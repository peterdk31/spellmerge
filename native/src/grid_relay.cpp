// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// BodyKernel's relay (see body_kernel.h; open-world OW10c, "A relay's window"): the room grid's
// layers' writers (core/projectiles/room_grid.gd) mirrored line by line on the grid's own arrays, read
// in place for one call (`Arr`): `relay_marks` is `RoomGrid._marks_box` with `_change_marks`,
// `relay_rect` and `relay_rects` are `gd_lay_one` (a wall, the void's wall, a mouth, a cut, a hole),
// `relay_middles` is `gd_middle_runs` (`_mark_middles`, `_mark_runs`: `wall_outside`'s and
// `build_unlaid`'s runs) and `relay_drop` is `_drop_marks`' window. Every write is bound to the relay's
// window (`_window`) as the GDScript's is, and the shut mouths' cells (`_shut_cells`) are kept with the
// marks as `_change_marks` keeps them, in the same order. The flags the GDScript sets (`_has_walls`,
// `_has_mouths`, `_has_holes`) are answered (`LAID_*`), and set by the GDScript (`RoomGrid._laid`).
// A grid whose arrays do not fit, a window or a box reaching past it, is refused (-1): the caller runs
// the GDScript (which errs where it would write outside), and nothing is written past an array.
// tests/core/test_native_relay.gd compares the two, byte for byte.

#include "body_kernel.h"
#include "packed.h"

#include <cstring>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/rect2i.hpp>
#include <godot_cpp/variant/variant.hpp>

using namespace godot;

namespace {

// RoomGrid's numbers (checked against the GDScript's by `relay_configure`).
constexpr double WALL_CELL = 8.0;
constexpr int64_t ROOM_CELL = 128;
constexpr int64_t MOUTH_CELL = 64;
constexpr int64_t BUILT_CELL = 32;
constexpr int64_t MARKS = ROOM_CELL | MOUTH_CELL | BUILT_CELL;
constexpr uint64_t ROOM_EIGHT = uint64_t(ROOM_CELL) * 0x0101010101010101ull;
constexpr uint64_t MOUTH_EIGHT = uint64_t(MOUTH_CELL) * 0x0101010101010101ull;
constexpr uint64_t BUILT_EIGHT = uint64_t(BUILT_CELL) * 0x0101010101010101ull;
constexpr uint64_t VOID_EIGHT = 0x0101010101010101ull;
constexpr int64_t LAY_WALL = 0;
constexpr int64_t LAY_VOID = 1;
constexpr int64_t LAY_MOUTH = 2;
constexpr int64_t LAY_CUT = 3;
constexpr int64_t LAY_HOLE = 4;
constexpr int64_t LAID_WALLS = 1;
constexpr int64_t LAID_MOUTHS = 2;
constexpr int64_t LAID_HOLES = 4;

bool same_number(const Dictionary &config, const char *name, double want) {
	const Variant value = config.get(name, Variant());
	if (value.get_type() == Variant::INT) {
		return double(int64_t(value)) == want;
	}
	return value.get_type() == Variant::FLOAT && double(value) == want;
}

// The grid's arrays and window for one call (`RoomGrid`'s members, read by name).
struct Relay {
	Arr<PackedByteArray> walls;
	Arr<PackedByteArray> voids;
	Arr<PackedByteArray> holes;
	Arr<PackedByteArray> walks;
	Arr<PackedByteArray> ground;
	Dictionary shut;
	Array window;
	int64_t w = 0;
	int64_t h = 0;
	Vector2 origin;
	std::vector<uint8_t> *inside = nullptr;

	// False (not logged: the GDScript lays it) when the arrays do not fit the grid's size, or a box of the
	// window reaches past it.
	bool load(Object *grid) {
		if (grid == nullptr) {
			return false;
		}
		w = grid->get("_wall_w");
		h = grid->get("_wall_h");
		const Rect2 bounds = grid->get("_bounds");
		origin = bounds.position;
		walls.load(grid, "_wall_cells");
		voids.load(grid, "_void_cells");
		holes.load(grid, "_hole_cells");
		walks.load(grid, "_walk_cells");
		ground.load(grid, "_ground_cells");
		shut = grid->get("_shut_cells");
		window = grid->get("_window");
		const int64_t cells = w * h;
		if (w < 1 || h < 1 || walls.n != cells || voids.n != cells || holes.n != cells || walks.n != cells || ground.n != cells) {
			return false;
		}
		// Every box of the window inside the grid (an empty one, `Rect2i()`, is): the writes are raw.
		for (int64_t i = 0; i < window.size(); i++) {
			const Rect2i box = window[i];
			if (box.size.x < 0 || box.size.y < 0 || (box.size.x > 0 && box.size.y > 0 &&
						(box.position.x < 0 || box.position.y < 0 || box.get_end().x > w || box.get_end().y > h))) {
				return false;
			}
		}
		return true;
	}

	// True when the cells from (x0, y0) up to (x1, y1) lie in the grid (or there are none).
	bool fits(int64_t x0, int64_t y0, int64_t x1, int64_t y1) const {
		return x1 <= x0 || y1 <= y0 || (x0 >= 0 && y0 >= 0 && x1 <= w && y1 <= h);
	}

	// `_window_boxes`.
	int64_t window_boxes() const { return window.size() > 1 ? window.size() : 1; }

	// `_clipped`.
	Rect2i clipped(int64_t at, int64_t x0, int64_t y0, int64_t x1, int64_t y1) const {
		if (x1 <= x0 || y1 <= y0) {
			return Rect2i();
		}
		const Rect2i box(int32_t(x0), int32_t(y0), int32_t(x1 - x0), int32_t(y1 - y0));
		if (window.is_empty()) {
			return box;
		}
		const Rect2i each = window[at];
		return box.intersection(each);
	}

	// `_in_window`.
	bool in_window(int64_t cell) const {
		if (window.is_empty()) {
			return true;
		}
		const Vector2i at(int32_t(cell % w), int32_t(cell / w));
		for (int64_t i = 0; i < window.size(); i++) {
			const Rect2i box = window[i];
			if (box.has_point(at)) {
				return true;
			}
		}
		return false;
	}

	// `_change_marks`: the only writer of a cell's marks, with the shut mouths' cells and the void's
	// grid kept with them.
	void change_marks(int64_t first, int64_t count, int64_t add, int64_t take, int64_t need, int64_t bar) {
		const int64_t both = ROOM_CELL | MOUTH_CELL;
		add &= MARKS;
		const int64_t keep = 255 & ~(take & MARKS);
		int64_t cell = first;
		const int64_t end = first + count;
		if ((add == ROOM_CELL || add == (ROOM_CELL | BUILT_CELL)) && keep == 255 && need == 0 && bar == 0) {
			const uint64_t add_eight = ROOM_EIGHT | (add != ROOM_CELL ? BUILT_EIGHT : 0);
			const int64_t last = end - 8;
			while (cell <= last) {
				uint64_t eight;
				std::memcpy(&eight, walls.p + cell, 8);
				const uint64_t mouths = eight & MOUTH_EIGHT;
				if (mouths != 0) {
					change_marks(cell, 8, add, 0, MOUTH_CELL, 0);
				}
				const uint64_t laid = eight | add_eight;
				std::memcpy(walls.p + cell, &laid, 8);
				const uint64_t walled = VOID_EIGHT & ~(mouths >> 6);
				std::memcpy(voids.p + cell, &walled, 8);
				cell += 8;
			}
		}
		while (cell < end) {
			const int64_t was = walls[cell];
			if ((was & need) == need && (was & bar) == 0) {
				const int64_t now = (was | add) & keep;
				if (now != was) {
					walls[cell] = uint8_t(now);
					if ((now & both) == both) {
						shut.set(cell, true);
					} else if ((was & both) == both) {
						shut.erase(cell);
					}
					const uint8_t walled = (now & both) == ROOM_CELL ? 1 : 0;
					if (walled != voids[cell]) {
						voids[cell] = walled;
					}
				}
			}
			cell += 1;
		}
	}

	// `_marks_box`.
	bool marks_box(int64_t x0, int64_t y0, int64_t x1, int64_t y1, int64_t add, int64_t take, int64_t need, int64_t bar) {
		bool wrote = false;
		for (int64_t at = 0; at < window_boxes(); at++) {
			const Rect2i box = clipped(at, x0, y0, x1, y1);
			if (box.size.x <= 0 || box.size.y <= 0) {
				continue;
			}
			wrote = true;
			for (int64_t y = box.position.y; y < box.get_end().y; y++) {
				change_marks(y * w + box.position.x, box.size.x, add, take, need, bar);
			}
		}
		return wrote;
	}

	// `gd_lay_one`.
	int64_t lay_one(int64_t op, const Rect2 &rect) {
		if (rect.size.x <= 0.0f || rect.size.y <= 0.0f) {
			return 0;
		}
		const Vector2 end = rect.get_end();
		const int64_t x0 = maxi(floori((double(rect.position.x) - double(origin.x)) / WALL_CELL), 0);
		const int64_t y0 = maxi(floori((double(rect.position.y) - double(origin.y)) / WALL_CELL), 0);
		const int64_t x1 = mini(ceili((double(end.x) - double(origin.x)) / WALL_CELL), w);
		const int64_t y1 = mini(ceili((double(end.y) - double(origin.y)) / WALL_CELL), h);
		int64_t laid = 0;
		if (op == LAY_WALL || op == LAY_VOID) {
			if (x1 > x0 && marks_box(x0, y0, x1, y1, ROOM_CELL | (op == LAY_WALL ? BUILT_CELL : 0), 0, 0, 0)) {
				laid = LAID_WALLS;
			}
			return laid;
		}
		if (op == LAY_MOUTH) {
			if (x1 <= x0) {
				return 0;
			}
			marks_box(x0, y0, x1, y1, MOUTH_CELL, 0, 0, ROOM_CELL);
		} else if (op == LAY_CUT) {
			marks_box(x0, y0, x1, y1, 0, MARKS, 0, 0);
		}
		for (int64_t at = 0; at < window_boxes(); at++) {
			const Rect2i box = clipped(at, x0, y0, x1, y1);
			for (int64_t y = box.position.y; y < box.get_end().y; y++) {
				for (int64_t x = box.position.x; x < box.get_end().x; x++) {
					const int64_t cell = y * w + x;
					if (op == LAY_MOUTH) {
						if ((walls[cell] & MOUTH_CELL) != 0) {
							laid = LAID_WALLS | LAID_MOUTHS;
						}
					} else if (op == LAY_CUT) {
						holes[cell] = 0;
						walks[cell] = ground[cell] != 0 ? 1 : 0;
					} else {
						holes[cell] = 1;
						walks[cell] = 1;
						laid = LAID_HOLES;
					}
				}
			}
		}
		return laid;
	}

	// `_fill_run`.
	static void fill(uint8_t *cells, int64_t from, int64_t count, uint8_t value) {
		if (count > 0) {
			std::memset(cells + from, value, size_t(count));
		}
	}

	// `_mark_middles` on the scratch `inside`.
	void mark_middles(const Rect2i &box, const Array &rects, uint8_t value, bool fresh) {
		const int64_t width = box.size.x;
		if (fresh) {
			inside->assign(size_t(width * box.size.y), 0);
		}
		for (int64_t i = 0; i < rects.size(); i++) {
			const Rect2 rect = rects[i];
			// Vector2 arithmetic, single precision, as GDScript's.
			const Vector2 low = (rect.position - origin) / real_t(WALL_CELL);
			const Vector2 high = (rect.get_end() - origin) / real_t(WALL_CELL);
			const int64_t x0 = maxi(ceili(double(low.x) - 0.5), box.position.x);
			const int64_t x1 = mini(ceili(double(high.x) - 0.5), box.get_end().x);
			if (x1 <= x0) {
				continue;
			}
			const int64_t y_end = mini(ceili(double(high.y) - 0.5), box.get_end().y);
			for (int64_t cy = maxi(ceili(double(low.y) - 0.5), box.position.y); cy < y_end; cy++) {
				fill(inside->data(), (cy - box.position.y) * width + x0 - box.position.x, x1 - x0, value);
			}
		}
	}

	// `PackedByteArray.find` on the scratch.
	int64_t find(uint8_t value, int64_t from) const {
		const int64_t size = int64_t(inside->size());
		for (int64_t i = from < 0 ? 0 : from; i < size; i++) {
			if ((*inside)[size_t(i)] == value) {
				return i;
			}
		}
		return -1;
	}

	// `_mark_runs`.
	bool mark_runs(const Rect2i &box, uint8_t value, int64_t add) {
		const int64_t width = box.size.x;
		const int64_t cells = width * box.size.y;
		const bool whole_rows = width == w;
		bool found = false;
		int64_t at = 0;
		while (at < cells) {
			const int64_t start = find(value, at);
			if (start < 0 || start >= cells) {
				break;
			}
			int64_t end = find(uint8_t(1 - value), start);
			if (end < 0 || end > cells) {
				end = cells;
			}
			if (!whole_rows) {
				end = mini(end, (start / width + 1) * width);
			}
			change_marks((box.position.y + start / width) * w + box.position.x + start % width, end - start, add, 0, 0, 0);
			found = true;
			at = end;
		}
		return found;
	}
};

} // namespace

bool BodyKernel::relay_configure(const Dictionary &config) {
	_relay_ready = same_number(config, "WALL_CELL", WALL_CELL) && same_number(config, "ROOM_CELL", ROOM_CELL) &&
			same_number(config, "MOUTH_CELL", MOUTH_CELL) && same_number(config, "BUILT_CELL", BUILT_CELL) &&
			same_number(config, "LAY_WALL", LAY_WALL) && same_number(config, "LAY_VOID", LAY_VOID) && same_number(config, "LAY_MOUTH", LAY_MOUTH) &&
			same_number(config, "LAY_CUT", LAY_CUT) && same_number(config, "LAY_HOLE", LAY_HOLE) && same_number(config, "LAID_WALLS", LAID_WALLS) &&
			same_number(config, "LAID_MOUTHS", LAID_MOUTHS) && same_number(config, "LAID_HOLES", LAID_HOLES);
	return _relay_ready;
}

int64_t BodyKernel::relay_marks(Object *grid, int64_t x0, int64_t y0, int64_t x1, int64_t y1, int64_t add, int64_t take, int64_t need, int64_t bar) const {
	Relay relay;
	if (!_relay_ready || !relay.load(grid) || !relay.fits(x0, y0, x1, y1)) {
		return -1;
	}
	return relay.marks_box(x0, y0, x1, y1, add, take, need, bar) ? 1 : 0;
}

int64_t BodyKernel::relay_rect(Object *grid, int64_t op, const Rect2 &rect) const {
	Relay relay;
	if (!_relay_ready || op < LAY_WALL || op > LAY_HOLE || !relay.load(grid)) {
		return -1;
	}
	return relay.lay_one(op, rect);
}

int64_t BodyKernel::relay_rects(Object *grid, int64_t op, const Array &rects, const Vector2 &place) const {
	Relay relay;
	if (!_relay_ready || op < LAY_WALL || op > LAY_HOLE || !relay.load(grid)) {
		return -1;
	}
	int64_t laid = 0;
	for (int64_t i = 0; i < rects.size(); i++) {
		const Rect2 rect = rects[i];
		laid |= relay.lay_one(op, Rect2(rect.position + place, rect.size));
	}
	return laid;
}

int64_t BodyKernel::relay_middles(Object *grid, const Array &among, const Array &but, int64_t value, int64_t add) const {
	Relay relay;
	if (!_relay_ready || (value != 0 && value != 1) || !relay.load(grid)) {
		return -1;
	}
	relay.inside = &_inside;
	bool found = false;
	for (int64_t at = 0; at < relay.window_boxes(); at++) {
		const Rect2i box = relay.clipped(at, 0, 0, relay.w, relay.h);
		if (box.size.x <= 0 || box.size.y <= 0) {
			continue;
		}
		relay.mark_middles(box, among, 1, true);
		relay.mark_middles(box, but, 0, false);
		if (relay.mark_runs(box, uint8_t(value), add)) {
			found = true;
		}
	}
	// The scratch let go (a whole grid's is megabytes), as the GDScript's.
	_inside.clear();
	_inside.shrink_to_fit();
	return found ? 1 : 0;
}

int64_t BodyKernel::relay_drop(Object *grid) const {
	Relay relay;
	if (!_relay_ready || !relay.load(grid)) {
		return -1;
	}
	for (int64_t i = 0; i < relay.window.size(); i++) {
		const Rect2i box = relay.window[i];
		for (int64_t y = box.position.y; y < box.get_end().y; y++) {
			Relay::fill(relay.walls.p, y * relay.w + box.position.x, box.size.x, 0);
			Relay::fill(relay.voids.p, y * relay.w + box.position.x, box.size.x, 0);
		}
	}
	if (!relay.shut.is_empty()) {
		const Array keys = relay.shut.keys();
		for (int64_t i = 0; i < keys.size(); i++) {
			const int64_t cell = keys[i];
			if (relay.in_window(cell)) {
				relay.shut.erase(cell);
			}
		}
	}
	return 0;
}

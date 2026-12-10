// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// BodyKernel's way-finding (see body_kernel.h): `AIWays._search` and `_lay_path`
// (gameplay/ai/ways.gd) mirrored line by line, the room grid's `walk_blocked` read in place. The same
// whole-number costs, heap keys, neighbour order and memo; it writes the caller's scratch arrays in
// place (sized by the caller) and keeps none of them. tests/gameplay/ai/test_ai_ways_native.gd
// compares the two, way by way.

#include "body_kernel.h"
#include "packed.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/variant.hpp>

using namespace godot;

namespace {

// AIWays' numbers (checked against the GDScript's by `way_configure`).
constexpr int64_t GRID_CELLS = 2;
constexpr int64_t STRAIGHT = 10;
constexpr int64_t DIAGONAL = 14;
constexpr int64_t COST_WEIGHT = 1;
constexpr int64_t GUESS_WEIGHT = 2;
constexpr int64_t MOST_CELLS = 4096;
constexpr int64_t KEY_BITS = 20;
constexpr int64_t KEY_MASK = (int64_t(1) << KEY_BITS) - 1;
constexpr int64_t STEP_X[8] = { 1, 0, -1, 0, 1, -1, -1, 1 };
constexpr int64_t STEP_Y[8] = { 0, 1, 0, -1, 1, 1, -1, -1 };
constexpr int64_t DIAGONAL_SIDES[4] = { 0b0011, 0b0110, 0b1100, 0b1001 };

bool same_ints(const Variant &value, const int64_t *want, int64_t count) {
	if (value.get_type() != Variant::ARRAY) {
		return false;
	}
	const Array values = value;
	if (values.size() != count) {
		return false;
	}
	for (int64_t i = 0; i < count; i++) {
		if (values[i].get_type() != Variant::INT || int64_t(values[i]) != want[i]) {
			return false;
		}
	}
	return true;
}

bool same_int(const Dictionary &config, const char *name, int64_t want) {
	const Variant value = config.get(name, Variant());
	return value.get_type() == Variant::INT && int64_t(value) == want;
}

// The room grid's walk layer, as `RoomGrid.walk_blocked` reads it.
struct WalkLayer {
	const uint8_t *walls = nullptr;
	const uint8_t *walks = nullptr;
	int64_t w = 0;
	int64_t h = 0;
	// `RoomGrid.walk_blocked`.
	inline bool blocked(int64_t x, int64_t y) const {
		if (x < 0 || x >= w || y < 0 || y >= h) {
			return true;
		}
		const int64_t cell = y * w + x;
		return walls[cell] != 0 || walks[cell] != 0;
	}
};

} // namespace

bool BodyKernel::way_configure(const Dictionary &config) {
	_ways_ready = same_int(config, "GRID_CELLS", GRID_CELLS) && same_int(config, "STRAIGHT", STRAIGHT) && same_int(config, "DIAGONAL", DIAGONAL) &&
			same_int(config, "COST_WEIGHT", COST_WEIGHT) && same_int(config, "GUESS_WEIGHT", GUESS_WEIGHT) && same_int(config, "MOST_CELLS", MOST_CELLS) &&
			same_int(config, "KEY_BITS", KEY_BITS) && same_ints(config.get("STEP_X", Variant()), STEP_X, 8) &&
			same_ints(config.get("STEP_Y", Variant()), STEP_Y, 8) && same_ints(config.get("DIAGONAL_SIDES", Variant()), DIAGONAL_SIDES, 4);
	return _ways_ready;
}

Vector2i BodyKernel::way_search(Object *grid, int64_t grid_x, int64_t grid_y, int64_t columns, int64_t rows, int64_t stamp, int64_t start, int64_t end,
		const PackedInt32Array &seen_array, const PackedInt32Array &shut_array, const PackedInt32Array &open_seen_array, const PackedByteArray &open_array,
		const PackedInt32Array &cost_array, const PackedInt32Array &came_array, const PackedInt64Array &heap_array, const PackedInt32Array &path_array) const {
	const Vector2i failed(-1, -1);
	ERR_FAIL_COND_V_MSG(!_ways_ready, failed, "BodyKernel: AIWays' numbers are not the kernel's (way_configure)");
	ERR_FAIL_NULL_V_MSG(grid, failed, "BodyKernel.way_search: no grid");
	// The grid's walk layer, read in place for this call (`RoomGrid._wall_cells`, `_walk_cells`).
	static const StringName WALL_CELLS("_wall_cells"), WALK_CELLS("_walk_cells"), WALL_W("_wall_w"), WALL_H("_wall_h");
	const Variant walls_value = grid->get(WALL_CELLS);
	const Variant walks_value = grid->get(WALK_CELLS);
	const Variant w_value = grid->get(WALL_W);
	const Variant h_value = grid->get(WALL_H);
	ERR_FAIL_COND_V_MSG(walls_value.get_type() != Variant::PACKED_BYTE_ARRAY || walks_value.get_type() != Variant::PACKED_BYTE_ARRAY ||
					w_value.get_type() != Variant::INT || h_value.get_type() != Variant::INT,
			failed, "BodyKernel.way_search: the room grid's walk layer is not as the kernel reads it");
	const PackedByteArray walls = walls_value;
	const PackedByteArray walks = walks_value;
	WalkLayer layer;
	layer.w = w_value;
	layer.h = h_value;
	ERR_FAIL_COND_V_MSG(layer.w < 0 || layer.h < 0 || walls.size() < layer.w * layer.h || walks.size() < layer.w * layer.h, failed,
			"BodyKernel.way_search: the room grid's cells are fewer than it says");
	layer.walls = walls.ptr();
	layer.walks = walks.ptr();
	const int64_t cells = columns * rows;
	ERR_FAIL_COND_V_MSG(columns <= 0 || rows <= 0 || seen_array.size() < cells || shut_array.size() < cells || open_seen_array.size() < cells ||
					open_array.size() < cells || cost_array.size() < cells || came_array.size() < cells || path_array.size() < cells ||
					heap_array.size() < 1 || cells > KEY_MASK + 1,
			failed, "BodyKernel.way_search: the scratch is smaller than the window");
	ERR_FAIL_COND_V_MSG(start < 0 || start >= cells || end < 0 || end >= cells, failed, "BodyKernel.way_search: start or end outside the window");

	// The caller's arrays, written in place (packed.h: `ptr()` shares the caller's buffer).
	int32_t *seen = const_cast<int32_t *>(seen_array.ptr());
	int32_t *shut = const_cast<int32_t *>(shut_array.ptr());
	int32_t *open_seen = const_cast<int32_t *>(open_seen_array.ptr());
	uint8_t *open = const_cast<uint8_t *>(open_array.ptr());
	int32_t *cost_of = const_cast<int32_t *>(cost_array.ptr());
	int32_t *came = const_cast<int32_t *>(came_array.ptr());
	int64_t *heap = const_cast<int64_t *>(heap_array.ptr());
	int32_t *path = const_cast<int32_t *>(path_array.ptr());
	const int32_t stamp32 = int32_t(stamp);

	// `AIWays._search`.
	const int64_t room = heap_array.size();
	const int64_t gx = end % columns;
	const int64_t gy = end / columns;
	int64_t size = 1;
	int64_t looked = 0;
	seen[start] = stamp32;
	cost_of[start] = 0;
	came[start] = -1;
	heap[0] = start;
	while (size > 0) {
		const int64_t cell = heap[0] & KEY_MASK;
		size -= 1;
		if (size > 0) {
			const int64_t last_key = heap[size];
			int64_t at = 0;
			while (true) {
				int64_t down = at * 2 + 1;
				if (down >= size) {
					break;
				}
				if (down + 1 < size && heap[down + 1] < heap[down]) {
					down += 1;
				}
				if (heap[down] >= last_key) {
					break;
				}
				heap[at] = heap[down];
				at = down;
			}
			heap[at] = last_key;
		}
		if (shut[cell] == stamp32) {
			continue;
		}
		shut[cell] = stamp32;
		looked += 1;
		if (cell == end) {
			// `AIWays._lay_path`: from `end` back along `came` to the start.
			int64_t count = 0;
			int64_t back = end;
			while (back >= 0) {
				count += 1;
				back = came[back];
			}
			ERR_FAIL_COND_V_MSG(count > path_array.size(), failed, "BodyKernel.way_search: the way is longer than the path's scratch");
			back = end;
			for (int64_t k = 0; k < count; k++) {
				path[k] = int32_t(back);
				back = came[back];
			}
			return Vector2i(int32_t(looked), int32_t(count));
		}
		if (looked >= MOST_CELLS) {
			return Vector2i(int32_t(looked), 0);
		}
		const int64_t x = cell % columns;
		const int64_t y = cell / columns;
		const int64_t here = cost_of[cell];
		int64_t side_open = 0;
		for (int64_t n = 0; n < 8; n++) {
			const int64_t nx = x + STEP_X[n];
			const int64_t ny = y + STEP_Y[n];
			if (nx < 0 || nx >= columns || ny < 0 || ny >= rows) {
				continue;
			}
			const int64_t next = ny * columns + nx;
			if (open_seen[next] != stamp32) {
				open_seen[next] = stamp32;
				// `AIWays._ground_at`.
				const int64_t cx = grid_x + nx * GRID_CELLS;
				const int64_t cy = grid_y + ny * GRID_CELLS;
				open[next] = (layer.blocked(cx, cy) || layer.blocked(cx + 1, cy) || layer.blocked(cx, cy + 1) || layer.blocked(cx + 1, cy + 1)) ? 0 : 1;
			}
			if (open[next] == 0) {
				continue;
			}
			int64_t cost = here + STRAIGHT;
			if (n < 4) {
				side_open |= int64_t(1) << n;
			} else {
				if ((side_open & DIAGONAL_SIDES[n - 4]) != DIAGONAL_SIDES[n - 4]) {
					continue;
				}
				cost = here + DIAGONAL;
			}
			if (shut[next] == stamp32 || (seen[next] == stamp32 && cost_of[next] <= cost)) {
				continue;
			}
			seen[next] = stamp32;
			cost_of[next] = int32_t(cost);
			came[next] = int32_t(cell);
			if (size >= room) {
				continue;
			}
			const int64_t dx = nx > gx ? nx - gx : gx - nx;
			const int64_t dy = ny > gy ? ny - gy : gy - ny;
			const int64_t guess = STRAIGHT * maxi(dx, dy) + (DIAGONAL - STRAIGHT) * mini(dx, dy);
			const int64_t key = (mini(cost * COST_WEIGHT + guess * GUESS_WEIGHT, KEY_MASK) << (KEY_BITS * 2)) | (mini(guess, KEY_MASK) << KEY_BITS) | next;
			int64_t up_at = size;
			size += 1;
			while (up_at > 0) {
				const int64_t up = (up_at - 1) >> 1;
				if (heap[up] <= key) {
					break;
				}
				heap[up_at] = heap[up];
				up_at = up;
			}
			heap[up_at] = key;
		}
	}
	return Vector2i(int32_t(looked), 0);
}

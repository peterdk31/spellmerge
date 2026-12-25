// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// A room's pits, drawn over its ground (`GroundKernel.draw_pits`): gameplay/feel/ground/ground_pits.gd,
// function by function, to the bit (the twin of tools/ground_pits.py, which says what a pit looks like
// and why).

#include "ground_kernel.h"
#include "ground_tools.h"

#include <set>
#include <utility>

using namespace godot;

namespace {

constexpr int64_t CELL = 8;
constexpr int64_t DETAIL = 2;
constexpr int64_t SIDE = CELL * DETAIL;
constexpr int64_t CORNER = 8;
constexpr int64_t JUTS = 3;
constexpr int64_t NORTH_JUTS[] = { -5, -2, 0, 1, 3, 6 };
constexpr int64_t RAGGED = 2;
constexpr int64_t WALL_FROM = 6;
constexpr int64_t HANG_MOST = 16;
constexpr int64_t SWEPT = 8;
constexpr int64_t FLOORED = 16;
constexpr int64_t NO_SIDE = -1048576;
enum Way { NORTH, EAST, SOUTH, WEST };
constexpr int64_t AWAY_X[] = { 0, 1, 0, -1 };
constexpr int64_t AWAY_Y[] = { -1, 0, 1, 0 };
enum Row { JOINT_ROW, LIT_ROW, FACE_ROW };
constexpr int64_t LENGTH = 9101;
constexpr int64_t JUT = 9102;
constexpr int64_t DEPTH = 9103;
constexpr int64_t TONE = 9104;
constexpr int64_t KIND = 9105;
constexpr int64_t WORN = 9106;
constexpr int64_t BLOCK = 9107;
constexpr int64_t GONE = 9108;
constexpr int64_t LOOSE = 9109;
constexpr int64_t BELOW = 9110;
constexpr int64_t RAG = 9131;
constexpr int64_t CRACK = 9132;
constexpr int64_t THING = 9133;

struct Cell {
	int64_t x = 0, y = 0;
};

// Which of a ground's cells are of a set, by place; none past its border.
struct Cells {
	int64_t cols, rows;
	std::vector<uint8_t> held;

	Cells(int64_t wide, int64_t high) : cols(wide), rows(high), held((size_t)(wide * high), 0) {}
	bool has(int64_t x, int64_t y) const { return x >= 0 && x < cols && y >= 0 && y < rows && held[(size_t)(y * cols + x)] != 0; }
	void put(const Cell &cell, uint8_t value) { held[(size_t)(cell.y * cols + cell.x)] = value; }
};

struct Stone {
	int64_t way, a0, a1, edge, jut, depth, key, kind, first, last;
};

struct Thing {
	Cell cell;
	String kind;
	int64_t at;
};

// `PackedByteArray.find`: the first `value` from `from` on, or -1.
int64_t find(const std::vector<uint8_t> &list, uint8_t value, int64_t from) {
	const void *at = from < (int64_t)list.size() ? std::memchr(list.data() + from, value, list.size() - (size_t)from) : nullptr;
	return at != nullptr ? (int64_t)((const uint8_t *)at - list.data()) : -1;
}

std::vector<int64_t> whole_numbers(const Array &list) {
	std::vector<int64_t> found;
	for (int64_t i = 0; i < list.size(); i++) {
		found.push_back((int64_t)(double)list[i]);
	}
	return found;
}

int64_t light_of(uint32_t word) { return (int64_t)((word & 0xFF) + ((word >> 8) & 0xFF) + ((word >> 16) & 0xFF)); }

struct Pits {
	int64_t w, h, seed;
	Taken floor, fine, under;
	std::vector<uint32_t> tones, cut, glows, rubble, wood, stuff_stone, stuff_root;
	uint32_t lip_light = 0, lip_dark = 0, sunk = 0, deep = 0;
	std::vector<int64_t> stone_length, stone_depth, courses, missing, block;
	int64_t gone = 0, sinks = 0, loose_share = 0, most = 0, shade = 0;
	std::vector<std::vector<uint32_t>> faces;
	std::vector<uint32_t> lights, joints;
	bool fades_sound = true;
	int64_t x0 = 0, y0 = 0, x1 = 0, y1 = 0, bw = 0;
	std::vector<uint8_t> open, base;
	std::vector<Thing> things;

	Pits(Dictionary &art, const Dictionary &spec, const Dictionary &shaft) :
			w((int64_t)art["width"] * DETAIL), h((int64_t)art["height"] * DETAIL), seed(inum(dict(spec, "shape"), "seed", 0)), floor(art, "floor"), fine(art, "fine_floor"), under(art, "fine_under") {
		read(shaft, spec["palette"]);
	}

	void read(const Dictionary &spec, const Dictionary &palette) {
		const Dictionary lip = dict(spec, "lip"), wall = dict(spec, "wall"), below = dict(spec, "below"), stuff = dict(spec, "things");
		const auto one = [&](const Dictionary &from, const char *name) { return word_of(colour_of(from.get(name, ""), palette)); };
		tones = words_of(arr(lip, "tones"), palette);
		lip_light = one(lip, "light");
		lip_dark = one(lip, "dark");
		sunk = one(lip, "sunk");
		stone_length = whole_numbers(arr(lip, "length"));
		stone_depth = whole_numbers(arr(lip, "depth"));
		gone = inum(lip, "gone", 0);
		sinks = inum(lip, "sinks", 0);
		loose_share = inum(lip, "loose", 0);
		deep = one(spec, "deep");
		cut = words_of(arr(spec, "cut"), palette);
		courses = whole_numbers(arr(wall, "courses"));
		missing = whole_numbers(arr(wall, "missing"));
		block = whole_numbers(arr(wall, "block"));
		std::vector<int64_t> fades = whole_numbers(arr(wall, "fade"));
		fades.push_back(100);
		const std::vector<uint32_t> plain = words_of(arr(wall, "faces"), palette);
		for (int64_t fade : fades) {
			fades_sound = fades_sound && fade >= 0 && fade <= 100;
			std::vector<uint32_t> faded;
			for (uint32_t face : plain) {
				faded.push_back(mix_words(face, deep, fade));
			}
			faces.push_back(faded);
			lights.push_back(mix_words(one(wall, "light"), deep, fade));
			joints.push_back(mix_words(one(wall, "joint"), deep, fade));
		}
		most = inum(wall, "most", 0);
		shade = inum(wall, "shade", 0);
		glows = words_of(arr(below, "glow"), palette);
		rubble = words_of(arr(below, "rubble"), palette);
		wood = words_of(arr(stuff, "wood"), palette);
		stuff_stone = words_of(arr(stuff, "stone"), palette);
		stuff_root = words_of(arr(stuff, "root"), palette);
	}

	// Whether the style has all that is read of it, each number where it makes sense: a list too short or a
	// range upside down is an error in the GDScript, and would be a crash here.
	bool sound() const {
		const auto range = [](const std::vector<int64_t> &list) { return list.size() == 2 && list[0] >= 1 && list[1] >= list[0]; };
		if (tones.empty() || cut.size() < 8 || glows.size() < 3 || rubble.size() < 2 || wood.size() < 3 || stuff_stone.size() < 3 || stuff_root.size() < 2) {
			return false;
		}
		// At most 16 courses: `_shaft` numbers its blocks by them.
		if (courses.empty() || courses.size() > 16 || missing.size() < courses.size() || faces.size() < courses.size() || faces[0].empty()) {
			return false;
		}
		return range(stone_length) && range(stone_depth) && range(block) && fades_sound;
	}

	// `_things_of`.
	void name_things(const Array &pits, bool mirror_x, bool mirror_y) {
		for (int64_t i = 0; i < pits.size(); i++) {
			const Dictionary pit = pits[i];
			if (!pit.has("shaft")) {
				continue;
			}
			const std::vector<int64_t> centre = whole_numbers(arr(pit, "centre"));
			ERR_CONTINUE_MSG(centre.size() != 2, "Ground: a pit with a shaft names no centre, so nothing sticks out of it.");
			Cell cell = { centre[0] / CELL, centre[1] / CELL };
			if (mirror_x) {
				cell.x = w / SIDE - 1 - cell.x;
			}
			if (mirror_y) {
				cell.y = h / SIDE - 1 - cell.y;
			}
			const Array shaft = pit["shaft"];
			for (int64_t k = 0; k < shaft.size(); k++) {
				const Dictionary thing = shaft[k];
				const int64_t at = inum(thing, "at", 0);
				ERR_CONTINUE_MSG(at <= 0 || at >= 100, "Ground: what sticks out of a pit's shaft stands within it, 1 to 99 per cent along.");
				things.push_back({ cell, thing.get("kind", ""), mirror_x ? 100 - at : at });
			}
		}
	}

	void run(const Array &pits, bool mirror_x, bool mirror_y) {
		// `pit_mask` and `cells_of`: the pits' world pixels, and the hole cells, row by row.
		const int64_t wide = w / DETAIL, high = h / DETAIL;
		std::vector<uint8_t> pit((size_t)(wide * high), 0);
		for (int64_t i = 0; i < pits.size(); i++) {
			fill_polygon(pit, wide, high, outline_points(pits[i]), 1);
		}
		if (mirror_x) {
			for (int64_t y = 0; y < high; y++) {
				std::reverse(pit.begin() + y * wide, pit.begin() + (y + 1) * wide);
			}
		}
		if (mirror_y) {
			for (int64_t y = 0; y < high / 2; y++) {
				std::swap_ranges(pit.begin() + y * wide, pit.begin() + (y + 1) * wide, pit.begin() + (high - 1 - y) * wide);
			}
		}
		name_things(pits, mirror_x, mirror_y);
		std::vector<Cell> cells;
		Cells left(wide / CELL, high / CELL);
		for (int64_t r = 0; r < high / CELL; r++) {
			for (int64_t c = 0; c < wide / CELL; c++) {
				if (pit[(size_t)((r * CELL + CELL / 2 - (int64_t)mirror_y) * wide + c * CELL + CELL / 2 - (int64_t)mirror_x)] != 0) {
					cells.push_back({ c, r });
					left.put({ c, r }, 1);
				}
			}
		}
		lay(pit, left);
		for (const Cell &start : cells) {
			if (!left.has(start.x, start.y)) {
				continue;
			}
			left.put(start, 0);
			std::vector<Cell> found = { start };
			for (size_t k = 0; k < found.size(); k++) {
				const Cell at = found[k];
				for (int64_t dy = -1; dy < 2; dy++) {
					for (int64_t dx = -1; dx < 2; dx++) {
						if (left.has(at.x + dx, at.y + dy)) {
							left.put({ at.x + dx, at.y + dy }, 0);
							found.push_back({ at.x + dx, at.y + dy });
						}
					}
				}
			}
			draw_pit(found);
		}
	}

	void lay(const std::vector<uint8_t> &pit, const Cells &held) {
		const int64_t wide = w / DETAIL, high = h / DETAIL;
		// Laid once all is asked, so what is asked is the floor as it was before any was laid.
		std::vector<int64_t> laid;
		// Each cell's: 0 not asked yet, 1 no floor of its own, 2 floored.
		std::vector<uint8_t> floored((size_t)(held.cols * held.rows), 0);
		for (int64_t at = find(pit, 1, 0); at >= 0; at = find(pit, 1, at + 1)) {
			const int64_t x = at % wide, y = at / wide, cx = x / CELL, cy = y / CELL;
			if (held.has(cx, cy)) {
				continue;
			}
			uint8_t &known = floored[(size_t)(cy * held.cols + cx)];
			if (known == 0) {
				known = has_floor(cx, cy, wide) ? 2 : 1;
			}
			if (known != 2) {
				continue;
			}
			laid.push_back(at);
			for (int way = 0; way < 4; way++) {
				const int64_t nx = x + AWAY_X[way], ny = y + AWAY_Y[way], fx = nx + AWAY_X[way], fy = ny + AWAY_Y[way];
				if (fx < 0 || fx >= wide || fy < 0 || fy >= high) {
					continue;
				}
				const int64_t q = ny * wide + nx;
				if (pit[(size_t)q] == 0 && floor.alpha(q) == 0 && floor.alpha(fy * wide + fx) != 0 && !held.has(nx / CELL, ny / CELL)) {
					laid.push_back(q);
				}
			}
		}
		for (int64_t at : laid) {
			const int64_t first = at / wide * DETAIL * w + at % wide * DETAIL;
			for (int64_t q : { first, first + 1, first + w, first + w + 1 }) {
				fine.set(q, tones[0]);
				under.set(q, 0);
			}
			floor.set(at, tones[0]);
		}
	}

	bool has_floor(int64_t cx, int64_t cy, int64_t wide) const {
		int64_t count = 0;
		for (int64_t j = 0; j < CELL; j++) {
			for (int64_t i = 0; i < CELL; i++) {
				count += floor.alpha((cy * CELL + j) * wide + cx * CELL + i) != 0;
			}
		}
		return count >= FLOORED;
	}

	void draw_pit(const std::vector<Cell> &cells) {
		Cells held(w / SIDE, h / SIDE);
		Cell least = cells[0], last = cells[0];
		for (const Cell &cell : cells) {
			held.put(cell, 1);
			least = { mini(least.x, cell.x), mini(least.y, cell.y) };
			last = { maxi(last.x, cell.x), maxi(last.y, cell.y) };
		}
		x0 = least.x * SIDE - SIDE;
		y0 = least.y * SIDE - SIDE;
		x1 = (last.x + 2) * SIDE;
		y1 = (last.y + 2) * SIDE;
		bw = x1 - x0;
		open.assign((size_t)(bw * (y1 - y0)), 0);
		for (const Cell &cell : cells) {
			mark(cell.x * SIDE, cell.y * SIDE, (cell.x + 1) * SIDE, (cell.y + 1) * SIDE, 1);
		}
		const std::vector<Stone> stones = stones_of(cells, held);
		cut_corners(cells, held);
		base = open;
		for (const Stone &stone : stones) {
			jut(stone);
		}
		ragged();
		open_out(cells, held);
		clear(cells);
		for (const Stone &stone : stones) {
			draw_stone(stone);
		}
		loose(stones);
		crack(stones);
		bevel();
		shaft(levels_of((last.y - least.y + 1) * SIDE));
		below(least.x * SIDE, least.y * SIDE, (last.x + 1) * SIDE, (last.y + 1) * SIDE);
		const int64_t left = x0 + SIDE, right = x1 - SIDE;
		for (const Thing &thing : things) {
			if (held.has(thing.cell.x, thing.cell.y)) {
				draw_thing(thing.kind, left + (right - left) * thing.at / 100, thing.at < 50 ? 1 : -1);
			}
		}
		coarse(x0 - SIDE, y0 - SIDE, x1 + SIDE, y1 + SIDE);
	}

	void mark(int64_t from_x, int64_t from_y, int64_t to_x, int64_t to_y, uint8_t value) {
		for (int64_t y = maxi(from_y, 0); y < mini(to_y, h); y++) {
			const int64_t row = (y - y0) * bw - x0;
			for (int64_t x = maxi(from_x, 0); x < mini(to_x, w); x++) {
				open[(size_t)(row + x)] = value;
			}
		}
	}

	std::vector<Stone> stones_of(const std::vector<Cell> &cells, const Cells &held) const {
		std::vector<Stone> found;
		for (int64_t way : { NORTH, WEST, EAST, SOUTH }) {
			const bool flat = way == NORTH || way == SOUTH;
			std::vector<std::pair<int64_t, int64_t>> sides;
			for (const Cell &cell : cells) {
				if (!held.has(cell.x + AWAY_X[way], cell.y + AWAY_Y[way])) {
					sides.emplace_back(flat ? cell.y : cell.x, flat ? cell.x : cell.y);
				}
			}
			std::sort(sides.begin(), sides.end());
			size_t k = 0;
			while (k < sides.size()) {
				const int64_t line = sides[k].first, first = sides[k].second;
				int64_t last = first;
				k++;
				while (k < sides.size() && sides[k].first == line && sides[k].second == last + 1) {
					last++;
					k++;
				}
				break_run(found, way, first * SIDE, (last + 1) * SIDE, (line + (way == EAST || way == SOUTH ? 1 : 0)) * SIDE);
			}
		}
		return found;
	}

	void break_run(std::vector<Stone> &found, int64_t way, int64_t a, int64_t end, int64_t edge) const {
		const int64_t low = stone_length[0], high = stone_length[1], first = a;
		while (a < end) {
			const int64_t key = hash4(seed, way, a, edge);
			int64_t size = low + hash2(key, LENGTH) % (high - low + 1);
			if (end - a - size < low) {
				size = end - a;
			}
			const int64_t roll = hash2(key, KIND) % 100;
			const int64_t juts = way == NORTH ? NORTH_JUTS[hash2(key, JUT) % 6] : hash2(key, JUT) % (2 * JUTS + 1) - JUTS;
			const int64_t depth = stone_depth[0] + hash2(key, DEPTH) % (stone_depth[1] - stone_depth[0] + 1);
			found.push_back({ way, a, a + size, edge, juts, depth, key, roll < gone ? 2 : (roll < gone + sinks ? 1 : 0), first, end });
			a += size;
		}
	}

	void jut(const Stone &stone) {
		const int64_t a0 = maxi(stone.a0, stone.first + CORNER), a1 = mini(stone.a1, stone.last - CORNER);
		if (a0 >= a1 || stone.jut == 0) {
			return;
		}
		const int64_t j = absi(stone.jut);
		const uint8_t value = stone.jut < 0 ? 1 : 0;
		const bool before = (stone.way == NORTH || stone.way == WEST) == (stone.jut < 0);
		const int64_t from = before ? stone.edge - j : stone.edge;
		if (stone.way == NORTH || stone.way == SOUTH) {
			mark(a0, from, a1, from + j, value);
		} else {
			mark(from, a0, from + j, a1, value);
		}
	}

	static std::vector<int64_t> profile(int64_t key, int64_t count, int64_t reach) {
		std::vector<int64_t> out;
		int64_t now = hash3(key, count, RAG) % (2 * reach + 1);
		while ((int64_t)out.size() < count) {
			const int64_t at = (int64_t)out.size();
			const int64_t step = 3 + hash3(key, at, RAG) % 7;
			const int64_t then = hash3(key, at, JUT) % (2 * reach + 1);
			const bool snapped_off = hash3(key, at, KIND) % 3 == 0;
			for (int64_t i = 0; i < step; i++) {
				out.push_back(snapped_off ? now : (now * (step - i) + then * i) / step);
			}
			now = then;
		}
		out.resize((size_t)count);
		return out;
	}

	void ragged() {
		int64_t key = hash4(seed, x0, y0, NORTH);
		std::vector<int64_t> starts = profile(key, bw, RAGGED), ends = profile(hash2(key, RAG), bw, RAGGED);
		std::vector<uint8_t> was = open;
		for (int64_t i = find(was, 1, 0); i >= 0;) {
			const int64_t end = find(was, 0, i), y = i / bw + y0;
			for (int64_t at = i; at < end; at++) {
				if (was[(size_t)(at - bw)] == 0) {
					move_end({ at % bw + x0, y }, { 0, 1 }, 0, starts[(size_t)(at % bw)] - RAGGED, 0);
				}
			}
			for (int64_t at = i; at < end; at++) {
				if (was[(size_t)(at + bw)] == 0) {
					move_end({ at % bw + x0, y }, { 0, 1 }, 1, ends[(size_t)(at % bw)] - RAGGED, 1);
				}
			}
			i = find(was, 1, end);
		}
		key = hash4(seed, x0, y0, WEST);
		starts = profile(key, y1 - y0, RAGGED);
		ends = profile(hash2(key, RAG), y1 - y0, RAGGED);
		was = open;
		for (int64_t i = find(was, 1, 0); i >= 0;) {
			const int64_t end = find(was, 0, i), row = i / bw;
			move_end({ i % bw + x0, row + y0 }, { 1, 0 }, 0, starts[(size_t)row] - RAGGED, 0);
			move_end({ (end - 1) % bw + x0, row + y0 }, { 1, 0 }, 1, ends[(size_t)row] - RAGGED, 1);
			i = find(was, 1, end);
		}
	}

	void move_end(Cell at, Cell along, int64_t past, int64_t off, int64_t value) {
		for (int64_t k = past + mini(0, off); k < past + maxi(0, off); k++) {
			const int64_t x = at.x + along.x * k, y = at.y + along.y * k;
			mark(x, y, x + 1, y + 1, (uint8_t)(off > 0 ? value : 1 - value));
		}
	}

	void crack(const std::vector<Stone> &stones) {
		for (const Stone &stone : stones) {
			if ((stone.way != NORTH && stone.way != SOUTH) || hash2(stone.key, CRACK) % 8 != 0) {
				continue;
			}
			int64_t x = stone.a0 + hash3(stone.key, CRACK, 1) % (stone.a1 - stone.a0);
			const int64_t back = stone.way == NORTH ? -1 : 1;
			const int64_t count = CORNER * 2 + 4 + hash3(stone.key, CRACK, 2) % 8;
			for (int64_t i = 0; i < count; i++) {
				const int64_t roll = hash4(stone.key, CRACK, 3, i) % 5;
				x += roll == 0 ? 1 : (roll == 1 ? -1 : 0);
				put_floor(x, stone.edge + back * (i - CORNER), lip_dark);
			}
		}
	}

	void cut_corners(const std::vector<Cell> &cells, const Cells &held) {
		std::set<std::pair<int64_t, int64_t>> corners;
		for (const Cell &cell : cells) {
			for (int64_t dx = 0; dx < 2; dx++) {
				for (int64_t dy = 0; dy < 2; dy++) {
					corners.emplace(cell.x + dx, cell.y + dy);
				}
			}
		}
		for (const std::pair<int64_t, int64_t> &corner : corners) {
			const int64_t cx = corner.first, cy = corner.second;
			const bool around[] = { held.has(cx - 1, cy - 1), held.has(cx, cy - 1), held.has(cx - 1, cy), held.has(cx, cy) };
			const int count = around[0] + around[1] + around[2] + around[3];
			if (count != 1 && count != 3) {
				continue;
			}
			const int64_t size = CORNER - hash4(seed, cx, cy, KIND) % 3;
			for (int i = 0; i < 4; i++) {
				if (around[i] != (count == 1)) {
					continue;
				}
				for (int64_t dy = 0; dy < size; dy++) {
					for (int64_t dx = 0; dx < size - dy; dx++) {
						const int64_t x = cx * SIDE + (i % 2 == 0 ? -1 - dx : dx), y = cy * SIDE + (i < 2 ? -1 - dy : dy);
						mark(x, y, x + 1, y + 1, count == 1 ? 0 : 1);
					}
				}
			}
		}
	}

	void open_out(const std::vector<Cell> &cells, const Cells &held) {
		for (int64_t way : { NORTH, WEST, EAST, SOUTH }) {
			const int64_t ax = AWAY_X[way], ay = AWAY_Y[way];
			for (const Cell &cell : cells) {
				if (held.has(cell.x + ax, cell.y + ay)) {
					continue;
				}
				for (int64_t k = 0; k < SIDE; k++) {
					const int64_t x = cell.x * SIDE + (ax == 0 ? k : (ax > 0 ? SIDE - 1 : 0));
					const int64_t y = cell.y * SIDE + (ay == 0 ? k : (ay > 0 ? SIDE - 1 : 0));
					if (floor_at(x + ax, y + ay) >= 0) {
						continue;
					}
					for (int64_t i = 0; i < SWEPT; i++) {
						const int64_t ix = x - ax * i, iy = y - ay * i, ox = x + ax * (i + 1), oy = y + ay * (i + 1);
						mark(ix, iy, ix + 1, iy + 1, 1);
						mark(ox, oy, ox + 1, oy + 1, 0);
					}
				}
			}
		}
	}

	void clear(const std::vector<Cell> &cells) {
		for (const Cell &cell : cells) {
			for (int64_t y = cell.y * SIDE; y < (cell.y + 1) * SIDE; y++) {
				for (int64_t x = cell.x * SIDE; x < (cell.x + 1) * SIDE; x++) {
					if (open[(size_t)((y - y0) * bw + x - x0)] == 0) {
						fine.set(y * w + x, tones[0]);
						under.set(y * w + x, 0);
					}
				}
			}
		}
		for (int64_t i = find(open, 1, 0); i >= 0;) {
			const int64_t end = find(open, 0, i), p = (i / bw + y0) * w + i % bw + x0;
			for (int64_t q = p; q < p + end - i; q++) {
				fine.set(q, 0);
				under.set(q, deep);
			}
			i = find(open, 1, end);
		}
	}

	// The floor's pixel (x, y), or -1 where there is none (the opening, the void).
	int64_t floor_at(int64_t x, int64_t y) const {
		if (x < 0 || x >= w || y < 0 || y >= h) {
			return -1;
		}
		const int64_t p = y * w + x;
		return fine.alpha(p) != 0 ? p : -1;
	}

	void put_floor(int64_t x, int64_t y, uint32_t word) {
		const int64_t p = floor_at(x, y);
		if (p >= 0) {
			fine.set(p, word);
		}
	}

	void bevel() {
		std::vector<Cell> dark, mid, lit;
		for (int64_t i = find(open, 1, 0); i >= 0;) {
			const int64_t end = find(open, 0, i), y = i / bw + y0, x = i % bw + x0, past = x + end - i;
			dark.push_back({ x - 1, y });
			lit.push_back({ past, y });
			mid.push_back({ past + 1, y });
			for (int64_t at = i; at < end; at++) {
				const int64_t ax = x + at - i;
				if (open[(size_t)(at - bw)] == 0) {
					dark.push_back({ ax, y - 1 });
				}
				if (open[(size_t)(at + bw)] == 0) {
					lit.push_back({ ax, y + 1 });
					mid.push_back({ ax, y + 2 });
					dark.push_back({ ax, y + 3 });
				}
			}
			i = find(open, 1, end);
		}
		for (const Cell &at : dark) {
			put_floor(at.x, at.y, lip_dark);
		}
		for (const Cell &at : mid) {
			put_floor(at.x, at.y, tones.back());
		}
		for (const Cell &at : lit) {
			put_floor(at.x, at.y, lip_light);
		}
	}

	void draw_stone(const Stone &s) {
		// The far lip is the floor's own flagstones, broken off.
		if (s.kind == 2 || s.way == NORTH) {
			return;
		}
		const bool low = s.kind == 1;
		if (s.way == SOUTH) {
			slab(s.a0, s.edge - s.jut, s.a1, s.edge + s.depth, s.key, low);
		} else if (s.way == WEST) {
			slab(s.edge - s.depth, s.a0, s.edge + s.jut, s.a1, s.key, low);
		} else {
			slab(s.edge - s.jut, s.a0, s.edge + s.depth, s.a1, s.key, low);
		}
	}

	void slab(int64_t left_x, int64_t top_y, int64_t right_x, int64_t foot_y, int64_t key, bool low) {
		const uint32_t tone = low ? sunk : tones[(size_t)(hash2(key, TONE) % (int64_t)tones.size())];
		const uint32_t first = low ? lip_dark : lip_light, last = low ? lip_light : lip_dark;
		int64_t cuts[4], lean[8];
		for (int64_t i = 0; i < 4; i++) {
			cuts[i] = hash3(key, WORN, i) % 6;
		}
		for (int64_t i = 0; i < 8; i++) {
			lean[i] = hash3(key, WORN, 4 + i) % 4;
		}
		const int64_t wide = maxi(1, right_x - left_x), high = maxi(1, foot_y - top_y);
		const int64_t speck_x = left_x + 3 + hash3(key, WORN, 12) % maxi(1, right_x - left_x - 5);
		const int64_t speck_y = top_y + 3 + hash3(key, WORN, 13) % maxi(1, foot_y - top_y - 5);
		const uint32_t speck = mix_words(tone, lip_dark, 40);
		std::vector<int64_t> tops, bottoms;
		for (int64_t along = 0; along < wide; along++) {
			tops.push_back(top_y + (lean[4] * (wide - along) + lean[5] * along) / wide);
			bottoms.push_back(foot_y - (lean[6] * (wide - along) + lean[7] * along) / wide);
		}
		for (int64_t y = maxi(0, top_y); y < mini(h, foot_y); y++) {
			const int64_t down = y - top_y;
			const int64_t left = left_x + (lean[0] * (high - down) + lean[1] * down) / high;
			const int64_t right = right_x - (lean[2] * (high - down) + lean[3] * down) / high;
			for (int64_t x = maxi(0, left); x < mini(w, right); x++) {
				const int64_t up = y - tops[(size_t)(x - left_x)], beneath = bottoms[(size_t)(x - left_x)] - 1 - y;
				const int64_t p = y * w + x;
				if (up < 0 || beneath < 0 || fine.alpha(p) == 0) {
					continue;
				}
				const int64_t from_left = x - left, from_right = right - 1 - x;
				const int64_t corner = mini(from_left, from_right) + mini(up, beneath) - cuts[(from_left > from_right ? 1 : 0) + (up > beneath ? 2 : 0)];
				if (corner < 0) {
					continue;
				}
				uint32_t word = tone;
				if (beneath == 0 || from_right == 0) {
					word = !low || beneath == 0 ? last : tone;
				} else if (up == 0 || from_left == 0 || corner == 0) {
					word = !low && hash4(x / 3, y / 3, key, WORN) % 4 == 0 ? tone : first;
				} else if (x == speck_x && y == speck_y) {
					word = speck;
				}
				fine.set(p, word);
			}
		}
	}

	void loose(const std::vector<Stone> &stones) {
		for (const Stone &stone : stones) {
			if (hash2(stone.key, LOOSE) % 100 >= loose_share) {
				continue;
			}
			const int64_t ax = AWAY_X[stone.way], ay = AWAY_Y[stone.way];
			const int64_t out = stone_depth[1] + 6 + hash3(stone.key, LOOSE, 1) % 20;
			const int64_t middle = (stone.a0 + stone.a1) / 2 + hash3(stone.key, LOOSE, 2) % 13 - 6;
			const int64_t cx = (ax == 0 ? middle : stone.edge) + ax * out, cy = (ay == 0 ? middle : stone.edge) + ay * out;
			const int64_t sw = 7 + hash3(stone.key, LOOSE, 3) % 5, sh = 5 + hash3(stone.key, LOOSE, 4) % 4;
			slab(cx - sw, cy - sh, cx + sw, cy + sh, hash3(stone.key, LOOSE, 5), hash3(stone.key, LOOSE, 6) % 3 != 0);
			coarse(cx - sw, cy - sh, cx + sw, cy + sh);
		}
	}

	std::vector<int64_t> levels_of(int64_t high) const {
		int64_t count = 0, run = (int64_t)cut.size();
		for (int64_t height : courses) {
			run += height;
			if (count > 0 && run * 100 > high * most) {
				break;
			}
			count++;
		}
		std::vector<int64_t> levels;
		for (int64_t course = 0; course < count; course++) {
			levels.push_back(course * (int64_t)courses.size() / count);
		}
		return levels;
	}

	void shaft(const std::vector<int64_t> &levels) {
		std::vector<int64_t> course_of, sizes, shifts;
		std::vector<Row> kind_of;
		for (int64_t course = 0; course < (int64_t)levels.size(); course++) {
			const int64_t height = courses[(size_t)course];
			for (int64_t row = 0; row < height; row++) {
				course_of.push_back(course);
				kind_of.push_back(row == height - 1 ? JOINT_ROW : (row == 0 ? LIT_ROW : FACE_ROW));
			}
			const int64_t size = block[0] + hash3(seed, course, BLOCK) % (block[1] - block[0] + 1);
			sizes.push_back(size);
			shifts.push_back((course % 2 != 0 ? size / 2 : 0) + hash3(seed, course, LENGTH) % size);
		}
		const int64_t walled = (int64_t)course_of.size();
		const std::vector<int64_t> thick = profile(hash4(seed, x0, y0, DEPTH), bw, 2);
		struct Column {
			int64_t top = 0, drop = 0, hang = 0;
			bool jointed = false, bare = false;
		};
		std::vector<Column> columns((size_t)bw);
		for (int64_t start : column_starts()) {
			const int64_t k = start % bw, x = k + x0;
			int64_t y = start / bw + y0;
			Column &c = columns[(size_t)k];
			if (open[(size_t)(start - bw)] == 0) {
				c.top = y;
				c.bare = floor_at(x, y - 1) < 0;
				c.jointed = is_jointed(x, y - 3);
				c.hang = 0;
				c.drop = NO_SIDE;
				if (base[(size_t)start] != 0) {
					c.drop = 0;
					while (base[(size_t)(start - (c.drop + 1) * bw)] != 0) {
						c.drop++;
					}
					c.hang = c.drop <= HANG_MOST ? c.drop : 0;
				}
			} else {
				c.drop = c.top - y;
			}
			if (c.bare) {
				continue;
			}
			const int64_t t = 3 + thick[(size_t)k];
			const bool sided = c.drop != NO_SIDE;
			const int64_t dark_from = sided ? c.top + maxi(t + 3 + c.hang, WALL_FROM + walled - c.drop) : h;
			int64_t course = -1, tone = -1;
			bool seam = false;
			for (int64_t at = start; y < dark_from && open[(size_t)at] != 0 && (at == start || base[(size_t)at] == 0 || base[(size_t)(at - bw)] != 0); at += bw, y++) {
				const int64_t d = y - c.top;
				uint32_t word = deep;
				if (d == 0) {
					word = hash3(seed, x / 5, THING) % 4 != 0 ? cut[0] : cut[1];
				} else if (d < t) {
					word = c.jointed ? joints[0] : cut[(size_t)mini(d, 4)];
				} else if (d < t + 3 + c.hang) {
					word = cut[(size_t)(5 + mini(d - t, 2))];
				} else {
					const int64_t hung = sided ? d + c.drop - WALL_FROM : -1, row = maxi(0, hung);
					if (row < walled) {
						if (course != course_of[(size_t)row]) {
							course = course_of[(size_t)row];
							const int64_t along = x + shifts[(size_t)course], size = sizes[(size_t)course];
							seam = along % size == 0;
							const int64_t key = hash4(seed, along / size, course, GONE);
							tone = hash2(key, GONE) % 100 < missing[(size_t)levels[(size_t)course]] ? -1 : hash2(key, TONE) % (int64_t)faces[0].size();
						}
						if (tone >= 0) {
							int64_t level = levels[(size_t)course], since = 0;
							while (since < shade && open[(size_t)(at - since - 1)] != 0) {
								since++;
							}
							if (since < shade) {
								level = mini(level + (since < shade / 2 ? 2 : 1), (int64_t)faces.size() - 1);
							}
							if (kind_of[(size_t)row] == JOINT_ROW || seam) {
								word = joints[(size_t)level];
							} else if (kind_of[(size_t)row] == LIT_ROW && hung >= 0) {
								word = lights[(size_t)level];
							} else {
								word = faces[(size_t)level][(size_t)tone];
							}
						}
					}
				}
				under.set(y * w + x, word);
			}
		}
	}

	std::vector<int64_t> column_starts() const {
		std::vector<int64_t> starts;
		for (int64_t at = bw; at < (int64_t)open.size(); at++) {
			if (open[(size_t)at] != 0 && (open[(size_t)(at - bw)] == 0 || (base[(size_t)at] != 0 && base[(size_t)(at - bw)] == 0))) {
				starts.push_back(at);
			}
		}
		return starts;
	}

	bool is_jointed(int64_t x, int64_t y) const {
		const int64_t p = floor_at(x, y);
		return p >= 0 && light_of(fine.get(p)) * 4 < light_of(tones[0]) * 3;
	}

	// -- what sticks out of a shaft --

	void draw_thing(const String &kind, int64_t x, int64_t way) {
		int64_t at = x - x0;
		while (at < (int64_t)base.size() && base[(size_t)at] == 0) {
			at += bw;
		}
		if (at >= (int64_t)base.size()) {
			return;
		}
		const int64_t y = at / bw + y0;
		if (floor_at(x, y - SWEPT) < 0) {
			return;
		}
		const int64_t key = hash4(seed, x, y, THING);
		if (kind == "beam") {
			beam(x, y + 17, way, key);
		} else if (kind == "stair") {
			stair(x, y, way, key);
		} else if (kind == "roots") {
			roots(x, y, way, key);
		} else if (kind == "pillar") {
			pillar(x, y, way, key);
		}
	}

	void paint(int64_t x, int64_t y, uint32_t word, int64_t dark) {
		if (x >= x0 && x < x1 && y >= y0 && y < y1 && open[(size_t)((y - y0) * bw + x - x0)] != 0) {
			under.set(y * w + x, mix_words(word, deep, mini(100, dark)));
		}
	}

	void beam(int64_t x, int64_t y, int64_t way, int64_t key) {
		for (int64_t j = -2; j < 9; j++) {
			for (int64_t i = -3; i < 2; i++) {
				paint(x + i * way, y + j, deep, 0);
			}
		}
		const int64_t length = 24 + hash2(key, 1) % 12;
		for (int64_t j = 0; j < 9; j++) {
			const int64_t to = length - hash3(key, 2, j / 2) % 7;
			for (int64_t i = 0; i < to; i++) {
				uint32_t word = j < 6 ? wood[1] : deep;
				if (j == 0) {
					word = wood[0];
				} else if (j == 6 || hash3(key, i / 5, j) % 6 == 0) {
					word = wood[2];
				}
				paint(x + i * way, y + i * 2 / 5 + j, word, 8 + i / 2);
			}
		}
	}

	void stair(int64_t x, int64_t y, int64_t way, int64_t key) {
		const std::vector<uint32_t> &stone = stuff_stone;
		const int64_t steps = 4 + hash2(key, 1) % 2;
		for (int64_t s = 0; s < steps; s++) {
			const bool all = s < steps - 1;
			for (int64_t i = 0; i < (all ? 10 : 5); i++) {
				const int64_t high = all ? 9 : 5 + hash3(key, 2, i / 2) % 4;
				for (int64_t j = 0; j < high + 3; j++) {
					paint(x + (s * 10 + i) * way, y + 13 + s * 6 + j, j == 0 ? stone[0] : (j < 3 ? stone[1] : (j < high ? stone[2] : deep)), 10 + s * 13);
				}
			}
		}
	}

	void roots(int64_t x, int64_t y, int64_t way, int64_t key) {
		const int64_t count = 4 + hash2(key, 1) % 3;
		for (int64_t r = 0; r < count; r++) {
			int64_t at = x + (r * 34 / count - 16 + hash3(key, 2, r) % 5) * way;
			const int64_t length = 14 + hash3(key, 3, r) % 26;
			for (int64_t i = 0; i < length; i++) {
				if (i % 3 == 2) {
					at += hash4(key, 4, r, i) % 3 - 1;
				}
				paint(at, y + 5 + i, stuff_root[0], i * 2);
				if (i * 2 < length) {
					paint(at + 1, y + 5 + i, stuff_root[1], i * 2);
				}
			}
		}
	}

	void pillar(int64_t x, int64_t y, int64_t way, int64_t key) {
		const std::vector<uint32_t> &stone = stuff_stone;
		for (int64_t i = 0; i < 16; i++) {
			const int64_t broken = hash3(key, 1, i / 3) % 7 + (way < 0 ? i : 15 - i) / 3;
			for (int64_t j = broken; j < 46; j++) {
				paint(x - 8 + i, y + 24 + j, j < broken + 2 ? stone[0] : (i % 5 == 0 || i > 12 ? stone[2] : stone[1]), 12 + (j - broken) * 2);
			}
		}
	}

	bool is_dark(int64_t x, int64_t y) const {
		if (x < x0 || x >= x1 || y < y0 || y >= y1 || open[(size_t)((y - y0) * bw + x - x0)] == 0) {
			return false;
		}
		const uint32_t now = under.get(y * w + x);
		return now == deep || std::find(glows.begin(), glows.end(), now) != glows.end();
	}

	void below(int64_t left, int64_t top, int64_t right, int64_t bottom) {
		const int64_t cx = (left + right) / 2 + (right - left) / 16, cy = top + (bottom - top) * 74 / 100;
		const int64_t rx = maxi(8, (right - left) * 34 / 100), ry = maxi(5, (bottom - top) * 17 / 100);
		for (int64_t y = maxi(y0, cy - ry); y < mini(y1, cy + ry + 1); y++) {
			const int64_t down = (y - cy) * (y - cy) * 100 / (ry * ry);
			int64_t reach = 0;
			while (reach < rx && (reach + 1) * (reach + 1) * 100 / (rx * rx) + down < 104) {
				reach++;
			}
			for (int64_t x = maxi(x0, cx - reach); x < mini(x1, cx + reach + 1); x++) {
				if (!is_dark(x, y)) {
					continue;
				}
				const int64_t far = (x - cx) * (x - cx) * 100 / (rx * rx) + down + hash4(x / 4, y / 2, seed, BELOW) % 24;
				int64_t k = far < 34 ? 2 : (far < 68 ? 1 : (far < 104 ? 0 : -1));
				const int64_t u = x - cx + rx, v = y - cy + ry;
				if (v % 7 == 0 || (u + v / 7 * 9 + v) % 19 == 0) {
					k--;
				}
				if (k >= 0) {
					under.set(y * w + x, glows[(size_t)k]);
				}
			}
		}
		for (int64_t i = 0; i < 2 + (right - left) / 40; i++) {
			const int64_t key = hash4(seed, left, top, BELOW + i);
			const int64_t x = cx - rx * 3 / 4 + hash2(key, 1) % maxi(1, rx * 3 / 2);
			const int64_t y = cy - ry / 2 + hash2(key, 2) % maxi(1, ry);
			const int64_t sw = 5 + hash2(key, 3) % 8, tall = 2 + hash2(key, 4) % 5;
			for (int64_t yy = y - 2; yy < y + tall; yy++) {
				for (int64_t xx = x; xx < x + sw; xx++) {
					if (is_dark(xx, yy)) {
						under.set(yy * w + xx, yy < y ? rubble[0] : rubble[1]);
					}
				}
			}
		}
	}

	void coarse(int64_t from_x, int64_t from_y, int64_t to_x, int64_t to_y) {
		const int64_t wide = w / DETAIL;
		for (int64_t y = maxi(0, from_y) / DETAIL; y < mini(h, to_y + 1) / DETAIL; y++) {
			for (int64_t x = maxi(0, from_x) / DETAIL; x < mini(w, to_x + 1) / DETAIL; x++) {
				floor.set(y * wide + x, fine.get(y * DETAIL * w + x * DETAIL));
			}
		}
	}
};

} // namespace

Dictionary GroundKernel::draw_pits(Dictionary art, const Dictionary &spec) const {
	const Array pits = arr(dict(spec, "shape"), "pits");
	const Array styles = arr(spec, "styles");
	const Dictionary shaft = styles.size() > 1 ? dict(styles[1], "shaft") : Dictionary();
	if (!pits.is_empty() && !shaft.is_empty()) {
		ERR_FAIL_COND_V_MSG((int64_t)art["width"] % CELL != 0 || (int64_t)art["height"] % CELL != 0, art, "Ground: a room is whole cells of 8 px, so its pits are not drawn.");
		Pits drawing(art, spec, shaft);
		ERR_FAIL_COND_V_MSG(!drawing.sound(), art, "Ground: the pits' style lacks something of its shaft (content/edges/README.md), so they are not drawn.");
		drawing.run(pits, spec.has("mirror_x") && (bool)spec["mirror_x"], spec.has("mirror_y") && (bool)spec["mirror_y"]);
	}
	return art;
}

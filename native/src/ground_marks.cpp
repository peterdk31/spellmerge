// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// What time and hands left on a laid room's floor (`GroundKernel.draw_marks`): gameplay/feel/ground/
// ground_marks.gd, function by function, to the bit (the twin of tools/ground_marks.py, which says what
// each looks like and why). A colour is worked out where it is wanted, with none of the GDScript's
// memos and pairs of pixels, which are only its speed.

#include "ground_kernel.h"
#include "ground_tools.h"

using namespace godot;

namespace {

constexpr int64_t DETAIL = 2;
constexpr int64_t STEP = 4;
constexpr int64_t DAB = 2;
constexpr int64_t SLAB_REACH = 90;
constexpr int64_t PIECE_X = 12, PIECE_Y = 8;
constexpr int64_t SLAB = 9203;
constexpr int64_t INLAY = 9204;
constexpr int64_t ROOT = 9205;

struct Point {
	int64_t x = 0, y = 0;
};
constexpr Point TRIES[] = {
	{ 0, 0 }, { 20, 0 }, { 0, 20 }, { -20, 0 }, { 0, -20 },
	{ 32, 32 }, { -32, 32 }, { 32, -32 }, { -32, -32 },
	{ 60, 0 }, { 0, 60 }, { -60, 0 }, { 0, -60 },
};

enum class Slab { SUNK, LIFTED, GONE };
enum class Pattern { NONE, STAR, MOON, SQUARES, CROSS, SUN, ROSETTE };

Pattern pattern_of(const String &name) {
	const char *const names[] = { "star", "moon", "squares", "cross", "sun", "rosette" };
	for (int i = 0; i < 6; i++) {
		if (name == names[i]) {
			return (Pattern)(i + 1);
		}
	}
	return Pattern::NONE;
}

inline int64_t square(int64_t v) { return v * v; }
inline int64_t whole(const Variant &v) { return (int64_t)(double)v; }

// `Hills`: smooth noise over a box of pixels, 0 to 255, each corner hashed once.
struct Hills {
	int64_t cell, x0, y0, wide;
	std::vector<int64_t> corners;

	Hills(Point least, Point most, int64_t size, int64_t key) :
			cell(size), x0(maxi(0, least.x) / size), y0(maxi(0, least.y) / size) {
		wide = maxi(0, most.x) / cell - x0 + 2;
		for (int64_t iy = y0; iy < maxi(0, most.y) / cell + 2; iy++) {
			for (int64_t ix = x0; ix < x0 + wide; ix++) {
				corners.push_back(hash3(ix, iy, key) % 256);
			}
		}
	}

	int64_t at(int64_t x, int64_t y) const {
		const int64_t fx = x % cell, fy = y % cell;
		const int64_t k = (y / cell - y0) * wide + x / cell - x0;
		const int64_t top = corners[k] * (cell - fx) + corners[k + 1] * fx;
		const int64_t foot = corners[k + wide] * (cell - fx) + corners[k + wide + 1] * fx;
		return (top * (cell - fy) + foot * fy) / (cell * cell);
	}
};

// `Look`: what a mark makes of a flagstone's pixel and of a joint's.
struct Look {
	uint32_t stone;
	int64_t stone_percent;
	uint32_t joint;
	int64_t joint_percent;
};

struct Marks {
	int64_t w, h, seed;
	Taken floor, fine;
	std::vector<uint32_t> stone, worn, edge, earth, root, inlay;
	Dictionary looks, palette;
	int64_t dark = 0;

	Marks(Dictionary &art, const Dictionary &spec) :
			w((int64_t)art["width"] * DETAIL), h((int64_t)art["height"] * DETAIL), seed(inum(dict(spec, "shape"), "seed", 0)), floor(art, "floor"), fine(art, "fine_floor") {
		const Dictionary ground = arr(spec, "grounds")[0];
		looks = dict(ground, "marks");
		palette = spec["palette"];
		stone = named("stone");
		worn = named("worn");
		edge = named("edge");
		earth = named("earth");
		root = named("root");
		inlay = named("inlay");
		dark = stone.empty() ? 0 : (int64_t)((stone[0] >> 8) & 0xFF) * 7;
	}

	std::vector<uint32_t> named(const Variant &name) const { return words_of(looks.get(name, Array()), palette); }

	bool dark_enough(int64_t p) const { return (int64_t)fine.green(p) * 8 >= dark; }
	void set_floor(int64_t x, int64_t y, uint32_t word) { floor.set(y / DETAIL * (w / DETAIL) + x / DETAIL, word); }

	// Whether the ground's marks have every colour a mark reads.
	bool sound() const { return !stone.empty() && worn.size() >= 2 && edge.size() >= 2 && earth.size() >= 2 && root.size() >= 2 && inlay.size() >= 3; }

	// Whether `mark` says all that its kind is drawn from, with places enough.
	bool sound(const Dictionary &mark, const String &kind) const {
		const int64_t places = arr(mark, "at").size();
		if (kind == "stain") {
			const Array radii = arr(mark, "radii");
			return places >= 1 && radii.size() == 2 && whole(radii[0]) > 0 && whole(radii[1]) > 0 && mark.has("of") && !named(mark["of"]).empty();
		}
		return places >= (kind == "roots" ? 2 : 1);
	}

	void run(const Array &marks, bool mirror_x, bool mirror_y) {
		for (int64_t index = 0; index < marks.size(); index++) {
			const Dictionary mark = marks[index];
			const String kind = mark.get("kind", "");
			ERR_CONTINUE_MSG(!sound(mark, kind), "Ground: a mark lacks its places, radii or colour, so it is not drawn.");
			const int64_t key = hash3(seed, index, SLAB);
			std::vector<Point> points;
			const Array places = arr(mark, "at");
			for (int64_t i = 0; i < places.size(); i++) {
				const Array place = places[i];
				const int64_t x = whole(place[0]) * DETAIL, y = whole(place[1]) * DETAIL;
				points.push_back({ mirror_x ? w - 1 - x : x, mirror_y ? h - 1 - y : y });
			}
			if (kind == "path") {
				path(points, inum(mark, "width", 0) * DETAIL / 2, key);
			} else if (kind == "stain") {
				const Array radii = arr(mark, "radii");
				stain(points[0], whole(radii[0]) * DETAIL, whole(radii[1]) * DETAIL, named(mark["of"])[0], key);
			} else if (kind == "sunk" || kind == "lifted" || kind == "gone") {
				const Slab as = kind == "sunk" ? Slab::SUNK : (kind == "lifted" ? Slab::LIFTED : Slab::GONE);
				for (const Point &at : points) {
					for (const Point &off : TRIES) {
						if (slab({ at.x + off.x, at.y + off.y }, as)) {
							break;
						}
					}
				}
			} else if (kind == "inlay") {
				draw_inlay(points[0], inum(mark, "radius", 0) * DETAIL, pattern_of(mark.get("pattern", "")), key);
			} else if (kind == "roots") {
				draw_roots(points[0], points[1], key);
			}
		}
	}

	// -- what they are drawn with --

	void tint(int64_t x, int64_t y, uint32_t to, int64_t percent) {
		if (x < 0 || x >= w || y < 0 || y >= h) {
			return;
		}
		const int64_t p = y * w + x;
		const uint32_t now = fine.get(p);
		if (now >> 24 == 0) {
			return;
		}
		const uint32_t word = mix_words(now, to, percent);
		fine.set(p, word);
		if (((x | y) & 1) == 0) {
			set_floor(x, y, word);
		}
	}

	uint32_t looked(uint32_t now, const Look &look) const {
		if (now >> 24 == 0) {
			return now;
		}
		if ((int64_t)((now >> 8) & 0xFF) * 8 >= dark) {
			return mix_words(now, look.stone, look.stone_percent);
		}
		return mix_words(now, look.joint, look.joint_percent);
	}

	void dab(int64_t x, int64_t y, const Look &look) {
		const int64_t p = y * w + x;
		// The 1x floor is drawn on its own: a joint that is left as it is stays its own there.
		const bool also = look.joint_percent > 0 || dark_enough(p);
		for (int64_t q : { p, p + 1, p + w, p + w + 1 }) {
			fine.set(q, looked(fine.get(q), look));
		}
		if (also) {
			set_floor(x, y, fine.get(p));
		}
	}

	bool is_stone(int64_t x, int64_t y) const { return x >= 0 && x < w && y >= 0 && y < h && dark_enough(y * w + x); }

	// -- the marks --

	void path(const std::vector<Point> &points, int64_t half, int64_t key) {
		const int64_t reach = half * 13 / 10, cols = w / STEP, rows = h / STEP;
		std::vector<uint8_t> blocks((size_t)(cols * rows), 0);
		const Hills hills({ 0, 0 }, { maxi(w, h), 440 }, 44, key), grit({ 0, 0 }, { maxi(w, h), 440 }, 10, key);
		for (size_t i = 0; i + 1 < points.size(); i++) {
			const Point a = points[i], b = points[i + 1];
			const bool flat = absi(b.x - a.x) >= absi(b.y - a.y);
			const Point from = flat ? Point{ a.x, b.x } : Point{ a.y, b.y };
			const Point side = flat ? Point{ a.y, b.y } : Point{ a.x, b.x };
			const Point limits = flat ? Point{ w, h } : Point{ h, w };
			const int64_t n = maxi(1, absi(from.y - from.x));
			const int64_t lean = square(side.y - side.x);
			const int64_t near = n * n * 256 / (n * n + lean);
			const int64_t aside = reach + reach * lean / (2 * n * n) + STEP;
			for (int64_t main = maxi(0, mini(from.x, from.y) - reach) / STEP; main < mini(limits.x, maxi(from.x, from.y) + reach) / STEP; main++) {
				const int64_t along = (main * STEP + 2 - from.x) * (from.y >= from.x ? 1 : -1);
				const int64_t on = clampi(along, 0, n);
				const int64_t middle = (side.x * (n - on) + side.y * on) / n;
				const int64_t past = square(along - on);
				const int64_t over = half * (35 + hills.at(main * STEP, 0) * 70 / 255 + grit.at(main * STEP, 0) * 25 / 255) / 100;
				const int64_t under = half * (35 + hills.at(main * STEP, 440) * 70 / 255 + grit.at(main * STEP, 440) * 25 / 255) / 100;
				for (int64_t cross = maxi(0, middle - aside) / STEP; cross < mini(limits.y, middle + aside) / STEP; cross++) {
					const int64_t off = cross * STEP + 2 - middle;
					const int64_t far = off * off * near / 256 + past;
					if (far >= reach * reach) {
						continue;
					}
					const int64_t wide = off < 0 ? under : over;
					const uint8_t much = far * 25 < wide * wide * 9 ? 3 : (far * 25 < wide * wide * 16 ? 2 : (far < wide * wide ? 1 : 0));
					uint8_t &block = blocks[(size_t)((flat ? cross : main) * cols + (flat ? main : cross))];
					block = std::max(block, much);
				}
			}
		}
		for (int64_t row = 0; row < rows; row++) {
			for (int64_t col = 0; col < cols; col++) {
				const int64_t much = blocks[(size_t)(row * cols + col)];
				if (much == 0) {
					continue;
				}
				const Look look = { worn[0], much * 13, worn[1], much * 26 };
				for (int64_t y = row * STEP; y < (row + 1) * STEP; y++) {
					for (int64_t x = col * STEP; x < (col + 1) * STEP; x++) {
						const int64_t p = y * w + x;
						const uint32_t word = looked(fine.get(p), look);
						fine.set(p, word);
						if (((x | y) & 1) == 0) {
							set_floor(x, y, word);
						}
					}
				}
			}
		}
	}

	void stain(Point at, int64_t rx, int64_t ry, uint32_t to, int64_t key) {
		const int64_t ox = rx * 5 / 4, oy = ry * 5 / 4;
		const Look rim = { to, 58, to, 58 }, middle = { to, 46, to, 46 }, between = { to, 34, to, 34 };
		const Hills hills({ at.x - ox - DAB, at.y - oy - DAB }, { at.x + ox, at.y + oy }, 34, key);
		for (int64_t y = maxi(0, at.y - oy) / DAB * DAB; y < mini(h, at.y + oy); y += DAB) {
			const int64_t down = (y - at.y) * (y - at.y) * 100 / (ry * ry);
			for (int64_t x = maxi(0, at.x - ox) / DAB * DAB; x < mini(w, at.x + ox); x += DAB) {
				int64_t far = (x - at.x) * (x - at.x) * 100 / (rx * rx) + down;
				if (far > 156) {
					continue;
				}
				far += hills.at(x, y) * 170 / 255;
				if (far >= 156) {
					continue;
				}
				dab(x, y, far >= 142 ? rim : (far < 80 ? middle : between));
			}
		}
	}

	bool slab(Point at, Slab kind) {
		if (!is_stone(at.x, at.y)) {
			return false;
		}
		constexpr int64_t half = SLAB_REACH + 8, wide = half * 2 + 1;
		std::vector<uint8_t> inside((size_t)(wide * wide), 0);
		const int64_t corner_x = at.x - half, corner_y = at.y - half;
		struct Run {
			int64_t first, last, y;
		};
		std::vector<Run> runs;
		std::vector<Point> left = { at };
		while (!left.empty()) {
			const Point from = left.back();
			left.pop_back();
			const int64_t y = from.y, row = (y - corner_y) * wide - corner_x, line = y * w;
			if (inside[(size_t)(row + from.x)] != 0) {
				continue;
			}
			int64_t first = from.x, last = from.x;
			while (first > 0 && dark_enough(line + first - 1)) {
				first--;
			}
			while (last < w - 1 && dark_enough(line + last + 1)) {
				last++;
			}
			if (at.x - first > SLAB_REACH || last - at.x > SLAB_REACH || absi(y - at.y) > SLAB_REACH) {
				return false;
			}
			for (int64_t i = first; i <= last; i++) {
				inside[(size_t)(row + i)] = 1;
			}
			runs.push_back({ first, last, y });
			for (int64_t next : { y - 1, y + 1 }) {
				if (next < 0 || next >= h) {
					continue;
				}
				const int64_t next_line = next * w, next_row = (next - corner_y) * wide - corner_x;
				bool before = false;
				for (int64_t i = first; i <= last; i++) {
					const bool stands = dark_enough(next_line + i);
					if (stands && !before && inside[(size_t)(next_row + i)] == 0) {
						left.push_back({ i, next });
					}
					before = stands;
				}
			}
		}
		const uint32_t light = edge[0], shade = edge[1];
		const int64_t rim = kind == Slab::GONE ? 6 : 3;
		const int64_t earths = (int64_t)earth.size();
		for (const Run &run : runs) {
			const int64_t y = run.y, row = (y - corner_y) * wide - corner_x;
			const int64_t above = row - rim * wide, below = row + 2 * wide;
			int64_t soil = 0;
			for (int64_t x = run.first; x <= run.last; x++) {
				int64_t part = inside[(size_t)(above + x)] == 0 || x - rim < run.first ? 1 : 0;
				if ((part == 0 || kind == Slab::LIFTED) && (inside[(size_t)(below + x)] == 0 || x + 2 > run.last)) {
					part = 2;
				}
				if (kind == Slab::GONE && (x == run.first || x % 3 == 0)) {
					const int64_t roll = hash4(x / 3, y / 2, seed, SLAB);
					soil = roll % (earths - 1) + (roll / 64 % 23 == 0 ? 8 : 0);
				}
				const int64_t p = y * w + x;
				uint32_t word = fine.get(p);
				if (kind == Slab::LIFTED) {
					word = mix_words(word, light, part == 1 ? 55 : 26);
				} else if (kind == Slab::GONE) {
					word = mix_words(word, earth[(size_t)(soil % 8)], 78);
					if (soil >= 8) {
						word = mix_words(word, earth[(size_t)(earths - 1)], 70);
					}
				} else {
					word = mix_words(word, shade, 36);
				}
				if (part != 0 && kind != Slab::LIFTED) {
					word = mix_words(word, part == 1 ? shade : light, part == 1 ? 60 : 55);
				} else if (part == 2) {
					word = mix_words(word, shade, 60);
				}
				fine.set(p, word);
				if (((x | y) & 1) == 0) {
					set_floor(x, y, word);
				}
			}
		}
		return true;
	}

	void draw_inlay(Point at, int64_t r, Pattern pattern, int64_t key) {
		// Each piece's: 0 not asked yet, 1 lost, 2 worn, 3 kept (by the first of its pixels asked).
		const int64_t cols = w / PIECE_X + 1;
		std::vector<uint8_t> pieces((size_t)(cols * (h / PIECE_Y + 1)), 0);
		const Hills hills({ at.x - r - DETAIL, at.y - r - DETAIL }, { at.x + r, at.y + r }, 40, key);
		for (int64_t y = maxi(0, at.y - r) / DETAIL * DETAIL; y < mini(h, at.y + r + 1); y += DETAIL) {
			for (int64_t x = maxi(0, at.x - r) / DETAIL * DETAIL; x < mini(w, at.x + r + 1); x += DETAIL) {
				const int64_t what = pattern_at(pattern, x - at.x, y - at.y, r);
				if (what == 0) {
					continue;
				}
				const int64_t px = x / PIECE_X, py = y / PIECE_Y;
				uint8_t &piece = pieces[(size_t)(py * cols + px)];
				if (piece == 0) {
					piece = hash4(px, py, key, INLAY) % 100 < 14 ? 1 : (hills.at(x, y) > 150 ? 2 : 3);
				}
				if (piece != 1) {
					const uint32_t of = inlay[(size_t)(what - 1)];
					dab(x, y, { of, piece == 2 ? 50 : 78, of, 0 });
				}
			}
		}
	}

	void draw_roots(Point at, Point to, int64_t key) {
		const bool flat = absi(to.x - at.x) >= absi(to.y - at.y);
		const int64_t n = maxi(1, maxi(absi(to.x - at.x), absi(to.y - at.y)));
		const Hills hills({ 0, 0 }, { n, 0 }, 24, key), twigs({ 0, 0 }, { 48, n }, 9, key);
		for (int64_t i = 0; i < n; i++) {
			const int64_t wander = hills.at(i, 0) * 28 / 255 - 14;
			const int64_t x = (at.x * (n - i) + to.x * i) / n + (flat ? 0 : wander);
			const int64_t y = (at.y * (n - i) + to.y * i) / n + (flat ? wander : 0);
			if (i % 26 == 13) {
				const int64_t twig = hash3(key, i, ROOT);
				const int64_t side = twig % 2 != 0 ? 1 : -1;
				const int64_t on = flat ? (to.x >= at.x ? 1 : -1) : (to.y >= at.y ? 1 : -1);
				for (int64_t j = 0; j < 14 + twig / 8 % 34; j++) {
					const int64_t off = side * (j * 7 / 10 + twigs.at(j, i) * 6 / 255);
					draw_root(x + (flat ? j * on : off), y + (flat ? off : j * on), j < 9 ? 2 : 1, flat);
				}
			}
			draw_root(x, y, 1 + (n - i) * 5 / n, flat);
		}
	}

	void draw_root(int64_t x, int64_t y, int64_t thick, bool flat) {
		for (int64_t k = 0; k < thick + 2; k++) {
			const bool bark = k < thick;
			tint(flat ? x : x + k, flat ? y + k : y, bark ? (k == 0 && thick > 1 ? root[0] : root[1]) : edge[1], bark ? 80 : 25);
		}
	}

	// `_pattern`: 0 the floor, 1 dark stone, 2 pale stone, 3 the groove round them.
	static int64_t pattern_at(Pattern name, int64_t dx, int64_t dy, int64_t r) {
		const bool along_x = absi(dx) >= absi(dy);
		const int64_t ax = along_x ? absi(dx) : absi(dy), ay = along_x ? absi(dy) : absi(dx);
		const int64_t d2 = ax * ax + ay * ay;
		if (name == Pattern::SQUARES) {
			if (ax > r - 8) {
				return ax < r - 2 ? 2 : 3;
			}
			if (ax + ay > r - 12 && ax + ay < r - 2) {
				return 1;
			}
			if (ax < r * 34 / 100) {
				return ax > r * 34 / 100 - 3 ? 3 : 1 + ((dx + 1200) / 14 + (dy + 1200) / 14) % 2;
			}
			return 0;
		}
		if (d2 > r * r) {
			return 0;
		}
		if (d2 >= (r - 7) * (r - 7)) {
			return 2;
		}
		if (d2 >= (r - 10) * (r - 10)) {
			return 3;
		}
		const int64_t n = r - 14;
		if (d2 > n * n) {
			return 0;
		}
		switch (name) {
			case Pattern::STAR: {
				if (ay * 100 < (n - ax) * 24) {
					return 1 + (int64_t)((dx * dy > 0) == along_x);
				}
				const int64_t along = (ax + ay) * 71 / 100, across = (ax - ay) * 71 / 100;
				if (across * 100 < (n * 68 / 100 - along) * 30) {
					return 1 + (int64_t)along_x;
				}
				return d2 > square(n * 46 / 100) && d2 < square(n * 46 / 100 + 3) ? 3 : 0;
			}
			case Pattern::MOON:
				if (d2 < square(n * 84 / 100) && square(dx - n * 34 / 100) + dy * dy > square(n * 64 / 100)) {
					return 2;
				}
				return absi(dx - n * 40 / 100) + absi(dy) < n * 16 / 100 ? 1 : 0;
			case Pattern::CROSS: {
				if (d2 < square(n * 30 / 100)) {
					return d2 < square(n * 30 / 100 - 3) ? 2 : 3;
				}
				const int64_t edge = 5 + ax * 26 / 100;
				return ay > edge ? 0 : (ay > edge - 3 ? 3 : 1);
			}
			case Pattern::SUN:
				if (d2 < square(n * 36 / 100)) {
					return d2 < square(n * 36 / 100 - 3) ? 2 : 3;
				}
				if (d2 < square(n * 44 / 100)) {
					return 0;
				}
				if (ay * 100 < ax * 13 || (ax - ay) * 100 < (ax + ay) * 13) {
					return 1;
				}
				return absi(ay * 1000 - ax * 414) < ax * 90 && d2 < square(n * 76 / 100) ? 2 : 0;
			case Pattern::ROSETTE: {
				const int64_t c = n / 2;
				const int64_t one = square(ax - c) + ay * ay - c * c, two = ax * ax + square(ay - c) - c * c;
				if (mini(absi(one), absi(two)) < c * 4) {
					return 3;
				}
				return one < 0 && two < 0 ? 2 : (d2 < square(n * 20 / 100) ? 1 : 0);
			}
			default:
				return 0;
		}
	}
};

} // namespace

Dictionary GroundKernel::draw_marks(Dictionary art, const Dictionary &spec) const {
	const Array marks = arr(dict(spec, "shape"), "marks");
	if (!marks.is_empty()) {
		Marks drawing(art, spec);
		ERR_FAIL_COND_V_MSG(!drawing.sound(), art, "Ground: its marks lack colours (content/grounds/README.md), so none is drawn.");
		drawing.run(marks, spec.has("mirror_x") && (bool)spec["mirror_x"], spec.has("mirror_y") && (bool)spec["mirror_y"]);
	}
	return art;
}

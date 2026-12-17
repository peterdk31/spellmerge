// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `ShotKernel.saw_roll`: a Saw disc's roll along the floor (`CarrierSaw._gd_roll_by` and the `_roll`
// and `_go` it calls each step, core/spells/carriers/saw.gd), line by line, to the bit (the owner,
// 2026-12-17: "Anything that can be moved into native code and yield better performance should do
// so"). The disc rolls STEP pixels at a time, each step the way most toward its wall that is free
// (`RoomGrid.circle_blocked` with holes, mirrored here), or, rolling free with nothing within its
// reach, the whole roll at once (`RoomGrid.square_clear`). It sends nothing and calls no script: a
// disc that lets go of its wall with homing is handed back with what is left of its roll, and
// GDScript picks its target (`_home`) and hands the rest back here. It reads the carrier's rows, the
// manager's room grid and its arrays in place and writes the disc's row through their shared
// buffers; it grows none: with a size not as it expects it writes nothing and refuses (-2), and
// GDScript rolls it. tests/core/test_native_saw.gd compares the two byte for byte.

#include "shot_kernel.h"
#include "dmath.h"
#include "packed.h"

#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/rect2.hpp>

namespace {

using namespace godot;

// CarrierSaw's constants (checked against the script by `saw_check`).
constexpr double S_PI = 3.1415926535897932384626433833;
constexpr double S_STEP = 4.0;
constexpr double S_TURN_STEP = S_PI / 30.0;
constexpr double S_TURN_MOST = S_PI / 2.0;
constexpr double S_LOST_TURN = S_PI * 1.1;
constexpr double S_ROLL_DONE = -1.0;
constexpr double S_ROLL_REFUSED = -2.0;
// The room grid's.
constexpr double S_WALL_CELL = 8.0;
constexpr double S_TAU = 6.2831853071795864769252867666;

struct SawConstant {
	const char *name;
	double value;
};

const SawConstant SAW_CONSTANTS[] = {
	{ "STEP", S_STEP },
	{ "TURN_STEP", S_TURN_STEP },
	{ "TURN_MOST", S_TURN_MOST },
	{ "LOST_TURN", S_LOST_TURN },
	{ "ROLL_DONE", S_ROLL_DONE },
	{ "ROLL_REFUSED", S_ROLL_REFUSED },
	{ "PI", S_PI },
	{ "TAU", S_TAU },
	{ "WALL_CELL", S_WALL_CELL },
};

// Every member it reads: of the carrier, the manager and its room grid, with their types (checked by
// `saw_check`).
#define SAW_FIELDS(X) \
	X(at, "_sd_at", PACKED_VECTOR2_ARRAY) \
	X(dir, "_sd_dir", PACKED_VECTOR2_ARRAY) \
	X(side, "_sd_side", PACKED_INT32_ARRAY) \
	X(free_turn, "_sd_free_turn", PACKED_FLOAT32_ARRAY) \
	X(spin, "_sd_spin", PACKED_INT32_ARRAY) \
	X(rolled, "_sd_rolled", PACKED_FLOAT32_ARRAY) \
	X(grind, "_sd_grind", PACKED_BYTE_ARRAY)

#define SAW_GRID_FIELDS(X) \
	X(g_bounds, "_bounds", RECT2) \
	X(g_has_walls, "_has_walls", BOOL) \
	X(g_footprints, "_footprints_laid", INT) \
	X(g_has_holes, "_has_holes", BOOL) \
	X(g_wall_cells, "_wall_cells", PACKED_BYTE_ARRAY) \
	X(g_ground_cells, "_ground_cells", PACKED_BYTE_ARRAY) \
	X(g_walk_cells, "_walk_cells", PACKED_BYTE_ARRAY) \
	X(g_wall_w, "_wall_w", INT) \
	X(g_wall_h, "_wall_h", INT)

struct SawNames {
#define SN_DECLARE(id, gd, type) StringName id = StringName(gd);
	SAW_FIELDS(SN_DECLARE)
	SAW_GRID_FIELDS(SN_DECLARE)
#undef SN_DECLARE
	StringName m_room_grid = StringName("_room_grid");
};

SawNames *saw_names = nullptr;

const SawNames &snames() {
	if (saw_names == nullptr) {
		saw_names = new SawNames();
	}
	return *saw_names;
}

// The rim's eight ways (`RoomGrid._rim`), worked out once: the same numbers at every call.
struct SawRim {
	Vector2 p[8];
	SawRim() {
		for (int n = 0; n < 8; n++) {
			p[n] = dmath::from_angle((double)n * S_TAU / 8.0);
		}
	}
};

const SawRim &rim() {
	static const SawRim r;
	return r;
}

// One call's arrays and numbers: the disc's row in the carrier's rows, and the room grid.
struct SawRoll {
	Arr<PackedVector2Array> at, dir;
	Arr<PackedInt32Array> side, spin;
	Arr<PackedFloat32Array> free_turn, rolled;
	Arr<PackedByteArray> grind, wall_cells, ground_cells, walk_cells;
	int64_t wall_w = 0, wall_h = 0, footprints = 0;
	Rect2 bounds;
	bool has_walls = false, has_holes = false;
	// The grid a step minds: `_walk_cells` with holes, else `_ground_cells` (`circle_blocked(.., true)`).
	const uint8_t *ground = nullptr;

	// `RoomGrid._square_clear(center, half, 255, ground, has_holes)`.
	bool square_clear(const Vector2 &center, double half) const {
		const Vector2 low = center - Vector2((real_t)half, (real_t)half);
		const Vector2 high = center + Vector2((real_t)half, (real_t)half);
		if (!(bounds.has_point(low) && bounds.has_point(high))) {
			return false;
		}
		if (!has_walls && footprints == 0 && !has_holes) {
			return true;
		}
		const int64_t x0 = maxi(floori(((double)low.x - (double)bounds.position.x) / S_WALL_CELL), 0);
		const int64_t y0 = maxi(floori(((double)low.y - (double)bounds.position.y) / S_WALL_CELL), 0);
		const int64_t x1 = mini(floori(((double)high.x - (double)bounds.position.x) / S_WALL_CELL), wall_w - 1);
		const int64_t y1 = mini(floori(((double)high.y - (double)bounds.position.y) / S_WALL_CELL), wall_h - 1);
		for (int64_t cy = y0; cy <= y1; cy++) {
			for (int64_t cx = x0; cx <= x1; cx++) {
				if (wall_cells.p[cy * wall_w + cx] != 0 || ground[cy * wall_w + cx] != 0) {
					return false;
				}
			}
		}
		return true;
	}

	// `RoomGrid.square_clear(center, half, true)`.
	bool square_clear_holes(const Vector2 &center, double half) const {
		if (!(half >= 0.0)) {
			return false;
		}
		return square_clear(center, half);
	}

	// `RoomGrid.circle_blocked(center, radius, true)`.
	bool blocked(const Vector2 &center, double radius) const {
		if (radius >= 0.0 && square_clear(center, radius)) {
			return false;
		}
		const SawRim &r = rim();
		for (int n = 0; n < 9; n++) {
			Vector2 point = center;
			if (n > 0) {
				point += vmul(r.p[n - 1], radius);
			}
			if (!bounds.has_point(point)) {
				return true;
			}
			if (!has_walls && footprints == 0 && !has_holes) {
				continue;
			}
			const int64_t cx = floori(((double)point.x - (double)bounds.position.x) / S_WALL_CELL);
			const int64_t cy = floori(((double)point.y - (double)bounds.position.y) / S_WALL_CELL);
			if (cx >= 0 && cx < wall_w && cy >= 0 && cy < wall_h && (wall_cells.p[cy * wall_w + cx] != 0 || ground[cy * wall_w + cx] != 0)) {
				return true;
			}
		}
		return false;
	}

	// A PackedFloat32Array's `+=` in GDScript: read as a double, added, stored as a float.
	static void add_to(float &slot, double by) {
		slot = (float)((double)slot + by);
	}

	// `CarrierSaw._go`.
	void go(int64_t a, Vector2 way, double length) {
		way = way.normalized();
		dir[a] = way;
		at[a] = at[a] + vmul(way, length);
		add_to(rolled[a], length);
	}

	// `CarrierSaw._roll` for disc `a`, one step `length` pixels round `radius`: true when it let go of
	// its wall (`_roll` then calls `_home`).
	bool roll(int64_t a, double length, double radius) {
		const Vector2 from = at[a];
		const Vector2 d = dir[a];
		const int32_t s = side[a];
		if (s == 0) {
			if (!blocked(from + vmul(d, length), radius)) {
				at[a] = from + vmul(d, length);
				add_to(rolled[a], length);
				return false;
			}
			const int64_t tries = ceili(S_PI / S_TURN_STEP);
			for (int64_t k = 1; k < tries + 1; k++) {
				for (int flip = 0; flip < 2; flip++) {
					const int32_t way = flip == 0 ? spin[a] : -spin[a];
					const Vector2 turned = dmath::rotated(d, S_TURN_STEP * (double)k * (double)way);
					if (!blocked(from + vmul(turned, length), radius)) {
						side[a] = -way;
						free_turn[a] = 0.0f;
						grind[a] = 1;
						go(a, turned, length);
						return false;
					}
				}
			}
			dir[a] = -d;
			return false;
		}
		const double most = minf(length / maxf(radius, 1.0), S_TURN_MOST);
		double turn = most;
		bool first = true;
		while (turn > -S_PI) {
			const Vector2 turned = dmath::rotated(d, turn * (double)s);
			if (!blocked(from + vmul(turned, length), radius)) {
				if (first) {
					add_to(free_turn[a], turn);
					if ((double)free_turn[a] >= S_LOST_TURN && !blocked(from + vmul(d, length), radius)) {
						side[a] = 0;
						free_turn[a] = 0.0f;
						go(a, d, length);
						return true;
					}
					if ((double)free_turn[a] >= S_LOST_TURN) {
						free_turn[a] = 0.0f;
					}
				} else {
					free_turn[a] = 0.0f;
					grind[a] = 1;
				}
				go(a, turned, length);
				return false;
			}
			first = false;
			turn -= S_TURN_STEP;
		}
		dir[a] = -d;
		side[a] = -s;
		grind[a] = 1;
		return false;
	}

	// `CarrierSaw._gd_roll_by` for disc `a`: S_ROLL_DONE, or with `homes` what is left of the roll
	// when it let go of its wall.
	double roll_by(int64_t a, double length, bool whole, bool homes, double radius) {
		double left = length;
		if (whole && side[a] == 0 && left > S_STEP && square_clear_holes(at[a], radius + left + 1.0)) {
			const Vector2 d = dir[a];
			while (left > 0.0) {
				const double free_step = minf(left, S_STEP);
				at[a] = at[a] + vmul(d, free_step);
				add_to(rolled[a], free_step);
				left -= free_step;
			}
			return S_ROLL_DONE;
		}
		while (left > 0.0) {
			const double step = minf(left, S_STEP);
			const bool let_go = roll(a, step, radius);
			left -= step;
			if (let_go && homes) {
				return left;
			}
		}
		return S_ROLL_DONE;
	}
};

} // namespace

namespace godot {

PackedStringArray ShotKernel::saw_check(const Dictionary &constants, Object *saw, Object *manager) const {
	PackedStringArray wrong;
	for (const SawConstant &c : SAW_CONSTANTS) {
		if (!constants.has(c.name)) {
			wrong.push_back(String("no constant ") + c.name);
		} else if ((double)constants[c.name] != c.value) {
			wrong.push_back(String(c.name) + " is " + String(constants[c.name]) + ", the kernel's " + String::num(c.value));
		}
	}
	ERR_FAIL_NULL_V(saw, wrong);
	const SawNames &k = snames();
#define SN_CHECK(id, gd, type)                                          \
	if (saw->get(k.id).get_type() != Variant::type) {                   \
		wrong.push_back(String("member ") + gd + " missing or not " #type); \
	}
	SAW_FIELDS(SN_CHECK)
#undef SN_CHECK
	ERR_FAIL_NULL_V(manager, wrong);
	Object *grid = manager->get(k.m_room_grid);
	if (grid == nullptr) {
		wrong.push_back(String("member _room_grid missing or empty"));
		return wrong;
	}
#define SN_GRID_CHECK(id, gd, type)                                     \
	if (grid->get(k.id).get_type() != Variant::type) {                  \
		wrong.push_back(String("room grid member ") + gd + " missing or not " #type); \
	}
	SAW_GRID_FIELDS(SN_GRID_CHECK)
#undef SN_GRID_CHECK
	return wrong;
}

double ShotKernel::saw_roll(Object *m, Object *saw, int64_t at, double length, bool whole, bool homes, double radius) {
	ERR_FAIL_NULL_V(m, S_ROLL_REFUSED);
	ERR_FAIL_NULL_V(saw, S_ROLL_REFUSED);
	const SawNames &k = snames();
	SawRoll p;
	p.at.load(saw, k.at);
	p.dir.load(saw, k.dir);
	p.side.load(saw, k.side);
	p.free_turn.load(saw, k.free_turn);
	p.spin.load(saw, k.spin);
	p.rolled.load(saw, k.rolled);
	p.grind.load(saw, k.grind);
	const int64_t rows = p.at.n;
	if (at < 0 || at >= rows || p.dir.n != rows || p.side.n != rows || p.free_turn.n != rows || p.spin.n != rows || p.rolled.n != rows ||
			p.grind.n != rows) {
		return S_ROLL_REFUSED;
	}
	Object *grid = m->get(k.m_room_grid);
	if (grid == nullptr) {
		return S_ROLL_REFUSED;
	}
	p.wall_cells.load(grid, k.g_wall_cells);
	p.ground_cells.load(grid, k.g_ground_cells);
	p.walk_cells.load(grid, k.g_walk_cells);
	p.wall_w = grid->get(k.g_wall_w);
	p.wall_h = grid->get(k.g_wall_h);
	p.has_walls = grid->get(k.g_has_walls);
	p.has_holes = grid->get(k.g_has_holes);
	p.footprints = grid->get(k.g_footprints);
	p.bounds = grid->get(k.g_bounds);
	const int64_t cells = p.wall_w * p.wall_h;
	if (p.wall_w < 0 || p.wall_h < 0 || p.wall_cells.n < cells || (!p.has_holes && p.ground_cells.n < cells) || (p.has_holes && p.walk_cells.n < cells)) {
		return S_ROLL_REFUSED;
	}
	p.ground = p.has_holes ? p.walk_cells.p : p.ground_cells.p;
	return p.roll_by(at, length, whole, homes, radius);
}

void ShotKernel::free_saw_names() {
	delete saw_names;
	saw_names = nullptr;
}

} // namespace godot

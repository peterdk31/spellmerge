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
//
// `ShotKernel.saw_steps`: `CarrierSaw.step`'s loop over the discs, in their order, for every disc
// whose step needs no GDScript (the owner, 2026-12-18: the GDScript round each disc's native roll
// and sweep cost about 12 ms of a 4-player Saw fight's step). Each disc it takes it steps as
// `_saw_step` does: its caster checked, its age on, its roll (as `saw_roll`), and its grind's purge of
// the bodies struck more than HIT_GAP ago and its sweep (sweep.h's walk, as `ShotKernel.sweep`). It
// stops at the first disc whose step needs GDScript, before the part that needs it, and hands it
// back (`HAND_*`): homing when it lets go of its wall, elements to pass over the floor, a body its
// grind has not struck within HIT_GAP (a strike sends events and may kill what the next disc would
// find), the body it was cast from still spared, its life out. GDScript does that disc's step from
// there and calls it again from the next disc, so every hit and event goes out in the same order as
// a disc at a time. It reads the hit masks GDScript worked out for each actor (`hits_of`, and
// whether it crosses the void), and hands back a disc whose actor has none yet.

#include "shot_kernel.h"
#include "dmath.h"
#include "packed.h"
#include "sweep.h"

#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/rect2.hpp>

#include <cmath>
#include <vector>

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
constexpr double S_HIT_GAP = 0.12;
// What `saw_steps` answers: every disc stepped, or refused (nothing written); else the disc handed
// back, and in `hand` the part of its step GDScript does from (its `HAND_*`), what is left of its
// roll and where its step started.
constexpr int64_t S_STEPS_DONE = -1;
constexpr int64_t S_STEPS_REFUSED = -2;
constexpr int64_t S_HAND_MASK = 0;
constexpr int64_t S_HAND_WHOLE = 1;
constexpr int64_t S_HAND_HOME = 2;
constexpr int64_t S_HAND_FLOOR = 3;
constexpr int64_t S_HAND_GRIND = 4;
constexpr int64_t S_HAND_END = 5;
constexpr int64_t S_HAND_SIZE = 4;
// An actor's entry of `known`: its mask worked out, and it crosses the void.
constexpr int64_t S_KNOWN_CROSSES = 2;
// ProjectileManager.CASTER_POINT.
constexpr int64_t S_CASTER_POINT = -2;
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
	{ "HIT_GAP", S_HIT_GAP },
	{ "STEPS_DONE", (double)S_STEPS_DONE },
	{ "STEPS_REFUSED", (double)S_STEPS_REFUSED },
	{ "HAND_MASK", (double)S_HAND_MASK },
	{ "HAND_WHOLE", (double)S_HAND_WHOLE },
	{ "HAND_HOME", (double)S_HAND_HOME },
	{ "HAND_FLOOR", (double)S_HAND_FLOOR },
	{ "HAND_GRIND", (double)S_HAND_GRIND },
	{ "HAND_END", (double)S_HAND_END },
	{ "HAND_SIZE", (double)S_HAND_SIZE },
	{ "KNOWN_CROSSES", (double)S_KNOWN_CROSSES },
	{ "CASTER_POINT", (double)S_CASTER_POINT },
	{ "GRID_CELL", sweep::GRID_CELL },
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
	X(grind, "_sd_grind", PACKED_BYTE_ARRAY) \
	X(on, "_sd_on", PACKED_BYTE_ARRAY) \
	X(born, "_sd_born", PACKED_INT64_ARRAY) \
	X(actor, "_sd_actor", PACKED_INT32_ARRAY) \
	X(caster, "_sd_caster", PACKED_INT32_ARRAY) \
	X(caster_seq, "_sd_caster_seq", PACKED_INT64_ARRAY) \
	X(age, "_sd_age", PACKED_FLOAT32_ARRAY) \
	X(life, "_sd_life", PACKED_FLOAT32_ARRAY) \
	X(ages, "_sd_ages", PACKED_FLOAT32_ARRAY) \
	X(age_n, "_sd_age_n", PACKED_INT32_ARRAY) \
	X(age_room, "_sd_age_room", INT) \
	X(spell, "_sd_spell", ARRAY) \
	X(source, "_sd_source", ARRAY) \
	X(struck, "_sd_struck", ARRAY)

// The manager's, for `saw_steps` (its sweeps' are sweep.h's, checked as `ShotKernel.sweep` reads them).
#define SAW_MANAGER_FIELDS(X) \
	X(m_cap, "_cap", INT) \
	X(m_alive, "_alive", PACKED_BYTE_ARRAY) \
	X(m_seq, "_seq", PACKED_INT64_ARRAY) \
	X(m_targets, "_targets", ARRAY) \
	X(m_grid_stale, "_grid_stale", BOOL) \
	X(m_stepping, "_stepping", BOOL)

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
	SAW_MANAGER_FIELDS(SN_DECLARE)
#undef SN_DECLARE
	StringName m_room_grid = StringName("_room_grid");
	// A disc's spell's (`CompiledSpell`).
	StringName sp_speed = StringName("speed");
	StringName sp_radius = StringName("radius");
	StringName sp_homing_range = StringName("homing_range");
	StringName sp_element_ids = StringName("element_ids");
};

SawNames *saw_names = nullptr;

const SawNames &snames() {
	if (saw_names == nullptr) {
		saw_names = new SawNames();
	}
	return *saw_names;
}

// GDScript's `is_instance_valid`: an object, not freed.
inline bool valid(const Variant &v) {
	return v.get_validated_object() != nullptr;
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

	// The carrier's rows and the manager's room grid: false (nothing read past it) where a size is not
	// as it expects or there is no grid.
	bool load(Object *m, Object *saw) {
		const SawNames &k = snames();
		at.load(saw, k.at);
		dir.load(saw, k.dir);
		side.load(saw, k.side);
		free_turn.load(saw, k.free_turn);
		spin.load(saw, k.spin);
		rolled.load(saw, k.rolled);
		grind.load(saw, k.grind);
		const int64_t rows = at.n;
		if (dir.n != rows || side.n != rows || free_turn.n != rows || spin.n != rows || rolled.n != rows || grind.n != rows) {
			return false;
		}
		Object *grid = m->get(k.m_room_grid);
		if (grid == nullptr) {
			return false;
		}
		wall_cells.load(grid, k.g_wall_cells);
		ground_cells.load(grid, k.g_ground_cells);
		walk_cells.load(grid, k.g_walk_cells);
		wall_w = grid->get(k.g_wall_w);
		wall_h = grid->get(k.g_wall_h);
		has_walls = grid->get(k.g_has_walls);
		has_holes = grid->get(k.g_has_holes);
		footprints = grid->get(k.g_footprints);
		bounds = grid->get(k.g_bounds);
		const int64_t cells = wall_w * wall_h;
		if (wall_w < 0 || wall_h < 0 || wall_cells.n < cells || (!has_holes && ground_cells.n < cells) || (has_holes && walk_cells.n < cells)) {
			return false;
		}
		ground = has_holes ? walk_cells.p : ground_cells.p;
		return true;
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
#define SN_MANAGER_CHECK(id, gd, type)                                  \
	if (manager->get(k.id).get_type() != Variant::type) {               \
		wrong.push_back(String("manager member ") + gd + " missing or not " #type); \
	}
	SAW_MANAGER_FIELDS(SN_MANAGER_CHECK)
#undef SN_MANAGER_CHECK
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
	SawRoll p;
	if (!p.load(m, saw) || at < 0 || at >= p.at.n) {
		return S_ROLL_REFUSED;
	}
	return p.roll_by(at, length, whole, homes, radius);
}

int64_t ShotKernel::saw_steps(Object *m, Object *saw, int64_t from, int64_t end, int64_t first_new, double delta, const PackedInt64Array &masks,
		const PackedByteArray &known, const PackedFloat64Array &hand) {
	ERR_FAIL_NULL_V(m, S_STEPS_REFUSED);
	ERR_FAIL_NULL_V(saw, S_STEPS_REFUSED);
	const SawNames &k = snames();
	// Everything it reads, checked before any disc is touched: with a size not as it expects it
	// refuses, nothing written, and GDScript steps the discs.
	SawRoll p;
	if (!p.load(m, saw)) {
		return S_STEPS_REFUSED;
	}
	const int64_t rows = p.at.n;
	Arr<PackedByteArray> on;
	Arr<PackedInt64Array> born, caster_seq;
	Arr<PackedInt32Array> actor, caster, age_n;
	Arr<PackedFloat32Array> age, life, ages;
	on.load(saw, k.on);
	born.load(saw, k.born);
	actor.load(saw, k.actor);
	caster.load(saw, k.caster);
	caster_seq.load(saw, k.caster_seq);
	age.load(saw, k.age);
	life.load(saw, k.life);
	ages.load(saw, k.ages);
	age_n.load(saw, k.age_n);
	const int64_t age_room = saw->get(k.age_room);
	const Array spells = saw->get(k.spell);
	const Array sources = saw->get(k.source);
	const Array struck_rows = saw->get(k.struck);
	if (on.n != rows || born.n != rows || actor.n != rows || caster.n != rows || caster_seq.n != rows || age.n != rows || life.n != rows ||
			age_n.n != rows || spells.size() != rows || sources.size() != rows || struck_rows.size() != rows || age_room < 0 || ages.n < rows * age_room ||
			masks.size() != known.size() || hand.size() < S_HAND_SIZE || end > rows) {
		return S_STEPS_REFUSED;
	}
	// The manager's shots (`live_caster_shot`), its targets and whether its grid waits for a fill
	// (`_query_ready`).
	const int64_t cap = m->get(k.m_cap);
	Arr<PackedByteArray> alive;
	Arr<PackedInt64Array> seq;
	alive.load(m, k.m_alive);
	seq.load(m, k.m_seq);
	const Array targets = m->get(k.m_targets);
	const bool stale = (bool)m->get(k.m_grid_stale) && !(bool)m->get(k.m_stepping);
	// The targets' table, read when a disc first sweeps (as `ShotKernel.sweep` reads it only past its
	// checks): one that will not load (an error logged, as the sweep logs it) hands the disc back and
	// GDScript sweeps. The rows a sweep finds go to scratch of the targets' size (kept for the next call).
	::sweep::SweepTable table;
	int table_state = 0; // 0 not read, 1 read, -1 would not load
	thread_local std::vector<int32_t> found_rows;
	thread_local std::vector<Vector2> found_points, found_heads;
	auto table_ready = [&]() -> bool {
		if (table_state == 0) {
			table_state = (table.load_head(m) && table.load_targets(m, -1) && table.load_walls(m)) ? 1 : -1;
			if (table_state == 1 && (int64_t)found_rows.size() < table.target_pos.n) {
				found_rows.resize(table.target_pos.n);
				found_points.resize(table.target_pos.n);
				found_heads.resize(table.target_pos.n);
			}
		}
		return table_state == 1;
	};
	double *out = const_cast<double *>(hand.ptr());
	const int64_t *mask = masks.ptr();
	const uint8_t *mask_known = known.ptr();
	const int64_t actors = masks.size();
	// The numbers of the last disc's spell (most discs share one).
	Object *last_spell = nullptr;
	double speed = 0.0, radius = 0.0;
	bool homes = false, has_elements = false;
	// Hands disc `a` back at `stage`.
	auto hand_back = [&](int64_t a, int64_t stage, double rest, const Vector2 &start) -> int64_t {
		out[0] = (double)stage;
		out[1] = rest;
		out[2] = (double)start.x;
		out[3] = (double)start.y;
		return a;
	};
	for (int64_t a = MAX(from, (int64_t)0); a < end; a++) {
		if (on[a] == 0 || born[a] >= first_new) {
			continue;
		}
		const int64_t who = actor[a];
		Object *spell = spells[a];
		Array struck = struck_rows[a];
		const int64_t base = a * age_room;
		// What it cannot step: GDScript steps the whole disc.
		if (who < 0 || who >= actors || spell == nullptr || base + MIN(struck.size(), (int64_t)age_n[a]) > ages.n) {
			return hand_back(a, S_HAND_WHOLE, 0.0, Vector2());
		}
		if (mask_known[who] == 0) {
			return hand_back(a, S_HAND_MASK, 0.0, Vector2());
		}
		// `step`'s caster check (`live_caster_shot`): a shot that cast it and has ended leaves a point.
		const int64_t c = caster[a];
		if (c >= 0 && c < cap && (c >= alive.n || c >= seq.n)) {
			return hand_back(a, S_HAND_WHOLE, 0.0, Vector2());
		}
		if (spell != last_spell) {
			last_spell = spell;
			speed = spell->get(k.sp_speed);
			radius = spell->get(k.sp_radius);
			homes = (double)spell->get(k.sp_homing_range) > 0.0;
			has_elements = !((Array)spell->get(k.sp_element_ids)).is_empty();
		}
		if (c >= 0 && !(c < cap && alive[c] != 0 && seq[c] == caster_seq[a])) {
			caster[a] = (int32_t)S_CASTER_POINT;
		}
		// `_saw_step`: its age, and its roll (`_roll_by`).
		const Vector2 start = p.at[a];
		SawRoll::add_to(age[a], delta);
		p.grind[a] = 0;
		const double rest = p.roll_by(a, speed * delta, true, homes, radius);
		if (rest != S_ROLL_DONE) {
			return hand_back(a, S_HAND_HOME, rest, start);
		}
		if (has_elements) {
			return hand_back(a, S_HAND_FLOOR, 0.0, start);
		}
		// `_grind`: those struck long enough ago may be struck again.
		const double now = age[a];
		const int64_t had = MIN(struck.size(), (int64_t)age_n[a]);
		int64_t kept = 0;
		for (int64_t i = 0; i < had; i++) {
			if (now - (double)ages[base + i] < S_HIT_GAP && valid(struck[i])) {
				// GDScript's `struck[kept] = struck[i]` (the same when nothing before it was dropped).
				if (kept != i) {
					struck[kept] = struck[i];
				}
				ages[base + kept] = ages[base + i];
				kept += 1;
			}
		}
		struck.resize(kept);
		age_n[a] = (int32_t)kept;
		// The body it was cast from, still spared: GDScript asks whether it has left it.
		if (sources[a].get_type() != Variant::NIL) {
			return hand_back(a, S_HAND_GRIND, 0.0, start);
		}
		// `Projectiles.sweep(actor, centre, dir, 1, -PI, PI, radius, HITS, null, true)`: its checks, the
		// grid's fill (`_query_ready`: GDScript's), then the walk; a body found that it has not struck
		// is a strike: GDScript's.
		const Vector2 centre = p.at[a];
		const Vector2 way = p.dir[a];
		if (centre.is_finite() && way.is_finite() && !way.is_zero_approx() && std::isfinite(radius) && radius > 0.0 && !targets.is_empty()) {
			if (stale || !table_ready()) {
				return hand_back(a, S_HAND_GRIND, 0.0, start);
			}
			const ::sweep::Cells cells = table.cells(centre, radius);
			if (table.any(cells)) {
				const int64_t found = table.walk(cells, centre, way, 1, -S_PI, S_PI, radius, 0.0, mask[who], -1, true, mask_known[who] == S_KNOWN_CROSSES,
						found_rows.data(), found_points.data(), found_heads.data(), table.target_pos.n);
				for (int64_t i = 0; i < found; i++) {
					const int64_t row = found_rows[i];
					if (row >= targets.size()) {
						return hand_back(a, S_HAND_GRIND, 0.0, start);
					}
					const Variant body = targets[row];
					if (valid(body) && !struck.has(body)) {
						return hand_back(a, S_HAND_GRIND, 0.0, start);
					}
				}
			}
		}
		// Its life out: GDScript ends it.
		if ((double)age[a] >= (double)life[a]) {
			return hand_back(a, S_HAND_END, 0.0, start);
		}
	}
	return S_STEPS_DONE;
}

void ShotKernel::free_saw_names() {
	delete saw_names;
	saw_names = nullptr;
	::sweep::free_names();
}

} // namespace godot

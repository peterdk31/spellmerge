// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `ShotKernel.hazard_in_near` and `hazard_along_near`: an AI's questions of the hazards near a spot or
// a walk (`AISight._gd_in_hazard_near` and `_gd_hazard_along_near`, gameplay/ai/sight.gd, and the
// `ProjectileManager.hazards_hurting_in` they ask, with its `HazardGrid.rows_in` and `_hazard_hurts`),
// line by line, to the bit (the owner, 2026-12-17: "Anything that can be moved into native code and
// yield better performance should do so"). Each brain asks them every step to keep out of the runes,
// pools and walls that would hurt it (`Brain._steer_off_keep_outs`, `move_clear`, its way).
//
// It reads the manager's arrays and its hazard grid's in place and writes nothing of theirs: the rows
// the grid's cells and tail hold whose box meets the asked area are gathered here (sorted and each
// once, as `rows_in` answers them; its stamps are its own scratch), then each that hurts the asker,
// in that order, is measured as `AISight.in_hazard` and `hazard_along` measure it. It refuses
// (HAZARDS_REFUSED, nothing done) while the grid is not built for this step (GDScript asks, which
// builds it) or an array is not as it expects; tests/gameplay/ai/test_ai_hazards_native.gd compares
// the two.

#include "shot_kernel.h"
#include "grid_ray.h"
#include "packed.h"

#include <algorithm>

#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/rect2.hpp>

namespace {

using namespace godot;

// ProjectileManager's (checked with the rest of its constants by `check`).
constexpr int64_t HN_MOTION_STILL = 1;
constexpr int64_t HN_F_SPENT = 2048;
constexpr int64_t HN_F_FIELD = 4096;
constexpr int64_t HN_F_HOLE = 8192;
// What a question answers when it refuses (AISight.HAZARDS_REFUSED).
constexpr int64_t HAZARDS_REFUSED = -2;
// RoomGrid.WALL_CELL (the manager's too, checked by `hazards_check`).
constexpr double HN_WALL_CELL = 8.0;
// What the keep-out probe answers (AIBrain's KEEP_*: the tests compare its answers with the GDScript's).
constexpr real_t KEEP_REFUSED = 0;
constexpr real_t KEEP_WALK_OUT = 1;
constexpr real_t KEEP_CLEAR = 2;
constexpr real_t KEEP_STAY = 3;
constexpr real_t KEEP_TURN = 4;
// AISight.DIRECTIONS: the eight ways a detour is probed, clockwise from right.
// GDScript reads each number as a double and rounds it to single precision in the Vector2.
constexpr real_t KEEP_DIAGONAL = (real_t)0.70710678;
const Vector2 KEEP_WAYS[8] = { Vector2(1, 0), Vector2(KEEP_DIAGONAL, KEEP_DIAGONAL), Vector2(0, 1), Vector2(-KEEP_DIAGONAL, KEEP_DIAGONAL), Vector2(-1, 0),
	Vector2(-KEEP_DIAGONAL, -KEEP_DIAGONAL), Vector2(0, -1), Vector2(KEEP_DIAGONAL, -KEEP_DIAGONAL) };

// Every member it reads: of the manager, its hazard grid and a wall's Solid, with their types
// (checked by `hazards_check`; a Solid's at each read).
#define HN_FIELDS(X) \
	X(bind_stamp, "_bind_stamp", INT) \
	X(hazard_live, "_hazard_live", INT) \
	X(hazard_slot, "_hazard_slot", PACKED_INT32_ARRAY) \
	X(hazard_seq, "_hazard_seq", PACKED_INT64_ARRAY) \
	X(step_index, "_step_index", INT) \
	X(hazard_grid, "_hazard_grid", OBJECT) \
	X(alive, "_alive", PACKED_BYTE_ARRAY) \
	X(seq, "_seq", PACKED_INT64_ARRAY) \
	X(motion, "_motion", PACKED_BYTE_ARRAY) \
	X(flags, "_flags", PACKED_INT32_ARRAY) \
	X(layers, "_layers", PACKED_INT32_ARRAY) \
	X(pos, "_pos", PACKED_VECTOR2_ARRAY) \
	X(radius, "_radius", PACKED_FLOAT32_ARRAY) \
	X(solids, "_solids", DICTIONARY) \
	X(target_id, "_target_id", PACKED_INT64_ARRAY) \
	X(target_layer, "_target_layer", PACKED_INT32_ARRAY) \
	X(target_key, "_target_key", PACKED_INT64_ARRAY) \
	X(target_owner, "_target_owner", PACKED_INT32_ARRAY)

#define HN_GRID_FIELDS(X) \
	X(g_version, "_version", INT) \
	X(g_built_step, "_built_step", INT) \
	X(g_origin, "_origin", VECTOR2) \
	X(g_cell, "_cell", FLOAT) \
	X(g_columns, "_columns", INT) \
	X(g_rows, "_rows", INT) \
	X(g_count, "_count", INT) \
	X(g_indexed, "_indexed", INT) \
	X(g_low, "_low", PACKED_VECTOR2_ARRAY) \
	X(g_high, "_high", PACKED_VECTOR2_ARRAY) \
	X(g_start, "_start", PACKED_INT32_ARRAY) \
	X(g_list, "_list", PACKED_INT32_ARRAY) \
	X(g_span, "_span", PACKED_INT32_ARRAY) \
	X(g_fill, "_fill", PACKED_INT32_ARRAY)

// The open wells (`ProjectileManager.well_count`, `well_rows`, `well_open`, `well_position`,
// `well_core`, `well_reach`) and the room grid's walk (`RoomGrid.line_clear`, `walk_clear`) the
// keep-out probe reads.
#define HN_WELL_FIELDS(X) \
	X(well_live, "_well_live", INT) \
	X(well_on, "_well_on", PACKED_BYTE_ARRAY) \
	X(well_pos, "_well_pos", PACKED_VECTOR2_ARRAY) \
	X(well_core, "_well_core", PACKED_FLOAT32_ARRAY) \
	X(well_reach, "_well_reach", PACKED_FLOAT32_ARRAY) \
	X(room_grid, "_room_grid", OBJECT)

#define HN_ROOM_FIELDS(X) \
	X(r_has_walls, "_has_walls", BOOL) \
	X(r_has_holes, "_has_holes", BOOL) \
	X(r_footprints, "_footprints_laid", INT) \
	X(r_bounds, "_bounds", RECT2) \
	X(r_wall_cells, "_wall_cells", PACKED_BYTE_ARRAY) \
	X(r_ground_cells, "_ground_cells", PACKED_BYTE_ARRAY) \
	X(r_walk_cells, "_walk_cells", PACKED_BYTE_ARRAY) \
	X(r_wall_w, "_wall_w", INT) \
	X(r_wall_h, "_wall_h", INT)

#define HN_SOLID_FIELDS(X) \
	X(s_across, "across", VECTOR2) \
	X(s_stones, "stones", INT) \
	X(s_gap, "gap", FLOAT)

struct HazardNames {
#define HN_DECLARE(id, gd, type) StringName id = StringName(gd);
	HN_FIELDS(HN_DECLARE)
	HN_GRID_FIELDS(HN_DECLARE)
	HN_WELL_FIELDS(HN_DECLARE)
	HN_ROOM_FIELDS(HN_DECLARE)
	HN_SOLID_FIELDS(HN_DECLARE)
#undef HN_DECLARE
};

HazardNames *hazard_names = nullptr;

const HazardNames &hnames() {
	if (hazard_names == nullptr) {
		hazard_names = new HazardNames();
	}
	return *hazard_names;
}

// The manager's members a question keeps between calls (`ShotKernel::HazardKeep`), by slot.
enum HazardKeepSlot {
	HK_HAZARD_SLOT,
	HK_HAZARD_SEQ,
	HK_ALIVE,
	HK_SEQ,
	HK_MOTION,
	HK_FLAGS,
	HK_LAYERS,
	HK_POS,
	HK_RADIUS,
	HK_SOLIDS,
	HK_TARGET_ID,
	HK_TARGET_LAYER,
	HK_TARGET_KEY,
	HK_TARGET_OWNER,
	HK_WELL_ON,
	HK_WELL_POS,
	HK_WELL_CORE,
	HK_WELL_REACH,
	HK_HAZARD_GRID,
	HK_SLOTS,
};

} // namespace

namespace godot {

// What the hazard questions keep between calls (the owner, 2026-12-18; native/README.md, "Kept
// members"): the manager's arrays, its Solids and its hazard grid (`Kept`, read again when the
// manager's `_bind_stamp` turns: at each step's end and whenever its arrays are assigned anew,
// `_link_jobs`), the step they were kept in, and the hazard grid's numbers and arrays, read again
// when its `_version` turns (`HazardGrid`: every build, row boxed and stale).
struct ShotKernel::HazardKeep {
	Kept<HK_SLOTS> m;
	int64_t step_index = 0;
	uint64_t grid_id = 0;
	int64_t grid_version = -1;
	int64_t built_step = -1;
	Vector2 origin;
	double cell = 0.0;
	int64_t columns = 0, rows = 0, count = 0, indexed = 0;
	Variant low, high, start, list;
};

} // namespace godot

namespace {

using KeepOf = ShotKernel::HazardKeep;

// A call's start on `m`: what is kept of it read again when its stamp has turned (and the step it is in).
void keep_begin(KeepOf &keep, Object *m) {
	const HazardNames &k = hnames();
	if (keep.m.begin(m, m->get(k.bind_stamp))) {
		keep.step_index = m->get(k.step_index);
		keep.grid_version = -1;
	} else {
		kept_value(m, k.step_index, keep.step_index);
	}
}

// `AISight._segment_distance_squared`.
double segment_distance_squared(const Vector2 &point, const Vector2 &from, const Vector2 &to) {
	const Vector2 way = to - from;
	const double length_squared = way.length_squared();
	if (length_squared <= 0.0) {
		return point.distance_squared_to(from);
	}
	const double along = clampf((double)(point - from).dot(way) / length_squared, 0.0, 1.0);
	return point.distance_squared_to(from + vmul(way, along));
}

// `AISight._segments_distance_squared`.
double segments_distance_squared(const Vector2 &a0, const Vector2 &a1, const Vector2 &b0, const Vector2 &b1) {
	const Vector2 a = a1 - a0;
	const Vector2 b = b1 - b0;
	const double d0 = a.cross(b0 - a0);
	const double d1 = a.cross(b1 - a0);
	const double d2 = b.cross(a0 - b0);
	const double d3 = b.cross(a1 - b0);
	if (((d0 > 0.0 && d1 < 0.0) || (d0 < 0.0 && d1 > 0.0)) && ((d2 > 0.0 && d3 < 0.0) || (d2 < 0.0 && d3 > 0.0))) {
		return 0.0;
	}
	return minf(minf(segment_distance_squared(a0, b0, b1), segment_distance_squared(a1, b0, b1)),
			minf(segment_distance_squared(b0, a0, a1), segment_distance_squared(b1, a0, a1)));
}

// `AISight._core_point`.
Vector2 core_point(const Vector2 &middle, const Vector2 &half, const Vector2 &at) {
	if (half == Vector2()) {
		return middle;
	}
	const Vector2 way = vmul(half, 2.0);
	const double along = clampf((double)(at - (middle - half)).dot(way) / (double)way.length_squared(), 0.0, 1.0);
	return middle - half + vmul(way, along);
}

// `get_solid_half_of(slot)` of a live slot of radius `radius` (`ProjectileWalls.solid_half`), ZERO for
// a slot that is no wall: false to refuse (a Solid not as it expects).
bool solid_half_of(const Dictionary &solids, int64_t slot, double radius, Vector2 &half) {
	const Variant found = solids.get(slot, Variant());
	if (found.get_type() == Variant::NIL) {
		half = Vector2();
		return true;
	}
	Object *solid = found;
	if (solid == nullptr) {
		return false;
	}
	const HazardNames &k = hnames();
	const Variant across = solid->get(k.s_across);
	const Variant stones = solid->get(k.s_stones);
	const Variant gap = solid->get(k.s_gap);
	if (across.get_type() != Variant::VECTOR2 || stones.get_type() != Variant::INT || gap.get_type() != Variant::FLOAT) {
		return false;
	}
	// `solid.across * (solid.stones - 1) * 0.5 * solid.gap * radius`: each factor a single first.
	half = (Vector2)across * (real_t)((int64_t)stones - 1) * (real_t)0.5 * (real_t)(double)gap * (real_t)radius;
	return true;
}

// A question of hazards by their slots (a brain's `hazards_hurting`, handed by GDScript): the
// manager's `hazard_position`, `hazard_radius` and `hazard_half` of a slot.
struct HazardSlots {
	Arr<PackedByteArray> alive;
	Arr<PackedVector2Array> pos;
	Arr<PackedFloat32Array> radius;
	Dictionary solids;

	// False to refuse (an array shorter than the slots). Its call begun (`keep_begin`).
	bool load(Object *m, KeepOf &keep) {
		const HazardNames &k = hnames();
		alive.load(keep.m.get(m, HK_ALIVE, k.alive));
		pos.load(keep.m.get(m, HK_POS, k.pos));
		radius.load(keep.m.get(m, HK_RADIUS, k.radius));
		solids = keep.m.get(m, HK_SOLIDS, k.solids);
		return pos.n >= alive.n && radius.n >= alive.n;
	}

	// `ProjectileManager.is_alive`.
	bool live(int64_t slot) {
		return slot >= 0 && slot < alive.n && alive[slot] != 0;
	}

	// `hazard_position`: INF for a dead slot.
	Vector2 position(int64_t slot) {
		return live(slot) ? pos[slot] : Vector2(INFINITY, INFINITY);
	}

	// `hazard_radius`: 0 for a dead slot.
	double radius_of(int64_t slot) {
		return live(slot) ? (double)radius[slot] : 0.0;
	}

	// `hazard_half`: false to refuse.
	bool half(int64_t slot, Vector2 &out) {
		if (!live(slot)) {
			out = Vector2();
			return true;
		}
		return solid_half_of(solids, slot, radius[slot], out);
	}
};

// One question's reads: the arrays loaded as it needs them (the hazards' rows only once a row is met).
struct HazardsNear {
	Object *m = nullptr;
	std::vector<int32_t> &met;
	KeepOf &keep;
	int64_t live = 0;
	int64_t target = -1;
	Arr<PackedInt32Array> hazard_slot, flags, layers, target_layer, target_owner;
	Arr<PackedInt64Array> hazard_seq, seq, target_id, target_key;
	Arr<PackedByteArray> alive, motion;
	Arr<PackedVector2Array> pos;
	Arr<PackedFloat32Array> radius;
	Dictionary solids;

	HazardsNear(Object *manager, std::vector<int32_t> &scratch, KeepOf &kept) :
			m(manager), met(scratch), keep(kept) {}

	// `hazards_hurting_in`'s start: its live count and the asker's target row (`_target_row`); false
	// when it finds none (0 hazards for it, as the GDScript answers). Its call begun (`keep_begin`).
	bool begin(Object *asker) {
		const HazardNames &k = hnames();
		live = m->get(k.hazard_live);
		if (live == 0) {
			return false;
		}
		if (asker == nullptr) {
			return false;
		}
		target_id.load(keep.m.get(m, HK_TARGET_ID, k.target_id));
		const int64_t id = (int64_t)asker->get_instance_id();
		for (int64_t t = 0; t < target_id.n; t++) {
			if (target_id[t] == id) {
				target = t;
				return true;
			}
		}
		return false;
	}

	// The hazard grid's members, read once a call (`grid_loaded`): false to refuse (the grid not built
	// for this step, or its arrays not as it expects).
	bool grid_loaded = false;
	Vector2 g_origin;
	double g_cell = 0.0;
	int64_t g_columns = 0, g_rows = 0, g_count = 0, g_indexed = 0;
	Arr<PackedVector2Array> low_of, high_of;
	Arr<PackedInt32Array> start, list;

	bool load_grid() {
		if (grid_loaded) {
			return true;
		}
		const HazardNames &k = hnames();
		Object *grid = keep.m.get(m, HK_HAZARD_GRID, k.hazard_grid);
		if (grid == nullptr) {
			return false;
		}
		// Its numbers and arrays as kept, read again when its version has turned.
		const int64_t version = grid->get(k.g_version);
		const uint64_t id = (uint64_t)grid->get_instance_id();
		if (version != keep.grid_version || id != keep.grid_id) {
			keep.grid_version = version;
			keep.grid_id = id;
			keep.built_step = grid->get(k.g_built_step);
			keep.origin = grid->get(k.g_origin);
			keep.cell = grid->get(k.g_cell);
			keep.columns = grid->get(k.g_columns);
			keep.rows = grid->get(k.g_rows);
			keep.count = grid->get(k.g_count);
			keep.indexed = grid->get(k.g_indexed);
			keep.low = grid->get(k.g_low);
			keep.high = grid->get(k.g_high);
			keep.start = grid->get(k.g_start);
			keep.list = grid->get(k.g_list);
		} else if (kept_check::on) {
			kept_value(grid, k.g_built_step, keep.built_step);
			kept_value(grid, k.g_origin, keep.origin);
			kept_value(grid, k.g_cell, keep.cell);
			kept_value(grid, k.g_columns, keep.columns);
			kept_value(grid, k.g_rows, keep.rows);
			kept_value(grid, k.g_count, keep.count);
			kept_value(grid, k.g_indexed, keep.indexed);
			kept_value(grid, k.g_low, keep.low);
			kept_value(grid, k.g_high, keep.high);
			kept_value(grid, k.g_start, keep.start);
			kept_value(grid, k.g_list, keep.list);
		}
		if (keep.built_step != keep.step_index) {
			return false;
		}
		g_origin = keep.origin;
		g_cell = keep.cell;
		g_columns = keep.columns;
		g_rows = keep.rows;
		g_count = keep.count;
		g_indexed = keep.indexed;
		low_of.load(keep.low);
		high_of.load(keep.high);
		start.load(keep.start);
		list.load(keep.list);
		if (g_count < 0 || g_indexed < 0 || g_indexed > g_count || low_of.n < g_count || high_of.n < g_count || g_columns < 1 || g_rows < 1 ||
				(g_indexed > 0 && start.n < g_columns * g_rows + 1)) {
			return false;
		}
		grid_loaded = true;
		return true;
	}

	// `HazardGrid.rows_in(area)` into `met`, in row order: false to refuse (`load_grid`).
	bool rows_in(const Rect2 &area) {
		if (!load_grid()) {
			return false;
		}
		const Vector2 origin = g_origin;
		const double cell = g_cell;
		const int64_t columns = g_columns;
		const int64_t rows = g_rows;
		const int64_t count = g_count;
		const int64_t indexed = g_indexed;
		const Vector2 low = area.position;
		const Vector2 high = area.get_end();
		const auto meets = [&](int64_t row) {
			const Vector2 a = low_of[row];
			const Vector2 b = high_of[row];
			return a.x <= high.x && b.x >= low.x && a.y <= high.y && b.y >= low.y;
		};
		const auto column_of = [&](double x) { return clampi(floori((x - (double)origin.x) / cell), 0, columns - 1); };
		const auto row_of = [&](double y) { return clampi(floori((y - (double)origin.y) / cell), 0, rows - 1); };
		met.clear();
		if (indexed > 0) {
			const int64_t y0 = row_of(low.y), y1 = row_of(high.y);
			const int64_t x0 = column_of(low.x), x1 = column_of(high.x);
			for (int64_t y = y0; y <= y1; y++) {
				for (int64_t x = x0; x <= x1; x++) {
					const int64_t c = y * columns + x;
					const int64_t to = start[c + 1];
					if (start[c] < 0 || to > list.n) {
						return false;
					}
					for (int64_t at = start[c]; at < to; at++) {
						const int64_t row = list[at];
						if (row < 0 || row >= count) {
							return false;
						}
						if (meets(row)) {
							met.push_back((int32_t)row);
						}
					}
				}
			}
			// A row in several cells is met once.
			std::sort(met.begin(), met.end());
			met.erase(std::unique(met.begin(), met.end()), met.end());
		}
		for (int64_t row = indexed; row < count; row++) {
			if (meets(row)) {
				met.push_back((int32_t)row);
			}
		}
		return true;
	}

	// The hazards' and the targets' rows, read once a call (the first time a row is met), and the rows
	// met checked against them: false to refuse.
	bool rows_loaded = false;

	bool load_rows() {
		if (!rows_loaded) {
			if (!read_rows()) {
				return false;
			}
			rows_loaded = true;
		}
		return met_in_rows();
	}

	bool read_rows() {
		const HazardNames &k = hnames();
		hazard_slot.load(keep.m.get(m, HK_HAZARD_SLOT, k.hazard_slot));
		hazard_seq.load(keep.m.get(m, HK_HAZARD_SEQ, k.hazard_seq));
		alive.load(keep.m.get(m, HK_ALIVE, k.alive));
		seq.load(keep.m.get(m, HK_SEQ, k.seq));
		motion.load(keep.m.get(m, HK_MOTION, k.motion));
		flags.load(keep.m.get(m, HK_FLAGS, k.flags));
		layers.load(keep.m.get(m, HK_LAYERS, k.layers));
		pos.load(keep.m.get(m, HK_POS, k.pos));
		radius.load(keep.m.get(m, HK_RADIUS, k.radius));
		target_layer.load(keep.m.get(m, HK_TARGET_LAYER, k.target_layer));
		target_key.load(keep.m.get(m, HK_TARGET_KEY, k.target_key));
		target_owner.load(keep.m.get(m, HK_TARGET_OWNER, k.target_owner));
		solids = keep.m.get(m, HK_SOLIDS, k.solids);
		const int64_t cap = alive.n;
		if (target >= target_layer.n || target >= target_key.n || target >= target_owner.n || seq.n < cap || motion.n < cap ||
				flags.n < cap || layers.n < cap || pos.n < cap || radius.n < cap) {
			return false;
		}
		return true;
	}

	bool met_in_rows() {
		const int64_t cap = alive.n;
		for (const int32_t row : met) {
			if (row >= hazard_slot.n || row >= hazard_seq.n || hazard_slot[row] < 0 || hazard_slot[row] >= cap) {
				return false;
			}
		}
		return true;
	}

	// `_hazard_hurts(i, target)`.
	bool hurts(int64_t i) {
		const int64_t slot = hazard_slot[i];
		if (!(alive[slot] != 0 && seq[slot] == hazard_seq[i] && motion[slot] == HN_MOTION_STILL &&
					(flags[slot] & (HN_F_SPENT | HN_F_FIELD | HN_F_HOLE)) == 0)) {
			return false;
		}
		const int64_t lay = layers[slot];
		return (lay & target_layer[target]) != 0 && !((lay >> SPARE_SHIFT) > 0 && spares_target(lay, target_key[target], target_owner[target]));
	}

	// `get_solid_half_of(slot)` of a live slot: false to refuse (a Solid not as it expects).
	bool half_of(int64_t slot, Vector2 &half) {
		return solid_half_of(solids, slot, radius[slot], half);
	}

	// `AISight.in_hazard` of the hazards met that hurt the asker: the slot, -1 for none, or refused.
	int64_t in_hazard(const Vector2 &at, double body, double margin) {
		int64_t best = -1;
		double best_far = INFINITY;
		for (const int32_t i : met) {
			if (!hurts(i)) {
				continue;
			}
			const int64_t slot = hazard_slot[i];
			Vector2 half;
			if (!half_of(slot, half)) {
				return HAZARDS_REFUSED;
			}
			const double keep = ((double)radius[slot] + margin) + body;
			const double far = core_point(pos[slot], half, at).distance_squared_to(at);
			if (far < keep * keep && far < best_far) {
				best_far = far;
				best = slot;
			}
		}
		return best;
	}

	// `AISight.hazard_along` of the hazards met that hurt the asker: 1, 0, or refused.
	int64_t hazard_along(const Vector2 &from, const Vector2 &to, double body, double margin) {
		for (const int32_t i : met) {
			if (!hurts(i)) {
				continue;
			}
			const int64_t slot = hazard_slot[i];
			Vector2 half;
			if (!half_of(slot, half)) {
				return HAZARDS_REFUSED;
			}
			const double keep = ((double)radius[slot] + margin) + body;
			const double keep_squared = keep * keep;
			const Vector2 middle = pos[slot];
			const double far = keep + std::abs((double)half.x) + std::abs((double)half.y) + (double)from.distance_to(to);
			if ((double)middle.distance_squared_to(from) > far * far) {
				continue;
			}
			if ((double)core_point(middle, half, from).distance_squared_to(from) < keep_squared) {
				continue;
			}
			if (segments_distance_squared(middle - half, middle + half, from, to) < keep_squared) {
				return 1;
			}
		}
		return 0;
	}
};

// `AIBrain._gd_keep_out_answer`'s questions in one call: the open wells' (`AISight.in_well`,
// `well_along`), the hazards' near (one `HazardsNear` for every question: its grid and rows read
// once) and the walks' (`AISight.walk_clear`: the room grid read once, at the first walk).
struct KeepOuts {
	Object *m = nullptr;
	HazardsNear q;
	bool hazards = false;
	double hazard_round = 0.0;
	double margin = 0.0;
	double keep_share = 0.0;
	bool refused = false;
	// The wells', read once (none while `_well_live` is 0, as `well_count` answers).
	int64_t well_live = 0;
	Arr<PackedByteArray> well_on;
	Arr<PackedVector2Array> well_pos;
	Arr<PackedFloat32Array> well_core, well_reach;
	// The room grid's, read at the first walk.
	bool room_loaded = false;
	bool has_walls = false, has_holes = false;
	int64_t footprints = 0, wall_w = 0, wall_h = 0;
	Vector2 origin;
	Arr<PackedByteArray> wall_cells, ground_cells, walk_cells;

	KeepOuts(Object *manager, std::vector<int32_t> &scratch, KeepOf &keep) :
			m(manager), q(manager, scratch, keep) {}

	// False to refuse (an array not as it expects).
	bool load(Object *hurts, bool any_hazard) {
		const HazardNames &k = hnames();
		// `_hazard_any`, and a hurt target registered (`hazards_hurting_in` answers none for one that is not).
		hazards = any_hazard && q.begin(hurts);
		well_live = m->get(k.well_live);
		if (well_live == 0) {
			return true;
		}
		well_on.load(q.keep.m.get(m, HK_WELL_ON, k.well_on));
		well_pos.load(q.keep.m.get(m, HK_WELL_POS, k.well_pos));
		well_core.load(q.keep.m.get(m, HK_WELL_CORE, k.well_core));
		well_reach.load(q.keep.m.get(m, HK_WELL_REACH, k.well_reach));
		return well_pos.n >= well_on.n && well_core.n >= well_on.n && well_reach.n >= well_on.n;
	}

	// `AISight.well_keep` of an open well.
	double well_keep(int64_t well) {
		const double core = well_core[well];
		return core + maxf((double)well_reach[well] - core, 0.0) * keep_share;
	}

	// `AISight.in_well`.
	int64_t in_well(const Vector2 &at, double radius) {
		if (well_live == 0) {
			return -1;
		}
		int64_t best = -1;
		double best_far = INFINITY;
		for (int64_t well = 0; well < well_on.n; well++) {
			if (well_on[well] == 0) {
				continue;
			}
			const double keep = well_keep(well) + radius;
			const double far = well_pos[well].distance_squared_to(at);
			if (far < keep * keep && far < best_far) {
				best = well;
				best_far = far;
			}
		}
		return best;
	}

	// `AISight.well_along`.
	bool well_along(const Vector2 &from, const Vector2 &to, double radius) {
		if (well_live == 0) {
			return false;
		}
		for (int64_t well = 0; well < well_on.n; well++) {
			if (well_on[well] == 0) {
				continue;
			}
			const double keep = well_keep(well) + radius;
			const Vector2 middle = well_pos[well];
			if ((double)middle.distance_squared_to(from) < keep * keep) {
				continue;
			}
			if (segment_distance_squared(middle, from, to) < keep * keep) {
				return true;
			}
		}
		return false;
	}

	// `AISight.in_hazard_near` (`ShotKernel.hazard_in_near`'s answer); `refused` set when it refuses.
	int64_t in_hazard(const Vector2 &at, double body) {
		if (!q.rows_in(Rect2(at, Vector2()).grow((real_t)(body + margin)).grow((real_t)1.0))) {
			refused = true;
			return -1;
		}
		if (q.met.empty()) {
			return -1;
		}
		if (!q.load_rows()) {
			refused = true;
			return -1;
		}
		const int64_t found = q.in_hazard(at, body, margin);
		if (found == HAZARDS_REFUSED) {
			refused = true;
			return -1;
		}
		return found;
	}

	// `AISight.hazard_along_near` (`ShotKernel.hazard_along_near`'s answer); `refused` set when it refuses.
	bool hazard_along(const Vector2 &from, const Vector2 &to, double body) {
		if (!q.rows_in(Rect2(from, Vector2()).expand(to).grow((real_t)(body + margin)).grow((real_t)1.0))) {
			refused = true;
			return false;
		}
		if (q.met.empty()) {
			return false;
		}
		if (!q.load_rows()) {
			refused = true;
			return false;
		}
		const int64_t along = q.hazard_along(from, to, body, margin);
		if (along == HAZARDS_REFUSED) {
			refused = true;
			return false;
		}
		return along != 0;
	}

	// `AIBrain._keep_out_way`: the unit way out of the well or hazard a body of `radius` with its middle
	// at `middle` stands in, ZERO in none; a well first.
	Vector2 keep_out_way(const Vector2 &middle, double radius) {
		Vector2 from;
		bool found = false;
		const int64_t well = in_well(middle, radius);
		if (well >= 0) {
			from = well_pos[well];
			found = true;
		} else if (hazards) {
			const int64_t slot = in_hazard(middle, maxf(radius, hazard_round));
			if (refused) {
				return Vector2();
			}
			if (slot >= 0) {
				// `AISight.hazard_core`: the slot met is alive (it hurts), its half read already once.
				Vector2 half;
				if (!q.half_of(slot, half)) {
					refused = true;
					return Vector2();
				}
				from = core_point(q.pos[slot], half, middle);
				found = true;
			}
		}
		if (!found) {
			return Vector2();
		}
		const Vector2 out = middle - from;
		return out != Vector2() ? out.normalized() : Vector2(1, 0);
	}

	// `AIBrain._kept_out_along`.
	bool kept_out_along(const Vector2 &from, const Vector2 &to, double radius) {
		return well_along(from, to, radius) || (hazards && hazard_along(from, to, maxf(radius, hazard_round)));
	}

	// The room grid's members, read once: false to refuse.
	bool load_room() {
		if (room_loaded) {
			return true;
		}
		const HazardNames &k = hnames();
		Object *grid = m->get(k.room_grid);
		if (grid == nullptr) {
			return false;
		}
		has_walls = grid->get(k.r_has_walls);
		has_holes = grid->get(k.r_has_holes);
		footprints = grid->get(k.r_footprints);
		origin = ((Rect2)grid->get(k.r_bounds)).position;
		wall_w = grid->get(k.r_wall_w);
		wall_h = grid->get(k.r_wall_h);
		wall_cells.load(grid, k.r_wall_cells);
		ground_cells.load(grid, k.r_ground_cells);
		walk_cells.load(grid, k.r_walk_cells);
		const int64_t cells = wall_w * wall_h;
		if (wall_w < 0 || wall_h < 0 || (has_walls && wall_cells.n < cells) || (has_holes && walk_cells.n < cells) ||
				(!has_holes && footprints > 0 && ground_cells.n < cells)) {
			return false;
		}
		room_loaded = true;
		return true;
	}

	// `AISight.walk_clear` (a manager there): `RoomGrid.line_clear` (`wall_hit` < 0) and `walk_clear`
	// (`_way_hit` of the ground and holes < 0). `refused` set when the grid is not as it expects.
	bool walk_clear(const Vector2 &from, const Vector2 &to) {
		if (!load_room()) {
			refused = true;
			return false;
		}
		if (has_walls && grid_ray::wall_hit(wall_cells.p, wall_w, wall_h, HN_WALL_CELL, origin, from, to) >= 0.0) {
			return false;
		}
		const bool with_ground = has_holes || footprints > 0;
		if (!with_ground) {
			return true;
		}
		const uint8_t *ground = has_holes ? walk_cells.p : ground_cells.p;
		return grid_ray::way_hit(wall_cells.p, ground, wall_w, wall_h, HN_WALL_CELL, origin, from, to, 0, false, true) < 0.0;
	}

	// `AIBrain._keep_way`.
	Vector2 keep_way(const Vector2 &out, const Vector2 &feet, double probe) {
		if (walk_clear(feet, feet + vmul(out, probe))) {
			return out;
		}
		Vector2 best = out;
		double best_score = 0.0;
		for (const Vector2 &other : KEEP_WAYS) {
			const double score = other.dot(out);
			if (score > best_score && walk_clear(feet, feet + vmul(other, probe))) {
				best_score = score;
				best = other;
			}
		}
		return best;
	}
};

} // namespace

namespace godot {

int64_t ShotKernel::hazard_in_near(Object *manager, Object *hurts, const Vector2 &at, double body, double margin) {
	ERR_FAIL_NULL_V(manager, HAZARDS_REFUSED);
	keep_begin(hazard_keep(), manager);
	HazardsNear q(manager, _hazard_rows, hazard_keep());
	if (!q.begin(hurts)) {
		return -1;
	}
	// `Rect2(at, Vector2.ZERO).grow(radius + HAZARD_MARGIN)`, and the pixel more `hazards_hurting_in` adds.
	if (!q.rows_in(Rect2(at, Vector2()).grow((real_t)(body + margin)).grow((real_t)1.0))) {
		return HAZARDS_REFUSED;
	}
	if (q.met.empty()) {
		return -1;
	}
	if (!q.load_rows()) {
		return HAZARDS_REFUSED;
	}
	return q.in_hazard(at, body, margin);
}

int64_t ShotKernel::hazard_along_near(Object *manager, Object *hurts, const Vector2 &from, const Vector2 &to, double body, double margin) {
	ERR_FAIL_NULL_V(manager, HAZARDS_REFUSED);
	keep_begin(hazard_keep(), manager);
	HazardsNear q(manager, _hazard_rows, hazard_keep());
	if (!q.begin(hurts)) {
		return 0;
	}
	if (!q.rows_in(Rect2(from, Vector2()).expand(to).grow((real_t)(body + margin)).grow((real_t)1.0))) {
		return HAZARDS_REFUSED;
	}
	if (q.met.empty()) {
		return 0;
	}
	if (!q.load_rows()) {
		return HAZARDS_REFUSED;
	}
	return q.hazard_along(from, to, body, margin);
}

int64_t ShotKernel::close_hazards(Object *manager, const PackedInt32Array &slots, int64_t count, double round_it, const Vector2 &body, int64_t start,
		const Vector2 &origin, double cell, int64_t columns, int64_t rows, int64_t stamp, const PackedInt32Array &open_seen_array,
		const PackedByteArray &open_array, double margin) {
	ERR_FAIL_NULL_V(manager, HAZARDS_REFUSED);
	if (count <= 0) {
		return 0;
	}
	if (count > slots.size() || columns < 0 || rows < 0 || open_seen_array.size() < columns * rows || open_array.size() < columns * rows ||
			!(cell > 0.0)) {
		return HAZARDS_REFUSED;
	}
	keep_begin(hazard_keep(), manager);
	HazardSlots h;
	if (!h.load(manager, hazard_keep())) {
		return HAZARDS_REFUSED;
	}
	// Every hazard's half read first: a refusal writes nothing.
	_hazard_halves.resize((size_t)count);
	for (int64_t n = 0; n < count; n++) {
		if (!h.half(slots[n], _hazard_halves[(size_t)n])) {
			return HAZARDS_REFUSED;
		}
	}
	// The ask's memo, written in place (packed.h: `ptr()` shares the caller's buffer).
	int32_t *open_seen = const_cast<int32_t *>(open_seen_array.ptr());
	uint8_t *open = const_cast<uint8_t *>(open_array.ptr());
	// `AIWays._gd_close_hazards`.
	for (int64_t n = 0; n < count; n++) {
		const int64_t slot = slots[n];
		const Vector2 at_hazard = h.position(slot);
		if (!at_hazard.is_finite()) {
			continue;
		}
		// In feet: the hazard as far the other way as the body's middle is from its feet.
		const Vector2 middle = at_hazard - body;
		const Vector2 half = _hazard_halves[(size_t)n];
		const double keep = (h.radius_of(slot) + margin) + round_it;
		const Vector2 reach((real_t)(std::abs((double)half.x) + keep), (real_t)(std::abs((double)half.y) + keep));
		const int64_t low_x = maxi(floori(((double)middle.x - (double)reach.x - (double)origin.x) / cell), 0);
		const int64_t low_y = maxi(floori(((double)middle.y - (double)reach.y - (double)origin.y) / cell), 0);
		const int64_t high_x = mini(floori(((double)middle.x + (double)reach.x - (double)origin.x) / cell), columns - 1);
		const int64_t high_y = mini(floori(((double)middle.y + (double)reach.y - (double)origin.y) / cell), rows - 1);
		const double keep_squared = keep * keep;
		for (int64_t y = low_y; y <= high_y; y++) {
			for (int64_t x = low_x; x <= high_x; x++) {
				const int64_t c = y * columns + x;
				if (c == start) {
					continue;
				}
				// `_middle(cell) + body`.
				const Vector2 at = origin + vmul(Vector2((real_t)x, (real_t)y) + Vector2(0.5f, 0.5f), cell) + body;
				if ((double)core_point(at_hazard, half, at).distance_squared_to(at) < keep_squared) {
					open_seen[c] = (int32_t)stamp;
					open[c] = 0;
				}
			}
		}
	}
	return 0;
}

int64_t ShotKernel::hazards_along(Object *manager, const PackedInt32Array &slots, int64_t count, const Vector2 &from, const Vector2 &to, double radius, double margin) {
	ERR_FAIL_NULL_V(manager, HAZARDS_REFUSED);
	if (count <= 0) {
		return 0;
	}
	if (count > slots.size()) {
		return HAZARDS_REFUSED;
	}
	keep_begin(hazard_keep(), manager);
	HazardSlots h;
	if (!h.load(manager, hazard_keep())) {
		return HAZARDS_REFUSED;
	}
	// `AISight._gd_hazard_along`.
	for (int64_t n = 0; n < count; n++) {
		const int64_t slot = slots[n];
		const double keep = (h.radius_of(slot) + margin) + radius;
		const double keep_squared = keep * keep;
		const Vector2 middle = h.position(slot);
		Vector2 half;
		if (!h.half(slot, half)) {
			return HAZARDS_REFUSED;
		}
		// Far from both ends past the whole hazard and the walk's length: not near it (the cheap test first).
		const double far = keep + std::abs((double)half.x) + std::abs((double)half.y) + (double)from.distance_to(to);
		if ((double)middle.distance_squared_to(from) > far * far) {
			continue;
		}
		if ((double)core_point(middle, half, from).distance_squared_to(from) < keep_squared) {
			continue;
		}
		if (segments_distance_squared(middle - half, middle + half, from, to) < keep_squared) {
			return 1;
		}
	}
	return 0;
}

int64_t ShotKernel::hazard_grid_build(Object *manager, Object *grid, int64_t count) {
	ERR_FAIL_NULL_V(manager, HAZARDS_REFUSED);
	ERR_FAIL_NULL_V(grid, HAZARDS_REFUSED);
	const HazardNames &k = hnames();
	keep_begin(hazard_keep(), manager);
	Arr<PackedInt32Array> hazard_slot;
	hazard_slot.load(hazard_keep().m.get(manager, HK_HAZARD_SLOT, k.hazard_slot));
	HazardSlots h;
	if (count < 0 || count > hazard_slot.n || !h.load(manager, hazard_keep())) {
		return HAZARDS_REFUSED;
	}
	const Vector2 origin = grid->get(k.g_origin);
	const double cell = grid->get(k.g_cell);
	const int64_t columns = grid->get(k.g_columns);
	const int64_t rows = grid->get(k.g_rows);
	Arr<PackedVector2Array> low_of, high_of;
	Arr<PackedInt32Array> span, start, fill, list;
	low_of.load(grid, k.g_low);
	high_of.load(grid, k.g_high);
	span.load(grid, k.g_span);
	start.load(grid, k.g_start);
	fill.load(grid, k.g_fill);
	list.load(grid, k.g_list);
	const int64_t cells = columns * rows;
	if (columns < 1 || rows < 1 || !(cell > 0.0) || low_of.n < count || high_of.n < count || span.n < count * 4 || start.n < cells + 1 ||
			fill.n < cells + 1) {
		return HAZARDS_REFUSED;
	}
	// Every row's half read first: a refusal writes nothing.
	_hazard_halves.resize((size_t)count);
	for (int64_t i = 0; i < count; i++) {
		const int64_t slot = hazard_slot[i];
		if (slot < 0 || slot >= h.alive.n) {
			return HAZARDS_REFUSED;
		}
		if (h.alive[slot] != 0 && !h.half(slot, _hazard_halves[(size_t)i])) {
			return HAZARDS_REFUSED;
		}
	}
	// `ProjectileManager._box_hazard` of each row, and `HazardGrid.box`.
	for (int64_t i = 0; i < count; i++) {
		const int64_t slot = hazard_slot[i];
		Vector2 middle;
		Vector2 reach(-1.0f, -1.0f);
		if (h.alive[slot] != 0) {
			const Vector2 half = _hazard_halves[(size_t)i];
			const double radius = h.radius[slot];
			middle = h.pos[slot];
			reach = Vector2((real_t)(std::abs((double)half.x) + radius), (real_t)(std::abs((double)half.y) + radius));
		}
		low_of[i] = middle - reach;
		high_of[i] = middle + reach;
	}
	grid->set(k.g_count, count);
	// `HazardGrid.index`.
	const auto column_of = [&](double x) { return clampi(floori((x - (double)origin.x) / cell), 0, columns - 1); };
	const auto row_of = [&](double y) { return clampi(floori((y - (double)origin.y) / cell), 0, rows - 1); };
	for (int64_t c = 0; c < cells + 1; c++) {
		start[c] = 0;
	}
	int64_t total = 0;
	for (int64_t row = 0; row < count; row++) {
		const int64_t lx = column_of(low_of[row].x);
		const int64_t ly = row_of(low_of[row].y);
		const int64_t hx = column_of(high_of[row].x);
		const int64_t hy = row_of(high_of[row].y);
		span[row * 4] = (int32_t)lx;
		span[row * 4 + 1] = (int32_t)ly;
		span[row * 4 + 2] = (int32_t)hx;
		span[row * 4 + 3] = (int32_t)hy;
		for (int64_t y = ly; y <= hy; y++) {
			for (int64_t x = lx; x <= hx; x++) {
				start[y * columns + x + 1] += 1;
			}
		}
		total += (hx - lx + 1) * (hy - ly + 1);
	}
	for (int64_t c = 0; c < cells; c++) {
		start[c + 1] += start[c];
		fill[c] = start[c];
	}
	if (list.n < total) {
		// GDScript grows the list and asks again (a kernel never grows an array); nothing laid yet.
		grid->set(k.g_indexed, 0);
		return total;
	}
	for (int64_t row = 0; row < count; row++) {
		for (int64_t y = span[row * 4 + 1]; y <= span[row * 4 + 3]; y++) {
			for (int64_t x = span[row * 4]; x <= span[row * 4 + 2]; x++) {
				const int64_t c = y * columns + x;
				list[fill[c]] = (int32_t)row;
				fill[c] += 1;
			}
		}
	}
	grid->set(k.g_indexed, count);
	return total;
}

Vector3 ShotKernel::keep_out_steer(Object *manager, Object *hurts, const Vector2 &feet, const Vector2 &offset, double radius, bool hazards,
		double hazard_round, const Vector2 &move, double keep_side, double probe, double side_keep, double margin, double keep_share) {
	ERR_FAIL_NULL_V(manager, Vector3(0, 0, KEEP_REFUSED));
	keep_begin(hazard_keep(), manager);
	KeepOuts k(manager, _hazard_rows, hazard_keep());
	k.hazard_round = hazard_round;
	k.margin = margin;
	k.keep_share = keep_share;
	if (!k.load(hurts, hazards)) {
		return Vector3(0, 0, KEEP_REFUSED);
	}
	// `AIBrain._gd_keep_out_answer`, line by line.
	const Vector2 middle = feet + offset;
	const Vector2 out = k.keep_out_way(middle, radius);
	if (k.refused) {
		return Vector3(0, 0, KEEP_REFUSED);
	}
	if (out != Vector2()) {
		const Vector2 walk = k.keep_way(out, feet, probe);
		return k.refused ? Vector3(0, 0, KEEP_REFUSED) : Vector3(walk.x, walk.y, KEEP_WALK_OUT);
	}
	if (move == Vector2()) {
		return Vector3(0, 0, KEEP_CLEAR);
	}
	const Vector2 way = move.normalized();
	const bool kept = k.kept_out_along(middle, middle + vmul(way, probe), radius);
	if (k.refused) {
		return Vector3(0, 0, KEEP_REFUSED);
	}
	if (!kept) {
		return Vector3(0, 0, KEEP_CLEAR);
	}
	Vector2 best;
	double best_score = -INFINITY;
	for (const Vector2 &other : KEEP_WAYS) {
		double score = other.dot(way);
		if (keep_side != 0.0) {
			// `signf(way.cross(other))`.
			const double cross = way.cross(other);
			const double sign = cross > 0.0 ? 1.0 : (cross < 0.0 ? -1.0 : 0.0);
			if (sign == keep_side) {
				score += side_keep;
			}
		}
		if (score <= best_score || k.kept_out_along(middle, middle + vmul(other, probe), radius)) {
			if (k.refused) {
				return Vector3(0, 0, KEEP_REFUSED);
			}
			continue;
		}
		if (k.walk_clear(feet, feet + vmul(other, probe))) {
			best_score = score;
			best = other;
		}
		if (k.refused) {
			return Vector3(0, 0, KEEP_REFUSED);
		}
	}
	if (best == Vector2()) {
		return Vector3(0, 0, KEEP_STAY);
	}
	return Vector3(best.x, best.y, KEEP_TURN);
}

PackedStringArray ShotKernel::hazards_check(const Dictionary &constants, Object *manager) const {
	PackedStringArray wrong;
	const struct {
		const char *name;
		int64_t value;
	} wanted[] = {
		{ "MOTION_STILL", HN_MOTION_STILL },
		{ "F_SPENT", HN_F_SPENT },
		{ "F_FIELD", HN_F_FIELD },
		{ "F_HOLE", HN_F_HOLE },
		{ "SPARE_SHIFT", SPARE_SHIFT },
		{ "SPARE_OWNED", SPARE_OWNED },
		{ "ACTORS", SPARE_ACTORS },
		{ "HAZARDS_REFUSED", HAZARDS_REFUSED },
	};
	for (const auto &c : wanted) {
		if (!constants.has(c.name)) {
			wrong.push_back(String("no constant ") + c.name);
		} else if ((int64_t)constants[c.name] != c.value) {
			wrong.push_back(String(c.name) + " is " + String(constants[c.name]) + ", the kernel's " + String::num_int64(c.value));
		}
	}
	if (!constants.has("WALL_CELL")) {
		wrong.push_back(String("no constant WALL_CELL"));
	} else if ((double)constants["WALL_CELL"] != HN_WALL_CELL) {
		wrong.push_back(String("WALL_CELL is ") + String(constants["WALL_CELL"]) + ", the kernel's " + String::num(HN_WALL_CELL));
	}
	ERR_FAIL_NULL_V(manager, wrong);
	const HazardNames &k = hnames();
#define HN_CHECK(id, gd, type)                                          \
	if (manager->get(k.id).get_type() != Variant::type) {               \
		wrong.push_back(String("member ") + gd + " missing or not " #type); \
	}
	HN_FIELDS(HN_CHECK)
	HN_WELL_FIELDS(HN_CHECK)
#undef HN_CHECK
	Object *room = manager->get(k.room_grid);
	if (room == nullptr) {
		wrong.push_back(String("member _room_grid empty"));
		return wrong;
	}
#define HN_ROOM_CHECK(id, gd, type)                                       \
	if (room->get(k.id).get_type() != Variant::type) {                    \
		wrong.push_back(String("room grid member ") + gd + " missing or not " #type); \
	}
	HN_ROOM_FIELDS(HN_ROOM_CHECK)
#undef HN_ROOM_CHECK
	Object *grid = manager->get(k.hazard_grid);
	if (grid == nullptr) {
		wrong.push_back(String("member _hazard_grid empty"));
		return wrong;
	}
#define HN_GRID_CHECK(id, gd, type)                                       \
	if (grid->get(k.id).get_type() != Variant::type) {                    \
		wrong.push_back(String("hazard grid member ") + gd + " missing or not " #type); \
	}
	HN_GRID_FIELDS(HN_GRID_CHECK)
#undef HN_GRID_CHECK
	return wrong;
}

void ShotKernel::free_hazard_names() {
	delete hazard_names;
	hazard_names = nullptr;
}

ShotKernel::HazardKeep &ShotKernel::hazard_keep() {
	if (_hazard_keep == nullptr) {
		_hazard_keep = new HazardKeep();
	}
	return *_hazard_keep;
}

void ShotKernel::free_hazard_keep() {
	delete _hazard_keep;
	_hazard_keep = nullptr;
}

void ShotKernel::set_bind_checked(bool on) {
	kept_check::on = on;
	kept_check::misses = 0;
}

int64_t ShotKernel::bind_misses() const {
	return kept_check::misses;
}

} // namespace godot

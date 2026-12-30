// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// BodyKernel (online-ready N6): a body's move against the wall grid and the ground grid (props W4:
// the ground of the bodies that cannot move; a cell is a wall when either is not 0, the wall grid read
// through a mask of the bits the body minds: connected biomes CB2, a mouth), a circle
// sliding along the walls it meets, the same to the bit on every platform. It stands for `WallSlide.gd_slide`
// (core/projectiles/wall_slide.gd); `WallSlide.slide` calls it when the module is loaded, and
// tests/core/test_wall_slide.gd compares the two to the bit. The grid is handed in with each call
// and kept by nothing: a pure function of its arguments. The constants live in the GDScript and are
// handed over once (`configure`).
//
// `walk` (sim-native SN1, docs/milestones/sim-native.md) is a body's whole walk over the room grid in
// one call: `Actor.move`'s grid work, the twin of `RoomGrid.gd_walk_body` (core/projectiles/room_grid.gd),
// which calls `RoomGrid.slide_body`, `is_hole` and `touches_hole` in the order this mirrors.
// tests/core/test_body_walk.gd compares the two to the bit.
//
// `places` (sim-native SN2) is Flow's room life's first pass in one call: every open body's place
// worked out from where its node stands (`RoomGrid.place_at`, mirrored) and set as its `room`, the
// twin of `RoomLife.gd_find_places` (gameplay/flow/room_life.gd); tests/gameplay/flow/test_room_life.gd
// compares the two.
//
// `wake_bodies` (src/room_wake.cpp) is the room life's second pass: the places woken by the bodies
// that act in them, and whether one may rest, the twin of `RoomLife._wake_one`.
//
// `way_search` (src/way_search.cpp) is an enemy's way-finding search, `AIWays._search` and `_lay_path`
// (gameplay/ai/ways.gd): the A* over the room grid's cells two by two, its `walk_blocked` read in place,
// the caller's scratch written in place; tests/gameplay/ai/test_ai_ways_native.gd compares the two.

#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/rect2.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/rid.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/vector4.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include <godot_cpp/variant/vector3i.hpp>
#include <godot_cpp/variant/transform2d.hpp>

#include <cstdint>
#include <vector>

#include "state_copy.h"
#include "state_walk.h"

namespace godot {

class BodyKernel : public RefCounted {
	GDCLASS(BodyKernel, RefCounted)

public:
	// WallSlide's numbers ({"ITERATIONS": ..., "MIN_STRIDE": ...}); false when one is missing.
	bool configure(const Dictionary &config);
	// `WallSlide.gd_slide(cells, ground, w, h, cell, origin, from, motion, radius, mask)`: a cell is a
	// wall where its bits in `mask` are set in `cells` (connected biomes CB2: a wizard's walk minds
	// all but a mouth's), or it is not 0 in `ground`.
	Vector2 slide(const PackedByteArray &cells, const PackedByteArray &ground, int64_t w, int64_t h, double cell, const Vector2 &origin,
			const Vector2 &from, const Vector2 &motion, double radius, int64_t mask) const;
	// `RoomGrid.gd_walk_body(from, motion, crossed, radius, through_mouths, reach)` on the grid's arrays:
	// `walls`, `walk` (holes and ground), `ground` and `holes`, each `w` by `h` cells of `cell` pixels from
	// `origin`; `flags` the grid's (`RoomGrid.WALK_*`: walls laid, footprints laid, holes), `mask` the
	// wall bits the body minds. Where it ends as x and y; z the hole flags at its end
	// (`RoomGrid.WALKED_OVER_HOLE`, `WALKED_NEAR_HOLE`: a circle of `reach` there touches a hole).
	Vector3 walk(const PackedByteArray &walls, const PackedByteArray &walk, const PackedByteArray &ground, const PackedByteArray &holes, int64_t w,
			int64_t h, double cell, const Vector2 &origin, int64_t flags, int64_t mask, const Vector2 &from, const Vector2 &motion,
			const Vector2 &crossed, double radius, double reach) const;

	// `RoomGrid.gd_walk_place` (perf plan C2): `walk` where the grid has something laid (`flags` not 0;
	// else the whole way), then the place its end is in, `RoomGrid.place_at` on the places (`rects`, the
	// `place_cell` squares' `cells`, `over`, `mixed`, `touched`, `pw` by `ph` from `origin`): x and y where
	// it ends, z the hole flags at its end, w the place (NO_PLACE, -1, for none). `Actor.move`'s grid work
	// and its room in one call a body.
	Vector4 walk_place(const PackedByteArray &walls, const PackedByteArray &walk_cells, const PackedByteArray &ground, const PackedByteArray &holes,
			int64_t w, int64_t h, double cell, const Vector2 &origin, int64_t flags, int64_t mask, const Vector2 &from, const Vector2 &motion,
			const Vector2 &crossed, double radius, double reach, const Array &rects, const PackedByteArray &cells, const PackedByteArray &over,
			const PackedByteArray &mixed, const PackedByteArray &touched, int64_t pw, int64_t ph, double place_cell) const;

	// `RoomGrid.wall_hit` on `cells` (the grid has walls; sim-native SN4: the long rays of an AI's sight
	// and line of fire, `RoomGrid` hands over only paths past its fast ones), t in [0, 1] or -1 (-2, logged, for a grid smaller than w * h).
	double wall_hit(const PackedByteArray &cells, int64_t w, int64_t h, double cell, const Vector2 &origin, const Vector2 &from, const Vector2 &to) const;
	// `RoomGrid._way_hit` past its checks (an AI's walk: `ground_clear`, `walk_clear`, `clear_run`, sight
	// past a mouth): `ground` the walking or the ground grid, `walls` minded by `wall_mask` (-2, logged, for grids smaller than w * h).
	double way_hit(const PackedByteArray &walls, const PackedByteArray &ground, int64_t w, int64_t h, double cell, const Vector2 &origin, const Vector2 &from,
			const Vector2 &to, int64_t wall_mask, bool with_walls, bool with_ground) const;

	// `RoomLife.gd_find_places` on the bodies: for each of the first `count` actor ids in `ids`, the body
	// whose instance id `nodes` keeps there; one in the tree that keeps `projectiles` (the manager whose
	// grid this is) has its `room` set to the place it stands in (`RoomGrid.place_at` on
	// the places: `rects`, the PLACE_CELL squares' `cells`, `over`, `mixed`, `touched`, `w` by `h` from
	// `origin`; where it stands is its row of the body table, `rows[at]`, perf plan C6d), and `places[n]` is its `room` after; a missing body's is NO_PLACE (-1), and one of another manager is
	// left to GDScript (-2, `RoomLife.ASK_GDSCRIPT`). `places` is the
	// caller's array, sized, written in place.
	// False, with nothing written, when the arrays do not fit: the caller runs the GDScript.
	bool places(const PackedInt64Array &nodes, const PackedInt32Array &ids, int64_t count, const PackedVector2Array &rows, Object *projectiles, const Array &rects,
			const PackedByteArray &cells, const PackedByteArray &over, const PackedByteArray &mixed, const PackedByteArray &touched, int64_t w,
			int64_t h, double cell, const Vector2 &origin, const PackedInt32Array &places) const;

	// `RoomLife.wake`'s second pass (src/room_wake.cpp; `RoomLife._wake_one` the reference) over the first
	// `count` open ids `ids` from `from`, their places `places` (the first pass's): a body may rest while
	// `counts` (the laying's) of its place is at `unlay_ticks` or past (`strays` until one may), and each
	// place still asleep in `awake` is woken by the first body in it that acts (listed in `woken` from
	// `woke`). The actor table `table`'s nodes, `still`, seats and home seats read through its members;
	// `team_world` and `none` its numbers. x: where it stopped (`count`, or a body whose place is
	// `ASK_GDSCRIPT`, handed back); y: `woke` after; z: `strays` after (1 or 0). x is -1, logged, with
	// nothing written, when the arrays do not fit (checked before the first body): the caller runs the GDScript.
	Vector3i wake_bodies(Object *table, const PackedInt32Array &ids, int64_t from, int64_t count, const PackedInt32Array &places,
			const PackedInt32Array &counts, int64_t unlay_ticks, bool strays, const PackedByteArray &awake, const PackedInt32Array &woken, int64_t woke,
			int64_t team_world, int64_t none) const;

	// `Flow.gd_gather_party` (src/room_wake.cpp): of the first `count` open ids `ids`, each with a body in
	// play (`body_flags` has `flag_body`) that a seat drives or owns or that is of `team_wizards`, its place
	// (the actor table `table`'s `places`) carried by `inverse` into `out`, in order; how many. -1, logged,
	// when the arrays do not fit (the caller runs the GDScript; nothing it reads was written).
	int64_t party_points(Object *table, const PackedInt32Array &ids, int64_t count, const Transform2D &inverse, const PackedVector2Array &out,
			int64_t flag_body, int64_t none, int64_t team_wizards) const;

	// The bodies' looks a drawn frame (perf plan F4; src/body_looks.cpp): which bodies' looks are due
	// and for how long (`Actor.gd_looks_due`), and every listed body's staff animation read into the
	// looks' table (`StaffPoses.gd_read_looks`).
	int64_t looks_due(const PackedInt64Array &nodes, const PackedInt32Array &ids, int64_t count, const RID &canvas, bool split, const Rect2 &screen,
			const Array &to_screen, int64_t view_count, const PackedVector2Array &cell_points, const PackedInt32Array &cell_counts, int64_t corners_most,
			double margin,
			double most, const PackedInt32Array &due, const PackedFloat64Array &seconds) const;
	bool pose_looks(const PackedInt32Array &ids, int64_t count, double clock, const PackedInt32Array &layout, const Array &keys,
			const PackedFloat64Array &start, const PackedFloat32Array &wind, const PackedFloat32Array &strike, const PackedFloat32Array &lead,
			const PackedInt32Array &blow, const PackedFloat32Array &from, const PackedInt32Array &side, const PackedFloat32Array &turned,
			const PackedVector2Array &dir, const PackedColorArray &tint, const PackedByteArray &ended, const PackedFloat32Array &rows,
			const PackedByteArray &state) const;

	// The living staffs' springs a drawn frame (docs/milestones/enemy-looks.md; src/staff_springs.cpp):
	// `StaffSprings.NUMBERS` compared with the kernel's; false (and the two below refuse) when one differs.
	bool staff_configure(const Dictionary &numbers);
	// `StaffSprings.gd_step`: a body's row `row` moved on by `delta`, by its manner's `numbers`.
	bool staff_step(const PackedFloat64Array &row, const PackedFloat64Array &numbers, double delta, const Vector2 &velocity, const Vector2 &aim,
			double progress, int64_t does) const;
	// `StaffSprings.gd_swing`: its parts' springs, `count` rows of `rows` from `first`, by the body's row
	// `row`; the part whose turn changed has its node (`nodes`, instance ids) turned. Each is false, with
	// nothing written, when the arrays do not fit: the caller runs the GDScript.
	bool staff_swing(const PackedFloat64Array &rows, const PackedInt64Array &nodes, int64_t first, int64_t count, const PackedFloat64Array &row,
			double aim_x) const;

	// AIWays' numbers ({"GRID_CELLS": ..., "STEP_X": [...], ...}) compared with the kernel's; false (and
	// `way_search` refuses) when one differs.
	bool way_configure(const Dictionary &config);
	// `AIWays._search(grid, start, end)` and `_lay_path` on the window of `columns` by `rows` way cells whose
	// first is the room grid's cell (`grid_x`, `grid_y`), in the ask `stamp`: the room grid's walk layer read
	// from `grid` (`_wall_cells`, `_walk_cells`, `_wall_w`, `_wall_h`, as `RoomGrid.walk_blocked` reads
	// them), the scratch (`seen` ... `path`, each sized to the window by the caller, `heap` to its room)
	// written in place. x: the cells taken off the heap; y: the way's length in `path` (from `end` back to
	// `start`), 0 for no way. (-1, -1), logged, when the arrays do not fit: the caller runs the GDScript.
	Vector2i way_search(Object *grid, int64_t grid_x, int64_t grid_y, int64_t columns, int64_t rows, int64_t stamp, int64_t start, int64_t end,
			const PackedInt32Array &seen, const PackedInt32Array &shut, const PackedInt32Array &open_seen, const PackedByteArray &open,
			const PackedInt32Array &cost, const PackedInt32Array &came, const PackedInt64Array &heap, const PackedInt32Array &path) const;

	// The room grid's layers' writers (src/grid_relay.cpp; open-world OW10c, the relay): RoomGrid's numbers
	// ({"WALL_CELL": ..., "LAY_WALL": ..., "LAID_WALLS": ...}) compared with the kernel's; false (and the
	// writers refuse) when one differs.
	bool relay_configure(const Dictionary &config);
	// `RoomGrid._marks_box(x0, y0, x1, y1, add, take, need, bar)` on `grid`'s arrays and window: 1 when
	// any cell was in reach, else 0.
	int64_t relay_marks(Object *grid, int64_t x0, int64_t y0, int64_t x1, int64_t y1, int64_t add, int64_t take, int64_t need, int64_t bar) const;
	// `RoomGrid.gd_lay_one(op, rect)`: the flags it raises (`LAID_*`).
	int64_t relay_rect(Object *grid, int64_t op, const Rect2 &rect) const;
	// `gd_lay_one` of each of `rects` moved by `place`, in order (`RoomGrid.lay_rects`): the flags together.
	int64_t relay_rects(Object *grid, int64_t op, const Array &rects, const Vector2 &place) const;
	// `RoomGrid.gd_middle_runs(among, but, value, add)`: 1 when any run was found, else 0.
	int64_t relay_middles(Object *grid, const Array &among, const Array &but, int64_t value, int64_t add) const;
	// `RoomGrid._drop_marks`' window (`open_relay`): 0.
	int64_t relay_drop(Object *grid) const;
	// Each refuses with -1 (numbers not the grid's, or arrays that do not fit its size), writing nothing:
	// the caller runs the GDScript.

	// The state hash's walk over plain values (src/state_walk.h, `StateWalker::plan` and `members`): the twin of
	// `StateWalk._members_of` (core/sim/state_walk.gd).
	void state_plan(Object *script, const Array &names, const PackedByteArray &how, bool plain, bool idles);
	bool state_members(Object *walk, const String &path, Object *object, Object *script, const PackedByteArray &skip, const Array &values,
			const Dictionary &seen);
	// A snapshot's copy of an object's members (src/state_copy.h, `StateCopier::forms` and `members`), by the plans above:
	// the twin of `Snapshot.Taker._object`'s member loop (core/sim/snapshot.gd).
	void state_forms(const Ref<RefCounted> &obj, const Ref<RefCounted> &list, const Ref<RefCounted> &table, const Ref<RefCounted> &idle,
			const Ref<RefCounted> &seen, const Ref<RefCounted> &keep);
	void state_kind(Object *script, int64_t is);
	bool state_copy(Object *taker, Object *object, Object *script, const Array &values, const Dictionary &numbers) const;

protected:
	static void _bind_methods();

private:
	bool _ready = false;
	bool _ways_ready = false;
	bool _staff_ready = false;
	int64_t _iterations = 0;
	double _min_stride = 0.0;
	// `places`' copy of the places' rectangles, kept so a tick allocates nothing (numbers only).
	mutable std::vector<Rect2> _boxes;
	bool _relay_ready = false;
	// `relay_middles`' scratch (`RoomGrid._inside`), let go after each call. Like `_boxes`, it is kept on
	// the kernel: its calls come from the one thread that lays the grid (core/sim/README.md, "Laying").
	mutable std::vector<uint8_t> _inside;
	StateWalker _state;
	StateCopier _copier;
};

} // namespace godot

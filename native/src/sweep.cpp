// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `ShotKernel.sweep`: the walk of `ProjectileRays._gd_sweep` (core/projectiles/projectile_rays.gd)
// over the targets' grid, line by line, to the bit: every target whose hit shape reaches into a
// wedge (or a whole circle, or a ring's band) round a point, with no wall between. It is the search
// behind every melee carrier's and ring's hits (Saw, Flail, Pulse, Swing, Slam, Dash, Whip,
// Javelin; the owner, 2026-12-17: the GDScript walk cost them about 7 ms a step in a 4-player
// fight). It reads the manager's target table and its room grid's walls as `targets_near` does,
// and writes the rows it finds and where and which way the sweep meets each into `rows`, `points`
// and `heads` in place; the caller makes them room for every target, so it never grows them.
// GDScript makes each row its body and drops one freed since the grid was filled
// (`ProjectileRays._native_sweep`). The walk itself is sweep.h's, shared with the Saw's discs
// (`ShotKernel.saw_steps`). tests/core/test_native_sweep.gd compares the two.

#include "sweep.h"

namespace godot {

int64_t ShotKernel::sweep(Object *m, const Vector2 &origin, const Vector2 &direction, int64_t side, double from_angle, double to_angle, double reach, double inner,
		int64_t layers, int64_t skip_id, bool walls, bool crosses, const PackedInt32Array &rows, const PackedVector2Array &points,
		const PackedVector2Array &heads) {
	// The grid first: a sweep that reaches no target's cell reads nothing more (most of a crowd of
	// small sweeps).
	::sweep::SweepTable table;
	if (!table.load_head(m)) {
		return 0;
	}
	const ::sweep::Cells cells = table.cells(origin, reach);
	// No target in any cell it reaches: nothing found.
	if (!table.any(cells)) {
		return 0;
	}
	const int64_t room = rows.size();
	ERR_FAIL_COND_V(points.size() < room || heads.size() < room, 0);
	if (!table.load_targets(m, room)) {
		return 0;
	}
	if (walls && !table.load_walls(m)) {
		return 0;
	}
	return table.walk(cells, origin, direction, side, from_angle, to_angle, reach, inner, layers, table.skip_row(skip_id), walls, crosses,
			const_cast<int32_t *>(rows.ptr()), const_cast<Vector2 *>(points.ptr()), const_cast<Vector2 *>(heads.ptr()), room);
}

void ShotKernel::free_sweep_names() {
	::sweep::free_names();
}

} // namespace godot

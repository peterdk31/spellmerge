// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The search round one point of `ProjectileTargets.targets_near` (core/projectiles/projectile_targets.gd,
// no `to`, no `keep`), line by line, to the bit: the manager's target table read in place for one call,
// and each target whose hit shape overlaps the circle handed to the caller in the grid's order. Shared
// by `ShotKernel.targets_near` (targets_near.cpp, a zap's look) and `portal_bodies` (portal_gates.cpp,
// the portals' gate walk). The grid must be ready (`_query_ready`): a caller hands it back when not.

#pragma once

#include "packed.h"
#include "shot_kernel.h"

#include <godot_cpp/core/error_macros.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/rect2.hpp>

namespace {

using namespace godot;

// The manager's numbers the search reads, as the GDScript (ProjectileManager.GRID_CELL, Actors.NONE
// and Actors.TEAM_WORLD).
constexpr double NEAR_GRID_CELL = 64.0;
constexpr int64_t NEAR_TEAM_NONE = -1;
constexpr int64_t NEAR_TEAM_WORLD = 2;

// The members it reads; a file that searches makes them once (and frees them at the module's end).
struct NearNames {
	StringName target_pos = StringName("_target_pos");
	StringName target_half = StringName("_target_half");
	StringName target_radius = StringName("_target_radius");
	StringName target_layer = StringName("_target_layer");
	StringName target_key = StringName("_target_key");
	StringName target_owner = StringName("_target_owner");
	StringName target_team = StringName("_target_team");
	StringName target_next = StringName("_target_next");
	StringName target_id = StringName("_target_id");
	StringName cell_head = StringName("_cell_head");
	StringName grid_w = StringName("_grid_w");
	StringName grid_h = StringName("_grid_h");
	StringName bounds = StringName("_bounds");
	StringName max_target_reach = StringName("_max_target_reach");
};

// `HitShape.gap_sq`.
inline double near_gap_sq(const Vector2 &d, const Vector2 &half) {
	return (double)vmax(d.abs() - half, Vector2()).length_squared();
}

// The target table for one call.
struct NearTable {
	Arr<PackedVector2Array> target_pos, target_half;
	Arr<PackedFloat32Array> target_radius;
	Arr<PackedInt32Array> target_layer, target_owner, target_team, target_next, cell_head;
	Arr<PackedInt64Array> target_id, target_key;
	int64_t grid_w = 0;
	int64_t grid_h = 0;
	Rect2 bounds;
	double max_target_reach = 0.0;

	// False (with an error) for a grid the search cannot walk.
	bool load(Object *m, const NearNames &k) {
		target_pos.load(m, k.target_pos);
		target_half.load(m, k.target_half);
		target_radius.load(m, k.target_radius);
		target_layer.load(m, k.target_layer);
		target_key.load(m, k.target_key);
		target_owner.load(m, k.target_owner);
		target_team.load(m, k.target_team);
		target_next.load(m, k.target_next);
		cell_head.load(m, k.cell_head);
		target_id.load(m, k.target_id);
		grid_w = m->get(k.grid_w);
		grid_h = m->get(k.grid_h);
		bounds = m->get(k.bounds);
		max_target_reach = m->get(k.max_target_reach);
		ERR_FAIL_COND_V(grid_w <= 0 || grid_h <= 0 || cell_head.n < grid_w * grid_h, false);
		return true;
	}

	// `HitShape.outer_radius` of target `t`: its box's half's length and its radius, in a double,
	// kept as a PackedFloat32Array keeps it.
	float outer_radius(int64_t t) {
		return (float)((double)target_half[t].length() + (double)target_radius[t]);
	}

	// Calls `found(t)` for each target on `layers` that is a foe of `team` (Actors.NONE for none, never
	// the world's) whose hit shape overlaps the circle (`point`, `radius`), in the grid's order, until
	// it answers false; false when it did.
	template <typename F>
	bool each(const Vector2 &point, double radius, int64_t layers, int64_t team, F &&found) {
		// `_query_cells((point + end) * 0.5, radius + point.distance_to(end) * 0.5)` with `end` the
		// point: the point and the radius themselves, exactly.
		const Vector2 pad = vmul(Vector2(1, 1), MAX(radius, 0.0) + max_target_reach);
		const Vector2 low = point - pad;
		const Vector2 high = point + pad;
		const int64_t x0 = clampi(floori(((double)low.x - (double)bounds.position.x) / NEAR_GRID_CELL), 0, grid_w - 1);
		const int64_t y0 = clampi(floori(((double)low.y - (double)bounds.position.y) / NEAR_GRID_CELL), 0, grid_h - 1);
		const int64_t x1 = clampi(floori(((double)high.x - (double)bounds.position.x) / NEAR_GRID_CELL), 0, grid_w - 1);
		const int64_t y1 = clampi(floori(((double)high.y - (double)bounds.position.y) / NEAR_GRID_CELL), 0, grid_h - 1);
		for (int64_t y = y0; y <= y1; y++) {
			for (int64_t x = x0; x <= x1; x++) {
				int64_t t = cell_head[y * grid_w + x];
				while (t >= 0) {
					// `_query_match(t, point, radius, layers, -1)`, then the team's rules.
					if ((target_layer[t] & layers) != 0 && !spares_target(layers, target_key[t], target_owner[t]) &&
							::godot::gdextension_interface::object_get_instance_from_id((GDObjectInstanceID)target_id[t]) != nullptr) {
						const double reach = MAX(radius, 0.0) + (double)target_radius[t];
						if (near_gap_sq(point - target_pos[t], target_half[t]) <= reach * reach && target_team[t] != NEAR_TEAM_WORLD &&
								(team == NEAR_TEAM_NONE || target_team[t] != team)) {
							if (!found(t)) {
								return false;
							}
						}
					}
					t = target_next[t];
				}
			}
		}
		return true;
	}
};

} // namespace

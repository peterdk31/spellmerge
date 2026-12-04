// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `ShotKernel.targets_near`: the search round one point of `ProjectileTargets.targets_near`
// (core/projectiles/projectile_targets.gd, no `to`, no `keep`), line by line, to the bit. A zap shot
// looks for the bodies in its reach every other step (core/spells/spell_zaps.gd), and in a crowd its
// cells hold the whole crowd: the GDScript walked a hundred targets a look, about 20 us (the owner,
// 2026-11-28: zap slows the game when many shots carry it). It reads the manager's target table as
// `nearest_target` does and writes the bodies found into `out` and their centres and sizes into
// `centres` and `radii` in place; it never grows them: past their size it hands the search back
// (-1), and GDScript, which grows them as it always has, runs it. tests/core/test_targets_near.gd
// compares the two.

#include "shot_kernel.h"
#include "packed.h"

#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>

#include <vector>

namespace {

using namespace godot;

// The manager's numbers this search reads, as the GDScript (ProjectileManager, Actors).
constexpr double NEAR_GRID_CELL = 64.0;
constexpr int64_t NEAR_TEAM_NONE = -1;
constexpr int64_t NEAR_TEAM_WORLD = 2;

// The members it reads, made once (ShotKernel::free_names frees them).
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
	StringName targets = StringName("_targets");
	StringName grid_w = StringName("_grid_w");
	StringName grid_h = StringName("_grid_h");
	StringName bounds = StringName("_bounds");
	StringName max_target_reach = StringName("_max_target_reach");
};

NearNames *near_names = nullptr;
// The rows found by one search (the calling thread's only; it keeps its size, so a search allocates
// nothing once it has grown).
std::vector<int32_t> near_rows;

// `HitShape.gap_sq`.
inline double near_gap_sq(const Vector2 &d, const Vector2 &half) {
	return (double)vmax(d.abs() - half, Vector2()).length_squared();
}

} // namespace

namespace godot {

int64_t ShotKernel::targets_near(Object *m, const Vector2 &point, double radius, int64_t layers, int64_t team, Array out, const PackedVector2Array &centres,
		const PackedFloat32Array &radii) {
	if (near_names == nullptr) {
		near_names = new NearNames();
	}
	const NearNames &k = *near_names;
	Arr<PackedVector2Array> target_pos, target_half;
	Arr<PackedFloat32Array> target_radius;
	Arr<PackedInt32Array> target_layer, target_owner, target_team, target_next, cell_head;
	Arr<PackedInt64Array> target_id, target_key;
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
	const Array targets = m->get(k.targets);
	const int64_t grid_w = m->get(k.grid_w);
	const int64_t grid_h = m->get(k.grid_h);
	const Rect2 bounds = m->get(k.bounds);
	const double max_target_reach = m->get(k.max_target_reach);
	ERR_FAIL_COND_V(grid_w <= 0 || grid_h <= 0 || cell_head.n < grid_w * grid_h || centres.size() != radii.size(), -2);
	// Written through their buffers, shared with the caller's (never grown here).
	Vector2 *centre = const_cast<Vector2 *>(centres.ptr());
	float *size = const_cast<float *>(radii.ptr());
	const int64_t room = centres.size();
	// `_query_cells((point + end) * 0.5, radius + point.distance_to(end) * 0.5)` with `end` the point:
	// the point and the radius themselves, exactly.
	const Vector2 pad = vmul(Vector2(1, 1), MAX(radius, 0.0) + max_target_reach);
	const Vector2 low = point - pad;
	const Vector2 high = point + pad;
	const int64_t x0 = clampi(floori(((double)low.x - (double)bounds.position.x) / NEAR_GRID_CELL), 0, grid_w - 1);
	const int64_t y0 = clampi(floori(((double)low.y - (double)bounds.position.y) / NEAR_GRID_CELL), 0, grid_h - 1);
	const int64_t x1 = clampi(floori(((double)high.x - (double)bounds.position.x) / NEAR_GRID_CELL), 0, grid_w - 1);
	const int64_t y1 = clampi(floori(((double)high.y - (double)bounds.position.y) / NEAR_GRID_CELL), 0, grid_h - 1);
	near_rows.clear();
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
						if ((int64_t)near_rows.size() >= room) {
							// GDScript grows the arrays here: it runs the search.
							return -1;
						}
						centre[near_rows.size()] = target_pos[t];
						// `HitShape.outer_radius`: the box's half's length and the radius, in a double.
						size[near_rows.size()] = (float)((double)target_half[t].length() + (double)target_radius[t]);
						near_rows.push_back((int32_t)t);
					}
				}
				t = target_next[t];
			}
		}
	}
	const int64_t found = (int64_t)near_rows.size();
	out.resize(found);
	for (int64_t n = 0; n < found; n++) {
		out[n] = targets[near_rows[n]];
	}
	return found;
}

void ShotKernel::free_near_names() {
	delete near_names;
	near_names = nullptr;
}

} // namespace godot

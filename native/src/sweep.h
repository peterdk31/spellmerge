// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The walk of `ProjectileRays._gd_sweep` (core/projectiles/projectile_rays.gd) over the targets'
// grid, line by line, to the bit, shared by the kernels that sweep: `ShotKernel.sweep` (sweep.cpp:
// one sweep a call, every melee carrier's and ring's) and `ShotKernel.saw_steps` (saw_roll.cpp: the
// Saw's discs, many sweeps a call). `SweepTable` holds the manager's target table and its room
// grid's walls, read once (`load_head`, `load_targets`, `load_walls`); `cells`, `any` and `walk` are
// the sweep's three parts after its checks. Pure functions of the arrays read: it writes only the
// rows, points and heads it is handed.

#pragma once

#include "dmath.h"
#include "grid_ray.h"
#include "packed.h"
#include "shot_kernel.h"

#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/rect2.hpp>

#include <cmath>

// In each file that includes it (an anonymous namespace, as packed.h's `Arr`): its names too, freed
// by that file's `free_names` call.
namespace sweep {
namespace {

using namespace godot;

// The manager's and the room grid's numbers it reads, as the GDScript (ProjectileManager,
// RoomGrid: GRID_CELL, WALL_CELL, PAST_VOID: every wall bit but the room's and the mouth's).
constexpr double GRID_CELL = 64.0;
constexpr double WALL_CELL = 8.0;
constexpr int64_t PAST_VOID = 255 & ~128 & ~64;
// GDScript's PI and TAU.
constexpr double S_PI = 3.1415926535897932384626433833;
constexpr double S_TAU = 6.2831853071795864769252867666;

// The members it reads, made once (`free_names` frees them: ShotKernel::free_sweep_names and
// free_saw_names).
struct Names {
	StringName target_pos = StringName("_target_pos");
	StringName target_half = StringName("_target_half");
	StringName target_radius = StringName("_target_radius");
	StringName target_layer = StringName("_target_layer");
	StringName target_key = StringName("_target_key");
	StringName target_owner = StringName("_target_owner");
	StringName target_offset = StringName("_target_offset");
	StringName target_next = StringName("_target_next");
	StringName target_id = StringName("_target_id");
	StringName cell_head = StringName("_cell_head");
	StringName grid_w = StringName("_grid_w");
	StringName grid_h = StringName("_grid_h");
	StringName bounds = StringName("_bounds");
	StringName max_target_reach = StringName("_max_target_reach");
	StringName room_grid = StringName("_room_grid");
	StringName wall_cells = StringName("_wall_cells");
	StringName wall_w = StringName("_wall_w");
	StringName wall_h = StringName("_wall_h");
	StringName has_walls = StringName("_has_walls");
};

inline Names *&names_slot() {
	static Names *names = nullptr;
	return names;
}

inline const Names &names() {
	Names *&slot = names_slot();
	if (slot == nullptr) {
		slot = new Names();
	}
	return *slot;
}

inline void free_names() {
	Names *&slot = names_slot();
	delete slot;
	slot = nullptr;
}

// The engine's `angle_difference` (fmod is exact, so it is the same on every platform).
inline double angle_difference(double from, double to) {
	const double difference = std::fmod(to - from, S_TAU);
	return std::fmod(2.0 * difference, S_TAU) - difference;
}

// `HitShape.corner`.
inline Vector2 corner(const Vector2 &half, int n) {
	return Vector2((n & 1) != 0 ? half.x : -half.x, (n & 2) != 0 ? half.y : -half.y);
}

// `HitShape.sides` of a box (half not zero): its angles either side of its centre line, rounded to
// the Vector2 it returns.
inline Vector2 box_sides(const Vector2 &to, const Vector2 &half, double radius) {
	const double centre_angle = dmath::angle(to);
	double least = INFINITY;
	double most = -INFINITY;
	for (int n = 0; n < 4; n++) {
		const Vector2 at = to + corner(half, n);
		const double side = angle_difference(centre_angle, dmath::angle(at));
		const double round_by = radius > 0.0 ? dmath::asin(radius / (double)at.length()) : 0.0;
		least = minf(least, side - round_by);
		most = maxf(most, side + round_by);
	}
	return Vector2((real_t)least, (real_t)most);
}

// `HitShape.reach_toward`.
inline double reach_toward(const Vector2 &half, double radius, const Vector2 &way) {
	if (half == Vector2()) {
		return radius;
	}
	double out = INFINITY;
	if (way.x != 0.0f) {
		out = (double)half.x / std::abs((double)way.x);
	}
	if (way.y != 0.0f) {
		out = minf(out, (double)half.y / std::abs((double)way.y));
	}
	return (std::isfinite(out) ? out : 0.0) + radius;
}

// The grid cells a sweep reaches (inclusive).
struct Cells {
	int64_t x0 = 0, x1 = -1, y0 = 0, y1 = -1;
};

// The manager's target table and its room grid's walls, as a sweep reads them.
struct SweepTable {
	Arr<PackedInt32Array> cell_head;
	int64_t grid_w = 0, grid_h = 0;
	Rect2 bounds;
	double max_target_reach = 0.0;
	Arr<PackedVector2Array> target_pos, target_half, target_offset;
	Arr<PackedFloat32Array> target_radius;
	Arr<PackedInt32Array> target_layer, target_owner, target_next;
	Arr<PackedInt64Array> target_id, target_key;
	Arr<PackedByteArray> wall_cells;
	int64_t wall_w = 0, wall_h = 0;
	bool has_walls = false;
	Vector2 wall_origin;

	// The grid: false (an error logged) where it is empty or its heads are short.
	bool load_head(Object *m) {
		const Names &k = names();
		cell_head.load(m, k.cell_head);
		grid_w = m->get(k.grid_w);
		grid_h = m->get(k.grid_h);
		bounds = m->get(k.bounds);
		max_target_reach = m->get(k.max_target_reach);
		ERR_FAIL_COND_V(grid_w <= 0 || grid_h <= 0 || cell_head.n < grid_w * grid_h, false);
		return true;
	}

	// The target table: false (an error logged) where an array is shorter than the positions, or
	// than `room` (the rows the caller has for what it finds; below 0: as many as the positions).
	bool load_targets(Object *m, int64_t room) {
		const Names &k = names();
		target_pos.load(m, k.target_pos);
		target_half.load(m, k.target_half);
		target_radius.load(m, k.target_radius);
		target_layer.load(m, k.target_layer);
		target_key.load(m, k.target_key);
		target_owner.load(m, k.target_owner);
		target_offset.load(m, k.target_offset);
		target_next.load(m, k.target_next);
		target_id.load(m, k.target_id);
		if (room < 0) {
			room = target_pos.n;
		}
		ERR_FAIL_COND_V(room < target_pos.n || target_next.n < target_pos.n || target_radius.n < target_pos.n || target_half.n < target_pos.n ||
						target_layer.n < target_pos.n || target_key.n < target_pos.n || target_owner.n < target_pos.n || target_offset.n < target_pos.n,
				false);
		return true;
	}

	// The room grid's walls (`RoomGrid.shot_hit`, `cell_at`): false (an error logged) with no grid
	// or short cells.
	bool load_walls(Object *m) {
		const Names &k = names();
		Object *grid = m->get(k.room_grid);
		ERR_FAIL_NULL_V(grid, false);
		wall_cells.load(grid, k.wall_cells);
		wall_w = grid->get(k.wall_w);
		wall_h = grid->get(k.wall_h);
		has_walls = grid->get(k.has_walls);
		wall_origin = ((Rect2)grid->get(k.bounds)).position;
		ERR_FAIL_COND_V(wall_cells.n < wall_w * wall_h, false);
		return true;
	}

	// The cells a sweep of `reach` round `origin` reaches; `Vector2.ONE * (reach + _max_target_reach)`
	// is a Vector2 (floats), the sums after it doubles.
	Cells cells(const Vector2 &origin, double reach) const {
		const real_t pad = (real_t)(reach + max_target_reach);
		Cells c;
		c.x0 = clampi(floori(((double)origin.x - (double)pad - (double)bounds.position.x) / GRID_CELL), 0, grid_w - 1);
		c.x1 = clampi(floori(((double)origin.x + (double)pad - (double)bounds.position.x) / GRID_CELL), 0, grid_w - 1);
		c.y0 = clampi(floori(((double)origin.y - (double)pad - (double)bounds.position.y) / GRID_CELL), 0, grid_h - 1);
		c.y1 = clampi(floori(((double)origin.y + (double)pad - (double)bounds.position.y) / GRID_CELL), 0, grid_h - 1);
		return c;
	}

	// Any target in a cell of `c`.
	bool any(const Cells &c) const {
		for (int64_t y = c.y0; y <= c.y1; y++) {
			for (int64_t x = c.x0; x <= c.x1; x++) {
				if (cell_head.p[y * grid_w + x] >= 0) {
					return true;
				}
			}
		}
		return false;
	}

	// `_target_row(exclude)` by its id: the first row of `skip_id` (none, or 0: -1).
	int64_t skip_row(int64_t skip_id) const {
		if (skip_id != 0) {
			for (int64_t t = 0; t < target_id.n; t++) {
				if (target_id.p[t] == skip_id) {
					return t;
				}
			}
		}
		return -1;
	}

	// `RoomGrid.cell_at`.
	int64_t cell_at(const Vector2 &point) const {
		const int64_t x = floori(((double)point.x - (double)wall_origin.x) / WALL_CELL);
		const int64_t y = floori(((double)point.y - (double)wall_origin.y) / WALL_CELL);
		return (x >= 0 && x < wall_w && y >= 0 && y < wall_h) ? (int64_t)wall_cells.p[y * wall_w + x] : 0;
	}

	// The walk over the cells `c` (`_gd_sweep` past its `any`): the rows found, where and which way the
	// sweep meets each, into `row_out`, `point_out` and `head_out` (`room` of each); how many. The
	// walls (`walls`) are read only when loaded.
	int64_t walk(const Cells &c, const Vector2 &origin, const Vector2 &direction, int64_t side, double from_angle, double to_angle, double reach, double inner,
			int64_t layers, int64_t skip, bool walls, bool crosses, int32_t *row_out, Vector2 *point_out, Vector2 *head_out, int64_t room) const {
		const int64_t spare = (layers >> SPARE_SHIFT) - 1;
		const double base = dmath::angle(direction);
		const double turn = side >= 0 ? 1.0 : -1.0;
		const bool whole = to_angle - from_angle >= S_TAU;
		int64_t found = 0;
		for (int64_t y = c.y0; y <= c.y1; y++) {
			for (int64_t x = c.x0; x <= c.x1; x++) {
				int64_t t = cell_head.p[y * grid_w + x];
				while (t >= 0) {
					const Vector2 to = target_pos.p[t] - origin;
					const double radius = target_radius.p[t];
					const Vector2 box = target_half.p[t];
					// A pixel and more out of reach along either axis (the freed body's check is GDScript's).
					if (std::abs((double)to.x) - (double)box.x <= reach + radius + 1.0 && std::abs((double)to.y) - (double)box.y <= reach + radius + 1.0 &&
							(target_layer.p[t] & layers) != 0 && t != skip && !(spare >= 0 && spares_target(layers, target_key.p[t], target_owner.p[t]))) {
						const double distance = (double)to.length();
						// How far `origin` is from the shape's box (`HitShape.gap`).
						const double off = (double)vmax(to.abs() - box, Vector2()).length();
						if (off <= reach + radius && !(inner > 0.0 && distance + ((double)box.length() + radius) < inner)) {
							double low = -S_PI;
							double high = S_PI;
							if (off > radius) {
								if (box == Vector2()) {
									high = dmath::asin(radius / distance);
									low = -high;
								} else {
									const Vector2 sides = box_sides(to, box, radius);
									low = turn > 0.0 ? (double)sides.x : -(double)sides.y;
									high = turn > 0.0 ? (double)sides.y : -(double)sides.x;
								}
							}
							const double local = angle_difference(base, dmath::angle(to)) * turn;
							if (local + high >= from_angle && local + low <= to_angle) {
								bool hidden = false;
								if (walls) {
									// `ProjectileTargets.sight_point`: its feet when it is drawn over a wall.
									const Vector2 centre = target_pos.p[t];
									const Vector2 feet = centre - target_offset.p[t];
									const Vector2 sight = (cell_at(centre) != 0 && cell_at(feet) == 0) ? feet : centre;
									// `RoomGrid.shot_hit`.
									double cut = -1.0;
									if (has_walls) {
										cut = crosses ? grid_ray::way_hit(wall_cells.p, nullptr, wall_w, wall_h, WALL_CELL, wall_origin, origin, sight, PAST_VOID, true, false)
													  : grid_ray::wall_hit(wall_cells.p, wall_w, wall_h, WALL_CELL, wall_origin, origin, sight);
									}
									hidden = cut >= 0.0;
								}
								if (!hidden) {
									const Vector2 way = distance > 0.0 ? to / (real_t)distance : direction.normalized();
									ERR_FAIL_COND_V(found >= room, found);
									row_out[found] = (int32_t)t;
									point_out[found] = whole ? origin : origin + vmul(way, maxf(distance - reach_toward(box, radius, way), 0.0));
									head_out[found] = whole ? way : vmul(Vector2(-way.y, way.x), turn);
									found += 1;
								}
							}
						}
					}
					t = target_next.p[t];
				}
			}
		}
		return found;
	}
};

} // namespace
} // namespace sweep

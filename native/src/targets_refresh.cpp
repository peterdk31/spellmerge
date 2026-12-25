// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `ShotKernel.refresh_targets`: the pass of `ProjectileTargets._refresh_targets`
// (core/projectiles/projectile_targets.gd) over the registered targets, line by line, to the bit. It
// runs at the start of every projectile step, for every target of the world (a run's start has a
// hundred and more: its bodies and its props), where the GDScript cost about a microsecond and a half
// each, a fifth of a millisecond a tick, three times that on the web (the owner, 2026-12-14: a run's
// frame is twice the hub's). It reads the manager's target table and the body table's arrays it is
// handed, and writes each target's team, centre and chain, the grid's heads and the world's and the
// over-wall rows in place; it never grows them (the caller makes room for every target left).
//
// A target it cannot take is handed back untouched (its index returned), and GDScript takes it as
// ever and calls again after it: one freed or unregistered (GDScript drops it), or one that is not a
// row of the body table (GDScript reads its node's place, `Actors.node_place`, which counts the
// reads). Only called while no node came or went in the steps (`TreeLater.settled`), so a target in
// play is one in the tree. tests/core/test_targets_refresh.gd compares the two.

#include "shot_kernel.h"
#include "packed.h"

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>

namespace {

using namespace godot;

// The numbers this pass reads, as the GDScript's (ProjectileManager, Actors, RoomGrid), checked
// against them with the kernel's others (`refresh_constants_wrong`).
constexpr double REFRESH_GRID_CELL = 64.0;
constexpr double REFRESH_WALL_CELL = 8.0;
constexpr int64_t REFRESH_ACTORS = 1024;
constexpr int64_t REFRESH_TEAM_NONE = -1;
constexpr int64_t REFRESH_TEAM_WIZARDS = 0;
constexpr int64_t REFRESH_TEAM_ENEMIES = 1;
constexpr int64_t REFRESH_TEAM_WORLD = 2;
constexpr int64_t REFRESH_FLAG_BODY = 1;
// LAYER_PLAYER | SEAT_LAYERS (LAYER_SEAT_FIRST * 15).
constexpr int64_t REFRESH_PLAYER_LAYERS = 2 | (4 * 15);

// The members it reads, made once (ShotKernel::free_names frees them).
struct RefreshNames {
	StringName targets = StringName("_targets");
	StringName target_layer = StringName("_target_layer");
	StringName target_id = StringName("_target_id");
	StringName target_key = StringName("_target_key");
	StringName target_owner = StringName("_target_owner");
	StringName target_team = StringName("_target_team");
	StringName target_pos = StringName("_target_pos");
	StringName target_offset = StringName("_target_offset");
	StringName target_next = StringName("_target_next");
	StringName cell_head = StringName("_cell_head");
	StringName world_rows = StringName("_world_rows");
	StringName over_rows = StringName("_over_rows");
	StringName grid_x = StringName("_grid_x");
	StringName grid_y = StringName("_grid_y");
	StringName grid_w = StringName("_grid_w");
	StringName grid_h = StringName("_grid_h");
	StringName room_grid = StringName("_room_grid");
	StringName wall_cells = StringName("_wall_cells");
	StringName wall_w = StringName("_wall_w");
	StringName wall_h = StringName("_wall_h");
	StringName has_walls = StringName("_has_walls");
	StringName wall_bounds = StringName("_bounds");
};

RefreshNames *refresh_names = nullptr;

// `RoomGrid.cell_at`: the wall cell's marks at `point`, 0 outside the grid.
inline int64_t refresh_cell_at(const uint8_t *cells, int64_t w, int64_t h, const Vector2 &origin, const Vector2 &point) {
	const int64_t x = floori(((double)point.x - (double)origin.x) / REFRESH_WALL_CELL);
	const int64_t y = floori(((double)point.y - (double)origin.y) / REFRESH_WALL_CELL);
	return (x >= 0 && x < w && y >= 0 && y < h) ? (int64_t)cells[y * w + x] : 0;
}

} // namespace

namespace godot {

int64_t ShotKernel::refresh_targets(Object *m, int64_t from, const PackedInt32Array &teams, const PackedVector2Array &places, const PackedByteArray &flags,
		const PackedInt64Array &nodes, const PackedInt32Array &counts) {
	if (refresh_names == nullptr) {
		refresh_names = new RefreshNames();
	}
	const RefreshNames &k = *refresh_names;
	Arr<PackedInt32Array> target_layer, target_owner, target_team, target_next, cell_head, world_rows, over_rows;
	Arr<PackedInt64Array> target_id, target_key;
	Arr<PackedVector2Array> target_pos, target_offset;
	target_layer.load(m, k.target_layer);
	target_owner.load(m, k.target_owner);
	target_team.load(m, k.target_team);
	target_next.load(m, k.target_next);
	cell_head.load(m, k.cell_head);
	world_rows.load(m, k.world_rows);
	over_rows.load(m, k.over_rows);
	target_id.load(m, k.target_id);
	target_key.load(m, k.target_key);
	target_pos.load(m, k.target_pos);
	target_offset.load(m, k.target_offset);
	const int64_t n = ((Array)m->get(k.targets)).size();
	const double grid_x = m->get(k.grid_x);
	const double grid_y = m->get(k.grid_y);
	const int64_t grid_w = m->get(k.grid_w);
	const int64_t grid_h = m->get(k.grid_h);
	Object *grid = m->get(k.room_grid);
	ERR_FAIL_NULL_V(grid, -1);
	Arr<PackedByteArray> wall_cells;
	wall_cells.load(grid, k.wall_cells);
	const int64_t wall_w = grid->get(k.wall_w);
	const int64_t wall_h = grid->get(k.wall_h);
	const bool walled = grid->get(k.has_walls);
	const Vector2 wall_origin = ((Rect2)grid->get(k.wall_bounds)).position;
	ERR_FAIL_COND_V(counts.size() < 2 || from < 0 || grid_w <= 0 || grid_h <= 0 || cell_head.n < grid_w * grid_h, -1);
	ERR_FAIL_COND_V(target_layer.n < n || target_owner.n < n || target_team.n < n || target_next.n < n || target_id.n < n || target_key.n < n ||
					target_pos.n < n || target_offset.n < n,
			-1);
	ERR_FAIL_COND_V(walled && wall_cells.n < wall_w * wall_h, -1);
	int32_t *count = const_cast<int32_t *>(counts.ptr());
	int64_t world = count[0];
	int64_t over = count[1];
	ERR_FAIL_COND_V(world < 0 || over < 0 || world + (n - from) > world_rows.n || over + (n - from) > over_rows.n, -1);
	const int32_t *team_of = teams.ptr();
	const int64_t team_rows = teams.size();
	const Vector2 *row_place = places.ptr();
	const int64_t place_rows = places.size();
	const uint8_t *row_flags = flags.ptr();
	const int64_t flag_rows = flags.size();
	const int64_t *row_node = nodes.ptr();
	const int64_t node_rows = nodes.size();
	const int64_t last_x = grid_w - 1;
	const int64_t last_y = grid_h - 1;
	int64_t i = from;
	for (; i < n; i++) {
		// Every check before any write: a target handed back is left as it was.
		if (target_layer[i] == 0) {
			break;
		}
		Object *held = ObjectDB::get_instance((uint64_t)target_id[i]);
		Node *node = Object::cast_to<Node>(held);
		if (node == nullptr) {
			break;
		}
		const bool in_play = node->is_inside_tree();
		const int64_t key = target_key[i];
		const int64_t row = key > 0 ? key % REFRESH_ACTORS : -1;
		if (in_play && (row < 0 || row >= place_rows || row >= flag_rows || row >= node_rows || row_node[row] != target_id[i] ||
							   (row_flags[row] & REFRESH_FLAG_BODY) == 0)) {
			// Not a body of the table: GDScript reads its node's place.
			break;
		}
		const int64_t owner = target_owner[i];
		int64_t team = (owner >= 0 && owner < team_rows) ? (int64_t)team_of[owner] : REFRESH_TEAM_NONE;
		if (team == REFRESH_TEAM_NONE) {
			team = (target_layer[i] & REFRESH_PLAYER_LAYERS) != 0 ? REFRESH_TEAM_WIZARDS : REFRESH_TEAM_ENEMIES;
		}
		target_team[i] = (int32_t)team;
		if (team == REFRESH_TEAM_WORLD) {
			world_rows[world++] = (int32_t)i;
		}
		if (!in_play) {
			target_pos[i] = Vector2(INFINITY, INFINITY);
			target_next[i] = -1;
			continue;
		}
		const Vector2 centre = row_place[row] + target_offset[i];
		target_pos[i] = centre;
		// `drawn_over_wall(centre - offset, centre)`.
		if (walled && refresh_cell_at(wall_cells.p, wall_w, wall_h, wall_origin, centre) != 0 &&
				refresh_cell_at(wall_cells.p, wall_w, wall_h, wall_origin, centre - target_offset[i]) == 0) {
			over_rows[over++] = (int32_t)i;
		}
		const int64_t cell = clampi(floori(((double)centre.y - grid_y) / REFRESH_GRID_CELL), 0, last_y) * grid_w +
				clampi(floori(((double)centre.x - grid_x) / REFRESH_GRID_CELL), 0, last_x);
		target_next[i] = cell_head[cell];
		cell_head[cell] = (int32_t)i;
	}
	count[0] = (int32_t)world;
	count[1] = (int32_t)over;
	return i;
}

PackedStringArray ShotKernel::refresh_constants_wrong(const Dictionary &constants) {
	struct Named {
		const char *name;
		double value;
	};
	const Named named[] = {
		{ "GRID_CELL", REFRESH_GRID_CELL },
		{ "ACTORS", (double)REFRESH_ACTORS },
		{ "TEAM_NONE", (double)REFRESH_TEAM_NONE },
		{ "TEAM_WIZARDS", (double)REFRESH_TEAM_WIZARDS },
		{ "TEAM_ENEMIES", (double)REFRESH_TEAM_ENEMIES },
		{ "TEAM_WORLD", (double)REFRESH_TEAM_WORLD },
		{ "FLAG_BODY", (double)REFRESH_FLAG_BODY },
		{ "PLAYER_LAYERS", (double)REFRESH_PLAYER_LAYERS },
		{ "WALL_CELL", REFRESH_WALL_CELL },
	};
	PackedStringArray wrong;
	for (const Named &c : named) {
		if (!constants.has(c.name)) {
			wrong.push_back(String("no constant ") + c.name);
		} else if ((double)constants[c.name] != c.value) {
			wrong.push_back(String("refresh_targets: ") + c.name + " is " + String(constants[c.name]) + ", the kernel's " + String::num(c.value));
		}
	}
	return wrong;
}

void ShotKernel::free_refresh_names() {
	delete refresh_names;
	refresh_names = nullptr;
}

} // namespace godot

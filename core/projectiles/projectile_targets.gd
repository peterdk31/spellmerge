class_name ProjectileTargets
extends Object
## The projectile manager's targets (core/projectiles/projectile_manager.gd, the header and "Queries"):
## bodies registered with a hit shape, a layer and an owner, their grid of cells refreshed each step,
## and the asks over it (`nearest_target`, `targets_in`, `targets_near`). Methods working on the
## manager (`pm`), whose members hold all of it.

const Manager := preload("res://core/projectiles/projectile_manager.gd")

## Not state (core/sim/README.md): the manager, the other jobs this one calls and the manager's
## arrays it works on, each the manager's own array (shared, never a copy), linked by `link`.
const DERIVED: Array[StringName] = [&"pm", &"_pos", &"_radius", &"_actor", &"_shot_head", &"_shot_next", &"_alive", &"_targets", &"_target_radius", &"_target_half", &"_target_layer", &"_target_pos", &"_target_offset", &"_target_id", &"_target_key", &"_target_owner", &"_target_team", &"_cell_head", &"_world_rows", &"_over_rows", &"_cell_count", &"_cell_box", &"_cell_filled", &"_target_next", &"_skip_id", &"_skip_on", &"_skip_near"]

## How far back along a hit cut short at a wall `past_wall` looks for a body's feet from: off the
## wall's foot, in the open.
const PAST_WALL_BACK: float = 0.5

var pm: Manager = null
var _pos: PackedVector2Array
var _radius: PackedFloat32Array
var _actor: PackedInt32Array
var _shot_head: PackedInt32Array
var _shot_next: PackedInt32Array
var _alive: PackedByteArray
var _targets: Array
var _target_radius: PackedFloat32Array
var _target_half: PackedVector2Array
var _target_layer: PackedInt32Array
var _target_pos: PackedVector2Array
var _target_offset: PackedVector2Array
var _target_id: PackedInt64Array
var _target_key: PackedInt64Array
var _target_owner: PackedInt32Array
var _target_team: PackedInt32Array
var _cell_head: PackedInt32Array
var _world_rows: PackedInt32Array
var _over_rows: PackedInt32Array
var _cell_count: PackedInt32Array
var _cell_box: PackedVector4Array
var _cell_filled: PackedInt32Array
var _target_next: PackedInt32Array
var _skip_id: PackedInt64Array
var _skip_on: PackedFloat32Array
var _skip_near: PackedFloat32Array


## Takes the manager's arrays and jobs, by the names in DERIVED: again whenever the manager's arrays
## may have been replaced (`ProjectileManager._link_jobs`).
func link(manager: Manager) -> void:
	pm = manager
	for name: StringName in DERIVED:
		if name != &"pm":
			set(name, manager.get(name))


## After a restore: the target grid's chains linked again from the targets' places as the last
## filling read them (`_target_pos`, state; a target out of the tree then is in no chain), in the
## order `_refresh_targets` links them, so a query before the next filling finds what the machine
## that took the snapshot found. The cells' counts and boxes are taken again when first needed, and
## the shots' grid at its next use.
func _relink_targets() -> void:
	var cells: int = pm._grid_w * pm._grid_h
	_cell_head.resize(cells)
	_cell_head.fill(-1)
	_cell_count.resize(cells)
	_cell_count.fill(0)
	_cell_box.resize(cells)
	_cell_filled.resize(cells)
	_cell_filled.fill(-1)
	_shot_head.resize(cells)
	_shot_head.fill(-1)
	_shot_next.resize(pm._cap)
	pm._shot_reach = 0.0
	pm._scan_step = -1
	var rows: int = _target_pos.size()
	_target_next.resize(rows)
	for i in rows:
		var centre: Vector2 = _target_pos[i]
		if not centre.is_finite():
			_target_next[i] = -1
			continue
		var cell: int = clampi(floori((centre.y - pm._grid_y) / Manager.GRID_CELL), 0, pm._grid_h - 1) * pm._grid_w + clampi(floori((centre.x - pm._grid_x) / Manager.GRID_CELL), 0, pm._grid_w - 1)
		_target_next[i] = _cell_head[cell]
		_cell_head[cell] = i


## The team a target is aimed at as: its owner actor's (`Actors.aim_team_of`). A target no actor owns (until actors G6 every
## enemy that casts nothing, and the dummies) is on the team of its layer's bodies: the wizards'
## for PLAYER_LAYERS (LAYER_PLAYER or a seat's), else the enemies'.
func _team_of_target(owner: int, layer: int) -> int:
	var table: Manager.ActorsScript = pm.actor_table()
	var team: int = table.aim_team_of(owner) if table != null else Manager.ActorsScript.NONE
	if team != Manager.ActorsScript.NONE:
		return team
	return Manager.ActorsScript.TEAM_WIZARDS if (layer & Manager.PLAYER_LAYERS) != 0 else Manager.ActorsScript.TEAM_ENEMIES


## Register a Node2D as something projectiles can hit (`layer` is a non-zero
## bit mask). Registering twice only updates the shape, layer and owner. A freed target is dropped by itself.
## `owner` is the actor whose body it is (or whose totem), or Events.NO_PLAYER: aim reads it
## (homing never picks its own actor's body) and its team (see `_team_of_target`); a hit never
## asks it. Its hit shape (`HitShape`) is a circle of `radius`, or with a `half` a box that far
## either way of its centre (rounded by `radius`); `offset` moves its centre from the
## node's origin (usually the feet) to the drawn body, so a shot that looks like it touches
## the sprite does hit. `key` is its identity (`_target_key`): its actor's key (`Actors.key_of`); 0
## gives it one of the manager's own (a plain node, in tests). Registered again with a key, it takes it.
func add_target(node: Node2D, radius: float, layer: int = Manager.LAYER_ENEMY, owner: int = Manager.EventsScript.NO_PLAYER, offset: Vector2 = Vector2.ZERO, key: int = 0, half: Vector2 = Vector2.ZERO) -> void:
	if node == null or layer == 0:
		return
	half = half.max(Vector2.ZERO)
	pm._max_target_reach = maxf(pm._max_target_reach, HitShape.axis_reach(half, radius))
	var at: int = pm._target_row(node)
	if at >= 0:
		if key != 0:
			_target_key[at] = key
		_target_radius[at] = radius
		_target_half[at] = half
		_target_layer[at] = layer
		_target_owner[at] = owner
		_target_team[at] = _team_of_target(owner, layer)
		_target_offset[at] = offset
		return
	if key == 0:
		pm._minted_keys -= 1
		key = pm._minted_keys
	_targets.append(node)
	_target_id.append(node.get_instance_id())
	_target_key.append(key)
	_target_radius.append(radius)
	_target_half.append(half)
	_target_layer.append(layer)
	_target_owner.append(owner)
	_target_team.append(_team_of_target(owner, layer))
	_target_pos.append(Vector2.ZERO)
	_target_offset.append(offset)
	_target_next.append(-1)
	pm._grid_stale = true


## Give a registered target a new `owner` (see `add_target`): an enemy that casts a staff
## names its actor, so its own shots skip it. Returns false for a node not registered.
func set_target_owner(node: Node2D, owner: int) -> bool:
	if node == null or not Manager.is_caster(owner):
		return false
	var at: int = pm._target_row(node)
	if at < 0:
		return false
	_target_owner[at] = owner
	_target_team[at] = _team_of_target(owner, _target_layer[at])
	return true


func remove_target(node: Node2D) -> void:
	if node == null:
		return
	var at: int = pm._target_row(node)
	if at < 0:
		return
	if pm._stepping:
		_target_layer[at] = 0
	else:
		_remove_target_at(at)
		pm._grid_stale = true


## True when the circle (`point`, `radius`) overlaps the hit shape of the registered target
## `node` where it stands now (its node's place and offset, as each step reads it). False for a
## node that is not registered, freed or out of the tree.
func touches_target(node: Node, point: Vector2, radius: float) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var at: int = pm._target_row(node)
	if at < 0:
		return false
	var body: Node2D = _targets[at] as Node2D
	if body == null or not TreeLater.in_play(body):
		return false
	return HitShape.gap(point - (_place(at, body) + _target_offset[at]), _target_half[at]) <= _target_radius[at] + radius


## The shot in `slot` does not hit `node` (the body it started on: its caster's own, or the body whose
## hit fired it, as a payload; the spell runtime gives every launch one) until it has
## been clear of it: the first hit test whose step starts with the shot off that body's hit shape
## ends the exclusion (`_still_spares`), and from then on it hits that body as any other (owner,
## 2026-11-06: no timer, so a slow shot born on its source can no longer hit it as it crawls out).
## A body its own caster owns is the one it was cast from, at the staff tip off that body: it still
## spares the body while coming at it (`_skip_near`), so a shot aimed back across its caster (a
## nova's, a mirror's) passes them (owner, 2026-11-07), however fast it is and however they move
## (owner, 2026-11-16).
func exclude(slot: int, node: Node) -> void:
	if slot >= 0 and slot < pm._cap and _alive[slot] != 0 and node != null:
		# Kept by its key (N5); a node that is no target (none registered) is never hit anyway.
		var at: int = pm._target_row(node)
		_skip_id[slot] = _target_key[at] if at >= 0 else 0
		_skip_on[slot] = 1.0
		_skip_near[slot] = 0.0
		if at < 0 or _actor[slot] < 0 or _target_owner[at] != _actor[slot]:
			return
		var body: Node2D = _targets[at] as Node2D
		if body == null or not TreeLater.in_play(body):
			return
		var off: float = HitShape.gap(_pos[slot] - (_place(at, body) + _target_offset[at]), _target_half[at]) - _radius[slot] - _target_radius[at]
		_skip_near[slot] = (off if off > 0.0 and is_finite(off) else 0.0) + Manager.SPARE_DRIFT


## Where target row `at`'s body `body` stands: its row of the body table when it is an actor's
## (`Actors.place_of_key`, perf plan C6d), else its node's.
func _place(at: int, body: Node2D) -> Vector2:
	var table: Manager.ActorsScript = pm.actor_table()
	return table.place_of_key(_target_key[at], body) if table != null else Manager.ActorsScript.node_place(body)


## The registered target whose key is `key` (`key_of`), or null: none, or no longer registered.
func target_of_key(key: int) -> Node2D:
	if key == 0:
		return null
	var at: int = _target_key.find(key)
	if at < 0 or not is_instance_valid(_targets[at]):
		return null
	return _targets[at] as Node2D


func _remove_target_at(at: int) -> void:
	var last: int = _targets.size() - 1
	_targets[at] = _targets[last]
	_target_id[at] = _target_id[last]
	_target_key[at] = _target_key[last]
	_target_radius[at] = _target_radius[last]
	_target_half[at] = _target_half[last]
	_target_layer[at] = _target_layer[last]
	_target_owner[at] = _target_owner[last]
	_target_team[at] = _target_team[last]
	_target_pos[at] = _target_pos[last]
	_target_offset[at] = _target_offset[last]
	_targets.resize(last)
	_target_id.resize(last)
	_target_key.resize(last)
	_target_radius.resize(last)
	_target_half.resize(last)
	_target_layer.resize(last)
	_target_owner.resize(last)
	_target_team.resize(last)
	_target_pos.resize(last)
	_target_offset.resize(last)
	_target_next.resize(last)


## Whether a body standing at `feet`, its hit shape centred at `centre`, is drawn over a wall: its
## feet in the open and its shape's centre in a wall's cell. A body's shape is drawn above its feet
## (`Hurtbox.offset`), so one standing in front of a wall (a crypt's ossuary, a sarcophagus, the
## room's north wall) has its shape up over the wall's face, where every hit (a shot, a ray, a
## swing) is cut short at the wall's foot and never got to: only the shape's lowest rim could be hit
## (the owner, 2026-12-08: "I can't hit enemies that are right in front of the decorations"). Such a
## body is reached past the foot (`past_wall`, `sight_point`). The one place this is decided.
func drawn_over_wall(feet: Vector2, centre: Vector2) -> bool:
	return pm._room_grid.cell_at(centre) != 0 and pm._room_grid.cell_at(feet) == 0


## How far past `cut`, where a hit going `way` (unit length) was cut short at a wall's foot, it
## touches the shape of target row `t`, a body drawn over a wall (`_over_rows`), `reach` its own
## half width (a shot's radius, a beam's width): along the hit's line on into the wall, no farther
## than the body is drawn above its feet (its offset and its shape's reach), and only a body whose
## feet stand on the hit's side of the wall (no wall between the hit, half a pixel back, and its
## feet: one behind the wall is never reached). -1 when it does not.
func past_wall(t: int, cut: Vector2, way: Vector2, reach: float) -> float:
	var centre: Vector2 = _target_pos[t]
	var offset: Vector2 = _target_offset[t]
	var box: Vector2 = _target_half[t]
	var touch: float = reach + _target_radius[t]
	var span: Vector2 = way * (offset.length() + HitShape.axis_reach(box, _target_radius[t]))
	var along: float = HitShape.along(cut, span, span.length_squared(), centre, box)
	if HitShape.gap_sq(cut + span * along - centre, box) > touch * touch:
		return -1.0
	if pm._room_grid.wall_hit(cut - way * PAST_WALL_BACK, centre - offset) >= 0.0:
		return -1.0
	return along * span.length()


## The point of target row `t` a wall must not stand between a hit and, for the hit to reach it (a
## swing's sweep): its shape's centre, or the feet of a body drawn over a wall (`drawn_over_wall`).
func sight_point(t: int) -> Vector2:
	var centre: Vector2 = _target_pos[t]
	var feet: Vector2 = centre - _target_offset[t]
	return feet if drawn_over_wall(feet, centre) else centre


## Drop freed targets, read the positions of the rest and fill the grid.
func _refresh_targets() -> void:
	_cell_head.fill(-1)
	_world_rows.resize(0)
	_over_rows.resize(0)
	pm._grid_stale = false
	# A new filling: every cell's count and box are taken again when first needed (`_cell_info`).
	pm._grid_fill += 1
	# The table once for every target (this runs every step for every body).
	var table: Manager.ActorsScript = pm.actor_table()
	var grid_x: float = pm._grid_x
	var grid_y: float = pm._grid_y
	var last_x: int = pm._grid_w - 1
	var last_y: int = pm._grid_h - 1
	var width: int = pm._grid_w
	# Every actor's team at once (the table's own array, read only): a call per target cost more
	# than the rest of its filling.
	var teams: PackedInt32Array = table.aim_teams() if table != null else PackedInt32Array()
	var team_rows: int = teams.size()
	# Where each body stands: its row of the body table (perf plan C6d), the table's arrays read once
	# (`Actors.place_of_key` written out: a call per target cost as much as the read).
	var rows: PackedVector2Array = table.places if table != null else PackedVector2Array()
	var flags: PackedByteArray = table.body_flags if table != null else PackedByteArray()
	var row_nodes: PackedInt64Array = table.nodes() if table != null else PackedInt64Array()
	var has_rows: bool = table != null
	var walled: bool = pm._room_grid.has_walls()
	# The pass in C++ when the module is loaded (`ShotKernel.refresh_targets`, line by line this one):
	# it hands back each target it cannot take (freed, unregistered, not a row of the body table), which
	# is taken below as ever, and goes on after it. Only while no node came or went in these steps, so
	# a body in play is one in the tree.
	var native: bool = pm._kernel != null and pm._kernel_refresh and has_rows and TreeLater.settled()
	# One pass: a freed or removed target is dropped where it is found (the last one takes its
	# index and is read next), so the indices and the chains come out as a drop pass and then a
	# fill pass would leave them. Written out: every target, every step (2026-10-31).
	var i: int = 0
	while i < _targets.size():
		if native:
			var at: int = _native_refresh(i, teams, rows, flags, row_nodes)
			if at < 0:
				native = false
			else:
				i = at
				if i >= _targets.size():
					break
		var held: Variant = _targets[i]
		if _target_layer[i] == 0 or not is_instance_valid(held):
			_remove_target_at(i)
			continue
		var node: Node2D = held
		# A possession may have moved the owner to another team since the last step
		# (`_team_of_target`, written out: `teams` is `aim_team_of` for every id).
		var owner: int = _target_owner[i]
		var team: int = teams[owner] if owner >= 0 and owner < team_rows else Manager.ActorsScript.NONE
		if team == Manager.ActorsScript.NONE:
			team = Manager.ActorsScript.TEAM_WIZARDS if (_target_layer[i] & Manager.PLAYER_LAYERS) != 0 else Manager.ActorsScript.TEAM_ENEMIES
		_target_team[i] = team
		if team == Manager.ActorsScript.TEAM_WORLD:
			_world_rows.append(i)
		if not TreeLater.in_play(node):
			_target_pos[i] = Vector2.INF
			_target_next[i] = -1
			i += 1
			continue
		var key: int = _target_key[i]
		var row: int = key % Manager.ActorsScript.ACTORS if has_rows and key > 0 else -1
		var centre: Vector2 = (rows[row] if row >= 0 and row_nodes[row] == node.get_instance_id() and flags[row] & Manager.ActorsScript.FLAG_BODY != 0 else Manager.ActorsScript.node_place(node as Node2D)) + _target_offset[i]
		_target_pos[i] = centre
		# Its feet as `past_wall` and `sight_point` take them, from the centre.
		if walled and drawn_over_wall(centre - _target_offset[i], centre):
			_over_rows.append(i)
		var cell: int = clampi(floori((centre.y - grid_y) / Manager.GRID_CELL), 0, last_y) * width + clampi(floori((centre.x - grid_x) / Manager.GRID_CELL), 0, last_x)
		_target_next[i] = _cell_head[cell]
		_cell_head[cell] = i
		i += 1


## `_refresh_targets`' pass from target `from` on in C++ (`ShotKernel.refresh_targets`): the world's and
## the over-wall rows it finds appended (room made for every target left, then cut to what it wrote).
## The first target it hands back (`_targets.size()` when none), or -1 when it refused (nothing done).
func _native_refresh(from: int, teams: PackedInt32Array, rows: PackedVector2Array, flags: PackedByteArray, row_nodes: PackedInt64Array) -> int:
	var counts: PackedInt32Array = pm._refresh_counts
	var world: int = _world_rows.size()
	var over: int = _over_rows.size()
	counts[0] = world
	counts[1] = over
	var left: int = _targets.size() - from
	_world_rows.resize(world + left)
	_over_rows.resize(over + left)
	var at: int = pm._kernel.call(&"refresh_targets", pm, from, teams, rows, flags, row_nodes, counts)
	_world_rows.resize(counts[0] if at >= 0 else world)
	_over_rows.resize(counts[1] if at >= 0 else over)
	return at


## The nearest target on `layers` whose hit shape overlaps the circle (`point`,
## `radius`), by distance to its centre, or null. `exclude` is skipped (the target
## just hit, for a chain) and so is `exclude_also`. With a `team` (not NONE), targets of that
## team are skipped too, and the world's always: aim at foes only (`Actors.is_foe`: a chain's jump,
## an arc's zap).
## The hit shape's centre of the target returned is left in `nearest_point`. Allocation-free.
func nearest_target(point: Vector2, radius: float, layers: int, exclude: Node2D = null, exclude_also: Node2D = null, team: int = Manager.ActorsScript.NONE) -> Node2D:
	pm.nearest_point = Vector2.INF
	if not point.is_finite() or not is_finite(radius):
		return null
	_query_ready()
	var best: int = nearest_row(point, radius, layers, pm._target_row(exclude), pm._target_row(exclude_also), team)
	if best < 0:
		return null
	pm.nearest_point = _target_pos[best]
	return _targets[best]


## `nearest_target`'s search by rows, over a grid that is ready (`_query_ready`): the row of the nearest
## target, or -1; the rows `skip` and `skip_also` (-1: none) are skipped.
func nearest_row(point: Vector2, radius: float, layers: int, skip: int, skip_also: int, team: int) -> int:
	var _kernel: Object = pm._kernel
	var best: int = -1
	# The search in C++ when the module is loaded (sim-native SN3: an AI's look for its nearest foe
	# goes over the whole crowd), else here; -2 only when the kernel refused the grid.
	var native_search: bool = _kernel != null and pm._kernel_nearest
	if native_search:
		best = _kernel.call(&"nearest_target", pm, point, radius, layers, skip, skip_also, team)
	if best == -2 or not native_search:
		best = _gd_nearest_row(point, radius, layers, skip, skip_also, team)
	return best


## True when a target on `layers` that is a foe of `team` (not of `team`, Actors.NONE for none, and
## never the world's) has a hit shape overlapping the circle (`point`, `radius`): a staff-language
## condition's `close` (docs/milestones/staff-language.md, L2). A pure read: it writes nothing, not
## `nearest_point` and not the grid (it does not refresh a stale one, so between ticks it answers from
## the grid as the simulation last left it), so the HUD may ask it every frame without changing the
## state a tick hashes. `refresh`: asked in the tick, where a stale grid is refilled first, as
## `nearest_target` does. Allocation-free.
func has_foe_near(point: Vector2, radius: float, layers: int, team: int, refresh: bool = false) -> bool:
	if refresh:
		# In the tick (a sigil's close, staff-language L4): a stale grid is brought up to date first,
		# as every query of the simulation's is (`_query_ready`).
		_query_ready()
	if not point.is_finite() or not is_finite(radius) or _cell_head.size() < pm._grid_w * pm._grid_h:
		return false
	var cells: Vector4i = _query_cells(point, radius)
	for y in range(cells.y, cells.w + 1):
		for x in range(cells.x, cells.z + 1):
			var t: int = _cell_head[y * pm._grid_w + x]
			while t >= 0:
				if _query_match(t, point, radius, layers, -1) and _target_team[t] != Manager.ActorsScript.TEAM_WORLD and (team == Manager.ActorsScript.NONE or _target_team[t] != team):
					return true
				t = _target_next[t]
	return false


## `nearest_target`'s search in GDScript: the reference `ShotKernel.nearest_target` mirrors, and the
## fallback. The row of the nearest target (by distance to its centre) or -1.
func _gd_nearest_row(point: Vector2, radius: float, layers: int, skip: int, skip_also: int, team: int) -> int:
	var best: int = -1
	var best_sq: float = INF
	var cells: Vector4i = _query_cells(point, radius)
	for y in range(cells.y, cells.w + 1):
		for x in range(cells.x, cells.z + 1):
			var t: int = _cell_head[y * pm._grid_w + x]
			while t >= 0:
				if _query_match(t, point, radius, layers, skip) and t != skip_also and _target_team[t] != Manager.ActorsScript.TEAM_WORLD and (team == Manager.ActorsScript.NONE or _target_team[t] != team):
					var d: float = _target_pos[t].distance_squared_to(point)
					if d < best_sq:
						best_sq = d
						best = t
				t = _target_next[t]
	return best


## Fill `out` with the targets on `layers` that are foes of `team` (`Actors.is_foe`: not of `team`,
## Actors.NONE for none, and never the world's) whose hit shape
## overlaps the circle (`point`, `radius`), `centres` with where each one's hit shape is centred and
## `radii` with how far it reaches from there at most (`HitShape.outer_radius`: a circle's radius), in the same order; return how many (a zap's bodies in reach). Order is the grid's: the same every
## run. With a finite `to`, the circles round every point of the line from `point` to `to` (a
## beam's zap, a piece of its path at a time); with `keep`, `out` is added to, not cleared, and a
## target already in it is not added again. Pass the same arrays each time: nothing is allocated once they have grown.
func targets_near(point: Vector2, radius: float, layers: int, team: int, out: Array[Node2D], centres: PackedVector2Array, radii: PackedFloat32Array, to: Vector2 = Vector2.INF, keep: bool = false) -> int:
	if not keep:
		out.clear()
	if not point.is_finite() or not is_finite(radius):
		return out.size()
	var end: Vector2 = to if to.is_finite() else point
	_query_ready()
	# Round a point, in C++ when the module is loaded (a zap's look, every other step for every zap
	# shot: in a crowd its cells hold the whole crowd); -1 when `centres` must grow (here, as ever), -2
	# when the kernel refused the grid. `_gd_targets_near` stays the reference (test_targets_near.gd).
	if end == point and not keep and pm._kernel != null and pm._kernel_near:
		var found: int = pm._kernel.call(&"targets_near", pm, point, radius, layers, team, out, centres, radii)
		if found >= 0:
			return found
	return _gd_targets_near(point, end, radius, layers, team, out, centres, radii, keep)


## `targets_near` round a point for what lands on whoever is there and seeks nobody (a bell's ring, its rim): the
## actors aim passes over (`Actors.set_passed_over`) are in it too, last; the world's own things are not, as ever.
func bodies_near(point: Vector2, radius: float, layers: int, team: int, out: Array[Node2D], centres: PackedVector2Array, radii: PackedFloat32Array) -> int:
	var found: int = targets_near(point, radius, layers, team, out, centres, radii)
	if not point.is_finite() or not is_finite(radius):
		return found
	# Aimed at as the world's, they are among its rows: few, whatever the number of bodies.
	for t: int in _world_rows:
		var own_team: int = pm._team_of(_target_owner[t]) if t < _targets.size() else Manager.ActorsScript.NONE
		if own_team == Manager.ActorsScript.NONE or not Manager.ActorsScript.is_foe(team, own_team) or not _target_pos[t].is_finite() or not _query_match(t, point, radius, layers, -1):
			continue
		if centres.size() <= found:
			centres.resize(maxi(found * 2, 8))
			radii.resize(centres.size())
		centres[found] = _target_pos[t]
		radii[found] = HitShape.outer_radius(_target_half[t], _target_radius[t])
		out.append(_targets[t])
		found += 1
	return found


## `targets_near`'s search in GDScript (`point` to `end`, `out` cleared unless `keep`): the native
## kernel's reference (`ShotKernel.targets_near`, round a point) and the search along a line.
func _gd_targets_near(point: Vector2, end: Vector2, radius: float, layers: int, team: int, out: Array[Node2D], centres: PackedVector2Array, radii: PackedFloat32Array, keep: bool) -> int:
	var cells: Vector4i = _query_cells((point + end) * 0.5, radius + point.distance_to(end) * 0.5)
	for y in range(cells.y, cells.w + 1):
		for x in range(cells.x, cells.z + 1):
			var t: int = _cell_head[y * pm._grid_w + x]
			while t >= 0:
				var at: Vector2 = point if end == point else _nearest_on_line(t, point, end)
				if _query_match(t, at, radius, layers, -1) and _target_team[t] != Manager.ActorsScript.TEAM_WORLD and (team == Manager.ActorsScript.NONE or _target_team[t] != team) and not (keep and out.has(_targets[t])):
					if centres.size() <= out.size():
						centres.resize(maxi(out.size() * 2, 8))
						radii.resize(centres.size())
					centres[out.size()] = _target_pos[t]
					radii[out.size()] = HitShape.outer_radius(_target_half[t], _target_radius[t])
					out.append(_targets[t])
				t = _target_next[t]
	return out.size()


## Fill `out` (cleared first) with the targets on `layers` whose hit shape overlaps
## the circle (`point`, `radius`), and return how many; with a finite `to`, the circles round
## every point of the line from `point` to `to` (a beam's magnet). Pass the same array each time
## so nothing is allocated. Order is not defined.
func targets_in(point: Vector2, radius: float, layers: int, out: Array[Node2D], to: Vector2 = Vector2.INF) -> int:
	out.clear()
	if not point.is_finite() or not is_finite(radius):
		return 0
	var end: Vector2 = to if to.is_finite() else point
	_query_ready()
	var cells: Vector4i = _query_cells((point + end) * 0.5, radius + point.distance_to(end) * 0.5)
	for y in range(cells.y, cells.w + 1):
		for x in range(cells.x, cells.z + 1):
			var t: int = _cell_head[y * pm._grid_w + x]
			while t >= 0:
				if _query_match(t, _nearest_on_line(t, point, end), radius, layers, -1):
					out.append(_targets[t])
				t = _target_next[t]
	return out.size()


## Whether the hit shape of one of the world's targets (a prop's) lies within `width` of the line from
## `from` to `to`. The world's rows one by one (`_world_rows`) where they are no more than the grid cells
## the line's box can reach, else the targets in those cells: a biome lays hundreds of props round a
## wizard, and a line of fire passes a few (the neighbour rooms' cost, 2026-12-25). Allocation-free.
func world_near_line(from: Vector2, to: Vector2, width: float) -> bool:
	_query_ready()
	var cells: Vector4i = _box_cells(from.min(to), from.max(to), width)
	if not is_finite(width) or _world_rows.size() <= (cells.z - cells.x + 1) * (cells.w - cells.y + 1):
		return _gd_world_near_line(from, to, width)
	for y in range(cells.y, cells.w + 1):
		for x in range(cells.x, cells.z + 1):
			var t: int = _cell_head[y * pm._grid_w + x]
			while t >= 0:
				if _target_team[t] == Manager.ActorsScript.TEAM_WORLD and _target_pos[t].is_finite() and _query_match(t, _nearest_on_line(t, from, to), width, ~0, -1):
					return true
				t = _target_next[t]
	return false


## `world_near_line` by every one of the world's rows, over a grid that is ready: the reference of its
## walk by cells, and the cheaper way where the props are few.
func _gd_world_near_line(from: Vector2, to: Vector2, width: float) -> bool:
	for t in _world_rows:
		if t < _targets.size() and _target_pos[t].is_finite() and _query_match(t, _nearest_on_line(t, from, to), width, ~0, -1):
			return true
	return false


## Fill the grid when targets were added since it was last filled. Never inside a
## step, where the grid is in use and already current.
func _query_ready() -> void:
	if pm._grid_stale and not pm._stepping:
		_refresh_targets()


## The grid cells (x0, y0, x1, y1) a query circle can reach.
func _query_cells(point: Vector2, radius: float) -> Vector4i:
	return _box_cells(point, point, radius)


## The grid cells (x0, y0, x1, y1) that hold every target within `radius` of the box `least` to `most`.
func _box_cells(least: Vector2, most: Vector2, radius: float) -> Vector4i:
	var pad: Vector2 = Vector2.ONE * (maxf(radius, 0.0) + pm._max_target_reach)
	var low: Vector2 = least - pad
	var high: Vector2 = most + pad
	return Vector4i(
		clampi(floori((low.x - pm._bounds.position.x) / Manager.GRID_CELL), 0, pm._grid_w - 1),
		clampi(floori((low.y - pm._bounds.position.y) / Manager.GRID_CELL), 0, pm._grid_h - 1),
		clampi(floori((high.x - pm._bounds.position.x) / Manager.GRID_CELL), 0, pm._grid_w - 1),
		clampi(floori((high.y - pm._bounds.position.y) / Manager.GRID_CELL), 0, pm._grid_h - 1))


## The point of the line from `point` to `end` nearest target `t`'s hit shape (`HitShape.along`; a
## circle's: nearest its centre).
func _nearest_on_line(t: int, point: Vector2, end: Vector2) -> Vector2:
	var box: Vector2 = _target_half[t]
	if box == Vector2.ZERO:
		return Geometry2D.get_closest_point_to_segment(_target_pos[t], point, end)
	var path: Vector2 = end - point
	return point + path * HitShape.along(point, path, path.length_squared(), _target_pos[t], box)


func _query_match(t: int, point: Vector2, radius: float, layers: int, skip: int) -> bool:
	# A target freed since the grid was filled is skipped, never returned; `skip` is a row (-1: none).
	if (_target_layer[t] & layers) == 0 or t == skip or Manager.spares(layers, _target_key[t], _target_owner[t]) or not is_instance_valid(_targets[t]):
		return false
	var reach: float = maxf(radius, 0.0) + _target_radius[t]
	return HitShape.gap_sq(point - _target_pos[t], _target_half[t]) <= reach * reach

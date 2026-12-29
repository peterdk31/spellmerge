class_name ProjectileRays
extends Object
## The projectile manager's rays, sweeps and strikes (core/projectiles/projectile_manager.gd): a beam's
## path through walls, gates and bodies (`ray`, `_ray_path`), its points and curve, a swing's sweep and a
## strike's hits. Methods working on the manager (`pm`), whose members hold all of it.

const Manager := preload("res://core/projectiles/projectile_manager.gd")

## Not state (core/sim/README.md): the manager, the other jobs this one calls and the manager's
## arrays it works on, each the manager's own array (shared, never a copy), linked by `link`.
const DERIVED: Array[StringName] = [&"pm", &"_job_places", &"_job_targets", &"_job_guards", &"_job_walls", &"_targets", &"_target_radius", &"_target_half", &"_target_layer", &"_target_key", &"_target_owner", &"_target_pos", &"_over_rows", &"_cell_head", &"_target_next", &"_room_grid", &"_ray_nodes", &"_ray_along", &"_ray_points", &"_ray_heads", &"_ray_walks", &"_ray_turns", &"_path", &"ray_path", &"_walk_skips", &"sweep_nodes", &"sweep_points", &"sweep_heads", &"sweep_rows"]

var pm: Manager = null
var _job_places: ProjectilePlaces = null
var _job_targets: ProjectileTargets = null
var _job_guards: ProjectileGuards = null
var _job_walls: ProjectileWalls = null
var _targets: Array
var _target_radius: PackedFloat32Array
var _target_half: PackedVector2Array
var _target_layer: PackedInt32Array
var _target_key: PackedInt64Array
var _target_owner: PackedInt32Array
var _target_pos: PackedVector2Array
var _over_rows: PackedInt32Array
var _cell_head: PackedInt32Array
var _target_next: PackedInt32Array
var _room_grid: RoomGrid
var _ray_nodes: Array[Array]
var _ray_along: Array[Array]
var _ray_points: Array[Array]
var _ray_heads: Array[Array]
var _ray_walks: Array[Array]
var _ray_turns: Array[Array]
var _path: PackedVector2Array
var ray_path: PackedVector2Array
var _walk_skips: PackedInt32Array
var sweep_nodes: Array
var sweep_points: PackedVector2Array
var sweep_heads: PackedVector2Array
var sweep_rows: PackedInt32Array


## Takes the manager's arrays and jobs, by the names in DERIVED: again whenever the manager's arrays
## may have been replaced (`ProjectileManager._link_jobs`).
func link(manager: Manager) -> void:
	pm = manager
	for name: StringName in DERIVED:
		if name != &"pm":
			set(name, manager.get(name))


func ray(caster: int, origin: Vector2, direction: Vector2, length: float, pierce: int = 0, layers: int = Manager.LAYER_ENEMY, tag: int = 0, width: float = 0.0, exclude: Node = null, bounces: int = 0, ghost: bool = false) -> float:
	pm.ray_path_count = 0
	if not direction.is_finite() or direction.is_zero_approx() or not is_finite(length) or length <= 0.0 or not origin.is_finite():
		return _no_ray()
	_path[0] = origin
	_path[1] = origin + direction.normalized() * length
	return _ray_path(caster, 1, pierce, layers, tag, width, exclude, true, bounces, Callable(), ghost)


## A beam like `ray` along the path `points[offset]` to `points[offset + count - 1]`, cut to
## `length` pixels along it: a live beam, whose homing bends it from target to target, and which
## never reaches past its own length. With `hit` false it only finds how far the beam gets
## (walls, and the target that spends it) and sends nothing, for the look of a beam between its
## hits. With `bounces` it turns at walls as `ray` does, and goes on from there along `steer`'s
## path when it is given one (a homing beam homes again after every turn: `steer.call(turn, at,
## way, left)` gets the turn's index in the path, where it is, the way off the wall and the length
## left, and returns the points that follow `at`; empty for straight on), else straight. A
## `ghost` one passes through walls. Returns how far it got along the path; `ray_end` and
## `ray_end_heading` say where, and `ray_path` what it walked.
func ray_points(caster: int, points: PackedVector2Array, offset: int, count: int, length: float, pierce: int = 0, layers: int = Manager.LAYER_ENEMY, tag: int = 0, width: float = 0.0, exclude: Node = null, hit: bool = true, bounces: int = 0, steer: Callable = Callable(), ghost: bool = false) -> float:
	pm.ray_path_count = 0
	if count < 2 or offset < 0 or offset + count > points.size() or not is_finite(length) or length <= 0.0 or not points[offset].is_finite():
		return _no_ray()
	_fit_path(count)
	_path[0] = points[offset]
	var total: float = 0.0
	var used: int = 0
	for i in range(1, count):
		var point: Vector2 = points[offset + i]
		if not point.is_finite():
			break
		var piece: float = _path[i - 1].distance_to(point)
		used = i
		if total + piece >= length:
			_path[i] = _path[i - 1].move_toward(point, length - total)
			break
		total += piece
		_path[i] = point
	if used == 0:
		return _no_ray()
	return _ray_path(caster, used, pierce, layers, tag, width, exclude, hit, bounces, steer, ghost)


## Many beams' rays between their hits at once (the beam carrier's, `CarrierBeam.step`: a fan of
## split beams walks dozens a step, #972), each as `ray_points` walks it, with `hit` false, no bounce
## and no steer, after `ray_gates` and `ray_wells` are set (the carrier's call for a beam between its
## hits, which stops at a well's core, H5): ray `n` of
## `rays` is the `counts[n]` points of `points` from `offsets[n]`, `lengths[n]` pixels long, cast by
## `actors[n]` on `layers`, `widths[n]` either side, spent on its `pierces[n] + 1`th target, sparing
## `sources[n]` (null: none), through walls when `ghosts[n]` is 1. It sends nothing: how far each got
## goes to `got[n]`, where it ended and its heading there to `ends[n]` and `headings[n]` (`ray_end`,
## `ray_end_heading` after its `ray_points`), and the manager is left as those calls, one after
## another, leave it. The native kernel walks them (`ShotKernel.ray_walks`) when it is loaded, handing
## back each ray `ray_points` must walk here (one not cast, a scratch to grow, the targets' grid to fill
## first); else `ray_points` walks each. Only with no gate open, no front up and no ray caster set (`ray_cast_by`):
## the caller's to see (`walks_batch`).
func ray_walks(rays: int, actors: PackedInt32Array, points: PackedVector2Array, offsets: PackedInt32Array, counts: PackedInt32Array, lengths: PackedFloat64Array, pierces: PackedInt32Array, widths: PackedFloat64Array, ghosts: PackedByteArray, sources: Array[Node], layers: int, got: PackedFloat64Array, ends: PackedVector2Array, headings: PackedVector2Array) -> void:
	var kernel: Object = pm._kernel if pm._kernel_rays and walks_batch() else null
	# The kernel takes one mask for every ray: a batch with a ray whose caster passes through a body
	# (run loop RL7c) or spares an actor (`set_pass_actor`, `set_pass_owned`: souls and their
	# summoner) walks each ray here, masked by its own caster (`_ray_path`), as the kernel would; so does
	# a batch with a ray of a caster whose spells cross the void (Void Step: `RoomGrid.shot_hit`).
	if kernel != null:
		for n in rays:
			if pm.passed_by(actors[n]) != 0 or pm.spared_by(actors[n]) >= 0 or pm.passes_owned(actors[n]) or pm.crosses_void(actors[n]):
				kernel = null
				break
	var at: int = 0
	# The rows below are read again only after a ray here may have filled a stale grid.
	var skips_read: bool = false
	while at < rays:
		if kernel != null:
			if not skips_read:
				if _walk_skips.size() < rays:
					_walk_skips.resize(rays)
				# The bodies they are cast from, as rows of the targets' grid (`_ray_path`'s `skip_at`): a
				# stale grid is filled by the ray that needs it, handed back, and these are read again after.
				for n in range(at, rays):
					_walk_skips[n] = pm._target_row(sources[n])
				skips_read = true
			var stale: bool = pm._grid_stale and not pm._stepping
			if stale:
				skips_read = false
			var stop: int = kernel.call(&"ray_walks", pm, at, rays, actors, points, offsets, counts, lengths, pierces, widths, ghosts, _walk_skips, layers | Manager.ACTOR_LAYERS, _targets.size(), stale, got, ends, headings)
			if stop < 0:
				# Bad sizes (logged): the rest here.
				kernel = null
			else:
				at = stop
			if at >= rays:
				break
		# One ray here: the kernel handed it back, or there is none.
		pm.ray_gates = true
		pm.ray_wells = true
		pm.ray_air = 0.0
		got[at] = ray_points(actors[at], points, offsets[at], counts[at], lengths[at], pierces[at], layers, 0, widths[at], sources[at], false, 0, Callable(), ghosts[at] != 0)
		ends[at] = pm.ray_end
		headings[at] = pm.ray_end_heading
		at += 1


## True when `ray_walks` may walk rays together: no gate is open (a ray would stop at one, P4), no front
## is up (the same, `ShotFronts`) and no ray caster is set (a wall's own ray lifts its stone, `ray_cast_by`). Open wells are walked together
## (the kernel stops at their cores too).
func walks_batch() -> bool:
	return pm._gate_live <= 0 and pm.fronts.live <= 0 and pm._ray_caster < 0


## `_path`'s first `used` pieces with the first `air` pixels taken off its start (`ray_air`): returns
## how many pieces are left, 0 when the whole path is shorter.
func _trim_path(used: int, air: float) -> int:
	var left: float = air
	var first: int = 0
	while first < used:
		var piece: float = _path[first].distance_to(_path[first + 1])
		if piece > left:
			_path[first] = _path[first].move_toward(_path[first + 1], left)
			break
		left -= piece
		first += 1
	if first >= used:
		return 0
	for i in range(first, used + 1):
		_path[i - first] = _path[i]
	return used - first


## A beam like `ray`, bent: it follows the quadratic curve from `origin` to `end` pulled
## toward `bend` (a homing beam: `bend` along the aim, `end` on the target), walked as
## RAY_SEGMENTS straight pieces. With `hit` false it only finds how far the beam gets (walls, and
## the target that spends it) and sends nothing, for the look of a beam between its hits. With
## `bounces` it turns at walls as `ray` does. Returns how far it got along the curve; `ray_end`
## and `ray_end_heading` say where, and `ray_path` what it walked.
func ray_curve(caster: int, origin: Vector2, bend: Vector2, end: Vector2, pierce: int = 0, layers: int = Manager.LAYER_ENEMY, tag: int = 0, width: float = 0.0, exclude: Node = null, hit: bool = true, bounces: int = 0) -> float:
	pm.ray_path_count = 0
	if not origin.is_finite() or not bend.is_finite() or not end.is_finite() or origin.is_equal_approx(end):
		return _no_ray()
	_path[0] = origin
	for i in range(1, Manager.RAY_SEGMENTS + 1):
		var t: float = float(i) / Manager.RAY_SEGMENTS
		var u: float = 1.0 - t
		_path[i] = origin * (u * u) + bend * (2.0 * u * t) + end * (t * t)
	return _ray_path(caster, Manager.RAY_SEGMENTS, pierce, layers, tag, width, exclude, hit, bounces)


## A ray that is not cast: its `ray_cast_by` is used up all the same.
func _no_ray() -> float:
	pm._ray_caster = -1
	pm.ray_gates = false
	pm.ray_wells = false
	pm.ray_air = 0.0
	pm.ray_recent = null
	pm.ray_quiet = false
	_set_ray_gate(-1, Vector2.INF, Vector2.ZERO, 0.0)
	pm.ray_well = -1
	return 0.0


## `_path` holds at least `count` points.
func _fit_path(count: int) -> void:
	if _path.size() < count:
		_path.resize(maxi(count, _path.size() * 2))


## The scratch of nesting level `level`, made the first time a ray goes that deep.
func _ray_level(level: int) -> void:
	while _ray_nodes.size() <= level:
		_ray_nodes.append([])
		_ray_along.append([])
		_ray_points.append([])
		_ray_heads.append([])
		_ray_walks.append([])
		_ray_turns.append([])


## The bodies a swing's sweep touches (melee I2): every target on `layers` (and ACTOR_LAYERS, as
## in `ray`) whose hit shape reaches into the wedge round `origin` from `from_angle` to
## `to_angle` radians off `direction` (`side` 1 counts clockwise on screen, -1 the other way;
## `to_angle` not below `from_angle`), out to `reach` pixels, with no wall between it and
## `origin` (its feet, for a body drawn over a wall: `ProjectileTargets.sight_point`). Only
## `exclude` is skipped (the body it is cast from: its caster's own body is hit
## like any other). It sends nothing: it
## fills `sweep_nodes`, `sweep_points` (where the wedge meets the body, on its line from
## `origin`; for a whole circle `origin` itself, what strikes from there) and `sweep_heads` (the
## way the sweep moves there: round `origin`, or outward for a whole circle) and returns how many (every one: the results grow). Each step of a swing asks for
## the wedge it turned through since the last, so a fast sweep misses nothing between two steps.
## Without `walls` a wall between hides nothing (an explosion). With an `inner` above 0 it finds only
## the bodies whose shape reaches out to `inner` pixels from `origin` (by its centre's distance and
## its outer radius, `HitShape.outer_radius`): a ring's band (`CarrierPulse`), whatever is wholly
## inside it left out. Allocation-free.
##
## In C++ when the module is loaded (`ShotKernel.sweep`, native/src/sweep.cpp: the grid walk, the
## wedge and the wall test, behind every melee carrier's and ring's hits); `_gd_sweep` stays the
## reference and the fallback (tests/core/test_native_sweep.gd compares them byte for byte).
func sweep(caster: int, origin: Vector2, direction: Vector2, side: int, from_angle: float, to_angle: float, reach: float, layers: int = Manager.LAYER_ENEMY, exclude: Node = null, walls: bool = true, inner: float = 0.0) -> int:
	# A Void Step wearer's swing reaches across the void (`RoomGrid.shot_hit`).
	var crosses: bool = pm.crosses_void(caster)
	if not Manager.is_caster(caster) or not origin.is_finite() or not direction.is_finite() or direction.is_zero_approx():
		return 0
	if not is_finite(reach) or reach <= 0.0 or not is_finite(from_angle) or not is_finite(to_angle) or to_angle < from_angle or _targets.is_empty():
		return 0
	_job_targets._query_ready()
	if pm._kernel == null or not pm._kernel_sweep:
		return _gd_sweep(caster, origin, direction, side, from_angle, to_angle, reach, layers, exclude, walls, inner, crosses)
	# In C++ (`ShotKernel.sweep`): the kernel writes the rows it finds and their points and heads, in
	# `_gd_sweep`'s order; here each row is its body, and a body freed since the grid was filled is
	# dropped (as `_gd_sweep`'s `is_instance_valid` drops it), the rest kept in order. The arrays
	# first hold a row for every target, so the kernel never has to grow them.
	var room: int = _targets.size()
	if sweep_rows.size() < room:
		sweep_rows.resize(room)
	if sweep_points.size() < room:
		sweep_nodes.resize(room)
		sweep_points.resize(room)
		sweep_heads.resize(room)
	# The body skipped, as the kernel knows it: its row's id in the targets' table (`_gd_sweep`'s
	# `_target_row`), none (0) for one not in it.
	var skip_row: int = pm._target_row(exclude)
	var skip_id: int = pm._target_id[skip_row] if skip_row >= 0 else 0
	var found: int = pm._kernel.call(&"sweep", pm, origin, direction, side, from_angle, to_angle, reach, inner, pm.hits_of(caster, layers), skip_id, walls, crosses, sweep_rows, sweep_points, sweep_heads)
	var kept: int = 0
	for i in found:
		var row: int = sweep_rows[i]
		if not is_instance_valid(_targets[row]):
			continue
		sweep_nodes[kept] = _targets[row]
		sweep_points[kept] = sweep_points[i]
		sweep_heads[kept] = sweep_heads[i]
		kept += 1
	return kept


## `sweep`'s walk in GDScript, past its checks (`crosses`: its caster's swing reaches across the
## void): the native kernel's reference (`ShotKernel.sweep`, line by line this one) and its fallback.
func _gd_sweep(caster: int, origin: Vector2, direction: Vector2, side: int, from_angle: float, to_angle: float, reach: float, layers: int, exclude: Node, walls: bool, inner: float, crosses: bool) -> int:
	var pad: Vector2 = Vector2.ONE * (reach + pm._max_target_reach)
	var x0: int = clampi(floori((origin.x - pad.x - pm._bounds.position.x) / Manager.GRID_CELL), 0, pm._grid_w - 1)
	var x1: int = clampi(floori((origin.x + pad.x - pm._bounds.position.x) / Manager.GRID_CELL), 0, pm._grid_w - 1)
	var y0: int = clampi(floori((origin.y - pad.y - pm._bounds.position.y) / Manager.GRID_CELL), 0, pm._grid_h - 1)
	var y1: int = clampi(floori((origin.y + pad.y - pm._bounds.position.y) / Manager.GRID_CELL), 0, pm._grid_h - 1)
	# No target in any cell it reaches: nothing found, and nothing more worked out (a small sweep made
	# often, a wisp's touch, mostly meets none).
	var any: bool = false
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if _cell_head[y * pm._grid_w + x] >= 0:
				any = true
				break
		if any:
			break
	if not any:
		return 0
	# Less what its caster passes through (run loop RL7c).
	layers = pm.hits_of(caster, layers)
	var spare: int = (layers >> Manager.SPARE_SHIFT) - 1
	var base: float = DMath.angle(direction)
	var turn: float = 1.0 if side >= 0 else -1.0
	var whole: bool = to_angle - from_angle >= TAU
	var skip: int = pm._target_row(exclude)
	var found: int = 0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var t: int = _cell_head[y * pm._grid_w + x]
			while t >= 0:
				var to: Vector2 = _target_pos[t] - origin
				var radius: float = _target_radius[t]
				var box: Vector2 = _target_half[t]
				# A pixel and more out of reach along either axis: out of reach (its shape's gap is at
				# least that, whatever the rounding), with nothing more worked out.
				if absf(to.x) - box.x <= reach + radius + 1.0 and absf(to.y) - box.y <= reach + radius + 1.0 and (_target_layer[t] & layers) != 0 and t != skip and not (spare >= 0 and Manager.spares(layers, _target_key[t], _target_owner[t])) and is_instance_valid(_targets[t]):
					var distance: float = to.length()
					# How far `origin` is from the shape's box (a circle's centre).
					var off: float = HitShape.gap(to, box)
					# Within `inner` all of it: not in a ring's band.
					if off <= reach + radius and not (inner > 0.0 and distance + HitShape.outer_radius(box, radius) < inner):
						# How far either side of its centre line the body's shape reaches, counted the
						# sweep's way round: a circle's the same both ways (in doubles), a box's
						# `HitShape.sides`; all round from on it.
						var low: float = -PI
						var high: float = PI
						if off > radius:
							if box == Vector2.ZERO:
								high = DMath.asin(radius / distance)
								low = -high
							else:
								var sides: Vector2 = HitShape.sides(to, box, radius)
								low = sides.x if turn > 0.0 else -sides.y
								high = sides.y if turn > 0.0 else -sides.x
						var local: float = angle_difference(base, DMath.angle(to)) * turn
						if local + high >= from_angle and local + low <= to_angle and not (walls and _room_grid.shot_hit(origin, _job_targets.sight_point(t), crosses) >= 0.0):
							var way: Vector2 = to / distance if distance > 0.0 else direction.normalized()
							if found == sweep_nodes.size():
								sweep_nodes.resize(found * 2)
								sweep_points.resize(found * 2)
								sweep_heads.resize(found * 2)
							sweep_nodes[found] = _targets[t]
							sweep_points[found] = origin if whole else origin + way * maxf(distance - HitShape.reach_toward(box, radius, way), 0.0)
							sweep_heads[found] = way if whole else Vector2(-way.y, way.x) * turn
							found += 1
				t = _target_next[t]
	return found


## True when a target's hit shape may come within `reach` of `origin`: one linked in a cell of the
## targets' grid a `sweep` of that reach round `origin` walks, no farther along either axis than
## `reach` past its shape (whatever its layer, team or walls). With none, such a sweep finds none (a
## wisp's touch looks only when one is near: `CarrierWisps._move_all`, mirrored to the bit by
## `ShotKernel.wisps_move`). The grid as it is: made ready by the caller. Allocation-free.
func touches_near(origin: Vector2, reach: float) -> bool:
	if not origin.is_finite() or not is_finite(reach) or _targets.is_empty():
		return false
	var pad: Vector2 = Vector2.ONE * (reach + pm._max_target_reach)
	var x0: int = clampi(floori((origin.x - pad.x - pm._bounds.position.x) / Manager.GRID_CELL), 0, pm._grid_w - 1)
	var x1: int = clampi(floori((origin.x + pad.x - pm._bounds.position.x) / Manager.GRID_CELL), 0, pm._grid_w - 1)
	var y0: int = clampi(floori((origin.y - pad.y - pm._bounds.position.y) / Manager.GRID_CELL), 0, pm._grid_h - 1)
	var y1: int = clampi(floori((origin.y + pad.y - pm._bounds.position.y) / Manager.GRID_CELL), 0, pm._grid_h - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var t: int = _cell_head[y * pm._grid_w + x]
			while t >= 0:
				var to: Vector2 = _target_pos[t] - origin
				var radius: float = _target_radius[t]
				var box: Vector2 = _target_half[t]
				if absf(to.x) - box.x <= reach + radius and absf(to.y) - box.y <= reach + radius:
					return true
				t = _target_next[t]
	return false


## One hit of an instant carrier on `target` (a swing's, `sweep`): `projectile_impact` with `carrier_card`
## for its look, then `projectile_hit(caster, target, point, tag)`, as a beam's hit sends them.
## Returns false when it sent nothing (no events, or a gone target). It nests one ray level, as a
## ray's hits do, so a ray its handlers fire has scratch of its own.
func strike(caster: int, target: Node, point: Vector2, heading: Vector2, tag: int, carrier_card: StringName) -> bool:
	var events: Manager.EventsScript = pm.events
	if events == null or not is_instance_valid(target) or not Manager.is_caster(caster):
		return false
	# A body its caster's spells pass through is never struck (run loop RL7c).
	if pm.passes_target(caster, target):
		return false
	pm._ray_depth += 1
	var outer_slot: int = pm._event_slot
	pm._event_slot = -1
	var row: int = pm.hit_table.write(caster, target, point, heading, tag, -1, 1, carrier_card, 0, Color.WHITE, 0, 0)
	pm.impact_carrier_card = carrier_card
	pm.impact_core = Color.WHITE
	pm.impact_look = 0
	pm.impact_tag = 0
	pm._sent += 1
	var outer_told: int = pm.hit_table.told
	pm.hit_table.told = row
	events.projectile_impact.emit(caster, target, point, heading)
	pm.hit_table.told = outer_told
	pm.impact_carrier_card = &""
	# One hit, whatever merged hit's handler struck it (`impact_count`).
	var outer_count: int = pm.impact_count
	pm.impact_count = 1
	pm._send_hit_row(row)
	pm.impact_count = outer_count
	pm._ray_depth -= 1
	pm._event_slot = outer_slot
	return true


## The beam along the first `segments` pieces of `_path` (see `ray` and `ray_curve`). One that falls
## `from_above` lands behind any front (`ShotFronts`); every other ends at the first it meets.
func _ray_path(caster: int, segments: int, pierce: int, layers: int, tag: int, width: float, exclude: Node, hit: bool, bounces: int = 0, steer: Callable = Callable(), ghost: bool = false, from_above: bool = false, lead: float = 0.0) -> float:
	var events: Manager.EventsScript = pm.events
	var air: float = pm.ray_air
	if air > 0.0:
		# Its first `ray_air` pixels are in the air (a falling beam): walked touching nothing.
		pm.ray_air = 0.0
		var left: int = _trim_path(segments, air)
		if left == 0:
			_no_ray()
			return air
		return air + _ray_path(caster, left, pierce, layers, tag, width, exclude, hit, bounces, steer, ghost, true, air)
	pm.ray_end = Vector2.INF
	pm.ray_end_heading = Vector2.ZERO
	pm.ray_path_count = 0
	pm.ray_gate = -1
	pm.ray_gate_at = Vector2.INF
	pm.ray_gate_heading = Vector2.ZERO
	pm.ray_gate_left = 0.0
	pm.ray_well = -1
	# The flag is for this ray alone: a ray its hit handlers send (a zap, a jump) passes gates by.
	var gates: bool = pm.ray_gates and pm._gate_live > 0
	pm.ray_gates = false
	var g_gate: int = -1
	var g_at: Vector2 = Vector2.INF
	var g_heading: Vector2 = Vector2.ZERO
	var g_left: float = 0.0
	# The same for the wells' cores (a beam stops at one and feeds it, H5): the well it stopped at.
	var wells: bool = pm.ray_wells and pm._well_live > 0
	pm.ray_wells = false
	var w_well: int = -1
	# The front it stopped at (`ShotFronts`), and the one it passes: that of the body it is cast from.
	var fronts: ShotFronts = pm.fronts if pm.fronts.live > 0 and not from_above else null
	var front: int = -1
	var own_front: int = _front_actor(exclude) if fronts != null else -1
	# Who it spares, and whether it tells of walls (`ray_recent`, `ray_quiet`): for this ray alone too.
	var recent: RecentHits = pm.ray_recent
	pm.ray_recent = null
	var quiet: bool = pm.ray_quiet
	pm.ray_quiet = false
	# A wall's own ray leaves it: its row is lifted while the ray walks (`ray_cast_by`).
	var own: Manager.Solid = _job_walls._solid_of(pm._ray_caster, pm._ray_caster_seq)
	pm._ray_caster = -1
	if not Manager.is_caster(caster):
		return 0.0
	# A Void Step wearer's ray crosses the void (`RoomGrid.shot_hit`).
	var crosses: bool = pm.crosses_void(caster)
	var level: int = pm._ray_depth
	_ray_level(level)
	if own != null:
		_job_walls._mark_solid(own, -1)
	# Cut the path at the first wall, or turn there while it has bounces: the rest of the path
	# is dropped and it goes on, off the wall, for the length the rest had: along `steer`'s path
	# (a homing beam homes again), else straight.
	var left_turns: int = maxi(bounces, 0)
	var left: float = 0.0
	if left_turns > 0 or gates:
		for i in segments:
			left += _path[i].distance_to(_path[i + 1])
	var reach: float = 0.0
	var walled: bool = false
	var used: int = 0
	# The turns: their indices in the path, `turned` of them.
	var turns: Array = _ray_turns[level]
	var turned: int = 0
	var at_piece: int = 0
	while at_piece < segments:
		var a: Vector2 = _path[at_piece]
		var b: Vector2 = _path[at_piece + 1]
		var piece: float = a.distance_to(b)
		used = at_piece + 1
		# A gate before the wall (or with no wall): the ray stops where it goes in, and its beam
		# goes on from the other side (`ray_gate`).
		var gate_at: float = _job_places.gate_cut(a, b) if gates else -1.0
		# A well's core before the gate (or with no gate): the ray ends at the core's edge.
		var well_at: float = _job_places.well_cut(a, b) if wells else -1.0
		if fronts != null:
			# A front before the gate, the core and the wall (or with none of them): the ray ends there.
			var front_at: float = fronts.cut(a, b, width, _job_guards._team_now(caster), at_piece == 0, own_front)
			if front_at >= 0.0 and (gate_at < 0.0 or front_at <= gate_at) and (well_at < 0.0 or front_at <= well_at):
				var wall_past: float = _room_grid.shot_hit(a, b, crosses) if not ghost else -1.0
				if wall_past < 0.0 or front_at <= wall_past:
					front = fronts.found
					_path[at_piece + 1] = a.lerp(b, front_at)
					reach += piece * front_at
					break
		if well_at >= 0.0 and (gate_at < 0.0 or well_at < gate_at):
			gate_at = -1.0
		else:
			well_at = -1.0
		if well_at >= 0.0:
			var wall_first: float = _room_grid.shot_hit(a, b, crosses) if not ghost else -1.0
			if wall_first < 0.0 or well_at <= wall_first:
				w_well = pm.well_hit
				_path[at_piece + 1] = a.lerp(b, well_at)
				reach += piece * well_at
				break
		if gate_at >= 0.0:
			var wall_at: float = _room_grid.shot_hit(a, b, crosses) if not ghost else -1.0
			if wall_at < 0.0 or gate_at <= wall_at:
				var into: Vector2 = a.lerp(b, gate_at)
				g_gate = pm.gate_hit
				g_at = into
				g_heading = (b - a) / piece if piece > 0.0 else Vector2.ZERO
				g_left = maxf(left - piece * gate_at, 0.0)
				_path[at_piece + 1] = into
				reach += piece * gate_at
				break
		if _room_grid.has_walls() and not ghost:
			# A ray walks every cell it crosses, however long it is.
			var cut: float = _room_grid.shot_hit(a, b, crosses)
			if cut >= 0.0:
				var at: Vector2 = a.lerp(b, cut)
				var heading: Vector2 = (b - a) / piece if piece > 0.0 else Vector2.ZERO
				left -= piece * cut
				if left_turns > 0 and reach + piece * cut > 0.0 and left > 0.5 and not heading.is_zero_approx():
					# Step back out of the wall, as a bouncing shot does, and turn there.
					if turns.size() <= turned:
						turns.resize(maxi(8, turned * 2))
					turns[turned] = at_piece + 1
					turned += 1
					left_turns -= 1
					at -= heading * 0.5
					left += 0.5
					reach += a.distance_to(at)
					var way: Vector2 = _job_walls._bounced(at, heading, heading, RoomGrid.PAST_VOID if crosses else 255)
					_fit_path(at_piece + 2)
					_path[at_piece + 1] = at
					var added: int = 0
					if steer.is_valid():
						# Its own path from the turn on, cut to the length it has left.
						var more: PackedVector2Array = steer.call(at_piece + 1, at, way, left)
						var from: Vector2 = at
						var gone: float = 0.0
						for point in more:
							if not point.is_finite() or gone >= left:
								break
							var step: float = from.distance_to(point)
							_fit_path(at_piece + 3 + added)
							if gone + step >= left:
								point = from.move_toward(point, left - gone)
								step = left - gone
							_path[at_piece + 2 + added] = point
							added += 1
							gone += step
							from = point
					if added == 0:
						_fit_path(at_piece + 3)
						_path[at_piece + 2] = at + way * left
						added = 1
					segments = at_piece + 1 + added
					at_piece += 1
					continue
				walled = true
				_path[at_piece + 1] = at
				reach += piece * cut
				break
		left -= piece
		reach += piece
		at_piece += 1
	if own != null:
		_job_walls._mark_solid(own, 1)
	var nodes: Array = _ray_nodes[level]
	var alongs: Array = _ray_along[level]
	var points: Array = _ray_points[level]
	var heads: Array = _ray_heads[level]
	var wanted: int = maxi(pierce, 0) + 1
	var found: int = 0
	if not _targets.is_empty() and reach > 0.0:
		_job_targets._query_ready()
		# Less what its caster passes through (run loop RL7c).
		layers = pm.hits_of(caster, layers)
		var spare: int = (layers >> Manager.SPARE_SHIFT) - 1
		var wide: float = maxf(width, 0.0)
		var pad: Vector2 = Vector2.ONE * (wide + pm._max_target_reach)
		var start: float = 0.0
		# `exclude`, the body it is cast from (the caller found it starts on it), is spared until a
		# later piece of the path starts off it (as a shot's step does, `exclude`): a beam that
		# bounces or bends back into it hits it.
		var skip_at: int = pm._target_row(exclude)
		# The pieces left to search here: none once the kernel searched them.
		var search: int = used
		if pm._kernel != null and pm._kernel_search and wanted <= Manager.RAY_SEARCH_KEEP:
			# In C++ (`ShotKernel.ray_search`, line by line the loop below): the targets it keeps, then
			# the row it spares at the end, for the bodies over a wall below.
			var kept: int = pm._kernel.call(&"ray_search", pm, used, wanted, width, skip_at, layers, _targets.size(), pm._search_rows, pm._search_along, pm._search_points, pm._search_heads, pm._search_skip)
			if kept >= 0:
				found = _ray_kept(nodes, alongs, points, heads, kept)
				skip_at = pm._search_skip[0]
				search = 0
		for i in search:
			var a: Vector2 = _path[i]
			var b: Vector2 = _path[i + 1]
			if skip_at >= 0 and i > 0:
				var on: float = wide + _target_radius[skip_at]
				if HitShape.gap_sq(a - _target_pos[skip_at], _target_half[skip_at]) > on * on:
					skip_at = -1
			var piece: float = a.distance_to(b)
			if piece <= 0.0:
				continue
			var heading: Vector2 = (b - a) / piece
			var low: Vector2 = a.min(b) - pad
			var high: Vector2 = a.max(b) + pad
			var x0: int = clampi(floori((low.x - pm._bounds.position.x) / Manager.GRID_CELL), 0, pm._grid_w - 1)
			var x1: int = clampi(floori((high.x - pm._bounds.position.x) / Manager.GRID_CELL), 0, pm._grid_w - 1)
			var y0: int = clampi(floori((low.y - pm._bounds.position.y) / Manager.GRID_CELL), 0, pm._grid_h - 1)
			var y1: int = clampi(floori((high.y - pm._bounds.position.y) / Manager.GRID_CELL), 0, pm._grid_h - 1)
			for y in range(y0, y1 + 1):
				for x in range(x0, x1 + 1):
					var t: int = _cell_head[y * pm._grid_w + x]
					while t >= 0:
						if (_target_layer[t] & layers) != 0 and t != skip_at and not (spare >= 0 and Manager.spares(layers, _target_key[t], _target_owner[t])) and is_instance_valid(_targets[t]):
							var box: Vector2 = _target_half[t]
							var along: float = 0.0
							if box == Vector2.ZERO:
								along = clampf((_target_pos[t] - a).dot(heading), 0.0, piece)
							else:
								var span: Vector2 = b - a
								along = HitShape.along(a, span, span.length_squared(), _target_pos[t], box) * piece
							var closest: Vector2 = a + heading * along
							var touch: float = wide + _target_radius[t]
							if HitShape.gap_sq(closest - _target_pos[t], box) <= touch * touch:
								found = _ray_keep(nodes, alongs, points, heads, found, wanted, t, start + along, closest, heading)
						t = _target_next[t]
			start += piece
		if hit and walled and not _over_rows.is_empty():
			# Cut short at a wall's foot, it still reaches the bodies drawn over that wall
			# (`ProjectileTargets.past_wall`), each where it met the wall, after all on its path. Spent
			# on one, it meets no wall (no spark, no `wall_met`), as a shot its hits spent. Only when it
			# hits: its look between hits (and the native `ray_walks`) ends at the wall as before.
			var cut: Vector2 = _path_point(used, reach)
			var way: Vector2 = pm._path_heading
			for t: int in _over_rows:
				if t < _targets.size() and (_target_layer[t] & layers) != 0 and t != skip_at and not (spare >= 0 and Manager.spares(layers, _target_key[t], _target_owner[t])) and is_instance_valid(_targets[t]) and _job_targets.past_wall(t, cut, way, wide) >= 0.0:
					found = _ray_keep(nodes, alongs, points, heads, found, wanted, t, reach, cut, way)
	var got: float = reach
	if found > 0 and found == wanted:
		# The beam is spent on its last target.
		got = alongs[found - 1]
		walled = false
		if got < reach - 0.001:
			# Spent before the gate, the core or the front: it never got there.
			g_gate = -1
			w_well = -1
			front = -1
	var end: Vector2 = _path_point(used, got)
	var end_heading: Vector2 = pm._path_heading
	# What it walked, kept for `ray_path` (and its turns' events) past the hit handlers' rays.
	var walk: Array = _ray_walks[level]
	var walked: int = pm._path_piece + 2
	if walk.size() < walked:
		walk.resize(walked)
	for n in pm._path_piece + 1:
		walk[n] = _path[n]
	walk[pm._path_piece + 1] = end
	if not hit:
		for n in found:
			nodes[n] = null
		pm.ray_end = end
		pm.ray_end_heading = end_heading
		_keep_ray_path(walk, walked)
		_set_ray_gate(g_gate, g_at, g_heading, g_left)
		pm.ray_well = w_well
		return got
	if front >= 0 and not quiet:
		fronts.strike(front, end, pm.damage_of(tag))
	pm._ray_depth += 1
	var outer_slot: int = pm._event_slot
	pm._event_slot = -1
	for i in found:
		var node: Variant = nodes[i]
		if events != null and is_instance_valid(node) and (recent == null or recent.take(pm.key_of(node))):
			var row: int = pm.hit_table.write(caster, node, points[i], heads[i], tag, -1, 1, &"beam", 0, Color.WHITE, 0, 0)
			pm.impact_carrier_card = &"beam"
			pm.impact_core = Color.WHITE
			pm.impact_look = 0
			pm.impact_tag = 0
			pm._sent += 1
			var outer_told: int = pm.hit_table.told
			pm.hit_table.told = row
			events.projectile_impact.emit(caster, node, points[i], heads[i])
			pm.hit_table.told = outer_told
			pm.impact_carrier_card = &""
			pm.impact_core = Color.WHITE
			pm.impact_look = 0
			# One hit, whatever merged hit's handler fired the ray (`impact_count`).
			var outer_count: int = pm.impact_count
			pm.impact_count = 1
			var outer_along: float = pm.ray_along
			pm.ray_along = lead + alongs[i]
			pm._send_hit_row(row)
			pm.ray_along = outer_along
			pm.impact_count = outer_count
		nodes[i] = null
	if quiet:
		# Nothing of the walls it met.
		turned = 0
		walled = false
	if pm._any_solid:
		# The round solid shots it turned at or ended on are struck (the Bell).
		for k in turned:
			if turns[k] < walked - 1:
				_job_walls.strike_round(walk[turns[k]], walk[turns[k] - 1], width)
		if walled:
			_job_walls.strike_round(end, walk[walked - 2] if walked > 1 else end, width)
	# A spark at every wall it turned at before it ended, and at the wall it ended on; then
	# `wall_met` for each (a handler's payload may fire rays: this level's scratch is kept).
	for k in turned:
		var n: int = turns[k]
		if n >= walked - 1:
			break
		var turn: Vector2 = walk[n]
		if events != null:
			pm.impact_carrier_card = &"beam"
			pm.impact_core = Color.WHITE
			pm.impact_look = 0
			pm.impact_tag = 0
			pm._sent += 1
			var way: Vector2 = (walk[n - 1] as Vector2).direction_to(turn)
			# Its row, for the drawing: a spark on no body (`HitTable.ROW_WALL`).
			var spark: int = pm.hit_table.write(caster, null, turn, way, tag, -1, 0, &"beam", 0, Color.WHITE, 0, 0)
			var outer_spark: int = pm.hit_table.told
			pm.hit_table.told = spark
			events.projectile_impact.emit(caster, null, turn, way)
			pm.hit_table.told = outer_spark
			pm.impact_carrier_card = &""
			pm.impact_core = Color.WHITE
			pm.impact_look = 0
	if walled and events != null:
		pm.impact_carrier_card = &"beam"
		pm.impact_core = Color.WHITE
		pm.impact_look = 0
		pm.impact_tag = 0
		pm._sent += 1
		var last: int = pm.hit_table.write(caster, null, end, end_heading, tag, -1, 0, &"beam", 0, Color.WHITE, 0, 0)
		var outer_last: int = pm.hit_table.told
		pm.hit_table.told = last
		events.projectile_impact.emit(caster, null, end, end_heading)
		pm.hit_table.told = outer_last
		pm.impact_carrier_card = &""
		pm.impact_core = Color.WHITE
		pm.impact_look = 0
	for k in turned:
		var n: int = turns[k]
		if n >= walked - 1:
			break
		var turn: Vector2 = walk[n]
		pm._sent += 1
		pm._signals.wall_met.emit(caster, turn, turn.direction_to(walk[n + 1]), tag, -1)
	if walled:
		pm._sent += 1
		pm._signals.wall_met.emit(caster, end - end_heading * 0.5, end_heading, tag, -1)
	pm._ray_depth -= 1
	pm._event_slot = outer_slot
	pm.ray_end = end
	pm.ray_end_heading = end_heading
	_keep_ray_path(walk, walked)
	_set_ray_gate(g_gate, g_at, g_heading, g_left)
	pm.ray_well = w_well
	return got


## The actor of a front laid now whose body is `body` (-1: none).
func _front_actor(body: Node) -> int:
	if body == null:
		return -1
	for row in pm.fronts.live:
		var actor: int = pm.fronts.actor_at(row)
		if pm.actor_table().node_of(actor) == body:
			return actor
	return -1


## What the last ray says of the gate it stopped at (`ray_gate`).
func _set_ray_gate(gate: int, at: Vector2, heading: Vector2, left: float) -> void:
	pm.ray_gate = gate
	pm.ray_gate_at = at
	pm.ray_gate_heading = heading
	pm.ray_gate_left = left


## Copy the first `count` points of `walk` into `ray_path`.
func _keep_ray_path(walk: Array, count: int) -> void:
	if ray_path.size() < count:
		ray_path.resize(maxi(count, ray_path.size() * 2))
	for n in count:
		ray_path[n] = walk[n]
	pm.ray_path_count = count


## The point `distance` pixels along the first `segments` pieces of `_path`; its heading there
## is left in `_path_heading`, and the piece it is on in `_path_piece`.
func _path_point(segments: int, distance: float) -> Vector2:
	var left: float = maxf(distance, 0.0)
	pm._path_heading = Vector2.ZERO
	pm._path_piece = 0
	for i in segments:
		var a: Vector2 = _path[i]
		var b: Vector2 = _path[i + 1]
		var piece: float = a.distance_to(b)
		pm._path_piece = i
		if piece > 0.0:
			pm._path_heading = (b - a) / piece
		if left <= piece or i == segments - 1:
			return a + pm._path_heading * minf(left, piece)
		left -= piece
	return _path[0]


## The `kept` targets `ShotKernel.ray_search` kept (the manager's `_search_*`, nearest first) put into
## a level's scratch of the best hits (`nodes`, `alongs`, `points`, `heads`) as `_ray_keep` would have
## put them, growing it when they do not fit (scratch: its size is no state); returns how many.
func _ray_kept(nodes: Array, alongs: Array, points: Array, heads: Array, kept: int) -> int:
	if kept > nodes.size():
		var size: int = maxi(16, kept * 2)
		nodes.resize(size)
		alongs.resize(size)
		points.resize(size)
		heads.resize(size)
	for i in kept:
		nodes[i] = _targets[pm._search_rows[i]]
		alongs[i] = pm._search_along[i]
		points[i] = pm._search_points[i]
		heads[i] = pm._search_heads[i]
	return kept


## Put target `t` (at `along` pixels, nearest point `closest`, the beam heading `heading` there)
## into a level's sorted scratch of the best hits (`nodes`, `alongs`, `points`, `heads`) if it is
## among the `wanted` nearest; returns the new count. A target a bent beam touches on two pieces
## keeps its nearer place. The scratch grows when it is full.
func _ray_keep(nodes: Array, alongs: Array, points: Array, heads: Array, found: int, wanted: int, t: int, along: float, closest: Vector2, heading: Vector2) -> int:
	for i in found:
		if nodes[i] == _targets[t]:
			if along >= alongs[i]:
				return found
			# Nearer on this piece: take it out and insert it again below.
			for j in range(i, found - 1):
				alongs[j] = alongs[j + 1]
				points[j] = points[j + 1]
				nodes[j] = nodes[j + 1]
				heads[j] = heads[j + 1]
			found -= 1
			nodes[found] = null
			break
	if found == wanted and along >= alongs[found - 1]:
		return found
	if found == nodes.size():
		var size: int = maxi(16, found * 2)
		nodes.resize(size)
		alongs.resize(size)
		points.resize(size)
		heads.resize(size)
	var at: int = mini(found, wanted - 1)
	while at > 0 and alongs[at - 1] > along:
		alongs[at] = alongs[at - 1]
		points[at] = points[at - 1]
		nodes[at] = nodes[at - 1]
		heads[at] = heads[at - 1]
		at -= 1
	alongs[at] = along
	points[at] = closest
	nodes[at] = _targets[t]
	heads[at] = heading
	return mini(found + 1, wanted)

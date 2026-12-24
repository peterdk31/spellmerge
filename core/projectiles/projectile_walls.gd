class_name ProjectileWalls
extends Object
## The projectile manager's walls (core/projectiles/projectile_manager.gd, "Walls"): a room's wall bodies
## as rectangles, solid shots (`set_solid`: a segment in the wall grid while they live), and what a
## shot does at a wall (`_wall_end`: it ends, bounces or passes). Methods working on the manager
## (`pm`), whose members hold all of it.

const Manager := preload("res://core/projectiles/projectile_manager.gd")

## Not state (core/sim/README.md): the manager, the other jobs this one calls and the manager's
## arrays it works on, each the manager's own array (shared, never a copy), linked by `link`.
const DERIVED: Array[StringName] = [&"pm", &"_job_hits", &"_job_moves", &"_pos", &"_prev", &"_vel", &"_radius", &"_actor", &"_tag", &"_motion", &"_orbit_way", &"_seq", &"_bounce", &"_flags", &"_base", &"_caster_slot", &"_caster_seq", &"_alive", &"_solids", &"_room_grid"]

var pm: Manager = null
var _job_hits: ProjectileHits = null
var _job_moves: ProjectileMoves = null
var _pos: PackedVector2Array
var _prev: PackedVector2Array
var _vel: PackedVector2Array
var _radius: PackedFloat32Array
var _actor: PackedInt32Array
var _tag: PackedInt64Array
var _motion: PackedByteArray
var _orbit_way: PackedFloat32Array
var _seq: PackedInt64Array
var _bounce: PackedInt32Array
var _flags: PackedInt32Array
var _base: PackedVector2Array
var _caster_slot: PackedInt32Array
var _caster_seq: PackedInt64Array
var _alive: PackedByteArray
var _solids: Dictionary
var _room_grid: RoomGrid


## Takes the manager's arrays and jobs, by the names in DERIVED: again whenever the manager's arrays
## may have been replaced (`ProjectileManager._link_jobs`).
func link(manager: Manager) -> void:
	pm = manager
	for name: StringName in DERIVED:
		if name != &"pm":
			set(name, manager.get(name))


## Lay every solid shot's cells (state) back into the room grid (`RoomGrid.relay_solid`): after a
## restore, and by whoever lays the room's layers again over the same bounds (`BiomeWorld`), so the
## stones stand where the snapshot says without a step.
func relay_solids() -> void:
	for slot: int in _solids:
		_room_grid.relay_solid((_solids[slot] as Manager.Solid).cells)


## The room grid's walls are gone: the solid shots lie on no cell, and lay themselves again at their
## next step.
func _forget_solid_cells() -> void:
	for slot: int in _solids:
		var solid: Manager.Solid = _solids[slot]
		solid.cells.clear()
		solid.at = Vector2.INF



## Make the still shot in `slot` a wall while it lives (the Wall card, rules R4 F6): a row of
## `stones` stones across `across`, `gap` pixels apart (and its radius thick, both growing with
## it). It lies in the wall grid, which bodies cannot walk through (`slide_body`), it hits along its
## row, and it follows the shot when homing moves it, stopping at a wall. False for an empty slot
## or a shot that is not still.
func set_solid(slot: int, across: Vector2, stones: int, gap: float) -> bool:
	if slot < 0 or slot >= pm._cap or _alive[slot] == 0 or _motion[slot] != Manager.MOTION_STILL or across.is_zero_approx() or not across.is_finite():
		return false
	var solid := Manager.Solid.new()
	solid.across = across.normalized()
	solid.across_from = solid.across
	solid.stones = maxi(stones, 1)
	solid.gap = gap / maxf(_radius[slot], 0.01)
	_solids[slot] = solid
	pm._any_solid = true
	_lay_solid(slot, solid)
	return true


## Make the still shot in `slot` a round wall while it lives (the Bell card): a closed ring `rim`
## pixels to either side of its radius, nothing of it a stone (its carrier draws it: `stones` 0), that
## hits nothing itself. One held in the air (`freeze_shot`) lies in no cell until its first step on the
## ground (`_step_solid`).
## Whatever is inside is shut in and whatever is outside shut out, and what strikes it is noted
## (`strike_round`, `strike_solids`) for its carrier (`take_struck`). False for an empty slot or a shot
## that is not still. One that does not lie (`lies` false) is no wall and nothing strikes it: only undrawn
## and hitting nothing (a bell under another).
func set_round_solid(slot: int, rim: float, lies: bool = true) -> bool:
	if slot < 0 or slot >= pm._cap or _alive[slot] == 0 or _motion[slot] != Manager.MOTION_STILL or not (rim > 0.0) or not is_finite(rim):
		return false
	var solid := Manager.Solid.new()
	solid.stones = 0
	solid.rim = rim
	solid.lies = lies
	_solids[slot] = solid
	pm._any_solid = true
	pm._layers[slot] = 0
	return true


## What struck the round solid shot in `slot` since this was last asked (`Manager.STRUCK_*`, 0 for
## nothing), forgotten now; where it was struck first stays readable (`struck_at_of`).
func take_struck(slot: int) -> int:
	if not pm._any_solid or not _solids.has(slot):
		return 0
	var solid: Manager.Solid = _solids[slot]
	var struck: int = solid.struck
	solid.struck = 0
	return struck


## Something `wide` pixels to either side, coming from `from`, met a wall at `at`: every round solid
## shot whose wall that is was struck there, from inside or outside it.
func strike_round(at: Vector2, from: Vector2, wide: float) -> void:
	for slot: int in _solids:
		var solid: Manager.Solid = _solids[slot]
		if solid.rim <= 0.0 or not solid.at.is_finite():
			continue
		# A cell of its wall reaches a cell and a half past its rim at most.
		if absf(at.distance_to(solid.at) - solid.radius) <= solid.rim + Manager.WALL_CELL * 1.5 + minf(wide, Manager.WALL_CELL) and _is_its_wall(solid, at, from):
			_note_strike(solid, at, from.distance_to(solid.at) < solid.radius)


## True when the wall that what came from `from` met at `at` is the round `solid`'s own, not the room's
## (`RoomGrid.MARKS`) or a stone's beside it. At a cell's very corner, where no cell is found on its
## way, it is the solid's.
func _is_its_wall(solid: Manager.Solid, at: Vector2, from: Vector2) -> bool:
	var way: Vector2 = from.direction_to(at)
	if way.is_zero_approx():
		way = at.direction_to(solid.at) if at.distance_to(solid.at) > solid.radius else solid.at.direction_to(at)
	var t: float = _room_grid.shot_hit(at, at + way * Manager.WALL_CELL, false)
	if t < 0.0:
		return true
	var cell: int = _room_grid.cell_of(at + way * (Manager.WALL_CELL * t + 0.05))
	if cell < 0 or _room_grid._wall_cells[cell] == 0:
		return true
	return (_room_grid._wall_cells[cell] & RoomGrid.MARKS) == 0 and solid.cells.has(cell)


func _note_strike(solid: Manager.Solid, at: Vector2, inside: bool) -> void:
	if solid.struck == 0:
		solid.struck_at = at
	solid.struck |= Manager.STRUCK_INSIDE if inside else Manager.STRUCK_OUTSIDE


## A melee carrier's sweep or a blast (the numbers of `ProjectileRays.sweep`, which finds the bodies
## it strikes) strikes every round solid shot whose wall it reaches: from outside as it would a body
## as wide, from inside where its wedge meets the wall round it. With `walls`, a wall before it hides
## it (`ProjectileManager.sweep` calls it for what strikes).
func strike_solids(origin: Vector2, direction: Vector2, side: int, from_angle: float, to_angle: float, reach: float, walls: bool, inner: float) -> void:
	if not origin.is_finite() or not direction.is_finite() or direction.is_zero_approx() or not is_finite(reach) or reach <= 0.0:
		return
	for slot: int in _solids:
		var solid: Manager.Solid = _solids[slot]
		if solid.rim <= 0.0 or not solid.at.is_finite():
			continue
		var to: Vector2 = solid.at - origin
		var distance: float = to.length()
		var inside: bool = distance < solid.radius
		var way: Vector2 = Vector2.INF
		if inside:
			way = _way_to_rim(solid, origin, direction, 1.0 if side >= 0 else -1.0, from_angle, to_angle, reach)
		elif distance - solid.radius - reach_of_rim(solid.rim) <= reach and distance + solid.radius + solid.rim >= inner:
			var wide: float = DMath.asin(minf((solid.radius + solid.rim) / distance, 1.0))
			var local: float = angle_difference(DMath.angle(direction), DMath.angle(to)) * (1.0 if side >= 0 else -1.0)
			if local + wide >= from_angle and local - wide <= to_angle:
				way = to / distance * maxf(distance - solid.radius - solid.rim, 0.0)
		if not way.is_finite():
			continue
		var at: Vector2 = origin + way
		if walls and not clear_past_solid(slot, origin, at):
			continue
		_note_strike(solid, at, inside)


## A ring round `centre` (a pulse's) whose edge crossed the band `from` to `to` pixels out strikes every
## round solid shot whose near side lies in it, once as it passes, with no other wall between.
func strike_ring(centre: Vector2, from: float, to: float) -> void:
	for slot: int in _solids:
		var solid: Manager.Solid = _solids[slot]
		if solid.rim <= 0.0 or not solid.at.is_finite():
			continue
		var off: Vector2 = solid.at - centre
		var distance: float = off.length()
		var inside: bool = distance < solid.radius
		var gap: float = maxf(absf(distance - solid.radius) - solid.rim, 0.0)
		if gap < from or gap > to:
			continue
		var way: Vector2 = off / distance if distance > 0.0 else Vector2.DOWN
		var at: Vector2 = centre + way * (-gap if inside else gap)
		if clear_past_solid(slot, centre, at):
			_note_strike(solid, at, inside)


## The way from `origin`, inside the round `solid`, to its wall within the wedge `from_angle` to
## `to_angle` (counted the way `turn` from `direction`): along the first of the wedge's middle and its
## two sides that meets it within `reach`; INF for none.
func _way_to_rim(solid: Manager.Solid, origin: Vector2, direction: Vector2, turn: float, from_angle: float, to_angle: float, reach: float) -> Vector2:
	var off: Vector2 = origin - solid.at
	var face: float = maxf(solid.radius - solid.rim, 0.0)
	# A strike its own cells cut short (a hammer's, a whip's: `RoomGrid.clip_to_walls`) met it.
	var met: float = reach + reach_of_rim(solid.rim) - solid.rim
	for n in 3:
		var angle: float = (from_angle + to_angle) * 0.5 if n == 0 else (from_angle if n == 1 else to_angle)
		var way: Vector2 = DMath.rotated(direction.normalized(), angle * turn)
		var along: float = off.dot(way)
		var left: float = maxf(sqrt(maxf(along * along + face * face - off.length_squared(), 0.0)) - along, 0.0)
		if left <= met:
			return way * left
	return Vector2.INF


## Where a body `size` round that comes up or down at `point` (out of the ground, out of the air) while
## round solid shots stand there stands: `point`, or clear of the rim it would be in (`clear_of_rim`). One
## that `heaves` (a boss's), or is too big for the one it is in, is noted there (`Manager.Solid.heaved_at`)
## for its carrier, and stays where it is.
func stand_clear(point: Vector2, size: float, heaves: bool) -> Vector2:
	for slot: int in _solids:
		var solid: Manager.Solid = _solids[slot]
		if solid.rim <= 0.0 or not solid.at.is_finite():
			continue
		if point.distance_to(solid.at) < solid.radius and (heaves or size > solid.radius - reach_of_rim(solid.rim)):
			solid.heaved_at = point
			continue
		point = clear_of_rim(solid.at, solid.radius, solid.rim, point, size)
	return point


## How far to either side of its radius the cells of a round wall `rim` thick reach (`RoomGrid.lay_round`).
static func reach_of_rim(rim: float) -> float:
	return rim + Manager.WALL_CELL * (0.5 + sqrt(0.5))


## Where a body `size` round at `point` stands clear of a round wall, `radius` round `at` and `rim` thick:
## `point` itself when it is clear, just inside when its middle is in, else just outside, or inside when a
## wall or a hole is there and it fits. Where that is in another wall (a room's, a second bell's), the
## nearest ground clear of them all.
func clear_of_rim(at: Vector2, radius: float, rim: float, point: Vector2, size: float) -> Vector2:
	var room: float = radius - reach_of_rim(rim)
	var outer: float = radius + reach_of_rim(rim)
	var far: float = point.distance_to(at)
	if far + size <= room or far - size >= outer:
		return point
	var way: Vector2 = at.direction_to(point) if far > 0.0 else Vector2.DOWN
	if far >= radius:
		var out: Vector2 = at + way * (outer + size + 0.5)
		if not _room_grid.circle_blocked(out, size, true):
			return out
	var spot: Vector2 = at + way * maxf(minf(far, room - size - 0.5), 0.0)
	return spot if size <= room and not _room_grid.circle_blocked(spot, size) else _room_grid.nearest_ground(point, size)


## How far off the wall of a round solid shot round `point` is at most, whichever way one strikes: of
## the nearest such round it; 0 when none shuts it in.
func shut_in(point: Vector2) -> float:
	var nearest: float = INF
	for slot: int in _solids:
		var solid: Manager.Solid = _solids[slot]
		if solid.rim > 0.0 and solid.at.is_finite():
			var off: float = point.distance_to(solid.at)
			if off < solid.radius:
				nearest = minf(nearest, solid.radius + off)
	return nearest if is_finite(nearest) else 0.0


## True when no wall but the solid shot in `slot` itself, and any round one about the same spot, is
## between `from` and `to` (their cells lifted while it looks): what its ring reaches, what may strike it.
func clear_past_solid(slot: int, from: Vector2, to: Vector2) -> bool:
	var solid: Manager.Solid = _solids.get(slot)
	if solid != null:
		_mark_about(solid, -1)
	var clear: bool = _room_grid.shot_hit(from, to, false) < 0.0
	if solid != null:
		_mark_about(solid, 1)
	return clear


## `_mark_solid` of `solid` and of every other round one with the same middle (two bells of one cast on
## one body stand in one another).
func _mark_about(solid: Manager.Solid, by: int) -> void:
	for slot: int in _solids:
		var other: Manager.Solid = _solids[slot]
		if other == solid or (solid.rim > 0.0 and other.rim > 0.0 and other.at.is_finite() and other.at.distance_to(solid.at) < 1.0):
			_mark_solid(other, by)


## Half the row of the solid shot in `slot`: from its middle to its last stone's centre.
func _solid_half(slot: int, solid: Manager.Solid) -> Vector2:
	return solid_half(solid, _radius[slot])


## `_solid_half` of a solid shot of hit radius `radius`, from the numbers alone (the drawing hands
## it its view's, `ProjectileDraw._write_stones`).
static func solid_half(solid: Manager.Solid, radius: float) -> Vector2:
	return solid.across * (solid.stones - 1) * 0.5 * solid.gap * radius


## A solid shot's step, in place of a wall check: when it moved or grew it is lifted, stopped
## where a wall cuts its way (`_place_at`: a circling one holds there, pressing on the wall until
## its circle clears it), and laid again, its row turned as far as the shot has gone round
## (`_turned`: a circling wall is carried round as one piece).
func _step_solid(slot: int, solid: Manager.Solid) -> void:
	if not solid.lies or (_pos[slot] == solid.at and _radius[slot] == solid.radius):
		return
	_lift_solid(solid)
	if _pos[slot] != _prev[slot] and _room_grid.shot_hit(_prev[slot], _pos[slot], (_flags[slot] & Manager.F_VOID) != 0) >= 0.0:
		_job_moves._place_at(slot, _prev[slot])
	solid.across = DMath.rotated(solid.across_from, _job_moves._turned(slot))
	_lay_solid(slot, solid)


## True when no wall stands between the shots in `a` and `b`, neither being one itself: a solid shot
## is not in the way of a line that starts or ends in it (Electric Fence's arcs).
func shots_clear(a: int, b: int) -> bool:
	var solid_a: Manager.Solid = _solids.get(a)
	var solid_b: Manager.Solid = _solids.get(b)
	if solid_a != null:
		_mark_solid(solid_a, -1)
	if solid_b != null:
		_mark_solid(solid_b, -1)
	var clear: bool = _room_grid.line_clear(_pos[a], _pos[b])
	if solid_a != null:
		_mark_solid(solid_a, 1)
	if solid_b != null:
		_mark_solid(solid_b, 1)
	return clear


## Lay the solid shot in `slot` into the wall grid where it is now: every cell whose centre is
## within its radius and half a cell of its row, so a shot cannot slip between two cells.
func _lay_solid(slot: int, solid: Manager.Solid) -> void:
	solid.at = _pos[slot]
	solid.radius = _radius[slot]
	if solid.rim > 0.0:
		solid.cells = _room_grid.lay_round(solid.at, solid.radius, solid.rim + Manager.WALL_CELL * 0.5, solid.cells)
		return
	var half: Vector2 = _solid_half(slot, solid)
	var a: Vector2 = solid.at - half
	var b: Vector2 = solid.at + half
	var reach: float = solid.radius + Manager.WALL_CELL * 0.5
	solid.cells = _room_grid.lay_solid(a, b, reach, solid.cells)


## Take a solid shot's cells out of the wall grid.
func _lift_solid(solid: Manager.Solid) -> void:
	_mark_solid(solid, -1)
	solid.cells.clear()


## Add `by` (1 or -1) to the count of every cell a solid shot lies on.
func _mark_solid(solid: Manager.Solid, by: int) -> void:
	_room_grid.mark_cells(solid.cells, by)


## The live solid shot that cast the shot in `slot` (a payload of a wall), or null.
func _own_solid(slot: int) -> Manager.Solid:
	return _solid_of(_caster_slot[slot], _caster_seq[slot])


## Where the shot in `slot` meets a wall this step (`cut`, as `RoomGrid.wall_hit` found it) when the
## wall that cast it does not count: a wall's own payloads leave it (its row is lifted while
## they look again). Asked only when it met a wall, so a step with none costs nothing.
func _past_own_solid(slot: int, cut: float) -> float:
	var own: Manager.Solid = _own_solid(slot)
	if own == null:
		return cut
	_mark_solid(own, -1)
	cut = _room_grid.shot_hit(_prev[slot], _pos[slot], (_flags[slot] & Manager.F_VOID) != 0)
	_mark_solid(own, 1)
	return cut


## The solid shot in `caster` while it is still the shot numbered `seq`, or null.
func _solid_of(caster: int, seq: int) -> Manager.Solid:
	if not pm._any_solid or caster < 0 or caster >= pm._cap:
		return null
	if _alive[caster] != 0 and _seq[caster] == seq and _solids.has(caster):
		return _solids[caster]
	return null


## The solid shot in `slot` ended: its wall goes.
func _drop_solid(slot: int) -> void:
	var solid: Manager.Solid = _solids[slot]
	_solids.erase(slot)
	pm._any_solid = not _solids.is_empty()
	_lift_solid(solid)


## A shot met a wall: it bounces while it has bounces left, otherwise it ends there.
func _wall_end(slot: int) -> void:
	if _bounce[slot] <= 0 and (_flags[slot] & Manager.F_HOLE) != 0 and _motion[slot] == Manager.MOTION_STRAIGHT:
		# A flying black hole halts just short of the wall and stays there, open (H1): no impact, no end. What
		# its `on wall` fires goes off the wall's face, as a bounce would.
		var way: Vector2 = _vel[slot].normalized()
		var off: Vector2 = _bounced(_pos[slot] - way * 0.5, way, way, _wall_bits(slot))
		_job_moves.halt(slot, way)
		var outer: int = pm._event_slot
		pm._event_slot = slot
		pm._sent += 1
		pm._signals.wall_met.emit(_actor[slot], _pos[slot], off, _tag[slot], slot)
		pm._event_slot = outer
		return
	pm.wall_hits += 1
	pm._emit_wall_impact(slot, _vel[slot])
	if _bounce[slot] <= 0:
		pm.expired_on_wall = true
		pm._expire(slot)
		pm.expired_on_wall = false
		return
	_bounce[slot] -= 1
	var heading: Vector2 = _vel[slot].normalized()
	# Step back out of the wall cell, then find which face was hit: a face is hit when the
	# cell one cell further along that axis is solid.
	var at: Vector2 = _pos[slot] - heading * 0.5
	if _motion[slot] == Manager.MOTION_ORBIT:
		# Its circle is its path: it turns back round it from where it met the wall, the bounce
		# rule in its motion (the face does not matter; the orbit pass puts it back on the circle).
		_orbit_way[slot] = -_orbit_way[slot]
		_vel[slot] = -_vel[slot]
	else:
		_vel[slot] = _bounced(at, heading, _vel[slot], _wall_bits(slot))
	_job_moves._place_at(slot, at)
	_base[slot] = at
	# A bounced shot may hit what it hit before.
	_job_hits._forget_all(slot)
	# Last: a handler's payload may take this slot over (a cap drop).
	var outer_slot: int = pm._event_slot
	pm._event_slot = slot
	pm._sent += 1
	pm._signals.wall_met.emit(_actor[slot], at, _vel[slot].normalized(), _tag[slot], slot)
	pm._event_slot = outer_slot


## `velocity` turned off the wall face met at `at` (just out of the wall, heading `heading`): a
## face is hit when the cell one cell further along that axis is solid; both or neither (a
## corner) send it back the way it came. A shot's bounce and a beam's turn share it.
func _bounced(at: Vector2, heading: Vector2, velocity: Vector2, bits: int = 255) -> Vector2:
	var flip_x: bool = _solid_at(at + Vector2(signf(heading.x) * Manager.WALL_CELL, 0.0), bits)
	var flip_y: bool = _solid_at(at + Vector2(0.0, signf(heading.y) * Manager.WALL_CELL), bits)
	if flip_x == flip_y:
		return -velocity
	if flip_x:
		return Vector2(-velocity.x, velocity.y)
	return Vector2(velocity.x, -velocity.y)


## Whether the cell at `point` is a wall to a shot that sees the wall grid's `bits` (`_wall_bits`).
func _solid_at(point: Vector2, bits: int = 255) -> bool:
	return (_room_grid.cell_at(point) & bits) != 0


## The bits of the wall grid the shot in `slot` meets as walls: all, or a void crosser's
## (`Manager.F_VOID`, `RoomGrid.PAST_VOID`), so it bounces off the face of the built wall it met.
func _wall_bits(slot: int) -> int:
	return RoomGrid.PAST_VOID if (_flags[slot] & Manager.F_VOID) != 0 else 255

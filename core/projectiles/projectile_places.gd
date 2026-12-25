class_name ProjectilePlaces
extends Object
## The places shots pass into (core/projectiles/projectile_manager.gd): the portal's gates
## (`open_gate`, `shots_into_gates`, `gate_cut`), the fields a shot crosses (`set_field`, `_pass_fields`),
## the wells that bend shots and eat them (`open_well`, `_pass_wells`),
## and where a shot that passes comes out (`shot_places`, `pass_shot`). Methods working on the
## manager (`pm`), whose members hold all of it.

const Manager := preload("res://core/projectiles/projectile_manager.gd")

## Not state (core/sim/README.md): the manager, the other jobs this one calls and the manager's
## arrays it works on, each the manager's own array (shared, never a copy), linked by `link`.
const DERIVED: Array[StringName] = [&"pm", &"_pos", &"_prev", &"_vel", &"_radius", &"_layers", &"_motion", &"_home_at", &"_seq", &"_flags", &"_radius0", &"_floor", &"_field_out", &"_field_out_field", &"_base", &"_hold", &"_freeze", &"_caster_slot", &"_caster_seq", &"_state", &"_alive", &"_room_grid", &"_gate_on", &"_gate_pos", &"_gate_face", &"_gate_radius", &"_gate_group", &"_gate_tag", &"_gate_mouth", &"gate_shots", &"gate_shot_gates", &"_places_found", &"_well_on", &"_well_pos", &"_well_core", &"_well_reach", &"_well_bend", &"_well_edge", &"_well_feed", &"_well_out", &"_well_out_well"]

var pm: Manager = null
var _pos: PackedVector2Array
var _prev: PackedVector2Array
var _vel: PackedVector2Array
var _radius: PackedFloat32Array
var _layers: PackedInt32Array
var _motion: PackedByteArray
var _home_at: PackedVector2Array
var _seq: PackedInt64Array
var _flags: PackedInt32Array
var _radius0: PackedFloat32Array
var _floor: PackedFloat32Array
var _field_out: PackedInt32Array
var _field_out_field: PackedInt32Array
var _base: PackedVector2Array
var _hold: PackedFloat32Array
var _freeze: PackedFloat32Array
var _caster_slot: PackedInt32Array
var _caster_seq: PackedInt64Array
var _state: PackedByteArray
var _alive: PackedByteArray
var _room_grid: RoomGrid
var _gate_on: PackedByteArray
var _gate_pos: PackedVector2Array
var _gate_face: PackedVector2Array
var _gate_radius: PackedFloat32Array
var _gate_group: PackedInt64Array
var _gate_tag: PackedInt64Array
var _gate_mouth: PackedByteArray
var gate_shots: PackedInt32Array
var gate_shot_gates: PackedInt32Array
var _places_found: PackedByteArray
var _well_on: PackedByteArray
var _well_pos: PackedVector2Array
var _well_core: PackedFloat32Array
var _well_reach: PackedFloat32Array
var _well_bend: PackedFloat32Array
var _well_edge: PackedFloat32Array
var _well_feed: PackedFloat64Array
var _well_out: PackedInt32Array
var _well_out_well: PackedInt32Array


## Takes the manager's arrays and jobs, by the names in DERIVED: again whenever the manager's arrays
## may have been replaced (`ProjectileManager._link_jobs`).
func link(manager: Manager) -> void:
	pm = manager
	for name: StringName in DERIVED:
		if name != &"pm":
			set(name, manager.get(name))


## Opens a gate of the portal `group` (cast as the spell `tag`) at `at`, facing `face` (unit),
## `radius` pixels round: its mouth when `mouth`, else one of its exits. Returns its row (rows are reused once closed, the
## lowest free first, so the order is the same every run), or -1 for a bad one.
func open_gate(group: int, tag: int, at: Vector2, face: Vector2, radius: float, mouth: bool) -> int:
	if not at.is_finite() or not face.is_finite() or face.is_zero_approx() or not (radius > 0.0):
		return -1
	var row: int = _gate_on.find(0)
	if row < 0:
		row = _gate_on.size()
		var size: int = maxi(8, row * 2)
		for column: Variant in [_gate_on, _gate_pos, _gate_face, _gate_radius, _gate_group, _gate_tag, _gate_mouth]:
			column.resize(size)
		for n in range(row, size):
			_gate_on[n] = 0
	_gate_on[row] = 1
	_gate_pos[row] = at
	_gate_face[row] = face.normalized()
	_gate_radius[row] = radius
	_gate_group[row] = group
	_gate_tag[row] = tag
	_gate_mouth[row] = 1 if mouth else 0
	pm._gate_live += 1
	return row


## Closes gate `gate` (nothing when it is not open).
func close_gate(gate: int) -> void:
	if pm.gate_open(gate):
		_gate_on[gate] = 0
		pm._gate_live -= 1


## Where what goes into gate `gate` comes out: from a mouth, every exit of its portal; from an
## exit, its portal's mouth (a portal works both ways; owner, 2026-11-05). Fills `out` (grown when
## needed) in row order and returns how many.
func gate_outs(gate: int, out: PackedInt32Array) -> int:
	if not pm.gate_open(gate):
		return 0
	var group: int = _gate_group[gate]
	var want: int = 0 if _gate_mouth[gate] != 0 else 1
	var found: int = 0
	for row in _gate_on.size():
		if _gate_on[row] != 0 and row != gate and _gate_group[row] == group and _gate_mouth[row] == want:
			if out.size() <= found:
				out.resize(maxi(4, found * 2))
			out[found] = row
			found += 1
	return found


## The way something going `way` into gate `from` leaves gate `to`: the same way. A gate is a
## sphere with no front (owner, 2026-11-05): what hits it from one side leaves the other gate on the
## far side, going on as it went; what is fired back at an exit leaves the mouth flying at the one
## who opened it (P3). Every pass asks here, so a later rule for turning is one place.
func gate_turn(from: int, to: int, way: Vector2) -> Vector2:
	if not pm.gate_open(from) or not pm.gate_open(to):
		return way
	return way


## The share (0 to 1) of the segment from `a` to `b` at which it first goes into an open gate's
## circle widened by `pad`, starting outside it (a segment that starts inside a gate is leaving it);
## -1.0 for none. `gate_hit` says which gate (the lower row of two met at the same point).
func gate_cut(a: Vector2, b: Vector2, pad: float = 0.0) -> float:
	pm.gate_hit = -1
	if pm._gate_live <= 0:
		return -1.0
	var d: Vector2 = b - a
	var dd: float = d.length_squared()
	var best: float = 2.0
	for row in _gate_on.size():
		if _gate_on[row] == 0:
			continue
		var r: float = _gate_radius[row] + pad
		var f: Vector2 = a - _gate_pos[row]
		var c: float = f.length_squared() - r * r
		if c <= 0.0:
			continue
		if dd <= 0.0:
			continue
		var bq: float = f.dot(d)
		if bq >= 0.0:
			continue
		var disc: float = bq * bq - dd * c
		if disc < 0.0:
			continue
		var t: float = (-bq - sqrt(disc)) / dd
		if t >= 0.0 and t <= 1.0 and t < best:
			best = t
			pm.gate_hit = row
	return best if pm.gate_hit >= 0 else -1.0


## The share (0 to 1) of the segment from `a` to `b` at which it first goes into an open well's core,
## starting outside it (a segment that starts inside a core is leaving it, as a shot born in one is
## spared); -1.0 for none. `well_hit` says which well (the lower row of two met at the same point).
## `gate_cut`'s sum on the wells' cores; the native `ShotKernel.ray_walks` is this, to the bit.
func well_cut(a: Vector2, b: Vector2) -> float:
	pm.well_hit = -1
	if pm._well_live <= 0:
		return -1.0
	var d: Vector2 = b - a
	var dd: float = d.length_squared()
	if dd <= 0.0:
		return -1.0
	var best: float = 2.0
	for row in _well_on.size():
		if _well_on[row] == 0:
			continue
		var r: float = _well_core[row]
		var f: Vector2 = a - _well_pos[row]
		var c: float = f.length_squared() - r * r
		if c <= 0.0:
			continue
		var bq: float = f.dot(d)
		if bq >= 0.0:
			continue
		var disc: float = bq * bq - dd * c
		if disc < 0.0:
			continue
		var t: float = (-bq - sqrt(disc)) / dd
		if t >= 0.0 and t <= 1.0 and t < best:
			best = t
			pm.well_hit = row
	return best if pm.well_hit >= 0 else -1.0


## The flying shots whose centre went into a gate on their last step (from where they were to
## where they are), in slot order: `gate_shots` and `gate_shot_gates` (each one's gate), and how
## many. Only shots that fly on their own (straight, not stuck, held or frozen); a still shot, an
## orbit and one that did not move never go through. Nothing is allocated once the lists have grown.
func shots_into_gates() -> int:
	if pm._gate_live <= 0:
		return 0
	var found: int = 0
	for slot in pm._high:
		if _alive[slot] == 0 or _motion[slot] != Manager.MOTION_STRAIGHT:
			continue
		var state: int = _state[slot]
		if state == Manager.S_STUCK or state == Manager.S_FROZEN or state == Manager.S_HELD:
			continue
		var from: Vector2 = _prev[slot]
		var to: Vector2 = _pos[slot]
		if from == to:
			continue
		if gate_cut(from, to) < 0.0:
			continue
		if gate_shots.size() <= found:
			gate_shots.resize(maxi(8, found * 2))
			gate_shot_gates.resize(gate_shots.size())
		gate_shots[found] = slot
		gate_shot_gates[found] = pm.gate_hit
		found += 1
	return found


## The fields (the `field` carrier, docs/milestones/field.md): the still shot in `slot` is a field.
## It hits nothing (no hit layers: the hit pass tests no target for it), and the field pass never
## hands it back itself (it does not take another field's cards).
func set_field(slot: int) -> bool:
	if slot < 0 or slot >= pm._cap or _alive[slot] == 0:
		return false
	_flags[slot] |= Manager.F_FIELD
	_layers[slot] = 0
	return true


## The field pass: the shots in one of the first `count` fields of `fields` (their slots; a dead or
## stale one is passed by) after the last step: every shot whose middle is inside a field's circle
## now, wherever it came from (one that flew in, one cast, split or spawned inside it, one the field
## grew over), or that went through it in the step (a fast shot). Every shot is seen, flying,
## circling, homing or stopped by its speed, but a field, a still one (a rune, a pool, a wall), a
## held one (a local stop: one a field holds; a linger's hold; a stuck one), a falling one in the air
## and a field's own payload (a shot whose caster is that field's shot, `set_caster_shot`). A shot in
## two fields is the first one's of them in `fields` (the oldest, for the field carrier). Returns how
## many; `field_shot(n)` and `field_of(n)` say which, in slot order (at most the cap of them: a shot
## past it is dropped, caught the next step; more shots in fields in one step than the cap holds
## shots is not a game that is played). The native kernel's `field_pass` is this, to the bit;
## nothing is asked of it with no field.
func shots_into_fields(fields: PackedInt32Array, count: int) -> int:
	var _kernel: Object = pm._kernel
	count = mini(count, fields.size())
	if count <= 0:
		return 0
	if _kernel != null:
		var found: int = _kernel.call(&"field_pass", pm, fields, count)
		if found >= 0:
			return found
	return _pass_fields(fields, count)


## `shots_into_fields`' GDScript (the reference the kernel is held to, and its fallback).
func _pass_fields(fields: PackedInt32Array, count: int) -> int:
	var found: int = 0
	var most: int = _field_out.size()
	# The box round every live field: a shot outside it is in none (a shortcut the kernel need not
	# take: it changes no answer).
	var box := Rect2()
	var boxed: bool = false
	for n in count:
		var field: int = fields[n]
		if field < 0 or field >= pm._high or _alive[field] == 0 or (_flags[field] & Manager.F_FIELD) == 0:
			continue
		var round_it := Rect2(_pos[field] - Vector2(_radius[field], _radius[field]), Vector2(_radius[field], _radius[field]) * 2.0)
		box = round_it if not boxed else box.merge(round_it)
		boxed = true
	if not boxed:
		return 0
	box = box.grow(1.0)
	for slot in pm._high:
		if _alive[slot] == 0:
			continue
		var flags: int = _flags[slot]
		if (flags & Manager.F_FIELD) != 0 or _motion[slot] == Manager.MOTION_STILL:
			continue
		var state: int = _state[slot]
		# Stopped: a local stop (`_freeze`), a linger's hold (`_hold`; its S_HELD is the hit pass's
		# S_DONE by now), stuck.
		if state == Manager.S_FROZEN or state == Manager.S_STUCK or state == Manager.S_HELD or _freeze[slot] > 0.0 or _hold[slot] > 0.0:
			continue
		var to: Vector2 = _pos[slot]
		var from: Vector2 = _prev[slot]
		if not from.is_finite() or not to.is_finite():
			continue
		if not box.intersects(Rect2(from, Vector2.ZERO).expand(to), true):
			continue
		if (flags & Manager.F_FALLING) != 0 and to.y < _floor[slot] - Manager.FALL_BAND:
			continue
		for n in count:
			var field: int = fields[n]
			if field < 0 or field >= pm._high or _alive[field] == 0 or (_flags[field] & Manager.F_FIELD) == 0:
				continue
			# A field's own payload (a Timer's bolt from its middle) is born in it: never its.
			if _caster_slot[slot] == field and _caster_seq[slot] == _seq[field]:
				continue
			var centre: Vector2 = _pos[field]
			var radius: float = _radius[field]
			# A step that stays off the circle's box on one side never comes into it (most, at once).
			if minf(from.x, to.x) > centre.x + radius or maxf(from.x, to.x) < centre.x - radius or minf(from.y, to.y) > centre.y + radius or maxf(from.y, to.y) < centre.y - radius:
				continue
			var within: float = radius * radius
			if to.distance_squared_to(centre) > within:
				# Not inside now: in only if it went through it in this step (a fast shot).
				var way: Vector2 = to - from
				if from == to:
					continue
				var t: float = clampf((centre - from).dot(way) / way.dot(way), 0.0, 1.0)
				if (from + way * t).distance_squared_to(centre) > within:
					continue
			if found >= most:
				return found
			_field_out[found] = slot
			_field_out_field[found] = n
			found += 1
			# In two fields at once, it is the first one's.
			break
	return found


## Opens a well (H4, H7) at `at`: shots whose middle comes into its `core` (pixels round) are eaten,
## and flying shots within its `reach` are turned toward its middle by `bend` radians a second at the
## middle, falling in a straight line to `edge` at the reach. Returns its row (rows are reused once
## closed, the lowest free first, so the order is the same every run), or -1 for a bad one or with
## SpellLimits.WELLS_MOST open already.
func open_well(at: Vector2, core: float, reach: float, bend: float, edge: float) -> int:
	if pm._well_live >= SpellLimits.WELLS_MOST or not _well_numbers(at, core, reach, bend, edge):
		return -1
	var row: int = _well_on.find(0)
	if row < 0:
		row = _well_on.size()
		var size: int = maxi(4, row * 2)
		for column: Variant in [_well_on, _well_pos, _well_core, _well_reach, _well_bend, _well_edge, _well_feed]:
			column.resize(size)
		for n in range(row, size):
			_well_on[n] = 0
	_well_on[row] = 1
	_well_feed[row] = 0.0
	pm._well_live += 1
	move_well(row, at, core, reach, bend, edge)
	return row


## Well `well` is at `at` with these numbers from now on (see `open_well`): a well that grows and
## moves with its hole. False for one not open or bad numbers (it keeps what it had).
func move_well(well: int, at: Vector2, core: float, reach: float, bend: float, edge: float) -> bool:
	if not pm.well_open(well) or not _well_numbers(at, core, reach, bend, edge):
		return false
	_well_pos[well] = at
	_well_core[well] = core
	_well_reach[well] = reach
	_well_bend[well] = bend
	_well_edge[well] = edge
	return true


static func _well_numbers(at: Vector2, core: float, reach: float, bend: float, edge: float) -> bool:
	return at.is_finite() and core >= 0.0 and reach >= 0.0 and bend >= 0.0 and edge >= 0.0 and is_finite(core) and is_finite(reach) and is_finite(bend) and is_finite(edge)


## Closes well `well` (nothing when it is not open).
func close_well(well: int) -> void:
	if pm.well_open(well):
		_well_on[well] = 0
		pm._well_live -= 1


## The well pass (H4), after a step's moves and hits, with a well open: every live flying shot
## (`MOTION_STRAIGHT`; not falling, a hole's own (`F_HOLE`), held, stuck or stopped) whose middle came into a well's core in the
## step (from outside it: one born or left inside a core is spared until it has left it) is listed in
## `_well_out`, with the first such well in row order in `_well_out_well`, in slot order (at most the
## cap of them). Every other such shot that flies is turned toward each well whose reach its middle is
## within, in row order: by the well's bend falling in a straight line from its middle to its edge,
## times `delta`, never past the way to the well (`DMath`), keeping its speed. Still shots, orbits and
## falling ones are passed by. Returns how many it listed. The native kernel's `well_pass` is this,
## to the bit (keep the two alike). A black hole's own shot (`F_HOLE`) is passed by: its carrier moves
## the holes round one another.
func _pass_wells(delta: float) -> int:
	var found: int = 0
	var most: int = _well_out.size()
	var wells: int = _well_on.size()
	for slot in pm._high:
		if _alive[slot] == 0 or _motion[slot] != Manager.MOTION_STRAIGHT or (_flags[slot] & (Manager.F_FALLING | Manager.F_HOLE)) != 0:
			continue
		var state: int = _state[slot]
		if state == Manager.S_FROZEN or state == Manager.S_STUCK or state == Manager.S_HELD or _freeze[slot] > 0.0 or _hold[slot] > 0.0:
			continue
		var to: Vector2 = _pos[slot]
		var from: Vector2 = _prev[slot]
		if not from.is_finite() or not to.is_finite():
			continue
		var eaten: int = -1
		for well in wells:
			if _well_on[well] == 0:
				continue
			var centre: Vector2 = _well_pos[well]
			var within: float = float(_well_core[well]) * float(_well_core[well])
			# Born or left inside the core: spared until it has left it.
			if from.distance_squared_to(centre) <= within:
				continue
			if to.distance_squared_to(centre) > within:
				# Not inside now: eaten only if it went through it in this step (a fast shot).
				if from == to:
					continue
				var way: Vector2 = to - from
				var t: float = clampf((centre - from).dot(way) / way.dot(way), 0.0, 1.0)
				if (from + way * t).distance_squared_to(centre) > within:
					continue
			eaten = well
			break
		if eaten >= 0:
			if found < most:
				_well_out[found] = slot
				_well_out_well[found] = eaten
				found += 1
			continue
		var velocity: Vector2 = _vel[slot]
		if velocity == Vector2.ZERO:
			continue
		for well in wells:
			if _well_on[well] == 0:
				continue
			var reach: float = _well_reach[well]
			var far: float = to.distance_squared_to(_well_pos[well])
			if far >= reach * reach:
				continue
			var want: Vector2 = _well_pos[well] - to
			if want == Vector2.ZERO:
				continue
			var bend: float = _well_bend[well]
			var turn: float = (bend + (float(_well_edge[well]) - bend) * (sqrt(far) / reach)) * delta
			velocity = DMath.rotated(velocity, clampf(DMath.angle_to(velocity, want), -turn, turn))
		_vel[slot] = velocity
	return found


## The field in `slot` is `radius` pixels round from now on (it grows with the shots it holds; the
## field carrier), at most the room's size, as Growth keeps any shot (`_pass_growth`): bigger than the
## room it would catch nothing more and is drawn clipped by the screen. Its Growth goes on from there.
## False for a dead slot or a bad radius.
func set_field_radius(slot: int, radius: float) -> bool:
	if slot < 0 or slot >= pm._cap or _alive[slot] == 0 or (_flags[slot] & Manager.F_FIELD) == 0 or not (radius > 0.0) or not is_finite(radius):
		return false
	_radius[slot] = minf(radius, maxf(pm.room_size(), _radius0[slot]))
	return true


func field_of(n: int) -> int:
	return _field_out_field[n]


## Mark in `out` (one byte a place of `grid`, sized to them) each place a live shot is in now
## (connected biomes CB3: a shot keeps a room awake, and wakes one it comes into), and list those
## places in `listed` (grown to the places when short, never shrunk), in no set order; returns how
## many. Walks the shots and the places marked, never every place of the world (dormant pieces, the
## owner, 2026-12-13). Allocates nothing once `out` and `listed` are sized.
func shot_places(grid: RoomGrid, out: PackedByteArray, listed: PackedInt32Array = PackedInt32Array()) -> int:
	var _kernel: Object = pm._kernel
	var count: int = grid.places()
	if out.size() != count:
		out.resize(count)
	out.fill(0)
	if count == 0:
		return 0
	if listed.size() < count:
		listed.resize(count)
	var marked: int = 0
	# A shot in a square wholly in one place, or in none, is answered by the grid's table, as
	# `place_at` would answer it; `place_at` is asked only where the square's points may differ
	# (the performance pass, 2026-11-20: asked for every shot, this was most of Flow's tick). The
	# native kernel walks the shots (`ShotKernel.shot_places`), marks the places it answers in
	# `_places_found` and hands back each ask.
	var whole: PackedByteArray = grid.whole_places()
	var from: int = 0
	if _kernel != null and grid == _room_grid:
		if _places_found.size() != count:
			_places_found.resize(count)
		_places_found.fill(0)
		while true:
			var asked: int = _kernel.call(&"shot_places", pm, from)
			if asked < -1:
				break
			if asked == -1:
				from = pm._high
				break
			var found: int = grid.place_at(_pos[asked])
			if found >= 0:
				_places_found[found] = 1
			from = asked + 1
		# The marks taken over by the bytes' own search: a few places among the world's.
		var place: int = _places_found.find(1)
		while place >= 0:
			out[place] = 1
			listed[marked] = place
			marked += 1
			place = _places_found.find(1, place + 1)
	return _shot_places_from(grid, whole, from, out, listed, marked)


## `shot_places`' GDScript, from slot `from` on (the reference the kernel is held to, and its
## fallback): marks in `out` the place of every live shot, from `whole` (`RoomGrid.whole_places`),
## and lists each place it marks in `listed` after the `marked` there already; returns how many are
## listed then.
func _shot_places_from(grid: RoomGrid, whole: PackedByteArray, from: int, out: PackedByteArray, listed: PackedInt32Array, marked: int) -> int:
	var count: int = out.size()
	var left: int = count - marked
	if left == 0:
		return marked
	var origin: Vector2 = grid.place_origin()
	var columns: int = grid.place_columns()
	var rows: int = grid.place_rows()
	for slot in range(from, pm._high):
		if _alive[slot] == 0:
			continue
		var at: Vector2 = _pos[slot]
		var x: int = floori((at.x - origin.x) / Manager.PLACE_CELL)
		var y: int = floori((at.y - origin.y) / Manager.PLACE_CELL)
		var place: int = RoomGrid.NO_PLACE
		if x >= 0 and x < columns and y >= 0 and y < rows:
			var code: int = whole[y * columns + x]
			if code == 0:
				continue
			place = code - 1 if code != Manager.PLACE_ASK else grid.place_at(at)
		else:
			place = grid.place_at(at)
		if place >= 0 and out[place] == 0:
			out[place] = 1
			listed[marked] = place
			marked += 1
			left -= 1
			if left == 0:
				return marked
	return marked


## Puts the shot in `slot` at `at` at once, flying `velocity` (a shot that came out of a gate): no
## tail across the gap and no hits swept across it, as a blink (`move_shot` with no seconds). Its
## speed (what homing and return keep) stays. False when there is no such shot.
func pass_shot(slot: int, at: Vector2, velocity: Vector2) -> bool:
	if slot < 0 or slot >= pm._cap or _alive[slot] == 0 or _motion[slot] == Manager.MOTION_ORBIT:
		return false
	if not at.is_finite() or not velocity.is_finite():
		return false
	pm._threat_step = -1
	_base[slot] += at - _pos[slot]
	_pos[slot] = at
	_prev[slot] = at
	_vel[slot] = velocity
	_flags[slot] &= ~Manager.F_DEFERRED
	pm.draw_log.jump(slot, at)
	_home_at[slot] = Vector2.INF
	return true

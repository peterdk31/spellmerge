class_name ProjectileRows
extends Object
## The projectile manager's rows (core/projectiles/projectile_manager.gd, the header and "The global
## cap"): a shot's row written at spawn (`_write_row`, `spawn_batch`), its budget's list and the cap's drop (its
## end, `_kill` and `_expire`, is the manager's). Methods working on the manager (`pm`), whose members hold all of it.

const Manager := preload("res://core/projectiles/projectile_manager.gd")
## The step between two 32-bit floats, as a part of the number: one to two steps of any number.
const FLOAT32_STEP: float = 1.0 / 8388608.0

## Not state (core/sim/README.md): the manager, the other jobs this one calls and the manager's
## arrays it works on, each the manager's own array (shared, never a copy), linked by `link`.
const DERIVED: Array[StringName] = [&"pm", &"_job_hits", &"_job_moves", &"_pos", &"_prev", &"_vel", &"_facing", &"_life", &"_radius", &"_actor", &"_team", &"_ramp", &"_layers", &"_pierce", &"_tag", &"_motion", &"_body", &"_carrier_card_ids", &"_orbit_centre", &"_turn", &"_home_at", &"_home_range", &"_home_target", &"_seq", &"_flags", &"_bounce", &"_shield", &"_deflect", &"_span", &"_radius0", &"_growth", &"_curve_from", &"_trail", &"_trail_x", &"_trail_y", &"_curve_to", &"_curve_ease", &"_curve_speed", &"_wave", &"_wave_age", &"_base", &"_linger", &"_hold", &"_stop_at", &"_second", &"_curl", &"_freeze", &"_stick", &"_stuck_to", &"_caster_slot", &"_caster_seq", &"_caster_at", &"_state", &"_own_head", &"_own_next", &"_alive", &"_free_slots", &"_owned", &"_room_grid", &"_core", &"_look", &"_born", &"_skip_on", &"_skip_near"]

var pm: Manager = null
var _job_hits: ProjectileHits = null
var _job_moves: ProjectileMoves = null
var _pos: PackedVector2Array
var _prev: PackedVector2Array
var _vel: PackedVector2Array
var _facing: PackedVector2Array
var _life: PackedFloat32Array
var _radius: PackedFloat32Array
var _actor: PackedInt32Array
var _team: PackedInt32Array
var _ramp: PackedInt32Array
var _layers: PackedInt32Array
var _pierce: PackedInt32Array
var _tag: PackedInt64Array
var _motion: PackedByteArray
var _body: PackedByteArray
var _carrier_card_ids: Array[StringName]
var _orbit_centre: PackedVector2Array
var _turn: PackedFloat32Array
var _home_at: PackedVector2Array
var _home_range: PackedFloat32Array
var _home_target: PackedInt64Array
var _seq: PackedInt64Array
var _flags: PackedInt32Array
var _bounce: PackedInt32Array
var _shield: PackedInt32Array
var _deflect: PackedByteArray
var _span: PackedFloat32Array
var _radius0: PackedFloat32Array
var _growth: PackedFloat32Array
var _curve_from: PackedFloat32Array
var _trail: PackedByteArray
var _trail_x: PackedInt32Array
var _trail_y: PackedInt32Array
var _curve_to: PackedFloat32Array
var _curve_ease: PackedFloat32Array
var _curve_speed: PackedFloat32Array
var _wave: PackedFloat32Array
var _wave_age: PackedFloat32Array
var _base: PackedVector2Array
var _linger: PackedFloat32Array
var _hold: PackedFloat32Array
var _stop_at: PackedFloat32Array
var _second: PackedFloat32Array
var _curl: PackedFloat32Array
var _freeze: PackedFloat32Array
var _stick: PackedFloat32Array
var _stuck_to: Array
var _caster_slot: PackedInt32Array
var _caster_seq: PackedInt64Array
var _caster_at: PackedVector2Array
var _state: PackedByteArray
var _own_head: PackedInt32Array
var _own_next: PackedInt32Array
var _alive: PackedByteArray
var _free_slots: PackedInt32Array
var _owned: PackedInt32Array
var _room_grid: RoomGrid
var _core: PackedColorArray
var _look: PackedInt32Array
var _born: PackedFloat32Array
var _skip_on: PackedFloat32Array
var _skip_near: PackedFloat32Array


## Takes the manager's arrays and jobs, by the names in DERIVED: again whenever the manager's arrays
## may have been replaced (`ProjectileManager._link_jobs`).
func link(manager: Manager) -> void:
	pm = manager
	for name: StringName in DERIVED:
		if name != &"pm":
			set(name, manager.get(name))


## Whether the pool has a free slot for each of `count` new shots (`spawn_batch` makes them then).
func has_room_for(count: int) -> bool:
	return count <= pm._free_count


## Straight shots of one launch at once (a nova's ring, a fan): `velocities.size()` of them, as
## `spawn` with each velocity in turn would make them, their slots written to `slots` (sized by
## the caller, at least as long; -1 for one not made). Returns how many it handled: every one, or
## -1 when it made none because the pool has no free slot for each (at the cap a spawn drops
## another shot, which could be one of these not yet set up by the caller: spawn them one by one
## then, each set up before the next). The caster's team, ramp and budget are read once.
func spawn_batch(caster: int, origin: Vector2, velocities: PackedVector2Array, lifetime: float, radius: float, hit_layers: int, pierce: int, tag: int, slots: PackedInt32Array) -> int:
	var count: int = velocities.size()
	if not Manager.is_caster(caster) or not (lifetime > 0.0) or not origin.is_finite() or slots.size() < count:
		return -1
	if count > pm._free_count:
		return -1
	if (_room_grid.cell_at(origin) & (RoomGrid.BUILT_CELL if pm.crosses_void(caster) else Manager.ROOM_CELL)) != 0:
		# Born inside a room wall, as `_spawn_row`: each counts as ended, none takes a slot.
		pm.wall_hits += count
		for n in count:
			slots[n] = -1
		return count
	var table: Manager.ActorsScript = pm.actors if pm.actors != null else pm._auto_actors
	if table == null or not is_instance_valid(table):
		table = pm.actor_table()
	var team: int = Manager.ActorsScript.NONE
	var ramp: int = Manager.ActorsScript.NONE
	var budget: int = Manager.ActorsScript.SHARED
	if table != null and table.is_open(caster):
		team = table.team_of(caster)
		ramp = table.ramp_of(caster)
		budget = table.budget_of(caster)
	# What they share, asked once: what they hit, their group and whether they cross the void.
	var layers: int = pm.hits_of(caster, hit_layers)
	var group: int = Manager.group_of(caster, tag)
	var flags: int = _flags_of(caster, Manager.MOTION_STRAIGHT)
	if pm._kernel_births:
		pm.draw_log.make_room(count)
		if pm._kernel.call(&"spawn_rows", pm, caster, origin, velocities, lifetime, radius, layers, pierce, tag, team, ramp, budget, group, flags, slots) == count:
			return count
	_gd_spawn_rows(caster, origin, velocities, lifetime, radius, layers, pierce, tag, team, ramp, budget, group, flags, slots)
	return count


## `spawn_batch`'s rows: a straight shot for each of `velocities`, its slot into `slots` (-1 for a
## velocity that is not finite), the pool having a free slot for each. The native kernel's
## `spawn_rows` (native/src/shot_births.cpp) is this with `_write_row`, to the bit
## (tests/core/test_native_births.gd).
func _gd_spawn_rows(caster: int, origin: Vector2, velocities: PackedVector2Array, lifetime: float, radius: float, layers: int, pierce: int, tag: int, team: int, ramp: int, budget: int, group: int, flags: int, slots: PackedInt32Array) -> void:
	for n in velocities.size():
		var velocity: Vector2 = velocities[n]
		if not velocity.is_finite():
			slots[n] = -1
			continue
		pm._free_count -= 1
		var slot: int = _free_slots[pm._free_count]
		_write_row(slot, caster, origin, velocity, lifetime, radius, layers, pierce, tag, Manager.MOTION_STRAIGHT, team, ramp, budget, group, flags)
		slots[n] = slot


## The flags (`Manager.F_*`) a shot of the actor `caster` of this `motion` is born with.
func _flags_of(caster: int, motion: int) -> int:
	return (Manager.F_QUAD if motion == Manager.MOTION_STILL else 0) | (Manager.F_VOID if pm.crosses_void(caster) else 0)


## The birth kept for a shot born at the clock `now`: `now` as `_born` holds it (32 bits), rounded down,
## never up. Rounded up it is after the clock, and the shot, drawn before the next step, has an age
## below 0, which its still clock (`still_code`) tells as long placed: a pool lay whole on the floor for the
## frame it was cast in, and a rune stood armed (the owner's report, 2026-12-23).
static func born_at(now: float) -> float:
	# A Vector2 holds 32 bits, as the packed array does, and allocates nothing.
	var kept: float = Vector2(now, 0.0).x
	return kept if kept <= now else now - now * FLOAT32_STEP


## Write a new shot into the free `slot` (taken off the free list by the caller), with the
## caster's `team`, `ramp` and `budget` as the actor table gave them, what it hits (`layers`, less
## what its caster passes through: `Manager.hits_of`, run loop RL7c, kept with the shot as it was
## cast), its `group` (`Manager.group_of`) and its `flags` (`_flags_of`). Change it and
## the native `spawn_rows` changes with it (`_gd_spawn_rows`).
func _write_row(slot: int, caster: int, origin: Vector2, velocity: Vector2, lifetime: float, radius: float, layers: int, pierce: int, tag: int, motion: int, team: int, ramp: int, budget: int, group: int, flags: int) -> void:
	_pos[slot] = origin
	_prev[slot] = origin
	_vel[slot] = velocity if motion == Manager.MOTION_STRAIGHT else Vector2.ZERO
	_motion[slot] = motion
	_body[slot] = 0
	_carrier_card_ids[slot] = &""
	_turn[slot] = 0.0
	_home_at[slot] = Vector2.INF
	_home_range[slot] = 0.0
	_home_target[slot] = 0
	_life[slot] = lifetime
	_radius[slot] = maxf(radius, 0.0)
	_actor[slot] = caster
	_team[slot] = team
	_ramp[slot] = ramp
	_layers[slot] = layers
	_pierce[slot] = maxi(pierce, 0)
	_tag[slot] = tag
	_core[slot] = Color.WHITE
	_look[slot] = 0
	_born[slot] = born_at(pm.sim_time)
	_seq[slot] = pm._next_seq
	pm._next_seq += 1
	# Its tail (with the tails off) starts where it does, from a phase of its own.
	pm.draw_log.born(slot, origin, _seq[slot])
	_trail[slot] = 0
	pm._join_group(slot, group)
	_skip_on[slot] = 0.0
	_skip_near[slot] = 0.0
	_flags[slot] = flags
	_facing[slot] = Vector2.ZERO
	_bounce[slot] = 0
	_shield[slot] = 0
	_deflect[slot] = 0
	_span[slot] = lifetime
	_radius0[slot] = maxf(radius, 0.0)
	_growth[slot] = 1.0
	_curve_from[slot] = 1.0
	_curve_to[slot] = 1.0
	_curve_ease[slot] = 1.0
	_curve_speed[slot] = 0.0
	_wave[slot] = 0.0
	_wave_age[slot] = 0.0
	_linger[slot] = 0.0
	_hold[slot] = -1.0
	_stop_at[slot] = 0.5
	_second[slot] = 0.0
	_curl[slot] = 0.0
	_freeze[slot] = 0.0
	_stick[slot] = 0.0
	_stuck_to[slot] = null
	_base[slot] = origin
	_caster_slot[slot] = Manager.CASTER_BODY
	_caster_at[slot] = Vector2.INF
	_job_moves._drop_moves(slot)
	_job_hits._forget_all(slot)
	_orbit_centre[slot] = Vector2.INF
	pm._threat_step = -1
	_state[slot] = Manager.S_IDLE
	_alive[slot] = 1
	pm._count += 1
	pm._join_budget(slot, budget)
	if slot >= pm._high:
		pm._high = slot + 1
		if pm._high > pm._slots_used:
			pm._slots_used = pm._high


# --- What a launch's shots share -----------------------------------------------------------
# A launch is set up row by row in one call each: a trigger's payloads make a hundred and fifty shots
# a tick, and a call a shot for each of these was as much as making them. Each does what the
# manager's setter for one shot does.

## See `ProjectileManager.set_trails`.
func set_trails(slots: PackedInt32Array, count: int) -> void:
	for n in count:
		var slot: int = slots[n]
		if slot < 0 or _alive[slot] == 0:
			continue
		if _trail[slot] == 0:
			_trail_x[slot] = Manager.TRAIL_NONE
			_trail_y[slot] = Manager.TRAIL_NONE
		_trail[slot] = 1


## See `ProjectileManager.set_speed_curves`.
func set_speed_curves(slots: PackedInt32Array, count: int, curve: Vector3) -> void:
	if not curve.is_finite() or not (curve.x > 0.0) or not (curve.y >= 0.0) or not (curve.z > 0.0):
		return
	for n in count:
		var slot: int = slots[n]
		if slot < 0 or not pm._moves(slot):
			continue
		_curve_from[slot] = curve.x
		_curve_to[slot] = curve.y
		_curve_ease[slot] = curve.z
		if _motion[slot] == Manager.MOTION_ORBIT:
			# Its speed (`set_orbit`) stays; the orbit pass reads the curve.
			continue
		_curve_speed[slot] = _vel[slot].length()
		_vel[slot] = _vel[slot] * _curve_from[slot]
		_job_moves._join(slot, Manager.B_CURVE)


## See `ProjectileManager.set_caster_shots`.
func set_caster_shots(slots: PackedInt32Array, count: int, caster: int) -> void:
	if caster < 0 or caster >= pm._cap or _alive[caster] == 0:
		return
	var seq: int = _seq[caster]
	var at: Vector2 = _pos[caster]
	for n in count:
		var slot: int = slots[n]
		if slot < 0 or _alive[slot] == 0 or slot == caster:
			continue
		_caster_slot[slot] = caster
		_caster_seq[slot] = seq
		_caster_at[slot] = at


## See `ProjectileManager.set_caster_places`.
func set_caster_places(slots: PackedInt32Array, count: int) -> void:
	for n in count:
		var slot: int = slots[n]
		if slot < 0 or _alive[slot] == 0 or _caster_slot[slot] != Manager.CASTER_BODY:
			continue
		_caster_slot[slot] = Manager.CASTER_POINT
		_caster_at[slot] = _pos[slot]


## Remove, quietly (no event, no `shot_ended`), every shot carrying `tag`. Returns how
## many. For the spell runtime, when a tag is revoked. Walks the pool: not for every frame.
func remove_by_tag(tag: int) -> int:
	var removed: int = 0
	for slot in pm._high:
		if _alive[slot] != 0 and _tag[slot] == tag:
			pm._kill(slot, false)
			removed += 1
	return removed


## End, where it is and with no end point (as `ProjectileManager.swallow`: only its spell is told its
## shot ended, `shot_ended`), every shot of the actor `actor`. Returns how many. For the spell runtime
## (`Spells.clear_air`), not in the shots' own step. Walks the pool: not for every frame. With a
## `shatter` the drawing is told of each, to break it outwards from `from` (`ShotBreaks`).
func remove_by_actor(actor: int, shatter: ShotShatter = null, from: Vector2 = Vector2.ZERO) -> int:
	var removed: int = 0
	for slot in pm._high:
		if _alive[slot] != 0 and _actor[slot] == actor:
			if shatter != null:
				pm.breaks.tell(pm, slot, from, shatter)
			pm._end_tail(slot, _pos[slot])
			pm._kill(slot)
			removed += 1
	return removed


## End, as `remove_by_actor` does, every spell's shot in `area` (world pixels) that is not the wizards' or the world's
## and of whose tag `left` says that who cast it is gone. A shot turned back is its new owner's. Returns how many. For `Spells.clear_left`.
func remove_left(area: Rect2, left: Callable, shatter: ShotShatter = null, from: Vector2 = Vector2.ZERO) -> int:
	# (A payload fired once its caster was gone has no team: NONE.)
	return _remove_against(area, Manager.ActorsScript.TEAM_WIZARDS, left, shatter, from).size()


## End, as `remove_by_actor` does, every spell's shot in `area` (world pixels) that is neither `team`'s nor the world's (a
## trap's), whoever cast it. Returns their slots, each still with its shot's birth (`get_seq_of`) until a shot is born there. For `Spells.break_shots`.
func remove_against(area: Rect2, team: int, shatter: ShotShatter = null, from: Vector2 = Vector2.ZERO) -> PackedInt32Array:
	return _remove_against(area, team, Callable(), shatter, from)


func _remove_against(area: Rect2, team: int, only: Callable, shatter: ShotShatter, from: Vector2) -> PackedInt32Array:
	var removed := PackedInt32Array()
	for slot in pm._high:
		if _alive[slot] == 0 or not area.has_point(_pos[slot]) or not SpellTag.is_spell_tag(_tag[slot]):
			continue
		if _team[slot] == team or _team[slot] == Manager.ActorsScript.TEAM_WORLD or (only.is_valid() and not only.call(_tag[slot])):
			continue
		if shatter != null:
			pm.breaks.tell(pm, slot, from, shatter)
		pm._end_tail(slot, _pos[slot])
		pm._kill(slot)
		removed.append(slot)
	return removed


## Make room: drop the oldest projectile of the budget with the most (the shared one on a tie,
## so the seats keep theirs).
func _drop_one() -> void:
	var richest: int = Manager.ActorsScript.SHARED
	for i in Manager.ActorsScript.SHARED:
		if _owned[i] > _owned[richest]:
			richest = i
	# Its oldest living shot: one its hits spent this pass ends anyway, and its slot is held
	# for its hit (`_take_back_slot` gave up the ones it could).
	var slot: int = _own_head[richest]
	while slot >= 0 and (_flags[slot] & Manager.F_SPENT) != 0 and _own_next[slot] >= 0:
		slot = _own_next[slot]
	pm._freeing_now = true
	pm._kill(slot)
	pm._freeing_now = false
	pm.dropped += 1

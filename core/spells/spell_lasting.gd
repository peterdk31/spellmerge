class_name SpellLasting
extends Object
## The carriers that last (core/spells/spells.gd): each carrier with a timer or a nearness trigger
## is a row (`_lc_*`), followed where its shot, row or body is now (`_lc_where`), its timer ticked
## and its payload fired (`_step_live`, `_lc_fire`). Methods working on the runtime (`rt`), whose
## members hold all of it (core/README.md, "The spell runtime").

const Runtime := preload("res://core/spells/spells.gd")

## The carriers whose `on near` is armed as it is cast (`_lc_join`), not once its caster has stepped
## away (`_lc_near`): an attached one stays on its caster, and a wave (a pulse) is round the point it
## is cast at, its caster's body when the caster casts it, and over before they could step out of
## it (the owner, 2026-12-14: "Arm at once on a pulse"; its bolt may hit a caster standing there).
const NEAR_ARMED_AT_ONCE: int = CarrierTraits.ATTACHED | CarrierTraits.WAVE | CarrierTraits.SHUTS

## The trigger a totem's row names (`_lc_trigger`; no trigger of its spell): its rhythm, which casts
## the whole spell from the totem's body every `Totem.gap` seconds (worked out from the spell each
## time, so the row keeps nothing more: `_lc_clock` is the seconds to its next cast).
const TOTEM_ROW: int = -2

## Not state (core/sim/README.md): the runtime, the other jobs this one calls and the runtime's
## arrays it works on, each the runtime's own (shared, never a copy), linked by `link`.
const DERIVED: Array[StringName] = [&"rt", &"_job_fires", &"_job_launches", &"_profiles", &"_lc_trigger", &"_lc_tag", &"_lc_kind", &"_lc_ref", &"_lc_seq", &"_lc_tied", &"_lc_left", &"_lc_clock", &"_lc_at", &"_lc_way", &"_lc_team", &"_lc_armed", &"_aim_dir", &"_aim_seen"]

var rt: Runtime = null
var _job_fires: SpellFires = null
var _job_launches: SpellLaunches = null
var _profiles: Dictionary
var _lc_trigger: PackedInt32Array
var _lc_tag: PackedInt64Array
var _lc_kind: PackedInt32Array
var _lc_ref: PackedInt32Array
var _lc_seq: PackedInt64Array
var _lc_tied: PackedByteArray
var _lc_left: PackedFloat32Array
var _lc_clock: PackedFloat32Array
var _lc_at: PackedVector2Array
var _lc_way: PackedVector2Array
var _lc_team: PackedInt32Array
var _lc_armed: PackedByteArray
var _aim_dir: PackedVector2Array
var _aim_seen: PackedByteArray


## Takes the runtime's arrays and jobs, by the names in DERIVED: again whenever the runtime's
## arrays may have been replaced (`SpellRuntime._link_jobs`).
func link(runtime: Runtime) -> void:
	rt = runtime
	for name: StringName in DERIVED:
		if name != &"rt":
			set(name, runtime.get(name))


## Lists a carrier of `tag` that lasts, once for each trigger of `TriggerBase.LIVE` it has (see
## `_lc_tag`): `kind` and `ref` (with `seq`, the row's birth) say where it is, `tied` that it ends
## with that row, else it lives `life` seconds; `at` is where it starts and `way` its way.
func _lc_join(spell: CompiledSpell, tag: int, kind: int, ref: int, seq: int, tied: bool, life: float, at: Vector2, way: Vector2) -> void:
	for t in spell.triggers.size():
		var trigger: CompiledSpell.Trigger = spell.triggers[t]
		if TriggerBase.LIVE.has(trigger.event):
			_lc_join_one(t, trigger.interval, tag, kind, ref, seq, tied, life, at, way)
			if trigger.event == TriggerBase.Event.NEAR:
				# On near looks at once, but it is armed only once its caster has been out of its
				# arming distance (`_lc_near`; the owner, 2026-12-14), so a foe near the caster's
				# hands does not set it off as it is cast. A carrier that stays on its caster
				# (`CarrierTraits.ATTACHED`: a swing, a dash) is armed from the start: its caster
				# never leaves it, so it would never fire. So is a pulse, and a bell, which shuts its
				# caster in with it (`NEAR_ARMED_AT_ONCE`).
				var row: int = rt._lc_count - 1
				_lc_clock[row] = 0.0
				_lc_armed[row] = 1 if spell.has_trait(NEAR_ARMED_AT_ONCE) else 0


## Lists a totem of `tag` standing on the actor `body`, asked for under `key` (`Totem`): one row,
## its rhythm (TOTEM_ROW), living `life` seconds or until its entity ends (`_lc_leave_key`), its first
## cast `gap` seconds from now.
func _lc_join_totem(tag: int, body: int, key: int, life: float, at: Vector2, way: Vector2, gap: float) -> void:
	_lc_join_one(TOTEM_ROW, gap, tag, Runtime.LC_ACTOR, body, key, false, life, at, way)
	_lc_clock[rt._lc_count - 1] = gap


## How many entries `_lc_join` lists for one carrier of `spell`: its triggers of
## `TriggerBase.LIVE`.
static func _lc_rows(spell: CompiledSpell) -> int:
	var rows: int = 0
	for trigger in spell.triggers:
		if TriggerBase.LIVE.has(trigger.event):
			rows += 1
	return rows


func _lc_join_one(trigger: int, interval: float, tag: int, kind: int, ref: int, seq: int, tied: bool, life: float, at: Vector2, way: Vector2) -> void:
	if rt._lc_count == _lc_tag.size():
		_lc_grow(rt._lc_count * 2)
	var i: int = rt._lc_count
	rt._lc_count += 1
	_lc_trigger[i] = trigger
	_lc_tag[i] = tag
	_lc_kind[i] = kind
	_lc_ref[i] = ref
	_lc_seq[i] = seq
	_lc_tied[i] = 1 if tied else 0
	_lc_left[i] = INF if tied else life
	_lc_clock[i] = Runtime.first_tick(interval, life)
	_lc_at[i] = at
	_lc_way[i] = way.normalized() if way.is_finite() and not way.is_zero_approx() else Vector2.RIGHT
	_lc_team[i] = rt._team(SpellTag.caster_of(tag))
	_lc_armed[i] = 1


func _lc_grow(size: int) -> void:
	_lc_trigger.resize(size)
	_lc_tag.resize(size)
	_lc_kind.resize(size)
	_lc_ref.resize(size)
	_lc_seq.resize(size)
	_lc_tied.resize(size)
	_lc_left.resize(size)
	_lc_clock.resize(size)
	_lc_at.resize(size)
	_lc_way.resize(size)
	_lc_team.resize(size)
	_lc_armed.resize(size)


## The rows of `from`'s carrier are `to`'s now (`SpellGenerations.change_infusions`): their entries go on
## under it, each trigger's clock as it was.
func _lc_change_tag(from: int, to: int) -> void:
	for i in rt._lc_count:
		if _lc_tag[i] == from and _lc_kind[i] == Runtime.LC_ROW:
			_lc_tag[i] = to


## Takes live carrier `i` off the list (the last one takes its place).
func _lc_remove(i: int) -> void:
	rt._lc_count -= 1
	_lc_trigger[i] = _lc_trigger[rt._lc_count]
	_lc_tag[i] = _lc_tag[rt._lc_count]
	_lc_kind[i] = _lc_kind[rt._lc_count]
	_lc_ref[i] = _lc_ref[rt._lc_count]
	_lc_seq[i] = _lc_seq[rt._lc_count]
	_lc_tied[i] = _lc_tied[rt._lc_count]
	_lc_left[i] = _lc_left[rt._lc_count]
	_lc_clock[i] = _lc_clock[rt._lc_count]
	_lc_at[i] = _lc_at[rt._lc_count]
	_lc_way[i] = _lc_way[rt._lc_count]
	_lc_team[i] = _lc_team[rt._lc_count]
	_lc_armed[i] = _lc_armed[rt._lc_count]


## A carrier of `tag` that is not tied to a row ended (an entity): one of its entries leaves, or
## with `every` all of them (its build was revoked).
func _lc_leave(tag: int, every: bool) -> void:
	# One carrier is listed once per trigger of `TriggerBase.LIVE` (`_lc_join`).
	var spell: CompiledSpell = _profiles.get(tag)
	var left: int = maxi(_lc_rows(spell), 1) if spell != null else 1
	var i: int = rt._lc_count - 1
	while i >= 0:
		if _lc_tag[i] == tag and _lc_tied[i] == 0:
			_lc_remove(i)
			left -= 1
			if not every and left <= 0:
				return
		i -= 1


## Every live carrier of `actor`'s cards leaves (`Spells.clear_air`).
func _lc_leave_actor(actor: int) -> void:
	for i in range(rt._lc_count - 1, -1, -1):
		if SpellTag.caster_of(_lc_tag[i]) == actor:
			_lc_remove(i)


## The entity with `key` (`entity_key`) of `tag` ended: its entries leave, and no other entity's
## of that tag (each totem is its own body).
func _lc_leave_key(tag: int, key: int) -> void:
	var i: int = rt._lc_count - 1
	while i >= 0:
		if _lc_tag[i] == tag and _lc_tied[i] == 0 and _lc_seq[i] == key and (_lc_kind[i] == Runtime.LC_ACTOR or _lc_kind[i] == Runtime.LC_POINT):
			_lc_remove(i)
		i -= 1


## Where live carrier `i` is now, or `Vector2.INF` when the row it follows is gone.
func _lc_where(i: int) -> Vector2:
	var projectiles: Runtime.ProjectilesScript = rt.projectiles
	var ref: int = _lc_ref[i]
	match _lc_kind[i]:
		Runtime.LC_SLOT:
			return projectiles.get_position_of(ref) if projectiles.get_seq_of(ref) == _lc_seq[i] else Vector2.INF
		Runtime.LC_ROW:
			var spell: CompiledSpell = _profiles.get(_lc_tag[i])
			return _job_launches._carrier_of(spell).tip_of(ref, _lc_seq[i]) if spell != null else Vector2.INF
		Runtime.LC_ACTOR:
			return projectiles.get_anchor(ref)
	return _lc_at[i]


## Whether the time of live carrier `i` stands still (`StoppedTime`): its shot's, by whose that is now, else its
## caster's.
func _stands(i: int) -> bool:
	var ref: int = _lc_ref[i]
	if _lc_kind[i] == Runtime.LC_SLOT and rt.projectiles.get_seq_of(ref) == _lc_seq[i]:
		return rt.projectiles.stands_still(ref)
	return rt.stands(SpellTag.caster_of(_lc_tag[i]))


## Runs the live carriers on by `delta`: each that ended leaves the list, each timer whose clock
## runs out fires its payload from where its carrier is. Payloads may list more carriers; they
## run from this step on.
func _step_live(delta: float) -> void:
	var i: int = 0
	while i < rt._lc_count:
		if _stands(i):
			i += 1
			continue
		var spell: CompiledSpell = _profiles.get(_lc_tag[i])
		var at: Vector2 = _lc_where(i)
		_lc_left[i] -= delta
		if spell == null or _lc_left[i] <= 0.0 or (_lc_tied[i] == 1 and not at.is_finite()):
			_lc_remove(i)
			continue
		if at.is_finite():
			_lc_at[i] = at
		var trigger: CompiledSpell.Trigger = _lc_trigger_of(i, spell)
		if _lc_trigger[i] == TOTEM_ROW:
			# Totem: it casts the whole spell from its body each time its gap runs out.
			_lc_clock[i] -= delta
			if _lc_clock[i] <= 0.0 and at.is_finite():
				_lc_clock[i] += Totem.gap(spell)
				_lc_totem(i, spell)
		elif trigger != null and trigger.event == TriggerBase.Event.TIMER:
			_lc_clock[i] -= delta
			if _lc_clock[i] <= 0.0:
				_lc_clock[i] += trigger.interval
				# The tick was its payload's wind-up: it leaves now.
				_lc_fire(i, trigger.payload, _lc_at[i], true)
		elif trigger != null and trigger.event == TriggerBase.Event.NEAR:
			_lc_clock[i] -= delta
			if _lc_clock[i] <= 0.0:
				_lc_near(i, trigger)
		i += 1


## `on near` of live carrier `i`, due to look. Until it is armed it only looks for its caster: it
## arms, for good, the first time its caster's body (`get_anchor`, its centre) is farther from it
## than its reach or SpellLimits.NEAR_ARM_DISTANCE, whichever is less, or once that caster has no
## body (the owner, 2026-12-14: never set off at the caster's hands as it is cast; a rune at the
## caster's feet arms as they step away; a carrier of NEAR_ARMED_AT_ONCE is armed from the start,
## `_lc_join`). Armed, the nearest foe of its caster within its payload's reach sets it off, and its
## payload winds up and fires from the carrier toward that foe; it waits its interval (the payload's
## wind-up, the time over carried as a timer's) before it can fire again. With no foe near it looks again SpellLimits.NEAR_LOOK_AGAIN later (paced, never
## dropped: rule 5), so many waiting mines cost a look each every few steps, not every step. Its
## foes are its caster's (`Actors.is_foe`), by the team it had when it joined once that caster is
## gone: a dead imp's mine still spares its pack.
func _lc_near(i: int, trigger: CompiledSpell.Trigger) -> void:
	if (_profiles[_lc_tag[i]] as CompiledSpell).has_trait(CarrierTraits.UNDER):
		# Nothing is near what is under the ground (`TriggerBase.NEEDS`).
		_lc_clock[i] = SpellLimits.NEAR_LOOK_AGAIN
		return
	var projectiles: Runtime.ProjectilesScript = rt.projectiles
	var caster: int = _lc_actor(i)
	var at: Vector2 = _lc_at[i]
	if _lc_armed[i] == 0:
		var body: Vector2 = projectiles.get_anchor(caster)
		var arm: float = minf(trigger.reach, SpellLimits.NEAR_ARM_DISTANCE)
		if body.is_finite() and body.distance_squared_to(at) <= arm * arm:
			_lc_clock[i] = SpellLimits.NEAR_LOOK_AGAIN
			return
		_lc_armed[i] = 1
	var team: int = rt._team(caster)
	if team == Runtime.ActorsScript.NONE:
		# It fell: its shot is still its team's, turned or not.
		var shot: int = _lc_shot(i)
		team = projectiles.get_team_of(shot) if shot >= 0 else _lc_team[i]
	var foe: Node2D = projectiles.nearest_target(at, trigger.reach, projectiles.hits_of(caster), null, null, team)
	if foe == null:
		_lc_clock[i] = SpellLimits.NEAR_LOOK_AGAIN
		return
	_lc_clock[i] += trigger.interval
	var toward: Vector2 = projectiles.nearest_point - at
	_lc_fire(i, trigger.payload, at, false, null, toward if not toward.is_zero_approx() else Vector2.ZERO)


## Whose live carrier `i` is: its shot's owner now (one that was turned back is its turner's, and so is what it sets
## off, as with `on hit`), else who cast it.
func _lc_actor(i: int) -> int:
	var shot: int = _lc_shot(i)
	return rt.projectiles.get_actor_of(shot) if shot >= 0 else SpellTag.caster_of(_lc_tag[i])


## The slot of the shot row `i` rides, -1 where it rides none or that one is gone.
func _lc_shot(i: int) -> int:
	var ref: int = _lc_ref[i]
	if _lc_kind[i] == Runtime.LC_SLOT and rt.projectiles.is_alive(ref) and rt.projectiles.get_seq_of(ref) == _lc_seq[i]:
		return ref
	return -1


## Fires the payload of live carrier `i` from `from`, along its row's own way when its carrier
## gives one (`Carrier.tip_way`), else `aim` when given (`on near`: toward the foe), else its way where it is: a shot's own (`_heading`); on an actor's body (a dash, a totem) the way that actor aims now; else outward from
## its caster's body through it; else its `_lc_way`. Its shot casts the payload while it flies, an
## actor's body while it is there (owner, 2026-11-06), else the point does.
func _lc_fire(i: int, payload: CompiledGroup, from: Vector2, wound: bool = false, source: Node = null, aim: Vector2 = Vector2.ZERO) -> void:
	var projectiles: Runtime.ProjectilesScript = rt.projectiles
	var spell: CompiledSpell = _profiles.get(_lc_tag[i])
	if spell == null:
		return
	var tag: int = _lc_tag[i]
	var actor: int = _lc_actor(i)
	var at: Vector2 = _lc_at[i]
	var slot: int = _lc_ref[i]
	if _lc_kind[i] != Runtime.LC_SLOT or not projectiles.is_alive(slot) or projectiles.get_seq_of(slot) != _lc_seq[i]:
		slot = -1
	var way: Vector2 = _lc_way[i]
	var caster: int = slot if slot >= 0 else Runtime.CASTER_POINT
	if slot >= 0:
		way = _job_launches._heading(spell, slot, at, actor)
	elif _lc_kind[i] == Runtime.LC_ACTOR:
		# An actor's body (a wizard's dash, a totem): the way that actor aims now.
		var body: int = _lc_ref[i]
		caster = Runtime.body_caster(body)
		# A body that went down has its aim cleared (INF, `clear_aim`): its way stays as it was.
		if body >= 0 and body < Runtime.ACTORS and _aim_seen[body] != 0 and _aim_dir[body].is_finite():
			way = _aim_dir[body]
	else:
		var body: Vector2 = projectiles.get_anchor(actor)
		if body.is_finite() and not (at - body).is_zero_approx():
			way = (at - body).normalized()
	if not aim.is_zero_approx():
		way = aim.normalized()
	if _lc_kind[i] == Runtime.LC_ROW:
		# A row may say its own way (a swing's or a flail's: outward from the hand through its head).
		var own: Vector2 = _job_launches._carrier_of(spell).tip_way(_lc_ref[i], _lc_seq[i])
		if own.is_finite() and not own.is_zero_approx():
			way = own
	_job_fires._fire_payload(payload, tag, actor, from, way, source, caster, wound)


## The totem of live carrier `i` (TOTEM_ROW) casts `spell` from its body along the way its body
## aims now (its controller aims it at the nearest foe), else the way it was planted (`Totem.cast`).
func _lc_totem(i: int, spell: CompiledSpell) -> void:
	var body: int = _lc_ref[i]
	var way: Vector2 = _lc_way[i]
	if body >= 0 and body < Runtime.ACTORS and _aim_seen[body] != 0 and _aim_dir[body].is_finite():
		way = _aim_dir[body]
	(rt._carriers.get(Totem.KIND) as Totem).cast(spell, _lc_tag[i], body, _lc_at[i], way)


## The trigger live carrier `i` fires, or null.
func _lc_trigger_of(i: int, spell: CompiledSpell) -> CompiledSpell.Trigger:
	var t: int = _lc_trigger[i]
	return spell.triggers[t] if spell != null and t >= 0 and t < spell.triggers.size() else null


## Brings live carrier `i`'s place up to date (`_lc_at`) for an event it fires now (a hurt, a
## recast); false when it follows a row that is gone (`tied`), so it fires nothing.
func _lc_follow(i: int) -> bool:
	var at: Vector2 = _lc_where(i)
	if at.is_finite():
		_lc_at[i] = at
		return true
	return _lc_tied[i] == 0

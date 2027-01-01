class_name SpellCasts
extends Object
## A staff's cast (core/spells/spells.gd): `cast_staff`, `press_staff` and `recast_staff`, the
## wind-up and wind-down, the cooldown, the cast that comes next and what it would do
## (`next_cast_*`, `cast_ready`), and a caster opened, closed and its room left. Methods working on
## the runtime (`rt`), whose members hold all of it (core/README.md, "The spell runtime").

const Runtime := preload("res://core/spells/spells.gd")

## Not state (core/sim/README.md): the runtime, the other jobs this one calls and the runtime's
## arrays it works on, each the runtime's own (shared, never a copy), linked by `link`.
const DERIVED: Array[StringName] = [&"rt", &"_job_fires", &"_job_generations", &"_job_lasting", &"_job_launches", &"_current", &"_installed", &"_cursor", &"_hold_tags", &"_last_carrier_card", &"_last_cast", &"_hold_mana", &"_profiles", &"_cooldown", &"_wind_due", &"_wind_walk", &"_wind_origin", &"_wind_dir", &"_lc_tag", &"_lc_at", &"_cast_count", &"_pour_until", &"_cast_turn", &"_cast_back", &"_walk_turn", &"_aim_origin", &"_aim_dir", &"_aim_seen", &"_aim_pivot", &"_ring", &"_open_ring", &"_open_builds"]

var rt: Runtime = null
var _job_fires: SpellFires = null
var _job_generations: SpellGenerations = null
var _job_lasting: SpellLasting = null
var _job_launches: SpellLaunches = null
var _current: PackedInt32Array
var _installed: Array[CompiledStaff]
var _cursor: PackedInt32Array
var _hold_tags: Array[PackedInt64Array]
var _last_carrier_card: Array[StringName]
var _last_cast: Array[CompiledCast]
var _hold_mana: PackedFloat32Array
var _profiles: Dictionary
var _cooldown: PackedFloat32Array
var _wind_due: PackedFloat64Array
var _wind_walk: PackedFloat32Array
var _wind_origin: PackedVector2Array
var _wind_dir: PackedVector2Array
var _lc_tag: PackedInt64Array
var _lc_at: PackedVector2Array
var _cast_count: PackedInt32Array
var _pour_until: PackedFloat64Array
var _cast_turn: PackedFloat32Array
var _cast_back: PackedByteArray
var _walk_turn: PackedFloat32Array
var _aim_origin: PackedVector2Array
var _aim_dir: PackedVector2Array
var _aim_seen: PackedByteArray
var _aim_pivot: PackedVector2Array
var _ring: PackedInt32Array
var _open_ring: PackedInt32Array
var _open_builds: PackedInt32Array


## Takes the runtime's arrays and jobs, by the names in DERIVED: again whenever the runtime's
## arrays may have been replaced (`SpellRuntime._link_jobs`).
func link(runtime: Runtime) -> void:
	rt = runtime
	for name: StringName in DERIVED:
		if name != &"rt":
			set(name, runtime.get(name))


## This actor's staff `slot` may cast again in no less than `seconds` (items I7: a staff put on a
## hand is drawn, and waits its own cooldown, so moving staffs between hands skips no delay).
func hold_staff(actor: int, slot: int, seconds: float) -> void:
	if not _in_range(actor, slot) or not is_finite(seconds) or seconds <= 0.0:
		return
	var index: int = actor * SpellLimits.STAFFS + slot
	_cooldown[index] = maxf(_cooldown[index], seconds)
	rt._cooldown_rows = maxi(rt._cooldown_rows, index + 1)


## This actor's staff `slot` may cast at once: no cooldown left (boss plan OB14: a boss's phase's
## staffs start ready). A cast it winds up is left to leave.
func ready_staff(actor: int, slot: int) -> void:
	if _in_range(actor, slot) and _wind_due[actor * SpellLimits.STAFFS + slot] == INF:
		_cooldown[actor * SpellLimits.STAFFS + slot] = 0.0


## Fires the next cast of this actor's staff from `origin` along `direction`. `mana` is what
## the caster has. Returns the mana spent (0.0 or more) when it fired, or `REFUSED` when it did
## not (nothing built, still in its delay, no cast left its mana pays, no direction, or every shot
## starting inside a wall); the caller then takes that much mana and reads no field. A cast the
## mana does not pay is skipped (docs/milestones/cast-timing.md, T3): the press fires the first
## one after it that it pays, up to the cycle's end; with none, the cycle ends (its cooldown runs,
## `cast_fizzled`) and nothing is paid. A refused cast changes nothing else, except that a cast
## with nothing in it (every card wasted) still moves the staff on, so it never sticks there.
##
## While the staff has sustained (`hold`) carriers on, a cast switches them all off instead,
## frees their reservation and returns 0.0. The caller decides which presses may do that (a
## held button should not switch on and off again and again).
##
## A held cast (this, not `press_staff`) of a carrier that pours on when held (`Carrier.pours_held`:
## a spray) that follows on from such a cast (by when the staff is ready again and `POUR_GRACE`)
## skips its staff's wind-up: an enemy telegraphs its spray
## once, then pours it while it holds the button (its cards' own wind-up stays; a player's staff has
## none). A held swing still winds up every time.
##
## `walk` is the way the caster's body walks (zero when it stands): a move it casts itself (a dash,
## a teleport: `CarrierTraits.MOVEMENT`) takes that way in place of `direction` (`CarrierMove`; staffs A6a, kept
## by the owner in R4 F1, teleport too since 2026-11-08).
##
## A body in the air casts nothing (`Runtime.body_in_air`; the owner, 2026-12-01): its cast is
## refused as one still in its delay is, nothing paid and the staff left on that card. Its Caster
## keeps the press and makes it once the body has landed (`Caster.cast`).
func cast_staff(actor: int, staff: int, origin: Vector2, direction: Vector2, mana: float, walk: Vector2 = Vector2.ZERO) -> float:
	var _clock: float = rt._clock
	if rt.projectiles == null or not _in_range(actor, staff) or not origin.is_finite():
		return Runtime.REFUSED
	if rt.body_in_air(actor):
		return Runtime.REFUSED
	if not direction.is_finite() or direction.is_zero_approx():
		return Runtime.REFUSED
	var index: int = actor * SpellLimits.STAFFS + staff
	var compiled: CompiledStaff = _installed[index]
	if compiled == null or compiled.is_empty() or _cooldown[index] > 0.0 or _wind_due[index] != INF:
		return Runtime.REFUSED
	if not _hold_tags[index].is_empty():
		# The switch-off press frees the staff at once (docs/milestones/cast-timing.md).
		_job_generations._release_hold(index)
		return 0.0
	# A cast the staff cannot pay is skipped (docs/milestones/cast-timing.md, T3): the press fires
	# the first one after it that it can, up to the cycle's end. With none, the cycle ends there:
	# its cooldown runs, nothing leaves and nothing is paid.
	var firing: int = _firing_cast(index, mana)
	if firing < 0:
		_cursor[index] = 0
		_cooldown[index] = compiled.staff.cooldown if compiled.staff != null else 0.0
		rt._cooldown_rows = maxi(rt._cooldown_rows, index + 1)
		if rt.events != null:
			rt.events.cast_fizzled.emit(actor, staff)
		return Runtime.REFUSED
	_cursor[index] = firing
	var cast: CompiledCast = compiled.casts[firing]
	var aim: Vector2 = direction.normalized()
	var turn: float = DMath.angle_to(aim, walk) if walk.is_finite() and not walk.is_zero_approx() else 0.0
	if cast.group.is_empty():
		_after_cast(index, compiled, cast)
		return Runtime.REFUSED
	var wind_up: float = cast.wind_up
	if _clock <= _pour_until[index] and compiled.staff != null and _pours(compiled, cast):
		# Held on, a spray pours on: its staff's wind-up (an enemy's telegraph) was its first cast's,
		# and only a new press, or a cast that does not follow on, winds it again. Its cards' own
		# wind-up stays.
		wind_up = maxf(wind_up - compiled.staff.wind_up, 0.0)
	if wind_up > 0.0:
		# It winds up first (docs/milestones/cast-timing.md): the staff is busy, its pose winds,
		# and the cast leaves from where the caster holds the staff then (`_release_winds`), its
		# mana paid as it leaves (`mana_spend_requested`).
		_wind_due[index] = _clock + wind_up
		_wind_walk[index] = turn
		_wind_origin[index] = origin
		_wind_dir[index] = aim
		rt._winding += 1
		_cooldown[index] = wind_up
		rt._cooldown_rows = maxi(rt._cooldown_rows, index + 1)
		_wind_pose(actor, staff, cast, aim, wind_up)
		if rt.events != null:
			# Its look (an enemy's telegraph) is the first carrier card's `wind_cue` (T6b); the staff
			# tip's, any caster's, each carrier's own wind-up look in turn, for its share.
			var first_spell: CompiledSpell = cast.group.spells[0]
			# A staff may name its own (a barrel's fuse; props W6): it plays in place of the card's.
			var staff_cue: StringName = compiled.staff.wind_cue if compiled.staff != null else &""
			# A warning is in its caster's colour unless a card infuses it, whatever its shots are made of (`StaffBase.throws_clods`).
			var warns_in: Color = first_spell.tint if first_spell.element_id != &"" else Color.WHITE
			rt.events.cast_winding.emit(actor, staff, first_spell.carrier_card_id, origin, aim, wind_up, warns_in, first_spell.look, SpellTag.make(actor, staff, first_spell.node, _current[index]), staff_cue, cast.group.wind_look_cards, cast.group.wind_look_seconds)
		return 0.0
	_walk_turn[actor] = turn
	if not _leave(index, compiled, cast, origin, aim):
		return Runtime.REFUSED
	return cast.mana


## Whether `cast` of `compiled` pours on while its button is held: its staff does (`StaffBase.pours`), or its
## carrier (`Carrier.pours_held`: a spray).
func _pours(compiled: CompiledStaff, cast: CompiledCast) -> bool:
	return (compiled.staff != null and compiled.staff.pours) or _job_launches._carrier_of(cast.group.spells[0]).pours_held()


## The cast `cast` of staff `index`'s cycle leaves from `origin` along `aim`: its group launched,
## the cycle moved on, `cast_left` sent first. False when no shot could start (every one inside a
## wall): then nothing changed but that it was told.
func _leave(index: int, compiled: CompiledStaff, cast: CompiledCast, origin: Vector2, aim: Vector2) -> bool:
	var actor: int = floori(float(index) / SpellLimits.STAFFS)
	var staff: int = index % SpellLimits.STAFFS
	_tell_leaving(index, compiled, cast, origin, aim)
	# The live carriers listed before this cast's own join: only they hear it (L3).
	var heard: int = rt._lc_count
	# Its staff may cast again `delay` on: a staff animation its carriers start plays faster to be
	# over by then (`StaffPoses.leave_rates`).
	var outer_gap: Vector3 = rt._poses.leaving(actor, cast.delay, cast.wind_up)
	var launched: int = _job_launches._launch_group(cast.group, actor, staff, _current[index], origin, aim, null, true)
	rt._poses.leaving(int(outer_gap.x), outer_gap.y, outer_gap.z)
	if launched == 0:
		return false
	_pour_until[index] = rt._clock + cast.delay + Runtime.POUR_GRACE if _pours(compiled, cast) else -1.0
	_has_left(index, compiled, cast, heard)
	return true


## Fires the next cast of this actor's staff from a spot its body has left (the sigil Left Behind,
## `SigilBase.LEAVES`): cast by that point, as a payload whose shot is gone is, so it stays there
## whatever its body does next, its wind-up too (a swing's or a slam's is its stand-in's,
## `StaffPoses.stand_in_wind`). From `hand` when every carrier plays its own staff animation (a
## stand-in holds it there), else from `tip`, the staff's own, along `direction`. What it pays, which
## cast fires and what the staff waits after are `cast_staff`'s, and it fires with its body in the air.
## None of its carriers is kept on: a sustained one lives its own life once, and it spares the actor's own
## body as a cast of its own does (`PendingLaunch.from_spot`). A payload it fires later is as any payload.
##
## Refused (`REFUSED`), nothing paid and the staff left on that cast: a staff that is busy or holds something, no
## cast its mana pays, and one that would move the body (`moves_body`: a point moves nothing, so a move
## it casts is the body's).
func cast_from_spot(actor: int, staff: int, hand: Vector2, tip: Vector2, direction: Vector2, mana: float) -> float:
	if rt.projectiles == null or not _in_range(actor, staff) or not hand.is_finite() or not tip.is_finite():
		return Runtime.REFUSED
	if not direction.is_finite() or direction.is_zero_approx():
		return Runtime.REFUSED
	var index: int = actor * SpellLimits.STAFFS + staff
	var compiled: CompiledStaff = _installed[index]
	if compiled == null or compiled.is_empty() or _cooldown[index] > 0.0 or _wind_due[index] != INF or not _hold_tags[index].is_empty():
		return Runtime.REFUSED
	var firing: int = _firing_cast(index, mana)
	if firing < 0:
		return Runtime.REFUSED
	var cast: CompiledCast = compiled.casts[firing]
	if cast.group.is_empty():
		# As `cast_staff`: a cast with nothing in it moves the staff on.
		_cursor[index] = firing
		_after_cast(index, compiled, cast)
		return Runtime.REFUSED
	if moves_body(cast.group):
		return Runtime.REFUSED
	_cursor[index] = firing
	var aim: Vector2 = direction.normalized()
	var stood: float = _job_fires._stood_wind(cast.group)
	var posed: bool = _poses_itself(cast.group)
	var origin: Vector2 = hand if posed else tip
	rt._from_spot = true
	_tell_leaving(index, compiled, cast, origin, aim)
	rt._from_spot = false
	var heard: int = rt._lc_count
	var wait: float = maxf(cast.wind_up - stood, 0.0)
	_job_launches._cast_as(Runtime.CASTER_POINT, 0)
	var launch: Runtime.PendingLaunch = _job_fires._delay(wait, cast.group, null, actor, staff, _current[index], origin, aim, null, false)
	launch.wound = true
	launch.from_spot = true
	_job_launches._cast_done()
	_has_left(index, compiled, cast, heard)
	# Its staff is as busy as the same cast from the hand: its wind-up, then its delay.
	_cooldown[index] += cast.wind_up
	if rt.events != null and not posed:
		rt.events.staff_left_behind.emit(actor, staff, hand, aim, wait + _stays(cast.group))
	return cast.mana


## True when every carrier of `group` plays its own staff animation (`Carrier.poses_itself`).
func _poses_itself(group: CompiledGroup) -> bool:
	for spell: CompiledSpell in group.spells:
		if not _job_launches._carrier_of(spell).poses_itself():
			return false
	return true


## The longest (seconds) a carrier of `group` stays on what casts it (a beam, a spray); 0 for none.
func _stays(group: CompiledGroup) -> float:
	var most: float = 0.0
	for spell: CompiledSpell in group.spells:
		if spell.has_trait(CarrierTraits.ATTACHED):
			most = maxf(most, spell.lifetime)
	return most


## True when `group` or a payload below it has a card that moves the body that casts it
## (`Carrier.moves_caster`: a dash, a teleport, a leap, a burrow, a swap) or pulls it. Cast by a point
## it would move the actor's own body (`CasterMoves.moved_by`).
func moves_body(group: CompiledGroup) -> bool:
	if group == null:
		return false
	for spell: CompiledSpell in group.spells:
		if _job_launches._carrier_of(spell).moves_caster() or spell.behaviour(ModifierBase.Behaviour.PULL) > 0.0:
			return true
		for trigger: CompiledSpell.Trigger in spell.all_triggers():
			if moves_body(trigger.payload):
				return true
	return false


## The cast `cast` of staff `index` is leaving from `origin` along `aim`: `cast_left` is sent, then its
## spread, its nova's turn and its orbit's way are set.
func _tell_leaving(index: int, compiled: CompiledStaff, cast: CompiledCast, origin: Vector2, aim: Vector2) -> void:
	var actor: int = floori(float(index) / SpellLimits.STAFFS)
	var staff: int = index % SpellLimits.STAFFS
	if rt.events != null:
		# Before its shots start (props W6): a caster that becomes something else as its cast leaves
		# (a barrel's fuse burns out into rubble) is that when they meet it. Before the spread is
		# seeded, so a cast a listener makes now does not take this one's.
		# A listener may make a cast of its own as this one leaves (a prop's `cast` trigger): the
		# outer cast is the leaving one again once it is told.
		var outer: CompiledCast = rt._leaving
		var outer_from: Vector2 = rt._leaving_from
		var outer_way: Vector2 = rt._leaving_way
		rt._leaving = cast
		rt._leaving_from = origin
		rt._leaving_way = aim
		rt.events.cast_left.emit(actor, staff)
		rt._leaving = outer
		rt._leaving_from = outer_from
		rt._leaving_way = outer_way
	_job_launches._scatter_from(hash(Vector3i(actor, staff, _cast_count[index])))
	_cast_turn[index] = SpellLaunches.nova_share(_cast_count[index], compiled.staff.ring_turn if compiled.staff != null else SpellLimits.RING_STEP)
	_cast_back[index] = 1 if Orbit.turns_back(compiled.staff, _cast_count[index]) else 0


## The cast `cast` of staff `index` has left: the live carriers listed before it (`heard` of them) hear
## it, the staff moves on, and its caster's last cast is this one.
func _has_left(index: int, compiled: CompiledStaff, cast: CompiledCast, heard: int) -> void:
	var actor: int = floori(float(index) / SpellLimits.STAFFS)
	# `on any cast` (L3): a cast that left (one whose every shot started in a wall is no cast) sets
	# off every live carrier of this caster with it, listed before it, so none hears the cast that made it.
	_any_cast(actor, heard)
	_cast_count[index] += 1
	_after_cast(index, compiled, cast)
	var first: CompiledSpell = cast.group.spells[0]
	_last_carrier_card[index] = first.carrier_card_id
	if not compiled.copied:
		_last_cast[actor] = cast
		rt._casts_told += 1


## The staff's pose winds for a cast that winds up, from its press: the first carrier's keys, over
## `wind_up` (the cast's, less its staff's for a spray poured on), turning with the live aim (the aim follows the caster until the cast
## leaves); the carrier starts its strike when it leaves.
func _wind_pose(actor: int, staff: int, cast: CompiledCast, aim: Vector2, wind_up: float) -> void:
	var spell: CompiledSpell = cast.group.spells[0]
	if spell.staff_pose.is_empty() or actor < 0 or actor >= Runtime.ACTORS:
		return
	var tag: int = SpellTag.make(actor, staff, spell.node, _current[actor * SpellLimits.STAFFS + staff])
	var carrier: Carrier = _job_launches._carrier_of(spell)
	rt._poses.start(actor, spell, tag, wind_up, StaffPoses.strike_of(carrier, spell, spell.lifetime), aim, carrier.pose_side(actor, aim))


## The casts whose wind-up is over leave now, from where their caster holds the staff and along
## where it aims (`set_aim`; where it was pressed when that is not known), and their mana is paid.
## One that cannot leave (every shot inside a wall) frees its staff and costs nothing. One whose body
## a jump has in the air waits there, wound up, and leaves at the first step its body is down again.
func _release_winds() -> void:
	var _clock: float = rt._clock
	for index in rt._cooldown_rows:
		if _wind_due[index] > _clock:
			continue
		var actor: int = floori(float(index) / SpellLimits.STAFFS)
		if rt.body_in_air(actor):
			# A body in the air casts nothing: its wind-up runs out up there, and the cast leaves once
			# it has landed (still winding until then, so its telegraph stays and nothing else casts
			# from that staff).
			continue
		_wind_due[index] = INF
		rt._winding -= 1
		_cooldown[index] = 0.0
		var staff: int = index % SpellLimits.STAFFS
		var compiled: CompiledStaff = _installed[index]
		if compiled == null or compiled.is_empty():
			continue
		var cast: CompiledCast = compiled.casts[mini(_cursor[index], compiled.casts.size() - 1)]
		var origin: Vector2 = rt.cast_origin_of(actor, staff)
		var aim: Vector2 = rt.cast_way_of(actor, staff)
		if not origin.is_finite():
			origin = _wind_origin[index]
		if not aim.is_finite():
			aim = _wind_dir[index]
		_walk_turn[actor] = _wind_walk[index]
		if _leave(index, compiled, cast, origin, aim) and rt.events != null and cast.mana > 0.0:
			rt.events.mana_spend_requested.emit(actor, staff, cast.mana)
		if rt._winding <= 0:
			return


## The tag of the cast the staff of row `index` (actor x STAFFS + staff) winds up, as its
## `cast_winding` told it: its first spell's. -1 for a staff that winds nothing. Read only (the
## views' hand-over asks it: `SpellsView.hand`).
func winding_tag(index: int) -> int:
	if index < 0 or index >= _wind_due.size() or _wind_due[index] == INF:
		return -1
	var compiled: CompiledStaff = _installed[index]
	if compiled == null or compiled.is_empty():
		return -1
	var cast: CompiledCast = compiled.casts[mini(_cursor[index], compiled.casts.size() - 1)]
	if cast.group.is_empty():
		return -1
	@warning_ignore("integer_division")
	return SpellTag.make(index / SpellLimits.STAFFS, index % SpellLimits.STAFFS, cast.group.spells[0].node, _current[index])


## `actor`'s winding casts leave no more and its staffs are free (a new driver took the body: the
## cast was the old one's; docs/milestones/cast-timing.md).
func cancel_winds(actor: int) -> void:
	if rt._winding <= 0 or actor < 0 or actor >= Runtime.ACTORS:
		return
	for staff in SpellLimits.STAFFS:
		_cancel_wind(actor * SpellLimits.STAFFS + staff)


## The winding cast of `actor`'s staff `staff` leaves no more and the staff is free (a prop left the
## state that wound it up, props W6); nothing was paid.
func cancel_wind(actor: int, staff: int) -> void:
	if rt._winding > 0 and _in_range(actor, staff):
		_cancel_wind(actor * SpellLimits.STAFFS + staff)


## `actor`'s winding casts are broken (a stagger past its mark, a daze: gameplay/combat/README.md,
## "Stagger"; the owner's decision of 2026-12-07): each fizzles (`cast_interrupted`, sent before its
## mana is asked), its mana is paid all the same (`mana_spend_requested`), no cooldown starts, its
## staff's pose eases back to rest (`StaffPoses.settle`) and its staff stays on that cast, free to wind
## it up again at once. Returns how many broke (0: none wound
## up). Allocates nothing.
func interrupt_winds(actor: int) -> int:
	if rt._winding <= 0 or actor < 0 or actor >= Runtime.ACTORS:
		return 0
	var broke: int = 0
	for staff in SpellLimits.STAFFS:
		var index: int = actor * SpellLimits.STAFFS + staff
		if _wind_due[index] == INF:
			continue
		var tag: int = winding_tag(index)
		var compiled: CompiledStaff = _installed[index]
		var mana: float = 0.0
		if compiled != null and not compiled.is_empty():
			mana = compiled.casts[mini(_cursor[index], compiled.casts.size() - 1)].mana
		_cancel_wind(index)
		broke += 1
		# Its staff eases back to rest rather than playing the broken cast's keys on.
		rt._poses.settle(tag)
		if rt.events != null:
			rt.events.cast_interrupted.emit(actor, staff, tag)
			if mana > 0.0:
				rt.events.mana_spend_requested.emit(actor, staff, mana)
	return broke


## `actor`'s winding casts wait `seconds` longer (its Caster asks while the body is slowed: a chill
## stretches a wind-up, a freeze holds it; docs/milestones/cast-timing.md). Allocates nothing.
func hold_winds(actor: int, seconds: float) -> void:
	if rt._winding <= 0 or seconds <= 0.0 or actor < 0 or actor >= Runtime.ACTORS:
		return
	for staff in SpellLimits.STAFFS:
		var index: int = actor * SpellLimits.STAFFS + staff
		if _wind_due[index] != INF:
			_wind_due[index] += seconds
			_cooldown[index] += seconds


## Staff `index`'s winding cast leaves no more (down, rebuilt, its caster gone): the staff is free
## and nothing was paid.
func _cancel_wind(index: int) -> void:
	if _wind_due[index] == INF:
		return
	_wind_due[index] = INF
	rt._winding -= 1
	_cooldown[index] = 0.0


## The delay and the next cast of the cycle, after `cast` fired (or had nothing in it).
func _after_cast(index: int, compiled: CompiledStaff, cast: CompiledCast) -> void:
	_cooldown[index] = cast.delay
	rt._cooldown_rows = maxi(rt._cooldown_rows, index + 1)
	_cursor[index] = 0 if cast.ends_cycle else (_cursor[index] + 1) % compiled.casts.size()


## `_after_cast` for a skipped cast: the same, but a cast that ends the cycle leaves the staff's
## cooldown out (the owner, 2026-12-12), so the cycle starts over at once; only the cast's
## wind-down runs (none when it has none).
func _after_skip(index: int, compiled: CompiledStaff, cast: CompiledCast) -> void:
	_after_cast(index, compiled, cast)
	_cooldown[index] = cast.wind_down


## Passes over the cast a press of this actor's staff with `mana` would fire next, as if it were
## cast: its place in the cycle and its wind-down go by (not the staff's cooldown, when it ends
## the cycle: that cycle starts over at once), but nothing leaves, nothing is paid and no `on recast` goes off. Only an enemy's
## AI asks it (`AIBrain`, gameplay/ai/README.md "Skipping"), for a cast it cannot use from where it
## stands; no player's input reaches it. Refused (false) as a cast would be: no build, the staff
## busy (its delay, a wind-up, sustained carriers on), the body in the air, or no cast the mana pays.
func skip_cast(actor: int, staff: int, mana: float) -> bool:
	if not _in_range(actor, staff) or rt.body_in_air(actor):
		return false
	var index: int = actor * SpellLimits.STAFFS + staff
	var compiled: CompiledStaff = _installed[index]
	if compiled == null or compiled.is_empty() or _cooldown[index] > 0.0 or _wind_due[index] != INF or not _hold_tags[index].is_empty():
		return false
	var firing: int = _firing_cast(index, mana)
	if firing < 0:
		return false
	_cursor[index] = firing
	_after_skip(index, compiled, compiled.casts[firing])
	return true


## What the cast after the next one of this actor's staff does (`CastSense`): the one a press with
## `mana` would fire once the next is passed over (`skip_cast`), from the cycle's start when the
## next ends it. Null with no build, a cycle of one cast, or none the mana pays.
func sense_after_next(actor: int, staff: int, mana: float = INF) -> CastSense:
	if not _in_range(actor, staff):
		return null
	var index: int = actor * SpellLimits.STAFFS + staff
	var compiled: CompiledStaff = _installed[index]
	var firing: int = _firing_cast(index, mana)
	if firing < 0:
		return null
	# Where `_after_cast` puts the cursor once the next has gone by.
	var after: int = firing_of(compiled, 0 if compiled.casts[firing].ends_cycle else (firing + 1) % compiled.casts.size(), mana)
	if after < 0 or after == firing:
		return null
	return compiled.casts[after].sense


## A new press of this actor's staff (not a held button's repeat: the caller tells them apart, as
## for a `hold`'s switch-off): its live `on recast` carriers go off (`recast_staff`), then it casts
## (`cast_staff`, whose return this is), so the carrier this press casts is not one of them. In the
## air as on a busy staff: the press is the detonation, and the cast is refused (`cast_staff`).
func press_staff(actor: int, staff: int, origin: Vector2, direction: Vector2, mana: float, walk: Vector2 = Vector2.ZERO) -> float:
	rt.recast_staff(actor, staff)
	if _in_range(actor, staff):
		# A new press is a new attack: it winds up whole, a spray too.
		_pour_until[actor * SpellLimits.STAFFS + staff] = -1.0
	return rt.cast_staff(actor, staff, origin, direction, mana, walk)


## `on recast`: staff `staff` of `actor` is pressed again (`press_staff`). Every live carrier that
## staff cast with that trigger fires its payload from where it is now, the way a timer's tick does,
## whether or not the staff is ready to cast again: the press is the detonation. It fires every
## time while the carrier lives; a payload's own `on recast` waits for the next press. Returns how
## many fired.
func recast_staff(actor: int, staff: int) -> int:
	if not _in_range(actor, staff):
		return 0
	var fired: int = 0
	# Payloads may list more such carriers; they sit past `count` and wait for the next press.
	var count: int = rt._lc_count
	for i in count:
		var tag: int = _lc_tag[i]
		if SpellTag.caster_of(tag) != actor or SpellTag.staff_of(tag) != staff:
			continue
		var spell: CompiledSpell = _profiles.get(tag)
		var trigger: CompiledSpell.Trigger = _job_lasting._lc_trigger_of(i, spell)
		if trigger == null or trigger.event != TriggerBase.Event.RECAST or spell.has_trait(CarrierTraits.UNDER) or not _job_lasting._lc_follow(i):
			continue
		_job_lasting._lc_fire(i, trigger.payload, _lc_at[i])
		fired += 1
	return fired


## `on any cast` (docs/milestones/staff-language.md, L3): a cast of any staff of `actor` is
## leaving (`_leave`). Every live carrier that caster cast with that trigger fires its payload from
## where it is now, as `on recast` does on a press. Payloads may list more such carriers; they sit
## past the count taken first and wait for the next cast. Returns how many fired.
func _any_cast(actor: int, heard: int) -> int:
	var fired: int = 0
	var count: int = mini(heard, rt._lc_count)
	for i in count:
		var tag: int = _lc_tag[i]
		if SpellTag.caster_of(tag) != actor:
			continue
		var spell: CompiledSpell = _profiles.get(tag)
		var trigger: CompiledSpell.Trigger = _job_lasting._lc_trigger_of(i, spell)
		if trigger == null or trigger.event != TriggerBase.Event.ANY_CAST or spell.has_trait(CarrierTraits.UNDER) or not _job_lasting._lc_follow(i):
			continue
		_job_lasting._lc_fire(i, trigger.payload, _lc_at[i])
		fired += 1
	return fired


## Opens the caster `actor` (an actor id a body opened in the actor table, actors G3b): its
## staffs, delays, aim and the rest start new, so it installs, casts and aims (`install_staff`,
## `cast_staff`, `set_aim`) from a clean row; generations go on round the ring, so shots of an
## earlier caster with the same id keep theirs. A body calls it once, before its first build.
## Returns false for an id outside the table.
func open_caster(actor: int) -> bool:
	if actor < 0 or actor >= Runtime.ACTORS:
		return false
	# Whatever an earlier caster with this id left (builds, holds, beams, launches) goes first.
	rt.close_caster(actor)
	for staff in SpellLimits.STAFFS:
		_open_ring[actor * SpellLimits.STAFFS + staff] = _ring[actor * SpellLimits.STAFFS + staff]
	return true


## True when the spell tag `tag` is of a build the caster open now under its id began (`open_caster`,
## then `install_staff`), not one of an earlier caster with the same id whose shots still fly, nor
## of a caster closed since: what reads the caster's body at the hit (Combat's power, boss plan OB7)
## asks it first. Builds count from the caster's open; past GENERATIONS of them every generation
## of the ring is its own (the older shots of each were revoked as it began them).
func cast_by_open(tag: int) -> bool:
	if not SpellTag.is_spell_tag(tag):
		return false
	var index: int = SpellTag.caster_of(tag) * SpellLimits.STAFFS + SpellTag.staff_of(tag)
	var builds: int = _open_builds[index]
	if builds <= 0:
		return false
	if builds >= SpellLimits.GENERATIONS:
		return true
	return posmod(SpellTag.generation_of(tag) - _open_ring[index] - 1, SpellLimits.GENERATIONS) < builds


## The caster `actor` is gone (its body left or died): its staffs are emptied, its own waiting
## launches (a cast's later firings), holds and beams end. Its shots in the air fly on with their
## own numbers until they end, and their waiting payloads fire on, as after an edit. The body
## closes its actor id in the table itself.
func close_caster(actor: int) -> void:
	if actor < 0 or actor >= Runtime.ACTORS:
		return
	_job_fires._drop_pending(func(launch: Runtime.PendingLaunch) -> bool: return launch.actor == actor and launch.caster == Runtime.CASTER_BODY)
	for staff in SpellLimits.STAFFS:
		var index: int = actor * SpellLimits.STAFFS + staff
		_open_builds[index] = 0
		_open_ring[index] = _ring[index]
		_job_generations._release_hold(index)
		var old: int = _current[index]
		_installed[index] = null
		_current[index] = -1
		if old >= 0:
			_job_generations._release_generation(actor, staff, old)
	for carrier: Carrier in rt._carriers.values():
		carrier.end_actor(actor)
	rt._edges.end_actor(actor)
	_reset_caster(actor)


## Which cast of staff `index`'s cycle a press with `mana` fires (docs/milestones/cast-timing.md,
## T3): the one at the cursor, or the first after it the mana pays, up to the cycle's end (the
## ones before it are skipped); -1 when the mana pays none of them, or the staff has no build.
## INF mana: the one at the cursor.
func _firing_cast(index: int, mana: float) -> int:
	return firing_of(_installed[index], _cursor[index], mana)


## `_firing_cast` for the staff `compiled` with its cursor at `cursor`: also what a view that holds
## the two works out itself (`SpellsView.firing_cast`).
static func firing_of(compiled: CompiledStaff, cursor: int, mana: float) -> int:
	if compiled == null or compiled.is_empty():
		return -1
	var count: int = compiled.casts.size()
	for at in range(mini(cursor, count - 1), count):
		if mana >= compiled.casts[at].mana:
			return at
	return -1


## Which cast of this actor's staff's cycle a press with `mana` fires (an unaffordable one is
## skipped; docs/milestones/cast-timing.md, T3), -1 when the mana pays none left in the cycle or it
## has no build: what the corner panel marks.
func firing_cast(actor: int, staff: int, mana: float) -> int:
	return _firing_cast(actor * SpellLimits.STAFFS + staff, mana) if _in_range(actor, staff) else -1


## The cast a press of this staff with `mana` would fire (`_firing_cast`), else the one at its
## cursor; null with no build.
func _next_cast(actor: int, staff: int, mana: float) -> CompiledCast:
	if not _in_range(actor, staff):
		return null
	var index: int = actor * SpellLimits.STAFFS + staff
	var compiled: CompiledStaff = _installed[index]
	if compiled == null or compiled.is_empty():
		return null
	var at: int = _firing_cast(index, mana)
	return compiled.casts[at if at >= 0 else mini(_cursor[index], compiled.casts.size() - 1)]


## The mana the next cast of this caster's staff costs: the one a press with `mana` would fire
## (an unaffordable one is skipped; with INF, the one at the cursor), 0.0 while its sustained
## carriers are on (that press switches them off), or REFUSED when it has no build. An enemy's AI
## asks before it winds up, so a telegraph is always followed by its cast.
func next_cast_mana(actor: int, staff: int, mana: float = INF) -> float:
	var cast: CompiledCast = _next_cast(actor, staff, mana)
	if cast == null:
		return Runtime.REFUSED
	if not _hold_tags[actor * SpellLimits.STAFFS + staff].is_empty():
		return 0.0
	return cast.mana


## True when a cast of this actor's staff can leave within `within` seconds with `mana` (that
## staff's pool): its delay is no longer than that, and `mana` less what the staff's sustained
## carriers hold (`reserved_mana`) pays a cast before the cycle's end (the ones it cannot pay are
## skipped; docs/milestones/cast-timing.md). False with no build, and while a jump has its body in
## the air (it casts nothing until it lands, `cast_staff`). One call for what an enemy's AI
## asks every step while its target is in reach (performance pass, 2026-10-28).
func cast_ready(actor: int, staff: int, within: float, mana: float) -> bool:
	if not _in_range(actor, staff):
		return false
	var index: int = actor * SpellLimits.STAFFS + staff
	if _cooldown[index] > within or rt.body_in_air(actor):
		return false
	var compiled: CompiledStaff = _installed[index]
	if compiled == null or compiled.is_empty():
		return false
	if not _hold_tags[index].is_empty():
		return true
	return _firing_cast(index, maxf(mana - _hold_mana[index], 0.0)) >= 0


## How far the next cast of this caster's staff reaches along its aim, for an enemy's telegraph:
## its first carrier's flight (speed x life), a beam's or swing's length;
## 0 for one that is not aimed (a nova, an orbit, a still shot, a totem...) or no build.
func next_cast_reach(actor: int, staff: int, mana: float = INF) -> float:
	var first: CompiledSpell = _next_carrier(actor, staff, mana)
	if first == null or first.nova_ways() > 1:
		# A nova goes every way: not aimed.
		return 0.0
	if rt._skyfall.falls(first):
		# Skyfall: it falls where it is cast, not along an aim.
		return 0.0
	if Orbit.orbits_on(first, _job_launches._carrier_of(first)):
		# Orbit: it circles its caster, not along an aim.
		return 0.0
	return _job_launches._carrier_of(first).reach_of(first)


## What the next cast of this caster's staff does (`CastSense`; docs/milestones/M2-enemy-ai.md),
## for an AI that plays whatever staffs it holds: the one a press with `mana` would fire; null
## with no build.
func next_cast_sense(actor: int, staff: int, mana: float = INF) -> CastSense:
	var cast: CompiledCast = _next_cast(actor, staff, mana)
	return cast.sense if cast != null else null


## The ward elements of every cast of caster `actor`'s staffs whose hits can strike it (run loop RL7b,
## `CastSense.caster_wards`, OR'd over its installed staffs; 0 for none or no caster).
func caster_wards(actor: int) -> int:
	var bits: int = 0
	for staff in SpellLimits.STAFFS:
		if not _in_range(actor, staff):
			return bits
		var compiled: CompiledStaff = _installed[actor * SpellLimits.STAFFS + staff]
		if compiled == null:
			continue
		for cast: CompiledCast in compiled.casts:
			if cast.sense != null:
				bits |= cast.sense.caster_wards
	return bits


## The hit radius of the next cast's first carrier (0 for none), for the width of a telegraph.
func next_cast_radius(actor: int, staff: int, mana: float = INF) -> float:
	var first: CompiledSpell = _next_carrier(actor, staff, mana)
	return first.radius if first != null else 0.0


## The first carrier of the next cast of this staff, or null (no build, or nothing in the cast).
func _next_carrier(actor: int, staff: int, mana: float = INF) -> CompiledSpell:
	var cast: CompiledCast = _next_cast(actor, staff, mana)
	return null if cast == null or cast.group.is_empty() else cast.group.spells[0]


## The party left the room for the next of the run (`room_left`, run generation RG4): what every
## caster's spells left in it ends quietly with it, as the room goes (no blast, no payload, no end
## point): its casts winding up, its waiting launches, its held carriers, every carrier's own rows
## (beams, portals, rings, swings, slams and totems) and its moves. The shots in the air are the projectile
## manager's to end (each `shot_ended`). Every caster keeps its builds, delays and mana: the party
## goes on as it is.
func leave_room() -> void:
	for actor in rt._caster_rows:
		for carrier: Carrier in rt._carriers.values():
			carrier.end_actor(actor)
		rt._edges.end_actor(actor)
	for index in _hold_tags.size():
		_job_generations._release_hold(index)
	_job_fires._drop_pending(func(_launch: Runtime.PendingLaunch) -> bool: return true)
	for actor in rt._caster_rows:
		rt._moves.reset_actor(actor)
		rt._plow.reset_actor(actor)
		for staff in SpellLimits.STAFFS:
			_cancel_wind(actor * SpellLimits.STAFFS + staff)


## Every live spell of `actor` ends now, quietly (no blast, no payload, no end point), and it plays on
## with its staffs as they are: its casts winding up fizzle, its waiting launches and its payloads
## go, its held carriers are switched off, every carrier's rows end and its shots leave the air
## (`ProjectileManager.remove_by_actor`). Its moves pay nothing off where they end. What another turned to its own (a deflect) is that one's.
func clear_air(actor: int, shatter: ShotShatter = null, from: Vector2 = Vector2.ZERO) -> void:
	if actor < 0 or actor >= Runtime.ACTORS:
		return
	interrupt_winds(actor)
	_job_fires._drop_pending(func(launch: Runtime.PendingLaunch) -> bool: return launch.actor == actor)
	for staff in SpellLimits.STAFFS:
		_job_generations._release_hold(actor * SpellLimits.STAFFS + staff)
	for carrier: Carrier in rt._carriers.values():
		carrier.clear_actor(actor)
	if rt.projectiles != null:
		rt.projectiles.remove_by_actor(actor, shatter, from)
	rt._moves.clear_actor(actor)
	rt._job_lasting._lc_leave_actor(actor)


## See `Spells.clear_left`.
func clear_left(area: Rect2, fallen: PackedInt32Array, shatter: ShotShatter = null, from: Vector2 = Vector2.ZERO) -> void:
	var left: Callable = func(tag: int) -> bool: return fallen.has(SpellTag.caster_of(tag)) and not _cast_by_standing(tag)
	_job_fires._drop_pending(func(launch: Runtime.PendingLaunch) -> bool: return area.has_point(launch.origin) and left.call(SpellTag.make(launch.actor, launch.staff, 0, launch.generation)))
	var table: Runtime.ActorsScript = rt._actor_table()
	for actor: int in fallen:
		if actor < 0 or actor >= Runtime.ACTORS or (table != null and table.is_open(actor) and not _dies(actor)):
			continue
		for carrier: Carrier in rt._carriers.values():
			carrier.clear_actor(actor)
		rt._moves.clear_actor(actor)
		rt._job_lasting._lc_leave_actor(actor)
	if rt.projectiles != null:
		rt.projectiles.remove_left(area, left, shatter, from)


## See `Spells.break_shots`.
func break_shots(area: Rect2, team: int, shatter: ShotShatter, from: Vector2) -> void:
	if rt.projectiles == null:
		return
	var broken: PackedInt32Array = rt.projectiles.remove_against(area, team, shatter, from)
	if broken.is_empty():
		return
	for carrier: Carrier in rt._carriers.values():
		carrier.drop_shots(broken)
	rt._moves.drop_shots(broken)


## `cast_by_open`, of a caster that is not dying: one that fell in this very tick keeps its id until the tick's close.
func _cast_by_standing(tag: int) -> bool:
	return cast_by_open(tag) and not _dies(SpellTag.caster_of(tag))


func _dies(actor: int) -> bool:
	var table: Runtime.ActorsScript = rt._actor_table()
	return table != null and table.body_flags[actor] & Runtime.ActorsScript.FLAG_DYING != 0


## See `Spells.empty_hand`.
func empty_hand(actor: int) -> void:
	if actor < 0 or actor >= Runtime.ACTORS:
		return
	interrupt_winds(actor)
	# (A fall whose hole is open is in the world already, `SpellFires._held`.)
	_job_fires._drop_pending(func(launch: Runtime.PendingLaunch) -> bool: return Runtime.body_of(launch.caster, launch.actor) == actor and not is_finite(launch.fall_floor))
	for staff in SpellLimits.STAFFS:
		_job_generations._release_hold(actor * SpellLimits.STAFFS + staff)
	for carrier: Carrier in rt._carriers.values():
		carrier.leave_hand(actor)
	rt._moves.let_go(actor)


## A caster's own state back to new (its builds are handled by the caller).
func _reset_caster(caster: int) -> void:
	for staff in SpellLimits.STAFFS:
		var index: int = caster * SpellLimits.STAFFS + staff
		_cancel_wind(index)
		_cooldown[index] = 0.0
		_cursor[index] = 0
		_cast_count[index] = 0
		_pour_until[index] = -1.0
		_cast_turn[index] = 0.0
		_cast_back[index] = 0
		_hold_mana[index] = 0.0
		_last_carrier_card[index] = &""
	_last_cast[caster] = null
	rt._moves.reset_actor(caster)
	rt._plow.reset_actor(caster)
	for carrier: Carrier in rt._carriers.values():
		carrier.reset_actor(caster)
	_aim_origin[caster] = Vector2.INF
	_aim_dir[caster] = Vector2.INF
	_aim_seen[caster] = 0
	_aim_pivot[caster] = Vector2.INF
	for staff in SpellLimits.STAFFS:
		rt.lift_stand(caster, staff)
	rt._strike_place[caster] = Vector2.INF
	rt._ray_most[caster] = INF
	rt._poses.reset_actor(caster)


## A caster's staff: any actor id and staff 0-3 (a caster never opened casts from a clean row).
func _in_range(actor: int, staff: int) -> bool:
	return staff >= 0 and staff < SpellLimits.STAFFS and actor >= 0 and actor < Runtime.ACTORS

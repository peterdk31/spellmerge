class_name AIStands
extends RefCounted
## The staffs a body planted (`AttackPlan.plants`) and what still casts from there: each casts from the point its foot
## stood on, along its own line, and with `AttackPlan.stays` goes on after its attack while the body walks off and
## makes the next. So a pattern sounds on under its blows. The brain keeps what is state (`stand_left`, `stand_at`,
## `stand_angle`, `stand_turns`, `stand_veers`, `stand_age`, `stand_casts`, `stand_plan`, `stand_number`, `stand_cast`, `stand_light`); these are steps of a brain, with nothing kept here.

## So far past a light's edge a cast of one that goes round them leaves (px).
const CLEAR: float = 10.0


## The staffs of an attack that puts a light out (`AttackPlan.snuffs`) cast from that light, toward whom it aims at.
static func plant_at_light(brain: AIBrain, plan: AttackPlan) -> void:
	if brain.actor.spells == null:
		return
	var from: Vector2 = brain.actor.snuffing.casts_from()
	for at: int in plan.staffs:
		var hand: int = AIAttackPlans.hand_of(brain, at)
		if hand < 0:
			continue
		brain.stand_left[hand] = INF
		brain.stand_at[hand] = from
		brain.stand_angle[hand] = DMath.angle(Actor.place_of(brain.target) - from)
		brain.stand_turns[hand] = 0.0
		brain.stand_veers[hand] = 0.0
		brain.stand_age[hand] = 0.0
		brain.stand_casts[hand] = 0
		brain.stand_plan[hand] = -1
		_tell(brain, hand)
		brain.actor.spells.count_anew(brain.actor.caster_number(), hand)


## Every staff of `plan` stands where the body plants its staff now, until the attack is over (`leave`).
static func plant(brain: AIBrain, plan: AttackPlan) -> void:
	if brain.actor.spells == null:
		return
	var room: Rect2 = _room(brain)
	for number in plan.staffs.size():
		var hand: int = AIAttackPlans.hand_of(brain, plan.staffs[number])
		if hand < 0:
			continue
		brain.stand_left[hand] = INF
		brain.stand_at[hand] = plan.plants.place_of(number, brain.actor.place(), brain.actor.size, room)
		brain.stand_angle[hand] = plan.plants.angle_of(number)
		brain.stand_turns[hand] = deg_to_rad(plan.plants.turns)
		brain.stand_veers[hand] = plan.plants.veers
		brain.stand_age[hand] = 0.0
		brain.stand_casts[hand] = plan.stays_casts[number] if number < plan.stays_casts.size() else 0
		brain.stand_plan[hand] = brain.profile.attack_plans.find(plan) if plan.plants.moves_on() else -1
		brain.stand_number[hand] = number
		brain.stand_cast[hand] = -1
		brain.stand_light[hand] = -1
		_tell(brain, hand)


## Whether `plan` may be planted now. One that `stands_once` (`AttackPlan`) not while a staff of it still stands; nor that
## of a body the storm charges (`SkyCall`), and that not while a prop that would take it lies there either: what it plants
## is lightning, but what rains (`StaffBase.rains`). One that comes `after_stands` not while anything it planted does. Any other: yes.
static func serves(brain: AIBrain, plan: AttackPlan) -> bool:
	if plan.after_stands and _any_goes_on(brain):
		return false
	if plan.plants != null and plan.plants.rounds != null and plan.plants.rounds.dug != &"":
		if brain.actor.digs == null or brain.actor.digs.by_turn(0, plan.plants.rounds.dug) == AIBrain.ActorsScript.NONE:
			return false
	var call: SkyCall = brain.actor.sky_call if not _rains(brain, plan) else null
	if plan.plants == null or not (plan.stays > 0.0) or (call == null and not plan.stands_once):
		return true
	for at: int in plan.staffs:
		var hand: int = AIAttackPlans.hand_of(brain, at)
		if hand >= 0 and brain.stand_left[hand] > 0.0:
			return false
	return call == null or not call.runs_off(plan.plants.place_of(0, brain.actor.place(), brain.actor.size, _room(brain)))


## Whether what `plan` plants is weather, not its body's lightning.
static func _rains(brain: AIBrain, plan: AttackPlan) -> bool:
	var entries: Array[StaffCards] = brain.actor.staff_entries()
	for at: int in plan.staffs:
		if at >= entries.size() or not entries[at].staff.rains:
			return false
	return true


static func _room(brain: AIBrain) -> Rect2:
	var grid: RoomGrid = brain.actor.projectiles.grid()
	return grid.place_rect(grid.place_at(brain.actor.place())) if grid.places() > 0 else grid.bounds()


## The attack `plan` is over: its staffs stand on for its `stays`, or until they have made their `stays_casts`.
static func leave(brain: AIBrain, plan: AttackPlan) -> void:
	if plan.plants == null or not (plan.stays > 0.0):
		return
	for hand in brain.stand_left.size():
		if brain.stand_left[hand] == INF:
			brain.stand_left[hand] = plan.stays


## The staffs of an attack that leaves nothing standing are taken up with it.
static func lift(brain: AIBrain) -> void:
	for hand in brain.stand_left.size():
		if brain.stand_left[hand] == INF:
			_end(brain, hand)


## The staffs after the blow of the attack `plan`, whose body lies in wait (`AttackPlan.lies`): while it lies flat each
## stands where its head lies and is held down, aimed as each wind-up begins at the next player in turn. What still winds up
## as it lies no more is broken off (`Ambush`).
static func lie(brain: AIBrain, plan: AttackPlan, intent: ActorIntent) -> void:
	var ambush: Ambush = brain.actor.ambush
	var number: int = brain.actor.caster_number()
	for n in range(1, plan.staffs.size()):
		var hand: int = AIAttackPlans.hand_of(brain, plan.staffs[n])
		if hand < 0 or brain.actor.spells == null:
			continue
		if ambush.stage != Ambush.Stage.LIES or brain.target == null:
			if brain.stand_left[hand] > 0.0:
				_end(brain, hand)
			intent.hold(hand, false)
			continue
		if brain.stand_left[hand] != INF:
			brain.stand_left[hand] = INF
			brain.stand_turns[hand] = 0.0
			brain.stand_casts[hand] = 0
			brain.actor.spells.count_anew(number, hand)
		if not brain.actor.caster.is_winding(hand):
			brain.stand_at[hand] = brain.actor.place() + ambush.way * ambush.lie.head_from
			var at: Actor = AIAttackPlans.by_turn(brain, brain.actor.spells.casts_made(number, hand))
			brain.stand_angle[hand] = DMath.angle((at.place() if at != null else Actor.place_of(brain.target)) - brain.stand_at[hand])
			_tell(brain, hand)
		if not intent.is_held(hand):
			intent.press(hand)
		intent.hold(hand, true)
		brain.attack_used[hand] = brain.clock


## None stands any more (its phase is over, another drives it).
static func end_all(brain: AIBrain) -> void:
	for hand in brain.stand_left.size():
		if brain.stand_left[hand] > 0.0:
			_end(brain, hand)


## Whether what stands on hand `hand` has outlived its attack, so that hand is no other attack's.
static func goes_on(brain: AIBrain, hand: int) -> bool:
	return brain.stand_left[hand] > 0.0 and brain.stand_left[hand] != INF


## Whether hand `hand` of the attack under way, `plan`, goes round what its body dug (`LightRound.dug`) and there is none
## left: it casts nothing then, rather than from the body.
static func has_no_place(brain: AIBrain, plan: AttackPlan, hand: int) -> bool:
	return plan.plants != null and plan.plants.rounds != null and plan.plants.rounds.dug != &"" and not (brain.stand_left[hand] > 0.0)


static func _any_goes_on(brain: AIBrain) -> bool:
	for hand in brain.stand_left.size():
		if goes_on(brain, hand):
			return true
	return false


## The one that would end first, ended and let go of, for an attack that needs a hand and finds none free (-1: none
## stands): held down still, what that hand takes up would wind up at once, before its turn (`AttackPlan.gap`).
static func soonest(brain: AIBrain) -> int:
	var found: int = -1
	for hand in brain.stand_left.size():
		if goes_on(brain, hand) and (found < 0 or brain.stand_left[hand] < brain.stand_left[found]):
			found = hand
	if found >= 0:
		_end(brain, found)
		brain.let_go_of(found)
	return found


## A step of `delta` seconds: each line turns, and what goes on alone is held down until its time or its casts are over, or
## its lightning finds an easier way down (`SkyCall.runs_off`). It holds its fire while the body tows somebody in, who can
## dodge nothing (`AIAttackPlans.draws_in`).
static func step(brain: AIBrain, delta: float, intent: ActorIntent) -> void:
	_let_run_off(brain, intent)
	var draws_in: bool = AIAttackPlans.draws_in(brain)
	for hand in brain.stand_left.size():
		if not (brain.stand_left[hand] > 0.0):
			continue
		if brain.stand_turns[hand] != 0.0:
			var turning: float = brain.stand_turns[hand] * StaffPlant.turning(brain.stand_age[hand], brain.stand_veers[hand])
			brain.stand_angle[hand] = wrapf(brain.stand_angle[hand] + turning * delta, -PI, PI)
			brain.stand_age[hand] += delta
			_tell(brain, hand)
		if brain.stand_plan[hand] >= 0 and not _move_on(brain, hand):
			_end(brain, hand)
			intent.hold(hand, false)
			continue
		if brain.stand_left[hand] == INF:
			continue
		brain.stand_left[hand] -= delta
		if brain.stand_left[hand] <= 0.0 or _has_cast_all(brain, hand) or not brain.casts_now():
			_end(brain, hand)
			intent.hold(hand, false)
			continue
		if draws_in:
			intent.hold(hand, false)
			continue
		if not intent.is_held(hand):
			intent.press(hand)
		intent.hold(hand, true)
		brain.attack_used[hand] = brain.clock


## What a body the storm charges left standing ends as a prop that takes lightning lies near it: all of it that stands on
## that spot at once, with one arc.
static func _let_run_off(brain: AIBrain, intent: ActorIntent) -> void:
	if brain.actor.sky_call == null:
		return
	var from := Vector2.INF
	for hand in brain.stand_left.size():
		if not goes_on(brain, hand) or brain.actor.caster.staff_of(hand).rains:
			continue
		if brain.stand_at[hand] != from:
			if not brain.actor.sky_call.runs_off(brain.stand_at[hand]):
				continue
			from = brain.stand_at[hand]
			brain.actor.sky_call.run_off(from)
		_end(brain, hand)
		intent.hold(hand, false)


## Whether what stands on hand `hand` has made every cast it is to make there (`AttackPlan.stays_casts`).
static func _has_cast_all(brain: AIBrain, hand: int) -> bool:
	return brain.stand_casts[hand] > 0 and brain.actor.spells.casts_made(brain.actor.caster_number(), hand) >= brain.stand_casts[hand]


## The staff on hand `hand` goes where its next cast leaves from (`StaffPlant.moves_on`). Whether there is
## such a place.
static func _move_on(brain: AIBrain, hand: int) -> bool:
	var plants: StaffPlant = brain.profile.attack_plans[brain.stand_plan[hand]].plants
	if plants.beyond != null:
		_go_beyond(brain, hand, plants.beyond)
	elif plants.rounds.dug != &"":
		return _go_by_dug(brain, hand, plants.rounds)
	else:
		_go_round(brain, hand)
	return true


## It stands behind the player whose turn it is (`StaffBeyond`), and stays there from the start of its wind-up on: where
## its warning shows is where it casts from. One that casts from the body goes with it.
static func _go_beyond(brain: AIBrain, hand: int, beyond: StaffBeyond) -> void:
	if brain.target == null:
		return
	var from_body: bool = beyond.from_body.has(brain.stand_number[hand])
	if from_body:
		# (It walks on as it winds up.)
		brain.stand_at[hand] = brain.actor.place()
	if brain.actor.caster.is_winding(hand):
		if from_body:
			_tell(brain, hand)
		return
	var cast: int = brain.actor.spells.casts_made(brain.actor.caster_number(), hand)
	var at: Actor = AIAttackPlans.by_turn(brain, cast + brain.stand_number[hand])
	var sought: Vector2 = at.place() if at != null else Actor.place_of(brain.target)
	if from_body:
		brain.stand_angle[hand] = DMath.angle(sought - brain.actor.place())
		_tell(brain, hand)
		return
	var there: Vector3 = beyond.place(brain.actor.place(), sought, _room(brain), cast + brain.stand_number[hand])
	var from := Vector2(there.x, there.y)
	brain.stand_at[hand] = _this_side(brain, sought, from, beyond.cover_within)
	brain.stand_angle[hand] = there.z
	_tell(brain, hand)


## The farthest point from `at` toward `to` with nothing solid between (`AISight`), or `to` itself where that would be
## nearer than `least`: what stands so near is cover.
static func _this_side(brain: AIBrain, at: Vector2, to: Vector2, least: float) -> Vector2:
	var far: float = at.distance_to(to)
	var step: Vector2 = at.direction_to(to) * CLEAR
	var from: Vector2 = at
	for n in floori(far / CLEAR):
		if not AISight.fire_clear(brain.actor.projectiles, from, from + step):
			return to if n * CLEAR < least + CLEAR else from - step
		from += step
	return to


## The staff on hand `hand` goes on to the next light as it has cast from one (`LightRound`), and one a few casts on
## glows. It casts from the edge of that light, so the light itself is not in its way.
static func _go_round(brain: AIBrain, hand: int) -> void:
	var goes: LightRound = brain.profile.attack_plans[brain.stand_plan[hand]].plants.rounds
	var number: int = brain.stand_number[hand]
	var cast: int = brain.actor.spells.casts_made(brain.actor.caster_number(), hand)
	var seeks: bool = goes.at_target.has(number)
	if cast == brain.stand_cast[hand] and not seeks:
		return
	var to: Actor = brain.target if seeks else null
	if cast != brain.stand_cast[hand]:
		var dial: PackedInt32Array = RoomLights.dial(brain.actor)
		if dial.is_empty():
			return
		var hour: int = goes.light_of(number, cast)
		for ahead in range(0 if brain.stand_cast[hand] < 0 else goes.ahead, goes.ahead + 1):
			if not goes.is_first(number, cast + ahead):
				continue
			_glow(brain, goes.glow_of(number), _light(brain, dial, goes.light_of(number, cast + ahead)))
		brain.stand_cast[hand] = cast
		brain.stand_light[hand] = _light(brain, dial, hour).id
		if to == null:
			to = _light(brain, dial, hour + floori(dial.size() * 0.5))
	var light := brain.actor.actors.node_of(brain.stand_light[hand]) as Actor
	if light == null or to == null:
		return
	var way: Vector2 = Actor.place_of(to) - light.place()
	if way.is_zero_approx():
		way = Vector2.DOWN
	brain.stand_angle[hand] = DMath.angle(way)
	brain.stand_at[hand] = light.place() + _out_of(light.prop.hurt_rect(), way.normalized())
	_tell(brain, hand)


## The staff on hand `hand` goes on to the next prop its body dug as it has cast from one (`LightRound.dug`), and leaves one
## that is shut under it, its wind-up broken off. Whether there is one.
static func _go_by_dug(brain: AIBrain, hand: int, goes: LightRound) -> bool:
	var digs: Digs = brain.actor.digs
	var number: int = brain.stand_number[hand]
	var cast: int = brain.actor.spells.casts_made(brain.actor.caster_number(), hand)
	var stays: bool = digs.is_in(brain.stand_light[hand], goes.dug)
	if cast != brain.stand_cast[hand] or not stays:
		if cast == brain.stand_cast[hand] and brain.actor.caster.is_winding(hand):
			brain.actor.caster.cancel_wind(hand)
		brain.stand_light[hand] = digs.by_turn(goes.light_of(number, cast), goes.dug)
		brain.stand_cast[hand] = cast
	if brain.stand_light[hand] == AIBrain.ActorsScript.NONE:
		return false
	brain.stand_at[hand] = digs.middle(brain.stand_light[hand])
	if goes.at_target.has(number) and brain.target != null:
		var at: Actor = AIAttackPlans.by_turn(brain, cast + number)
		brain.stand_angle[hand] = DMath.angle((at.place() if at != null else Actor.place_of(brain.target)) - brain.stand_at[hand])
	_tell(brain, hand)
	return true


static func _light(brain: AIBrain, dial: PackedInt32Array, hour: int) -> Actor:
	return brain.actor.actors.node_of(dial[posmod(hour, dial.size())]) as Actor


static func _glow(brain: AIBrain, cue: StringName, light: Actor) -> void:
	if cue != &"" and brain.actor.events != null:
		brain.actor.events.cue_shown.emit(brain.actor.id, cue, light.place() + light.prop.flame_at(), Vector2.UP, 0.0, Color.WHITE, 0)


## From a light's foot along `way` to a little past the edge of `box`, its body round the foot.
static func _out_of(box: Rect2, way: Vector2) -> Vector2:
	var far: float = INF
	if way.x != 0.0:
		far = maxf(box.end.x if way.x > 0.0 else -box.position.x, 0.0) / absf(way.x)
	if way.y != 0.0:
		far = minf(far, maxf(box.end.y if way.y > 0.0 else -box.position.y, 0.0) / absf(way.y))
	return way * (far + CLEAR)


static func _tell(brain: AIBrain, hand: int) -> void:
	brain.actor.spells.stand_staff(brain.actor.caster_number(), hand, brain.stand_at[hand], DMath.from_angle(brain.stand_angle[hand]))


static func _end(brain: AIBrain, hand: int) -> void:
	brain.stand_left[hand] = 0.0
	# (What stands on this hand next may stay where it is put: `lie`.)
	brain.stand_plan[hand] = -1
	if brain.actor != null and brain.actor.spells != null:
		brain.actor.spells.lift_stand(brain.actor.caster_number(), hand)

class_name AIStands
extends RefCounted
## The staffs a body planted (`AttackPlan.plants`) and what still casts from there: each casts from the point its foot
## stood on, along its own line, and with `AttackPlan.stays` goes on after its attack while the body walks off and
## makes the next. So a pattern sounds on under its blows. The brain keeps what is state (`stand_left`, `stand_at`,
## `stand_angle`, `stand_turns`, `stand_veers`, `stand_age`, `stand_casts`); these are steps of a brain, with nothing kept here.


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
		_tell(brain, hand)


## Whether `plan` may be planted now. One that `stands_once` (`AttackPlan`) not while a staff of it still stands; nor that
## of a body the storm charges (`SkyCall`), and that not while a prop that would take it lies there either: what it plants
## is lightning, but what rains (`StaffBase.rains`). Any other body's: yes.
static func serves(brain: AIBrain, plan: AttackPlan) -> bool:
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
	return grid.place_rect(grid.place_at(brain.actor.place()))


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


## None stands any more (its phase is over, another drives it).
static func end_all(brain: AIBrain) -> void:
	for hand in brain.stand_left.size():
		if brain.stand_left[hand] > 0.0:
			_end(brain, hand)


## Whether what stands on hand `hand` has outlived its attack, so that hand is no other attack's.
static func goes_on(brain: AIBrain, hand: int) -> bool:
	return brain.stand_left[hand] > 0.0 and brain.stand_left[hand] != INF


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


static func _tell(brain: AIBrain, hand: int) -> void:
	brain.actor.spells.stand_staff(brain.actor.caster_number(), hand, brain.stand_at[hand], DMath.from_angle(brain.stand_angle[hand]))


static func _end(brain: AIBrain, hand: int) -> void:
	brain.stand_left[hand] = 0.0
	if brain.actor != null and brain.actor.spells != null:
		brain.actor.spells.lift_stand(brain.actor.caster_number(), hand)

class_name AIStands
extends RefCounted
## The staffs a body planted (`AttackPlan.plants`) and what still casts from there: each casts from the point its foot
## stood on, along its own line, and with `AttackPlan.stays` goes on after its attack while the body walks off and
## makes the next. So a pattern sounds on under its blows. The brain keeps what is state (`stand_left`, `stand_at`,
## `stand_angle`, `stand_turns`, `stand_casts`); these are steps of a brain, with nothing kept here.


## Every staff of `plan` stands where the body plants its staff now, until the attack is over (`leave`).
static func plant(brain: AIBrain, plan: AttackPlan) -> void:
	if brain.actor.spells == null:
		return
	var room: Rect2 = brain.actor.projectiles.grid().place_rect(brain.actor.projectiles.grid().place_at(brain.actor.place()))
	for number in plan.staffs.size():
		var hand: int = AIAttackPlans.hand_of(brain, plan.staffs[number])
		if hand < 0:
			continue
		brain.stand_left[hand] = INF
		brain.stand_at[hand] = plan.plants.place_of(number, brain.actor.place(), brain.actor.size, room)
		brain.stand_angle[hand] = plan.plants.angle_of(number)
		brain.stand_turns[hand] = deg_to_rad(plan.plants.turns)
		brain.stand_casts[hand] = plan.stays_casts[number] if number < plan.stays_casts.size() else 0
		_tell(brain, hand)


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


## The one that would end first, ended, for an attack that needs a hand and finds none free (-1: none stands).
static func soonest(brain: AIBrain) -> int:
	var found: int = -1
	for hand in brain.stand_left.size():
		if goes_on(brain, hand) and (found < 0 or brain.stand_left[hand] < brain.stand_left[found]):
			found = hand
	if found >= 0:
		_end(brain, found)
	return found


## A step of `delta` seconds: each line turns, and what goes on alone is held down until its time or its casts are over.
static func step(brain: AIBrain, delta: float, intent: ActorIntent) -> void:
	for hand in brain.stand_left.size():
		if not (brain.stand_left[hand] > 0.0):
			continue
		if brain.stand_turns[hand] != 0.0:
			brain.stand_angle[hand] = wrapf(brain.stand_angle[hand] + brain.stand_turns[hand] * delta, -PI, PI)
			_tell(brain, hand)
		if brain.stand_left[hand] == INF:
			continue
		brain.stand_left[hand] -= delta
		if brain.stand_left[hand] <= 0.0 or _has_cast_all(brain, hand) or not brain.casts_now():
			_end(brain, hand)
			intent.hold(hand, false)
			continue
		if not intent.is_held(hand):
			intent.press(hand)
		intent.hold(hand, true)
		brain.attack_used[hand] = brain.clock


## Whether what stands on hand `hand` has made every cast it is to make there (`AttackPlan.stays_casts`).
static func _has_cast_all(brain: AIBrain, hand: int) -> bool:
	return brain.stand_casts[hand] > 0 and brain.actor.spells.casts_made(brain.actor.caster_number(), hand) >= brain.stand_casts[hand]


static func _tell(brain: AIBrain, hand: int) -> void:
	brain.actor.spells.stand_staff(brain.actor.caster_number(), hand, brain.stand_at[hand], DMath.from_angle(brain.stand_angle[hand]))


static func _end(brain: AIBrain, hand: int) -> void:
	brain.stand_left[hand] = 0.0
	if brain.actor != null and brain.actor.spells != null:
		brain.actor.spells.lift_stand(brain.actor.caster_number(), hand)

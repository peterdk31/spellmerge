class_name AIJoint
extends RefCounted
## Two partners who make one attack together (`AttackPlan.calls`, `AttackPlan.called`; `Actor.partners`): the one whose
## attack calls waits until the other's own is over, then both begin at once, each at its part. A part is never drawn by
## itself. It keeps nothing: questions of a brain.

## Seconds past the time both were free after which they begin from where they stand, however far apart (`AttackPlan.meets`).
const PATIENCE: float = 2.5
## Seconds into the caller's attack in which its partner still falls in.
const FALLS_IN: float = 0.3


## Whether `plan`, one half of a joint attack, can be made: the caller's while a partner who has the part can cast, a part
## only while it is called for.
static func serves(brain: AIBrain, plan: AttackPlan) -> bool:
	if plan.called:
		var part: int = part_called(brain)
		return part >= 0 and brain.profile.attack_plans[part] == plan
	return partner_for(brain, plan) != null


## The first partner who has the part `plan` calls for and is there to make it, not dazed (null: none).
static func partner_for(brain: AIBrain, plan: AttackPlan) -> AIBrain:
	# (Typed as the list is: a freed one may not be put in an `Actor`.)
	for partner: Node2D in brain.actor.partners:
		var other: AIBrain = AIAttackPlans.brain_of(partner as Actor) if is_instance_valid(partner) else null
		if other != null and other.casts_now() and not AIAttackPlans.is_dazed(other) and _has_part(other, plan.calls):
			return other
	return null


## The place in its list of the part a partner calls it to now, or -1.
static func part_called(brain: AIBrain) -> int:
	var by: AIBrain = caller(brain)
	return AIAttackPlans.current(by).calls if by != null else -1


## The partner who calls it now (null: none): its joint attack is due, or has only just begun.
static func caller(brain: AIBrain) -> AIBrain:
	# (Typed as the list is: a freed one may not be put in an `Actor`.)
	for partner: Node2D in brain.actor.partners:
		var other: AIBrain = AIAttackPlans.brain_of(partner as Actor) if is_instance_valid(partner) else null
		if other == null or not other.casts_now() or AIAttackPlans.is_dazed(other):
			continue
		var plan: AttackPlan = AIAttackPlans.current(other)
		if plan == null or plan.calls < 0 or not _has_part(brain, plan.calls) or partner_for(other, plan) != brain:
			continue
		if _calls_first(brain, other):
			continue
		if other.attack_since() <= FALLS_IN if other.state == AIBrain.State.ATTACK else other.clock >= other.attack_due:
			return other
	return null


## It takes the part it is called to, once its own attack is over; its own pause waits for no one.
static func hear(brain: AIBrain) -> void:
	if brain.state == AIBrain.State.ATTACK:
		return
	var part: int = part_called(brain)
	if part < 0:
		return
	brain.attack_due = minf(brain.attack_due, brain.clock)
	if brain.attack_next != part:
		AIAttackPlans.take(brain, part)


## Whether its half `plan` begins now: the caller's once its partner is free and near enough, the part as the caller has.
static func ready(brain: AIBrain, plan: AttackPlan) -> bool:
	if plan.called:
		var by: AIBrain = caller(brain)
		return by != null and by.state == AIBrain.State.ATTACK
	var other: AIBrain = partner_for(brain, plan)
	if other == null or other.state == AIBrain.State.ATTACK or other.attack_next != plan.calls or AIAttackPlans.winds_plan(other):
		return false
	return not (plan.meets > 0.0) or minf(brain.clock - brain.attack_due, other.clock - other.attack_due) >= PATIENCE or other.actor.place().distance_to(brain.actor.place()) <= plan.meets


## Where the one who is called walks before it: up to its partner (`AttackPlan.meets`). Vector2.INF: nowhere.
static func spot(brain: AIBrain) -> Vector2:
	var by: AIBrain = caller(brain)
	if by == null or not (AIAttackPlans.current(by).meets > 0.0) or brain.actor.projectiles == null:
		return Vector2.INF
	var from: Vector2 = by.actor.place()
	var side: Vector2 = from.direction_to(brain.actor.place()) if from != brain.actor.place() else Vector2.RIGHT
	return brain.actor.projectiles.grid().slide_body(from, side * AIAttackPlans.current(by).meets * 0.7, brain.actor.wall_radius())


## Whether `brain` calls its partner `other` itself and has waited longer for it: of two who call each other one gives way.
static func _calls_first(brain: AIBrain, other: AIBrain) -> bool:
	var plan: AttackPlan = AIAttackPlans.current(brain)
	if plan == null or plan.calls < 0 or other.state == AIBrain.State.ATTACK:
		return false
	var waited: float = brain.clock - brain.attack_due
	var theirs: float = other.clock - other.attack_due
	return waited > theirs or (waited == theirs and brain.actor.id < other.actor.id)


static func _has_part(brain: AIBrain, part: int) -> bool:
	return brain.profile != null and part >= 0 and part < brain.profile.attack_plans.size() and brain.profile.attack_plans[part].called

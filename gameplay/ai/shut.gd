class_name AIShut
extends RefCounted
## Two halves of one body (`Actor.half_of`) shutting on a wizard between them (`AttackPlan.shuts`): the whole draws the
## attack and its half takes its own, they walk to two sides of the whole's target, wind up at once, each aiming at the
## other, and end their run where they meet. It keeps nothing: questions and steps of a brain.

## This near its side of the target it is there.
const THERE: float = 28.0
## Seconds past the time it was due after which they shut from where they stand: between them is between them.
const PATIENCE: float = 1.5
## This near each other they have met (px).
const MET: float = 30.0


## The brain of `brain`'s other half (null: it has none, or something else drives it).
static func other(brain: AIBrain) -> AIBrain:
	var body: Actor = _other_body(brain)
	return AIAttackPlans.brain_of(body) if body != null else null


## Whether the attack can be made: both halves stand and can cast; the half only when the whole is at it.
static func serves(brain: AIBrain) -> bool:
	var beside: AIBrain = other(brain)
	return beside != null and beside.casts_now() and (_leads(brain) or _at_it(beside))


## The half takes the plan it shuts by as the whole has drawn its own, once its own attack is over.
static func hear(brain: AIBrain) -> void:
	if _leads(brain) or brain.state == AIBrain.State.ATTACK:
		return
	var beside: AIBrain = other(brain)
	if beside == null or not _at_it(beside):
		return
	# Its own pause waits for no one, also when it drew the plan by itself: they start together.
	brain.attack_due = minf(brain.attack_due, brain.clock)
	if _at_it(brain):
		return
	for at in brain.profile.attack_plans.size():
		var plan: AttackPlan = brain.profile.attack_plans[at]
		if plan.shuts > 0.0 and plan.is_for(brain.actor.players):
			AIAttackPlans.take(brain, at)
			return


## Whether it starts now: the whole once both are in place, or waited long enough for it; the half as the whole has.
static func ready(brain: AIBrain) -> bool:
	var beside: AIBrain = other(brain)
	if beside == null or not _at_it(beside):
		return false
	if not _leads(brain):
		return beside.state == AIBrain.State.ATTACK
	if beside.state == AIBrain.State.ATTACK or _winds(beside) or AIAttackPlans.is_dazed(beside):
		return false
	return brain.clock - brain.attack_due >= PATIENCE or (_is_there(brain) and _is_there(beside))


## Where it goes for it: its own side of the whole's target, on the line the halves stand on, as far out as the walls
## let it (Vector2.INF: the whole has no target).
static func spot(brain: AIBrain) -> Vector2:
	var beside: Actor = _other_body(brain)
	var whole: AIBrain = brain if _leads(brain) else other(brain)
	if beside == null or whole == null or whole.target == null or brain.actor.projectiles == null:
		return Vector2.INF
	var middle: Vector2 = Actor.place_of(whole.target)
	return brain.actor.projectiles.grid().slide_body(middle, -way(brain) * AIAttackPlans.current(brain).shuts, brain.actor.wall_radius())


## The way to its other half (the whole's to the right where they stand in one place).
static func way(brain: AIBrain) -> Vector2:
	var beside: Actor = _other_body(brain)
	var line: Vector2 = beside.place() - brain.actor.place() if beside != null else Vector2.ZERO
	if line == Vector2.ZERO:
		return Vector2.RIGHT if _leads(brain) else Vector2.LEFT
	return line.normalized()


## A step of the attack under way: the halves' runs end where they meet.
static func meet(brain: AIBrain) -> void:
	var beside: Actor = _other_body(brain)
	var mover: Mover = brain.actor.mover
	if beside != null and mover != null and mover.is_dashing() and beside.place().distance_to(brain.actor.place()) <= MET:
		mover.stop()


static func _leads(brain: AIBrain) -> bool:
	return brain.actor.half_of == null


static func _other_body(brain: AIBrain) -> Actor:
	if brain.actor.half_of != null:
		return brain.actor.half_of
	for partner: Node2D in brain.actor.partners:
		if is_instance_valid(partner) and (partner as Actor).half_of == brain.actor:
			return partner as Actor
	return null


## Whether the attack it is in or makes next is this one.
static func _at_it(brain: AIBrain) -> bool:
	var plan: AttackPlan = AIAttackPlans.current(brain)
	return plan != null and plan.shuts > 0.0


static func _is_there(brain: AIBrain) -> bool:
	var goal: Vector2 = spot(brain)
	return not goal.is_finite() or brain.actor.place().distance_to(goal) <= THERE


static func _winds(brain: AIBrain) -> bool:
	for hand in brain.actor.caster.staff_count:
		if brain.actor.caster.is_winding(hand):
			return true
	return false

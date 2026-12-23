class_name AICircle
extends RefCounted
## An add that circles a body whose attacks its circle plays (`AttackPlan.by_circle`, graveyard GY14;
## gameplay/ai/README.md, "Attacks its circle plays"): it hears from that body's brain which attack is under
## way and for how long, and casts its own staffs by it, in its turn round the circle. All of the circle go
## by that one clock, so what holds one of them back a while never puts the pattern out of step. It
## knows no boss and keeps nothing: questions and steps of a brain.

## Seconds of each beat it presses for: longer than a think apart, so none is missed.
const PRESS: float = 0.15


## The brain of the body this one's body circles, while that one's profile has its circle play its attacks;
## null for any other, and while somebody possesses that body.
static func leader(brain: AIBrain) -> AIBrain:
	var actor: Actor = brain.actor
	if actor.circles_id == ActorController.ActorsScript.NONE or actor.actors == null:
		return null
	var body := actor.actors.node_of(actor.circles_id) as Actor
	var mind := body.controller as AIController if body != null else null
	return mind.brain if mind != null and mind.brain.profile != null and mind.brain.profile.leads_circle() else null


## One step of an add led by `by`: it stands where its circle takes it, aims (`aim_of`) and holds the staffs
## that are due.
static func play(brain: AIBrain, by: AIBrain, intent: ActorIntent) -> void:
	intent.move = Vector2.ZERO
	intent.aim = aim_of(brain, by)
	if brain.actor.caster == null:
		return
	for hand in brain.actor.caster.staff_count:
		var on: bool = due(by, brain.actor.circle_place, hand)
		if on and not intent.is_held(hand):
			intent.press(hand)
			brain.chosen = hand
		intent.hold(hand, on)


## Whether the add at `place` of the circle of `by`'s body presses its staff `hand` now.
static func due(by: AIBrain, place: int, hand: int) -> bool:
	var plan: AttackPlan = AIAttackPlans.current(by)
	var since: float = by.attack_since()
	if plan == null or since < 0.0 or not plan.by_circle or by.actor.is_held():
		# A body dazed or frozen leads nothing: its circle is silent till it moves again.
		return false
	var at: int = plan.staffs.find(hand)
	if at < 0:
		return false
	since -= plan.gap * at + plan.beat * float(place % plan.turns) / float(plan.turns)
	return since >= 0.0 and (plan.beat <= 0.0 or fmod(since, plan.beat) < PRESS)


## Straight out from the body it circles; at its target while that is a player inside the circle, so the
## middle is no place to rest.
static func aim_of(brain: AIBrain, by: AIBrain) -> Vector2:
	var heart: Vector2 = by.actor.place()
	var out: Vector2 = brain.actor.place() - heart
	var foe := brain.target as Actor
	if foe != null and foe.team() == ActorController.ActorsScript.TEAM_WIZARDS and foe.place().distance_squared_to(heart) < out.length_squared():
		var way: Vector2 = foe.place() + foe.body_offset - brain.actor.place() - brain.actor.body_offset
		if way != Vector2.ZERO:
			return way.normalized()
	return out.normalized() if out != Vector2.ZERO else brain.actor.aim


## The hand that winds up, the soonest to leave, or -1.
static func winding(brain: AIBrain) -> int:
	var caster: Caster = brain.actor.caster
	var found: int = -1
	for hand in caster.staff_count:
		if caster.is_winding(hand) and (found < 0 or caster.wind_left(hand) < caster.wind_left(found)):
			found = hand
	return found

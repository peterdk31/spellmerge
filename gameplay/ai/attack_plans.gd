class_name AIAttackPlans
extends RefCounted
## A body's attacks one after another, as its profile plans them (`AIProfile.attack_plans`, graveyard
## GY10; gameplay/ai/README.md, "Attacks in turn"): each holds its staffs down for its seconds, then lets
## go and pauses. The brain keeps which is next, when it is due and how long the one under way has left;
## these are questions and steps of a brain, with nothing kept here.


## The plan under way, or the next one; null for a body with none.
static func current(brain: AIBrain) -> AttackPlan:
	var plans: Array[AttackPlan] = brain.profile.attack_plans
	return plans[brain.attack_next % plans.size()] if not plans.is_empty() else null


## Starts the next attack when it is due: its pause and the quiet after a relic's use are over, it has a
## target, and it stands where the attack is made. Returns whether it did.
static func begin(brain: AIBrain) -> bool:
	var plan: AttackPlan = current(brain)
	if plan == null or brain.target == null or brain.actor.caster == null or not brain.casts_now() or brain.clock < brain.attack_due:
		return false
	if plan.at_rest and not AIStation.is_there(brain):
		return false
	brain.begin_attack(plan.seconds)
	return true


## One step of the attack under way with `left` seconds to go: each staff held once its start has come.
static func hold(brain: AIBrain, left: float, intent: ActorIntent) -> void:
	var plan: AttackPlan = current(brain)
	intent.move = Vector2.ZERO
	for n in plan.staffs.size():
		var at: int = plan.staffs[n]
		if plan.seconds - left < plan.gap * n:
			continue
		if not intent.is_held(at):
			intent.press(at)
			brain.chosen = at
		intent.hold(at, true)


## The staff of the attack under way that winds up now, the soonest to leave, or -1.
static func winding(brain: AIBrain) -> int:
	var caster: Caster = brain.actor.caster
	var found: int = -1
	for at: int in current(brain).staffs:
		if caster.is_winding(at) and (found < 0 or caster.wind_left(at) < caster.wind_left(found)):
			found = at
	return found

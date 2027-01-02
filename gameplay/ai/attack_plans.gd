class_name AIAttackPlans
extends RefCounted
## A body's attacks one after another, as its profile plans them (`AIProfile.attack_plans`, graveyard
## GY10; gameplay/ai/README.md, "Attacks in turn"): which comes next is drawn, its staffs are taken onto
## its hands, it holds them down for its seconds, then lets go and pauses. The brain keeps what is state
## (`attack_next`, `attack_due`, `attack_waits`, `attack_used`); these are questions and steps of a brain,
## with nothing kept here.

## How near and how far the wizards stand (px) for a lean to tell all it can (`AttackPlan.far_lean`).
const NEAR: float = 70.0
const FAR: float = 190.0
## The most a lean adds to a plan's weight or takes off it, as a share.
const LEAN: float = 0.6
## Seconds past its time an attack in a fixed order (`AIProfile.attack_order`) waits for what it asks (a target near, a
## clear way): then it is made as things are, so nobody holds the order up by staying away.
const ORDER_PATIENCE: float = 4.0
## The most seconds a body holds back for a wave it means to ride (`AttackPlan.on_wave`).
const WAVE_PATIENCE: float = 3.0
## The most seconds later than `on_wave` that it still catches the wave; one nearer is let go by.
const WAVE_LATE: float = 0.2


## The plan under way, or the next one; null for a body with none, or whose first is not drawn yet.
static func current(brain: AIBrain) -> AttackPlan:
	var plans: Array[AttackPlan] = brain.profile.attack_plans
	return plans[brain.attack_next] if brain.attack_next >= 0 and brain.attack_next < plans.size() else null


## Starts its attacks afresh (its profile is new): the one that opens is next, else one is drawn as it
## comes to begin.
static func restart(brain: AIBrain) -> void:
	brain.attack_due = brain.clock + (brain.profile.attack_first if brain.profile != null else 0.0)
	brain.attack_waits.clear()
	brain.attack_from.clear()
	brain.attack_next = -1
	var plans: Array[AttackPlan] = brain.profile.attack_plans if brain.profile != null else ([] as Array[AttackPlan])
	if plans.is_empty():
		return
	brain.attack_waits.resize(plans.size())
	brain.attack_waits.fill(1)
	for plan: AttackPlan in plans:
		brain.attack_from.append(brain.clock + plan.every * 0.5)
	brain.attack_step = 0
	brain.attack_began = false
	if in_order(brain):
		take(brain, brain.profile.attack_order[0])
		return
	for at in plans.size():
		if plans[at].opens:
			take(brain, at)
			return


## Draws the next attack (the owner, 2026-12-22: "somewhat random as to which it uses, but maybe weighted
## towards attack that have not been used yet"): each by its weight, its lean, and the draws since its last
## one squared, never the last one again. One that has waited half as long again as there are attacks (for as many as play) comes
## without a roll, so all come round. One that is `urgent` comes before them all. Only those that can be made now (`serves`); the one there is, if there is one.
## A profile with a fixed order (`AIProfile.attack_order`) draws nothing: the next is the next in it.
static func draw(brain: AIBrain) -> void:
	if in_order(brain):
		var order: PackedInt32Array = brain.profile.attack_order
		brain.attack_step = brain.attack_step + 1 if brain.attack_step + 1 < order.size() else brain.profile.attack_order_again
		take(brain, order[brain.attack_step])
		return
	var plans: Array[AttackPlan] = brain.profile.attack_plans
	var comes: int = 0
	for plan: AttackPlan in plans:
		comes += 1 if plan.is_for(brain.actor.players) else 0
	@warning_ignore("integer_division")
	var overdue: int = comes + comes / 2
	if _took_urgent(brain):
		return
	var longest: int = -1
	var sum: float = 0.0
	var far: float = far_share(brain)
	for at in plans.size():
		if serves(brain, plans[at]) and (longest < 0 or brain.attack_waits[at] > brain.attack_waits[longest]):
			longest = at
		sum += _weight(brain, at, far)
	if longest < 0:
		# None of them now (its circle is gone, and it has none for itself): asked again as it would begin.
		brain.attack_next = -1
		return
	if brain.attack_waits[longest] >= overdue or sum <= 0.0:
		take(brain, longest)
		return
	var left: float = brain.next_roll() * sum
	var chosen: int = longest
	for at in plans.size():
		var weight: float = _weight(brain, at, far)
		if weight > 0.0 and left < weight:
			chosen = at
			break
		left -= weight
	take(brain, chosen)


## Whether its attacks come in a fixed order (`AIProfile.attack_order`).
static func in_order(brain: AIBrain) -> bool:
	return not brain.profile.attack_order.is_empty()


## Whether the next attack of a fixed order still waits for what it asks: it keeps its place, and is made as things are
## once ORDER_PATIENCE is over.
static func _order_waits(brain: AIBrain, plan: AttackPlan) -> bool:
	return brain.clock - brain.attack_due < ORDER_PATIENCE and (not serves(brain, plan) or (plan.sees and not _is_clear(brain, plan)))


## Takes the first attack that may not wait its turn (`AttackPlan.urgent`) and can be made now, if one can and
## none such is next already. Whether it did.
static func _took_urgent(brain: AIBrain) -> bool:
	var plans: Array[AttackPlan] = brain.profile.attack_plans
	for at in plans.size():
		if plans[at].urgent and serves(brain, plans[at]):
			if at != brain.attack_next:
				take(brain, at)
			return true
	return false


## The door `plan` goes under at: the nearest its body has, or NONE.
static func door_of(brain: AIBrain, plan: AttackPlan) -> int:
	return brain.actor.digs.nearest(plan.burrows) if brain.actor.digs != null and brain.actor.fade != null else AIBrain.ActorsScript.NONE


static func _weight(brain: AIBrain, at: int, far: float) -> float:
	var plan: AttackPlan = brain.profile.attack_plans[at]
	if not serves(brain, plan):
		return 0.0
	var waited: float = brain.attack_waits[at]
	return plan.weight * waited * waited * (1.0 + plan.far_lean * LEAN * (far * 2.0 - 1.0))


## Whether `plan` can be made as things are: its circle's while adds circle the body, its own for a time
## alone while none do; as many players in play as it is for; its target within its reach, its body's turn among partners, the charges it asks for and its clock,
## and a wave to ride near.
static func serves(brain: AIBrain, plan: AttackPlan) -> bool:
	if plan.within > 0.0 and (brain.target == null or Actor.place_of(brain.target).distance_to(brain.actor.place()) > plan.within):
		return false
	if not plan.is_for(brain.actor.players):
		return false
	if plan.takes_turn and not has_turn(brain) and not (plan.no_turns_from > 0 and brain.actor.players >= plan.no_turns_from):
		return false
	if plan.shuts > 0.0 and not AIShut.serves(brain):
		return false
	if (plan.called or plan.calls >= 0) and not AIJoint.serves(brain, plan):
		return false
	if plan.digs != null and (brain.actor.digs == null or not brain.actor.digs.may_add(plan.digs)):
		return false
	if plan.burrows != null and not (brain.actor.digs != null and brain.actor.digs.may_go(plan.burrows)):
		return false
	if plan.lies != null and brain.actor.ambush == null:
		return false
	if not _has_front(brain, plan):
		return false
	if plan.snuffs != null and (brain.actor.snuffing == null or not light_spot(brain, plan).is_finite()):
		return false
	if not _lights_serve(brain, plan):
		return false
	var charges: int = brain.actor.sky_call.charges if brain.actor.sky_call != null else 0
	var clock_of: int = plan.instead_of if plan.instead_of >= 0 else brain.profile.attack_plans.find(plan)
	# (A half joins its whole's Shut whatever its own clock says: the whole's holds for both.)
	var joins: bool = plan.shuts > 0.0 and brain.actor.half_of != null
	if (plan.every > 0.0 or plan.instead_of >= 0) and not joins and brain.clock < brain.attack_from[clock_of]:
		return false
	if charges < plan.charge_least or (plan.charge_most >= 0 and charges > plan.charge_most):
		return false
	if not AIStands.serves(brain, plan):
		return false
	if plan.covers and not _partner_open(brain, plan.seconds):
		return false
	if not _copies_serve(brain, plan):
		return false
	if plan.instead_of >= 0 and not _passed_over(brain, brain.profile.attack_plans[plan.instead_of]):
		return false
	if plan.on_wave > 0.0:
		var until: float = brain.look_tide().until
		if until > plan.on_wave + WAVE_PATIENCE or until < plan.on_wave - WAVE_LATE:
			return false
	return brain.actor.circled_by > 0 if plan.by_circle else (brain.actor.circled_by == 0 or not plan.alone)


## Whether what `plan` is done with is there (`AttackPlan.needs_front`).
static func _has_front(brain: AIBrain, plan: AttackPlan) -> bool:
	return not plan.needs_front or (brain.actor.front_guard != null and brain.actor.front_guard.is_whole())


## Whether what the attack under way is done with broke in the middle of it.
static func has_lost_front(brain: AIBrain) -> bool:
	return not _has_front(brain, current(brain))


## Whether as many lights shine in its room as `plan` asks for.
static func _lights_serve(brain: AIBrain, plan: AttackPlan) -> bool:
	if plan.lights_least <= 0 and plan.lights_most < 0:
		return true
	var lit: int = RoomLights.count(brain.actor, maxi(plan.lights_least, plan.lights_most + 1))
	return lit >= plan.lights_least and (plan.lights_most < 0 or lit <= plan.lights_most)


## The light `plan` puts out next (`AttackPlan.snuffs`): the one it is nearest to standing at; null with none left.
static func light_of(brain: AIBrain, plan: AttackPlan) -> Actor:
	return Snuffing.next(brain.actor, plan.snuffs)


## Where the round of `brain`'s body takes it next (`AttackPlan.walks`): to the light its profile's own plan would put
## out (Vector2.INF: it has none, or none is left).
static func next_on_round(brain: AIBrain) -> Vector2:
	for plan: AttackPlan in brain.profile.attack_plans:
		if plan.snuffs != null and brain.actor.snuffing != null:
			return light_spot(brain, plan)
	return Vector2.INF


## Where it stands to put that out (Vector2.INF: nowhere).
static func light_spot(brain: AIBrain, plan: AttackPlan) -> Vector2:
	var light: Actor = light_of(brain, plan)
	return Snuffing.spot(brain.actor, plan.snuffs, light) if light != null else Vector2.INF


## Whether each staff of `plan` that copies (`SigilBase.copies`) holds a spell, one that reaches the target from here.
static func _copies_serve(brain: AIBrain, plan: AttackPlan) -> bool:
	var caster: Caster = brain.actor.caster
	if caster == null:
		return true
	for at: int in plan.staffs:
		var hand: int = hand_of(brain, at)
		if hand < 0 or not caster.copies(hand):
			continue
		var sense: CastSense = caster.next_cast_sense(hand) if caster.copied_spell(hand) != null else null
		if sense == null or (brain.target != null and not brain.reaches(sense)) or caster.passes_over(hand):
			return false
	return true


## Whether a staff of `plan` that copies has nothing to cast: it holds no spell, or passes the closest wizard's over.
static func _passed_over(brain: AIBrain, plan: AttackPlan) -> bool:
	var caster: Caster = brain.actor.caster
	for at: int in plan.staffs:
		var hand: int = hand_of(brain, at) if caster != null else -1
		if hand >= 0 and caster.copies(hand) and (caster.copied_spell(hand) == null or caster.passes_over(hand)):
			return true
	return false


## Whether a big attack of `brain`'s body may start: none of its partners is in one or in the opening after
## one, and it did not make the last one itself, but where its partners let `AIProfile.turn_patience` go by (one that is
## dazed, or finds nobody within reach, never stops the fight).
static func has_turn(brain: AIBrain) -> bool:
	for partner: Node2D in brain.actor.partners:
		var other: AIBrain = brain_of(partner as Actor) if is_instance_valid(partner) else null
		if other == null:
			continue
		if _in_big(other) or other.clock < other.opening_until:
			return false
		if brain.went_last and brain.clock - brain.turn_since < brain.profile.turn_patience:
			return false
	return true


## Whether somebody is on its hook now (`AttackPlan.hooks`), who can dodge nothing: it draws them in first,
## with no new attack, and what it left standing holds its fire (`AIStands`).
static func draws_in(brain: AIBrain) -> bool:
	return brain.actor.hooks != null and brain.actor.hooks.states.has(Hooks.State.TOWS)


## Whether `brain`'s body is dazed: it thinks on, but does nothing.
static func is_dazed(brain: AIBrain) -> bool:
	return brain.actor.combat != null and brain.actor.combat.dazed_left(brain.actor) > 0.0


## Whether a partner of `brain`'s body is in the opening after a big attack of its own, `seconds` of it left.
static func _partner_open(brain: AIBrain, seconds: float) -> bool:
	for partner: Node2D in brain.actor.partners:
		var other: AIBrain = brain_of(partner as Actor) if is_instance_valid(partner) else null
		if other != null and other.clock + seconds < other.opening_until and not _in_big(other):
			return true
	return false


static func _in_big(brain: AIBrain) -> bool:
	return brain.state == AIBrain.State.ATTACK and current(brain) != null and current(brain).takes_turn


## The brain that drives `body` (null: something else does, a wizard who possesses it).
static func brain_of(body: Actor) -> AIBrain:
	var mind := body.controller as AIController
	return mind.brain if mind != null else null


## The plan `chosen` is its next.
static func take(brain: AIBrain, chosen: int) -> void:
	for at in brain.attack_waits.size():
		brain.attack_waits[at] += 1
	brain.attack_waits[chosen] = 0
	brain.attack_next = chosen


## How far off the standing wizards of its room keep, 0 (all close) to 1 (all far): the mean of them all,
## not of the one it aims at. A half with none.
static func far_share(brain: AIBrain) -> float:
	var actor: Actor = brain.actor
	if actor == null or actor.actors == null:
		return 0.5
	var sum: float = 0.0
	var count: int = 0
	for seat in actor.actors.SEATS:
		var id: int = actor.actors.actor_of_seat(seat)
		var body := actor.actors.node_of(id) as Actor if id >= 0 else null
		if body == null or body == actor or body.room != actor.room or body.is_down():
			continue
		sum += clampf((actor.actors.places[id].distance_to(actor.place()) - NEAR) / (FAR - NEAR), 0.0, 1.0)
		count += 1
	return sum / count if count > 0 else 0.5


## Starts the next attack when it is due: its pause and the quiet after a relic's use are over, nothing of
## the last one winds up any more, it has a target, and it stands where the attack is made. Returns whether it did.
static func begin(brain: AIBrain) -> bool:
	if brain.attack_waits.size() != brain.profile.attack_plans.size():
		# Its profile was handed to it since it began.
		restart(brain)
	AIShut.hear(brain)
	AIJoint.hear(brain)
	var ordered: bool = in_order(brain)
	if not ordered and not brain.profile.attack_plans.is_empty() and (brain.attack_next < 0 or not serves(brain, current(brain))):
		draw(brain)
	var plan: AttackPlan = current(brain)
	if plan == null or brain.target == null or brain.actor.caster == null or not brain.casts_now() or brain.clock < brain.attack_due or draws_in(brain):
		return false
	if ordered and _order_waits(brain, plan):
		return false
	if brain.behaviour != null and brain.behaviour.holds_attack(brain):
		# (It walks to where it is best made from.)
		return false
	if not ordered and not plan.called and _took_urgent(brain):
		plan = current(brain)
	if plan.at_rest and not AIStation.is_there(brain):
		return false
	if plan.burrows != null and not (AIStation.is_there(brain) and brain.actor.fade.ready_for(plan.burrows)):
		return false
	if plan.snuffs != null and (brain.actor.snuffing.is_busy() or not AIStation.is_there(brain)):
		return false
	if plan.shuts > 0.0 and not AIShut.ready(brain):
		return false
	if (plan.called or plan.calls >= 0) and not AIJoint.ready(brain, plan):
		return false
	if plan.by_circle and brain.actor.circled_coming > 0:
		# Its circle is still closing.
		return false
	if plan.on_wave > 0.0 and brain.look_tide().until > plan.on_wave:
		# The wave is on its way.
		return false
	if winds_plan(brain):
		# The last one's still leaves (a chill holds a wind-up back): no attack starts into another.
		return false
	if not ordered and plan.sees and not _is_clear(brain, plan):
		# (`flank.gd` walks it to where it is.)
		return false
	if not plan.by_circle:
		for at: int in plan.staffs:
			_take_up(brain, plan, at)
	if plan.takes_turn:
		brain.went_last = true
		# Should a daze end it before `finish`, its partners' patience counts from here.
		brain.turn_since = brain.clock + plan.seconds
		for partner: Node2D in brain.actor.partners:
			var other: AIBrain = brain_of(partner as Actor) if is_instance_valid(partner) else null
			if other != null:
				other.went_last = false
	var clock_of: int = plan.instead_of if plan.instead_of >= 0 else brain.attack_next
	brain.attack_from[clock_of] = brain.clock + brain.profile.attack_plans[clock_of].every
	if brain.actor.mover != null:
		brain.actor.mover.ended_walled = false
	if plan.plants != null:
		_plant(brain, plan)
	if plan.charge_costs > 0 and brain.actor.sky_call != null:
		brain.actor.sky_call.spend(plan.charge_costs)
	brain.begin_attack(plan.seconds)
	if brain.actor.hooks != null:
		brain.actor.hooks.line = plan.hooks
	if plan.burrows != null:
		brain.actor.fade.start(plan.burrows)
	if plan.lies != null:
		brain.actor.ambush.lie_down(plan.lies, Actor.place_of(brain.target) - brain.actor.place(), hand_of(brain, plan.staffs[0]))
	if plan.snuffs != null:
		brain.actor.snuffing.begin(plan.snuffs, light_of(brain, plan))
		if brain.actor.snuffing.is_busy():
			AIStands.plant_at_light(brain, plan)
	if plan.digs != null and brain.actor.events != null:
		var way: Vector2 = Actor.place_of(brain.target) - brain.actor.place()
		brain.actor.events.prop_dig_requested.emit(brain.actor.id, plan.digs, brain.actor.place() + brain.actor.digs.toward(way, plan.digs))
	if plan.raises > 0 and brain.actor.events != null:
		brain.actor.events.props_raise_requested.emit(brain.actor.id, plan.raises)
	return true


## Whether a staff of its attacks winds up now, in its hand and not where one stands on.
static func winds_plan(brain: AIBrain) -> bool:
	for hand in brain.actor.caster.staff_count:
		if has(brain, hand) and brain.actor.caster.is_winding(hand) and not AIStands.goes_on(brain, hand):
			return true
	return false


## The body plants its staff for `plan`, and the count its rings turn by starts anew.
static func _plant(brain: AIBrain, plan: AttackPlan) -> void:
	brain.actor.plant_staff(plan.plants.foot, plan.plants.way())
	AIStands.plant(brain, plan)
	if brain.actor.spells == null:
		return
	for at: int in plan.staffs:
		var hand: int = hand_of(brain, at)
		if hand >= 0:
			brain.actor.spells.count_anew(brain.actor.caster_number(), hand)


## The body takes the stagger `plan` says while it is under way (`AttackPlan.takes_stagger`). Said at each step of it, for a
## boss's first attack begins in the tick it stands, before Combat has its row, and a row begins at 1.
static func brace(brain: AIBrain, plan: AttackPlan) -> void:
	if plan.takes_stagger != 1.0 and brain.actor.combat != null:
		brain.braced = true
		brain.actor.combat.set_stagger_rate(brain.actor, plan.takes_stagger)


## The attack it braced for is over, or broken off: what fills its meter counts as it is again.
static func unbrace(brain: AIBrain) -> void:
	if brain.braced:
		brain.braced = false
		if brain.actor != null and brain.actor.combat != null:
			brain.actor.combat.set_stagger_rate(brain.actor, 1.0)


## The player the body turns to after an attack that turns on (`AttackPlan.turns_on`): the next standing one of its
## room by seat after its target's, round and round; null with no other.
static func next_by_seat(brain: AIBrain) -> Actor:
	var actor: Actor = brain.actor
	if actor.actors == null:
		return null
	var now: int = -1
	for seat in actor.actors.SEATS:
		var id: int = actor.actors.actor_of_seat(seat)
		if id >= 0 and brain.target != null and actor.actors.node_of(id) == brain.target:
			now = seat
	for step in range(1, actor.actors.SEATS):
		var id: int = actor.actors.actor_of_seat((now + step) % actor.actors.SEATS if now >= 0 else step - 1)
		var body := actor.actors.node_of(id) as Actor if id >= 0 else null
		if body != null and body != actor and body.room == actor.room and AIBrain.can_target(body):
			return body
	return null


## The standing player whose turn it is after `turns` others, round by seat from the lowest (null: none stands).
static func by_turn(brain: AIBrain, turns: int) -> Actor:
	var actor: Actor = brain.actor
	if actor.actors == null:
		return null
	var standing: int = 0
	for seat in actor.actors.SEATS:
		standing += int(_seated(brain, seat) != null)
	var left: int = turns % standing if standing > 0 else 0
	for seat in actor.actors.SEATS:
		var body: Actor = _seated(brain, seat)
		if body != null:
			if left == 0:
				return body
			left -= 1
	return null


## Whoever plays seat `seat`, if the body can go for them now, in its own room.
static func _seated(brain: AIBrain, seat: int) -> Actor:
	var actors: AIBrain.ActorsScript = brain.actor.actors
	var id: int = actors.actor_of_seat(seat)
	var body := actors.node_of(id) as Actor if id >= 0 else null
	return body if body != null and body != brain.actor and body.room == brain.actor.room and AIBrain.can_target(body) else null


## Whether its next attack is due and waits for a clear way to its target alone (`AttackPlan.sees`).
static func waits_to_see(brain: AIBrain) -> bool:
	var plan: AttackPlan = current(brain)
	return plan != null and plan.sees and brain.clock >= brain.attack_due and not _is_clear(brain, plan)


## Whether nothing is in the way of `plan` to its target, and no run of it would end in a hole or in harm.
static func _is_clear(brain: AIBrain, plan: AttackPlan) -> bool:
	if not brain.line_clear:
		return false
	var way: Vector2 = Actor.place_of(brain.target) - brain.actor.place()
	for at: int in plan.staffs:
		var hand: int = hand_of(brain, at)
		if hand >= 0 and not brain.move_ends_well(hand, way):
			return false
	return true


## The attack under way is over: the next is drawn, due after this one's pause and what its body is open for.
static func finish(brain: AIBrain) -> void:
	var opening: AttackOpening = opening_now(brain)
	brain.attack_due = brain.clock + maxf(pause_after(brain, current(brain)), opening.seconds if opening != null else 0.0)
	if current(brain).stuck > 0.0 and brain.actor.combat != null:
		brain.actor.combat.daze(brain.actor, current(brain).stuck, current(brain).stuck_takes)
	if current(brain).takes_turn:
		brain.opening_until = brain.attack_due
		brain.turn_since = brain.attack_due
	var then: int = current(brain).then
	if then >= 0 and serves(brain, brain.profile.attack_plans[then]):
		take(brain, then)
	else:
		draw(brain)


## What the body is open for as the attack under way ends now (null: nothing).
static func opening_now(brain: AIBrain) -> AttackOpening:
	var opening: AttackOpening = current(brain).opening
	return opening if opening != null and (not opening.at_wall or has_stuck(brain)) else null


## Whether the run of the attack under way that may stick (`AttackOpening.at_wall`) has left: it goes, and sticks, the way
## it was told, wherever its target is by then.
static func has_set_off(brain: AIBrain) -> bool:
	var opening: AttackOpening = current(brain).opening
	return opening != null and opening.at_wall and brain.attack_wound != 0 and winding(brain) < 0


## Whether the attack under way ran into something it sticks in (`AttackOpening.at_wall`).
static func has_stuck(brain: AIBrain) -> bool:
	var opening: AttackOpening = current(brain).opening
	return opening != null and opening.at_wall and brain.actor.mover != null and brain.actor.mover.ended_walled


## The pause after `plan`, shorter as its health falls (`AIProfile.attack_pause_least`).
static func pause_after(brain: AIBrain, plan: AttackPlan) -> float:
	var health: Health = brain.actor.health_hit()
	var left: float = clampf(health.health / maxf(health.max_health, 1.0), 0.0, 1.0) if health != null else 1.0
	return plan.pause * lerpf(brain.profile.attack_pause_least, 1.0, left)


## One step of the attack under way with `left` seconds to go: each staff held once its start has come.
static func hold(brain: AIBrain, left: float, intent: ActorIntent) -> void:
	var plan: AttackPlan = current(brain)
	intent.move = Vector2.ZERO
	if plan.by_circle:
		# Its adds hear it from its brain (`AICircle`).
		return
	# (One that lies in wait strikes with its first alone: the others were cast as it lay, `AIStands.lie`.)
	for n in plan.staffs.size() if plan.lies == null else 1:
		if plan.seconds - left < plan.gap * n:
			continue
		if plan.each_another and n >= brain.attack_aimed.size():
			# It has not aimed yet: the one before it still winds up.
			continue
		var hand: int = hand_of(brain, plan.staffs[n])
		if hand < 0:
			continue
		if plan.snuffs != null and not brain.actor.snuffing.holds(n, brain.windup_for(hand)) and not brain.actor.caster.is_winding(hand):
			intent.hold(hand, false)
			continue
		if AIStands.has_no_place(brain, plan, hand):
			intent.hold(hand, false)
			continue
		if plan.casts_once() and brain.attack_wound & (1 << n) != 0 and not brain.actor.caster.is_winding(hand):
			# It has cast: a button still held would cast again.
			intent.hold(hand, false)
			continue
		if not intent.is_held(hand):
			intent.press(hand)
			brain.chosen = hand
		intent.hold(hand, true)
		brain.attack_used[hand] = brain.clock


## The player the staff that starts now aims at (`AttackPlan.each_another`): the nearest standing one of its
## room not yet in `aimed` (their keys); null with none left.
static func another(brain: AIBrain, aimed: PackedInt64Array) -> Actor:
	var actor: Actor = brain.actor
	var found: Actor = null
	if actor.actors == null:
		return null
	for seat in actor.actors.SEATS:
		var id: int = actor.actors.actor_of_seat(seat)
		var body := actor.actors.node_of(id) as Actor if id >= 0 else null
		if body == null or body == actor or body.room != actor.room or body.is_down() or aimed.has(brain.key_of(body)):
			continue
		if found == null or actor.place().distance_squared_to(body.place()) < actor.place().distance_squared_to(found.place()):
			found = body
	return found


## The hand whose staff of the attack under way winds up now, the soonest to leave, or -1.
static func winding(brain: AIBrain) -> int:
	var caster: Caster = brain.actor.caster
	var found: int = -1
	if current(brain).by_circle:
		return -1
	for at: int in current(brain).staffs:
		var hand: int = hand_of(brain, at)
		if hand >= 0 and caster.is_winding(hand) and (found < 0 or caster.wind_left(hand) < caster.wind_left(found)):
			found = hand
	return found


## Whether the staff on hand `hand` is one its attacks have, so no behaviour's to press.
static func has(brain: AIBrain, hand: int) -> bool:
	var planned: int = brain.profile.planned_staffs()
	if planned == 0:
		return false
	var at: int = _entry_on(brain, hand)
	return at >= 0 and planned & (1 << at) != 0


# --- Its hands ---------------------------------------------------------------------------

## The hand staff `at` of its list is on, or -1.
static func hand_of(brain: AIBrain, at: int) -> int:
	for hand in brain.actor.caster.staff_count:
		if _entry_on(brain, hand) == at:
			return hand
	return -1


## The place in its list of the staff on hand `hand`, or -1 for one that is not of its list.
static func _entry_on(brain: AIBrain, hand: int) -> int:
	var caster: Caster = brain.actor.caster
	var staff: StaffBase = caster.staff_of(hand) if caster.holds(hand) else null
	var entries: Array[StaffCards] = brain.actor.staff_entries()
	if staff == null:
		return -1
	if hand < entries.size() and entries[hand] != null and entries[hand].staff == staff:
		return hand
	for at in entries.size():
		if entries[at] != null and entries[at].staff == staff:
			return at
	return -1


## Takes staff `at` of its list onto a hand if it is on none: the hand its attacks used longest ago, so
## what the last attack left in the air keeps its own staff, and none `plan` needs. A staff no attack has
## keeps its hand: its behaviours press it. So does one that copies (`SigilBase.copies`): put down, it forgets the spell
## it holds.
static func _take_up(brain: AIBrain, plan: AttackPlan, at: int) -> void:
	if hand_of(brain, at) >= 0:
		return
	var entries: Array[StaffCards] = brain.actor.staff_entries()
	var free: int = -1
	for hand in mini(entries.size(), brain.actor.caster.staff_count):
		if AIStands.goes_on(brain, hand) or plan.staffs.has(_entry_on(brain, hand)) or brain.actor.caster.copies(hand) or (brain.actor.caster.holds(hand) and not has(brain, hand)):
			continue
		if free < 0 or brain.attack_used[hand] < brain.attack_used[free]:
			free = hand
	if free < 0:
		free = AIStands.soonest(brain)
	if free >= 0 and at < entries.size():
		brain.actor.inventory.take_up(entries[at], free)
		brain.attack_used[free] = brain.clock

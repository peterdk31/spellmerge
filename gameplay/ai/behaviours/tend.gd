extends AIBehaviour
## Tend a bed (docs/milestones/castle-gardens.md, the Watering Can): a staff its data keeps for it
## (`StaffUses.TEND`), whose cast lands a set way off with an element that brings shut flowers back
## (`FloorLends.mended_by`: water on a burnt bed), is thrown at such a bed. A throw lands as far as it
## goes, so it first walks to where the bed is that far away, for GIVE_UP seconds at most: then it fights on for
## as many. With no shut bed it throws at an open one its cast makes spread (the rim opens too), but only
## one a throw away from where it stands: it walks for no such thing. Its staff's cooldown is what keeps it from doing nothing else. Neither bed, or the staff not
## ready: nothing.
##
## A bed is looked for among those it can walk to in time (`WALKS`), the best placed first, whatever room it is
## of; with none, it looks again AGAIN seconds later (a look walks a whole bed).
##
## Its memo is when it set out (-INF: it has not), or, still to come, when it looks again; its pick is the staff; its want finds the spot, which `act` finds again (the beds do not change between).

## Its want with the bed a throw away, and as it walks there: both above a ready shot.
const THROW: float = 1.2
const WALK: float = 1.1
## Seconds it walks at most.
const GIVE_UP: float = 4.0
## Pixels off the throw's end the spot may be: about half its burst.
const NEAR_ENOUGH: float = 14.0
## Seconds until it looks again after it found nothing to throw at.
const AGAIN: float = 1.0
## Pixels a bed may be past its throw to be walked to.
const WALKS: float = 160.0
## Shut beds, then open ones.
const KINDS: Array[bool] = [false, true]


func name() -> String:
	return "tend"


func use() -> StringName:
	return StaffUses.TEND


func want(brain: AIBrain) -> float:
	brain.picks[index] = -1
	var at: int = _staff(brain)
	if at < 0 or brain.memo[index] > brain.clock:
		return 0.0
	var spot: Vector2 = _spot(brain, brain.senses[at])
	if spot == Vector2.INF:
		brain.memo[index] = brain.clock + AGAIN
		return 0.0
	brain.picks[index] = at
	var reached: bool = _reached(brain, brain.senses[at], spot)
	if reached:
		brain.memo[index] = -INF
		return THROW
	var walked: float = brain.clock - brain.memo[index]
	if brain.memo[index] == -INF or walked > GIVE_UP * 2.0:
		brain.memo[index] = brain.clock
	elif walked > GIVE_UP:
		return 0.0
	return WALK


func act(brain: AIBrain) -> void:
	var at: int = brain.picks[index]
	if at < 0:
		return
	var spot: Vector2 = _spot(brain, brain.senses[at])
	if spot == Vector2.INF:
		return
	if _reached(brain, brain.senses[at], spot):
		brain.plan_staff = at
		brain.plan_spot = spot
		return
	var hand: Vector2 = brain.actor.aim_pivot()
	var way: Vector2 = spot.direction_to(hand)
	brain.plan_move = AIBrain.Move.POINT
	brain.plan_point = spot + (way if way != Vector2.ZERO else Vector2.DOWN) * brain.senses[at].reach - (hand - brain.actor.place())


## The ready staff its data keeps for tending, -1 for none.
func _staff(brain: AIBrain) -> int:
	for at in brain.staff_count:
		if brain.uses[at] & use_bit != 0 and brain.ready[at] != 0 and brain.holding[at] == 0:
			var sense: CastSense = brain.senses[at]
			if sense != null and sense.reach > 0.0 and not sense.elements.is_empty():
				return at
	return -1


## The spot it would throw at, of all rooms' beds the one nearest a throw away: a shut bed's it can walk to
## before an open one's, which must be a throw away as it stands; INF for none.
static func _spot(brain: AIBrain, sense: CastSense) -> Vector2:
	var hand: Vector2 = brain.actor.aim_pivot()
	for opened in KINDS:
		var best: Vector2 = Vector2.INF
		var best_off: float = NEAR_ENOUGH if opened else WALKS
		for floor_map in brain.floors():
			if (floor_map.thirsty if opened else floor_map.shut) == 0 or not floor_map.bounds.grow(sense.reach + best_off).has_point(hand):
				continue
			for element in sense.elements:
				var spot: Vector2 = floor_map.mend_spot(element, hand, sense.reach, opened)
				var off: float = absf(hand.distance_to(spot) - sense.reach) if spot != Vector2.INF else INF
				if off <= best_off:
					best_off = off
					best = spot
		if best != Vector2.INF:
			return best
	return Vector2.INF


static func _reached(brain: AIBrain, sense: CastSense, spot: Vector2) -> bool:
	return absf(brain.actor.aim_pivot().distance_to(spot) - sense.reach) <= NEAR_ENOUGH

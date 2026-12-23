extends AIBehaviour
## Keep behind a teammate that fights: a body whose staffs only mend (one that heals and hurts nobody,
## none that harms) has no range band of its own, so it stands where it is of use, BEHIND pixels past a
## teammate on the side away from its target. It goes by the most hurt teammate under `TeamBoard.HURT`,
## which its heal may not reach from here, else by the nearest.
##
## Only a teammate that can hurt a foe is worth hiding behind (`_fights`). With none left it wants
## nothing here and walks to its target as any harmless body does (`chase.gd`), so menders alone never
## back away behind each other and a fight always ends.

## Pixels past its teammate it stands, and within how many of its spot it is there.
const BEHIND: float = 56.0
const SETTLE: float = 14.0
## The shares of BEHIND it tries, the farthest first.
const SHARES: PackedFloat32Array = [1.0, 0.6]
## Its want off its spot (above keeping range, under a heal and a dodge) and on it (above a chase).
const OFF: float = 0.5
const THERE: float = 0.2


func name() -> String:
	return "keep behind"


func want(brain: AIBrain) -> float:
	brain.picks[index] = -1
	if brain.target == null or brain.ward_body() != null or not _only_mends(brain):
		return 0.0
	var mate: Actor = _mate(brain)
	if mate == null:
		return 0.0
	brain.picks[index] = mate.id
	return THERE if brain.actor.place().distance_squared_to(_spot(brain, mate)) <= SETTLE * SETTLE else OFF


func act(brain: AIBrain) -> void:
	var mate: Actor = brain.actor.actors.node_of(brain.picks[index]) as Actor if brain.picks[index] >= 0 else null
	if mate == null:
		return
	var spot: Vector2 = _spot(brain, mate)
	if brain.actor.place().distance_squared_to(spot) <= SETTLE * SETTLE:
		return
	# A POINT plan walks round what is in its way (`AIBrain._steer`).
	brain.plan_move = AIBrain.Move.POINT
	brain.plan_point = spot


## Whether some staff of the brain's may heal a teammate and none of them hurts anybody.
func _only_mends(brain: AIBrain) -> bool:
	var mends: bool = false
	for at in brain.staff_count:
		var sense: CastSense = brain.senses[at]
		if sense == null or sense.empty:
			continue
		if sense.harms():
			return false
		mends = mends or (sense.heals and brain.offered(at, StaffUses.bit(StaffUses.HEAL_ALLY)) != null)
	return mends


## The teammate on the board it keeps behind, or null: the most hurt that fights, else the nearest.
func _mate(brain: AIBrain) -> Actor:
	if brain.board == null or brain.actor.actors == null:
		return null
	var team: int = brain.actor.team()
	var best: Actor = null
	var best_share: float = INF
	var best_far: float = INF
	for slot in TeamBoard.PLACES:
		var who: int = brain.board.mate(team, slot)
		if who < 0 or who == brain.actor.id or brain.actor.actors.team_of(who) != team:
			continue
		var mate: Actor = brain.actor.actors.node_of(who) as Actor
		if mate == null or not AIBrain.can_target(mate) or not _fights(mate):
			continue
		# Every teammate that is well counts alike.
		var share: float = AIBrain.health_of(mate)
		share = share if share < TeamBoard.HURT else 1.0
		var far: float = brain.actor.place().distance_squared_to(mate.place())
		if share < best_share or (share == best_share and far < best_far):
			best = mate
			best_share = share
			best_far = far
	return best


## Whether the next cast of some staff of `mate` hurts.
static func _fights(mate: Actor) -> bool:
	if mate.caster == null:
		return false
	for at in mate.caster.staff_count:
		var sense: CastSense = mate.caster.next_cast_sense(at)
		if sense != null and not sense.empty and sense.harms():
			return true
	return false


## Where it stands behind `mate`: BEHIND past it from the target, nearer where the ground gives out.
static func _spot(brain: AIBrain, mate: Actor) -> Vector2:
	var feet: Vector2 = mate.place()
	var way: Vector2 = Actor.place_of(brain.target).direction_to(feet)
	var actor: Actor = brain.actor
	if actor.projectiles == null:
		return feet + way * BEHIND
	for share: float in SHARES:
		var spot: Vector2 = feet + way * BEHIND * share
		if AISight.stand_clear(actor.projectiles, spot, actor.wall_radius(), actor.hovers_on()) and AISight.line_clear(actor.projectiles, feet, spot):
			return spot
	return feet

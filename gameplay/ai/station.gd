class_name AIStation
extends RefCounted
## Where an AI's body keeps itself in its room by its profile (graveyard GY10; gameplay/ai/README.md,
## "Its place in its room"): its resting place (`AIProfile.rest_at`), where it makes the attacks that are
## made there (`AttackPlan.at_rest`), the door an attack goes under the ground at (`AttackPlan.burrows`), the side of the light it puts out (`AttackPlan.snuffs`), and in view of those below it (`AIProfile.most_below`), and the part of the room it stays in (`AIProfile.stays_in`). All
## steer the walk its brain wrote (`steer`), whatever its behaviour. It keeps nothing: questions of a brain.

## This near its resting place it is there.
const THERE: float = 4.0
## It walks no farther up once the lowest wizard is this near the most its profile lets them be below it.
const VIEW_EDGE: float = 4.0


## Its resting place in the world, or Vector2.INF: it has none, it stands in no room, or nobody could
## stand there (a wall, a hole). Then its attacks of the resting place are made from anywhere.
static func rest_spot(brain: AIBrain) -> Vector2:
	var actor: Actor = brain.actor
	var plan: AttackPlan = AIAttackPlans.current(brain)
	if plan != null and plan.burrows != null:
		var door: int = AIAttackPlans.door_of(brain, plan)
		return actor.digs.spot(door, plan.burrows) if door != AIBrain.ActorsScript.NONE else Vector2.INF
	if plan != null and plan.walks:
		return AIAttackPlans.next_on_round(brain)
	if plan != null and plan.snuffs != null:
		return AIAttackPlans.light_spot(brain, plan) if brain.state != AIBrain.State.ATTACK else Vector2.INF
	if plan != null and plan.shuts > 0.0:
		return AIShut.spot(brain)
	if plan != null and plan.called:
		return AIJoint.spot(brain)
	if not brain.profile.has_rest() or actor.projectiles == null:
		return Vector2.INF
	var room: Rect2 = _room_of(actor)
	if not room.has_area():
		return Vector2.INF
	var grid: RoomGrid = actor.projectiles.grid()
	var share: Vector2 = brain.profile.rest_at
	if actor.half_of != null:
		# The half of a body in two has its place across the room from its whole's.
		share.x = 1.0 - share.x
	var spot: Vector2 = room.position + room.size * share
	if grid.circle_blocked(spot, actor.wall_radius(), true, false, actor.hovers_on()) or actor.would_fall_at(spot, 0.0):
		return Vector2.INF
	return spot


## The room it stands in, its walls counted (no area: in none).
static func _room_of(actor: Actor) -> Rect2:
	if actor.projectiles == null:
		return Rect2()
	var grid: RoomGrid = actor.projectiles.grid()
	if grid.places() == 0:
		return grid.bounds()
	var place: int = grid.place_at(actor.place())
	return grid.place_rect(place) if place != RoomGrid.NO_PLACE else Rect2()


## Beside its resting place, for one that something lies on.
const BESIDE: float = 64.0
## Seconds past an attack's time after which it is made from where it stands (more than the slowest crosses a
## hall in): whatever keeps it off its place, a well or a fire, never silences it.
const GIVES_UP: float = 12.0


## Whether it stands at its resting place, or beside it while a rune or a well lies on it, or has none it
## could stand on, or has tried for GIVES_UP: an attack made there may start.
static func is_there(brain: AIBrain) -> bool:
	var spot: Vector2 = rest_spot(brain)
	if not spot.is_finite() or brain.clock - brain.attack_due >= GIVES_UP:
		return true
	var off: float = brain.actor.place().distance_squared_to(spot)
	return off <= THERE * THERE or (off <= BESIDE * BESIDE and brain.kept_off(spot))


## Whether its resting place is where it goes next: its profile rests there, or the attack under way or the
## next one is made there.
static func goes_next(brain: AIBrain) -> bool:
	var plan: AttackPlan = AIAttackPlans.current(brain)
	if plan != null and plan.shuts > 0.0:
		# At its target's side until it starts; then it stands, and goes as its cards take it.
		return brain.state != AIBrain.State.ATTACK
	if plan != null and plan.called:
		# Up to its partner until they start.
		return brain.state != AIBrain.State.ATTACK
	return brain.profile.rests or (plan != null and (plan.at_rest or plan.burrows != null or plan.snuffs != null or plan.walks))


## Whether it is to be at its resting place `spot` now, or on its way to it: its profile rests there, or
## the attack under way is made there, or the next one is and is due by the time it could have walked there.
static func rest_is_due(brain: AIBrain, spot: Vector2) -> bool:
	if not goes_next(brain):
		return false
	if brain.profile.rests:
		return true
	var actor: Actor = brain.actor
	var walk: float = actor.place().distance_to(spot) / maxf(actor.mover.speed, 1.0) if actor.mover != null else 0.0
	return brain.state == AIBrain.State.ATTACK or brain.attack_due - brain.clock <= walk


## Every step, after its brain wrote its walk: to its resting place while that is due, else no higher
## than its profile lets a wizard be below it, and never out of the part of its room it stays in; but for an
## attack it stands through (`AttackPlan.rooted`).
static func steer(brain: AIBrain, intent: ActorIntent) -> void:
	if brain.profile.has_rest() or goes_next(brain):
		var spot: Vector2 = rest_spot(brain)
		if spot.is_finite() and rest_is_due(brain, spot):
			_walk_to(brain, spot, intent, THERE)
			return
		if not spot.is_finite() and brain.state == AIBrain.State.ATTACK and AIAttackPlans.current(brain).walks and brain.target != null:
			_walk_to(brain, Actor.place_of(brain.target), intent, brain.profile.stands_off)
	if brain.state == AIBrain.State.ATTACK and AIAttackPlans.current(brain).rooted:
		return
	if brain.profile.drives_in and brain.state != AIBrain.State.ATTACK:
		_drive(brain, intent)
	if brain.profile.most_below != 0.0:
		_keep_in_view(brain, intent)
	if brain.profile.stays_in.has_area():
		_keep_inside(brain, intent)


## The part of its room it stays in (`AIProfile.stays_in`), in the world; no area: all of it, or no room.
static func _part_of(brain: AIBrain) -> Rect2:
	var room: Rect2 = _room_of(brain.actor)
	return Rect2(room.position + room.size * brain.profile.stays_in.position, room.size * brain.profile.stays_in.size)


static func _keep_inside(brain: AIBrain, intent: ActorIntent) -> void:
	var part: Rect2 = _part_of(brain)
	if not part.has_area():
		return
	var from: Vector2 = brain.actor.place()
	var inside: Vector2 = from.clamp(part.position, part.end)
	if from.distance_squared_to(inside) > THERE * THERE:
		_walk_to(brain, inside, intent, 0.0)
		return
	if from.x <= part.position.x or from.x >= part.end.x:
		intent.move.x = maxf(intent.move.x, 0.0) if from.x <= part.position.x else minf(intent.move.x, 0.0)
	if from.y <= part.position.y or from.y >= part.end.y:
		intent.move.y = maxf(intent.move.y, 0.0) if from.y <= part.position.y else minf(intent.move.y, 0.0)


## Round its target to the wall side of it (`AIProfile.drives_in`, `AIDrive`), as far as its place in the room lets it.
static func _drive(brain: AIBrain, intent: ActorIntent) -> void:
	var part: Rect2 = _part_of(brain) if brain.profile.stays_in.has_area() else _room_of(brain.actor)
	var north: float = -INF
	if brain.profile.most_below != 0.0:
		north = minf(lowest_wizard(brain.actor) - brain.profile.most_below, part.end.y)
	var spot: Vector2 = AIDrive.way(brain, part, north)
	if spot.is_finite():
		_walk_to(brain, spot, intent, THERE)


static func _keep_in_view(brain: AIBrain, intent: ActorIntent) -> void:
	var from: Vector2 = brain.actor.place()
	var south: float = lowest_wizard(brain.actor) - brain.profile.most_below
	var part: Rect2 = _part_of(brain)
	if part.has_area():
		# No farther than it may go: at that edge it walks along it, and does not stand pushing south.
		south = minf(south, part.end.y)
	var over: float = south - from.y
	if over > 0.0:
		_walk_to(brain, from + Vector2(0.0, over + VIEW_EDGE * 0.5), intent, 0.0)
	elif over > -VIEW_EDGE:
		intent.move.y = maxf(intent.move.y, 0.0)


static func _walk_to(brain: AIBrain, spot: Vector2, intent: ActorIntent, near: float) -> void:
	var way: Vector2 = spot - brain.actor.place()
	if way.length_squared() <= near * near:
		intent.move = Vector2.ZERO
	elif AISight.walk_clear(brain.actor.projectiles, brain.actor.place(), spot, brain.actor.hovers_on()):
		intent.move = way.normalized()
	else:
		intent.move = brain.way_round(spot)


## How far south in the world the lowest wizard of its room stands (-INF with none): of every seat's,
## standing or downed, and the body it drives.
static func lowest_wizard(actor: Actor) -> float:
	var lowest: float = -INF
	if actor.actors == null:
		return lowest
	for seat in actor.actors.SEATS:
		lowest = maxf(lowest, maxf(_low(actor, actor.actors.home_of_seat(seat)), _low(actor, actor.actors.actor_of_seat(seat))))
	return lowest


static func _low(actor: Actor, id: int) -> float:
	if id < 0 or id == actor.id:
		return -INF
	var body := actor.actors.node_of(id) as Actor
	return actor.actors.places[id].y if body != null and body.room == actor.room else -INF

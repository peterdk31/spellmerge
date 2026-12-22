class_name AIStation
extends RefCounted
## Where an AI's body keeps itself in its room by its profile (graveyard GY10; gameplay/ai/README.md,
## "Its place in its room"): its resting place (`AIProfile.rest_at`), where it casts the staffs that are
## cast there (`StaffCards.When.AT_REST`), and in view of those below it (`AIProfile.most_below`). Both
## steer the walk its brain wrote (`steer`), whatever its behaviour. It keeps nothing: questions of a brain.

## This near its resting place it is there.
const THERE: float = 4.0
## A cast out from its resting place keeps it there unless it was carried farther off than this.
const CARRIED: float = 48.0
## It walks no farther up once the lowest wizard is this near the most its profile lets them be below it.
const VIEW_EDGE: float = 4.0


## Its resting place in the world, or Vector2.INF: it has none, it stands in no room, or nobody could
## stand there (a wall, a hole). Then its staffs of the resting place are cast from anywhere.
static func rest_spot(brain: AIBrain) -> Vector2:
	var actor: Actor = brain.actor
	if not brain.profile.has_rest() or actor.projectiles == null:
		return Vector2.INF
	var grid: RoomGrid = actor.projectiles.grid()
	var room: Rect2 = grid.bounds()
	if grid.places() > 0:
		var place: int = grid.place_at(actor.place())
		if place == RoomGrid.NO_PLACE:
			return Vector2.INF
		room = grid.place_rect(place)
	var spot: Vector2 = room.position + room.size * brain.profile.rest_at
	if grid.circle_blocked(spot, actor.wall_radius(), true, false, actor.hovers_on()) or actor.would_fall_at(spot, 0.0):
		return Vector2.INF
	return spot


## Whether staff `at` may be pressed now by when it is for (`StaffCards.when`). A rune or a well on its
## resting place keeps it off, but not from casting.
static func serves_now(brain: AIBrain, at: int) -> bool:
	match brain.whens[at]:
		StaffCards.When.AT_REST:
			var spot: Vector2 = rest_spot(brain)
			return not spot.is_finite() or brain.actor.place().distance_squared_to(spot) <= THERE * THERE or brain.kept_off(spot)
		StaffCards.When.BETWEEN:
			return not _has_one_out(brain.actor)
		StaffCards.When.MEANWHILE:
			return _has_one_out(brain.actor)
	return true


## True while a beam, a swing or a burst of `actor`'s own is out.
static func _has_one_out(actor: Actor) -> bool:
	return actor.spells != null and actor.caster != null and actor.spells.in_hand(actor.caster.number)


## Whether it is to be at its resting place `spot` now, or on its way to it: its profile rests there, a
## cast it made there is out, or one of the staffs cast there winds up, or is ready by the time it could
## have walked there.
static func rest_is_due(brain: AIBrain, spot: Vector2) -> bool:
	if brain.profile.rests:
		return true
	var actor: Actor = brain.actor
	if actor.caster == null or actor.spells == null:
		return false
	var away: float = actor.place().distance_to(spot)
	var walk: float = away / maxf(actor.mover.speed, 1.0) if actor.mover != null else 0.0
	for at in brain.staff_count:
		if brain.whens[at] != StaffCards.When.AT_REST:
			continue
		if actor.caster.is_winding(at) or actor.spells.cooldown_left(actor.caster.number, at) <= walk:
			return true
		if away <= CARRIED and _has_one_out(actor):
			return true
	return false


## Every step, after its brain wrote its walk: to its resting place while that is due, else no higher
## than its profile lets a wizard be below it.
static func steer(brain: AIBrain, intent: ActorIntent) -> void:
	if brain.profile.has_rest():
		var spot: Vector2 = rest_spot(brain)
		if spot.is_finite() and rest_is_due(brain, spot):
			_walk_to(brain, spot, intent, THERE)
			return
	if brain.profile.most_below > 0.0:
		_keep_in_view(brain, intent)


static func _keep_in_view(brain: AIBrain, intent: ActorIntent) -> void:
	var from: Vector2 = brain.actor.place()
	var over: float = lowest_wizard(brain.actor) - from.y - brain.profile.most_below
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

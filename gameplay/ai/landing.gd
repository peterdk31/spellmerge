class_name AILanding
extends RefCounted
## Where an AI's body comes back from somewhere it steers to unseen (a vanish; graveyard GY13; the owner,
## 2026-12-22): a spot it gets to in a straight line within the reach its relic gives it, as a player
## would have to. The spots are the squares of SPOT pixels round it, looked at in an order one roll picks,
## each once, so if any is free it is found. A pure question of the room: it keeps nothing.

const ActorsScript := preload("res://core/actors/actors.gd")

## The side of the squares looked at, pixels.
const SPOT: float = 16.0
## A place nearer than this to where it stands is not elsewhere.
const LEAST_WAY: float = 64.0


## A spot for `actor` at most `reach` pixels off that keeps `plan`'s distances, or Vector2.INF when none
## is free: in the room it is in, where its body can stand (over props and pits only while its hover
## outlasts the `seconds` until it is back) and walk to in a line. `roll`: 0 to 1, where the looking begins.
static func find(actor: Actor, plan: RelicPlan, reach: float, seconds: float, roll: float) -> Vector2:
	if actor.projectiles == null or reach < LEAST_WAY:
		return Vector2.INF
	var grid: RoomGrid = actor.projectiles.grid()
	var from: Vector2 = actor.place()
	var place: int = grid.place_at(from) if grid.places() > 0 else RoomGrid.NO_PLACE
	if grid.places() > 0 and place == RoomGrid.NO_PLACE:
		# On a doorway between two rooms: it waits until it is in one.
		return Vector2.INF
	var hovers: bool = actor.hovers_on(seconds)
	var radius: float = actor.wall_radius()
	var side: int = 2 * floori(reach / SPOT) + 1
	var spots: int = side * side
	var at: int = mini(int(roll * spots), spots - 1)
	# A step with no factor in common with the count goes through every spot once.
	var stride: int = _stride(spots)
	for n in spots:
		var way: Vector2 = (Vector2(at % side, at / side) - Vector2.ONE * (side / 2)) * SPOT
		at = (at + stride) % spots
		var far: float = way.length_squared()
		var spot: Vector2 = from + way
		if far < LEAST_WAY * LEAST_WAY or far > reach * reach or not keeps_off(actor, spot, plan):
			continue
		if grid.circle_blocked(spot, radius, true, false, hovers) or actor.would_fall_at(spot, seconds):
			continue
		if place != RoomGrid.NO_PLACE and grid.place_at(spot) != place:
			continue
		if AIWays.walk_line(actor.projectiles, from, spot, radius, hovers):
			return spot
	return Vector2.INF


## True when `spot` is at least `plan.clearance` from every seat's wizard, standing or downed, and from the
## body it drives, and none of them stands more than `plan.most_below` below it.
static func keeps_off(actor: Actor, spot: Vector2, plan: RelicPlan) -> bool:
	if actor.actors == null:
		return true
	for seat in ActorsScript.SEATS:
		if not _keeps_off(actor, actor.actors.home_of_seat(seat), spot, plan) or not _keeps_off(actor, actor.actors.actor_of_seat(seat), spot, plan):
			return false
	return true


static func _keeps_off(actor: Actor, id: int, spot: Vector2, plan: RelicPlan) -> bool:
	if id == ActorsScript.NONE or id == actor.id:
		return true
	var foe: Vector2 = actor.actors.places[id]
	return spot.distance_squared_to(foe) >= plan.clearance * plan.clearance and (plan.most_below <= 0.0 or foe.y - spot.y <= plan.most_below)


## The first number from a golden share of `count` on that shares no factor with it.
static func _stride(count: int) -> int:
	var stride: int = maxi(count * 5 / 8, 1)
	while _shared_factor(stride, count) != 1:
		stride += 1
	return stride


static func _shared_factor(a: int, b: int) -> int:
	while b != 0:
		var rest: int = a % b
		a = b
		b = rest
	return a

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
## and `most_below` (its profile's) is free: in the room it is in, where its body can stand (over props and pits only while its hover
## outlasts the `seconds` until it is back) and walk to in a line. `roll`: 0 to 1, where the looking begins.
static func find(actor: Actor, plan: RelicPlan, most_below: float, reach: float, seconds: float, roll: float) -> Vector2:
	if actor.projectiles == null or reach < LEAST_WAY:
		return Vector2.INF
	var from: Vector2 = actor.place()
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
		if far >= LEAST_WAY * LEAST_WAY and far <= reach * reach and serves(actor, spot, plan, most_below, seconds):
			return spot
	return Vector2.INF


## True when `actor` may come back at `spot`: it keeps the distances, its body can stand there, and it
## gets there in a line in the room it is in (none while it is on a doorway between two).
static func serves(actor: Actor, spot: Vector2, plan: RelicPlan, most_below: float, seconds: float) -> bool:
	if not keeps_off(actor, spot, plan.clearance, most_below):
		return false
	var grid: RoomGrid = actor.projectiles.grid()
	var from: Vector2 = actor.place()
	var hovers: bool = actor.hovers_on(seconds)
	var radius: float = actor.wall_radius()
	if grid.circle_blocked(spot, radius, true, false, hovers) or actor.would_fall_at(spot, seconds):
		return false
	if grid.places() > 0:
		var place: int = grid.place_at(from)
		if place == RoomGrid.NO_PLACE or grid.place_at(spot) != place:
			return false
	return AIWays.walk_line(actor.projectiles, from, spot, radius, hovers)


## True when `spot` is at least `clearance` from every seat's wizard, standing or downed, and from the
## body it drives, and none of them stands more than `most_below` below it (0: no limit).
static func keeps_off(actor: Actor, spot: Vector2, clearance: float, most_below: float) -> bool:
	if actor.actors == null:
		return true
	for seat in ActorsScript.SEATS:
		if _too_near(actor, actor.actors.home_of_seat(seat), spot, clearance) or _too_near(actor, actor.actors.actor_of_seat(seat), spot, clearance):
			return false
	return is_zero_approx(most_below) or AIStation.lowest_wizard(actor) - spot.y <= most_below


static func _too_near(actor: Actor, id: int, spot: Vector2, clearance: float) -> bool:
	return id != ActorsScript.NONE and id != actor.id and spot.distance_squared_to(actor.actors.places[id]) < clearance * clearance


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

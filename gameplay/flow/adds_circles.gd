class_name AddsCircles
extends RefCounted
## The adds that circle their caller (`EnemyAdds.circle_radius`), each as a row: its place on the
## circle, out of how many, and the angle of that place now. The circle turns evenly round wherever its
## caller stands, and every step each add is sent to its place (`Mover.glide_to`): it slides there from
## where it rose, then goes along with it. An add that falls leaves its place empty; the next to come
## takes the empty place nearest to it. An add still rising stands till it has risen; one a wizard
## possesses is theirs to walk and slides back after; a caller possessed keeps its circle. Flow's state
## (it holds one).

const ActorsScript := preload("res://core/actors/actors.gd")

## State as who they point at (core/sim/README.md).
const REFS: Array[StringName] = [&"adds", &"callers"]

var adds: Array[Node] = []
var callers: Array[Node] = []
## Which of its caller's entries each is of (`Phases.adds_key`): one circle an entry.
var keys: PackedInt32Array = PackedInt32Array()
var places: PackedInt32Array = PackedInt32Array()
## How many places its circle has.
var of: PackedInt32Array = PackedInt32Array()
## The angle of its place now, in radians.
var angles: PackedFloat64Array = PackedFloat64Array()
## Seconds it may still take to its place for the first time (0: it is there, or has had its time: whatever
## holds one back never holds up those that wait for the circle, `Actor.circled_coming`).
var coming: PackedFloat64Array = PackedFloat64Array()

## The most seconds one takes, once risen, and this near its place (px) it is there.
const COMING_MOST: float = 5.0
const THERE: float = 6.0


## The add `add` of `caller`'s entry `key` joins its circle, one of `most` places when it is the first
## on it: at the empty place nearest to its way from the caller. A full circle makes room for one more
## (the others slide closer together).
func join(add: Actor, caller: Actor, key: int, most: int) -> void:
	var way: float = DMath.angle(Actor.place_of(add) - Actor.place_of(caller))
	var row: int = _first_of(caller, key)
	var count: int = maxi(most, 1)
	# The angle of the circle's place 0: the first add's own way for a new circle.
	var from: float = way
	if row >= 0:
		count = of[row]
		from = angles[row] - TAU * float(places[row]) / float(count)
	var taken := PackedInt32Array()
	for i in adds.size():
		if callers[i] == caller and keys[i] == key:
			taken.append(places[i])
	if taken.size() >= count:
		count = taken.size() + 1
		for i in adds.size():
			if callers[i] == caller and keys[i] == key:
				of[i] = count
				angles[i] = from + TAU * float(places[i]) / float(count)
	var best: int = -1
	var best_off: float = INF
	for at in count:
		var off: float = absf(angle_difference(way, from + TAU * float(at) / float(count)))
		if not taken.has(at) and off < best_off:
			best = at
			best_off = off
	adds.append(add)
	callers.append(caller)
	keys.append(key)
	places.append(best)
	of.append(count)
	angles.append(from + TAU * float(best) / float(count))
	coming.append(COMING_MOST)
	add.circles_id = caller.id
	add.circle_place = best
	caller.circled_by += 1
	caller.circled_coming += 1


## Every circle turns on by `delta` and each add is sent to its place. One that went, or whose caller
## did, leaves the circle.
func step(delta: float) -> void:
	for i in range(adds.size() - 1, -1, -1):
		var add := adds[i] as Actor if is_instance_valid(adds[i]) else null
		var caller := callers[i] as Actor if is_instance_valid(callers[i]) else null
		if add == null or add.is_dying() or caller == null or caller.is_dying():
			_leave(i, add)
			continue
		var entry: EnemyAdds = add.called_as
		angles[i] = wrapf(angles[i] + deg_to_rad(entry.circle_speed) * delta, 0.0, TAU)
		var spot: Vector2 = Actor.place_of(caller) + DMath.rotated(Vector2.RIGHT, angles[i]) * entry.circle_radius
		if coming[i] > 0.0 and not add.is_spawning():
			coming[i] = 0.0 if Actor.place_of(add).distance_squared_to(spot) <= THERE * THERE else maxf(coming[i] - delta, 0.0)
			if coming[i] == 0.0:
				caller.circled_coming -= 1
		if add.mover == null:
			continue
		if add.possessed_by != null:
			add.mover.glide_off()
		else:
			add.mover.glide_to(spot, entry.circle_slide)


## No circles (the room's enemies went).
func clear() -> void:
	for i in range(adds.size() - 1, -1, -1):
		_leave(i, null)


func _first_of(caller: Node, key: int) -> int:
	for i in adds.size():
		if callers[i] == caller and keys[i] == key:
			return i
	return -1


func _leave(at: int, add: Actor) -> void:
	if add != null:
		add.circles_id = ActorsScript.NONE
		if add.mover != null:
			add.mover.glide_off()
	var caller := callers[at] as Actor if is_instance_valid(callers[at]) else null
	if caller != null:
		caller.circled_by -= 1
		caller.circled_coming -= int(coming[at] > 0.0)
	adds.remove_at(at)
	callers.remove_at(at)
	keys.remove_at(at)
	places.remove_at(at)
	of.remove_at(at)
	angles.remove_at(at)
	coming.remove_at(at)

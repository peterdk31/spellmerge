class_name Regrowth
extends RefCounted
## The broken props that will rise again (`RoomBase.regrowth`, `PropRegrowth`) and when: Flow's state
## (hashed, snapshotted), pure rules. Flow stands the new one once its row is due and nobody is in its way.

## A row a broken prop, in the order they broke: its room, its actor id (what is left of it stands till
## then), the seconds to go, and whether an attack called it up (it waits for no turn).
var rooms: PackedInt32Array = PackedInt32Array()
var actors: PackedInt32Array = PackedInt32Array()
var left: PackedFloat32Array = PackedFloat32Array()
var called: PackedByteArray = PackedByteArray()


func clear() -> void:
	rooms.clear()
	actors.clear()
	left.clear()
	called.clear()


## The prop `actor` of `room` broke: it is due in `seconds`.
func broke(room: int, actor: int, seconds: float) -> void:
	if actors.has(actor):
		return
	rooms.append(room)
	actors.append(actor)
	left.append(seconds)
	called.append(0)


## Whether the prop `actor` is to rise again.
func names(actor: int) -> bool:
	return actors.has(actor)


func remove(row: int) -> void:
	rooms.remove_at(row)
	actors.remove_at(row)
	left.remove_at(row)
	called.remove_at(row)


## Calls up `count` of the props of `room`, dealt round `round_whom` (the players' places): each in turn
## the nearest to them not yet called, so everyone has one near before anyone has two. `at` tells a row's
## place ((row: int) -> Vector2).
func call_up(room: int, count: int, round_whom: PackedVector2Array, at: Callable) -> void:
	if round_whom.is_empty():
		return
	for n in count:
		var here: Vector2 = round_whom[n % round_whom.size()]
		var best: int = -1
		var near: float = INF
		for row in rooms.size():
			if rooms[row] != room or called[row] != 0:
				continue
			var far: float = here.distance_squared_to(at.call(row) as Vector2)
			if far < near:
				best = row
				near = far
		if best < 0:
			return
		called[best] = 1
		left[best] = 0.0

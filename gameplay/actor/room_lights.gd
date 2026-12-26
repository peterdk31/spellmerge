class_name RoomLights
extends RefCounted
## The lights of the room a body stands in: the props that shine in the state they are in and that a hit would put out
## (`PropBase.put_out_by`). Questions only, by the actor table; nothing here names a prop, and nothing is kept.

## Not state: scratch.
const DERIVED: Array[StringName] = [&"_ids"]
## No element asked for.
const ANY: Array[StringName] = []
static var _ids: PackedInt32Array = PackedInt32Array()


## The nearest to `actor` that one of `elements` puts out (of two as near the lower id), or null.
static func nearest(actor: Actor, elements: Array[StringName]) -> Actor:
	var found: Actor = null
	if actor.actors == null:
		return found
	var best: float = INF
	for n in actor.actors.open_ids(_ids):
		var id: int = _ids[n]
		var off: float = actor.actors.places[id].distance_squared_to(actor.place())
		if off < best and shines(actor, id, elements):
			best = off
			found = actor.actors.node_of(id) as Actor
	return found


## How many shine in the room of `actor` that anything could put out, counted no further than `most`.
static func count(actor: Actor, most: int) -> int:
	var found: int = 0
	if actor.actors == null:
		return found
	for n in actor.actors.open_ids(_ids):
		if found >= most:
			break
		if shines(actor, _ids[n], ANY):
			found += 1
	return found


## Whether actor `id` is a light of the room of `actor` that one of `elements` (none: any) puts out now.
static func shines(actor: Actor, id: int, elements: Array[StringName]) -> bool:
	var body := actor.actors.node_of(id) as Actor
	if body == null or body.prop == null or body.room != actor.room or body.state_triggers == null or body.is_dying():
		return false
	return body.prop.put_out_by(body.state_triggers.current(), elements)

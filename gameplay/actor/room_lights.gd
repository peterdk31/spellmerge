class_name RoomLights
extends RefCounted
## The lights of the room a body stands in: the props that shine in the state they are in and that a hit would put out
## (`PropBase.put_out_by`). Questions only, by the actor table; nothing here names a prop, and nothing is kept.

## Not state: scratch.
const DERIVED: Array[StringName] = [&"_ids", &"_dial", &"_hours"]
## No element asked for.
const ANY: Array[StringName] = []
static var _ids: PackedInt32Array = PackedInt32Array()
static var _dial: PackedInt32Array = PackedInt32Array()
static var _hours: PackedFloat64Array = PackedFloat64Array()
## The topmost may stand this little (radians) short of straight above the middle and still be the first.
const TOP: float = 0.05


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


## The lights of the room of `actor`, burning or not, as the hours of a dial: from the topmost clockwise round their
## middle. (One list for all who ask: read it at once.)
static func dial(actor: Actor) -> PackedInt32Array:
	_dial.clear()
	_hours.clear()
	if actor.actors == null:
		return _dial
	var middle := Vector2.ZERO
	for n in actor.actors.open_ids(_ids):
		if _is_light_of(actor, _ids[n]):
			_dial.append(_ids[n])
			middle += actor.actors.places[_ids[n]]
	middle /= maxf(_dial.size(), 1.0)
	for id: int in _dial:
		_hours.append(wrapf(DMath.angle(actor.actors.places[id] - middle) + PI * 0.5 + TOP, 0.0, TAU))
	for n in range(1, _dial.size()):
		var id: int = _dial[n]
		var hour: float = _hours[n]
		var to: int = n
		while to > 0 and _hours[to - 1] > hour:
			_dial[to] = _dial[to - 1]
			_hours[to] = _hours[to - 1]
			to -= 1
		_dial[to] = id
		_hours[to] = hour
	return _dial


static func _is_light_of(actor: Actor, id: int) -> bool:
	var body := actor.actors.node_of(id) as Actor
	return body != null and body.prop != null and body.room == actor.room and not body.is_dying() and body.prop.is_light()

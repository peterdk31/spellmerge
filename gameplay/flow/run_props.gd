class_name RunProps
extends RefCounted
## The props a run stands in its rooms besides what their layouts place (meta progression MP8: the
## folk's cage, docs/milestones/meta-progression.md, "Hub folk and islets"): told by the run area as a
## run begins (`run_prop_placed(room, prop)`), each stood the first time its room is entered, on clear
## ground above the room's middle (`spot_in`: off the middle, where the portal home, the keys and the
## rewards lie), or in the zone ZONE its template marks for it (a rescue room's cage). Flow knows no kind of prop here: a prop is its registry id. Flow's state (hashed,
## snapshotted), renewed with each run's map.

## How far above a room's middle a run's prop stands (world pixels), and how far round it clear
## ground is looked for.
const ABOVE: float = 72.0
const GROUND: float = 24.0
## The zone of a room made round such a prop.
const ZONE: StringName = &"run_prop"

## The props, a row each: the room (world-wide) and the prop's id.
var rooms: PackedInt32Array = PackedInt32Array()
var props: Array[StringName] = []


func clear() -> void:
	rooms = PackedInt32Array()
	props.clear()


## The prop `prop` stands in room `room` (once a room and prop).
func add(room: int, prop: StringName) -> void:
	if room < 0 or prop == &"":
		return
	for at in rooms.size():
		if rooms[at] == room and props[at] == prop:
			return
	rooms.append(room)
	props.append(prop)


## The props of room `room`, in the order told.
func of_room(room: int) -> Array[StringName]:
	var found: Array[StringName] = []
	for at in rooms.size():
		if rooms[at] == room:
			found.append(props[at])
	return found


## Where a run's prop stands in a room whose rectangle is `rect` (world pixels, before it is put on
## clear ground): the middle of its zone ZONE (`places`), else ABOVE its middle, kept inside it.
static func spot_in(rect: Rect2, places: RoomPlaces = null) -> Vector2:
	var zone: Rect2 = places.zone(ZONE) if places != null else Rect2()
	if zone.has_area():
		return zone.get_center().floor()
	var middle: Vector2 = rect.get_center()
	return Vector2(middle.x, maxf(middle.y - ABOVE, rect.position.y + GROUND)).floor()

class_name LaidPlaces
extends RefCounted
## Which place (a biome's id, or the hub's) each laid piece of the world stands in, for the looks that
## draw from that place's shared texture page (`TexturePage`): Feel tells it as each piece is laid
## (`lay`, gameplay/feel/ground/ground_layout.gd, before the world's bodies are set up), a look asks it
## once as it is set up. View only: nothing of the game reads it. Not state.

const EventsScript := preload("res://core/events/events.gd")

static var _places: Dictionary[int, StringName] = {}


## Piece `number` was laid as `layout_root` from the template `room` (null: unknown). It stands in the
## biome its layout says (`RoomBase.BIOME_META`, a borrowed room's too), a bridge in that of the room at
## its first end, any other (the hub) in its template's own. The first room is a new world: the last
## one's are forgotten.
static func lay(number: int, room: RoomBase, layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		_places.clear()
	var place: StringName = room.biome if room != null else &""
	if layout_root != null and layout_root.has_meta(RoomBase.BIOME_META):
		place = StringName(layout_root.get_meta(RoomBase.BIOME_META))
	elif layout_root != null and layout_root.has_meta(PieceShape.BRIDGE_ENDS_META):
		var ends := PackedInt32Array(layout_root.get_meta(PieceShape.BRIDGE_ENDS_META))
		if not ends.is_empty():
			place = of_piece(ends[0])
	_places[number] = place


## The place piece `number` stands in; for a piece not laid (a point in no piece, the hub's one room)
## the first room's. Empty: none known, and a look then draws from whichever page has its art.
static func of_piece(number: int) -> StringName:
	return _places.get(number, _places.get(EventsScript.FIRST_ROOM, &""))


## Forgets every piece (tests).
static func forget() -> void:
	_places.clear()

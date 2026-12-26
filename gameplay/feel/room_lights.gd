extends RefCounted
## The light, the shade and the air of the place stood in (docs/milestones/graveyard.md, "Light"): each
## room of a laid world is lit by its own template (`RoomBase.ambient`, `shade`) and its own air drifts in
## it (`RoomBase.air`), so a biome is as light and as dusty as its own rooms say, and the next one is
## lit another way.
##
## - **In the world, not in the view:** a place has one light, whoever looks. Two views of a split
##   screen with players in two biomes each show their own, and one view over a join shows both.
## - **Smooth:** the light runs softly from one room's into the next's over about three cells
##   (`NearestRooms.softened`, ~200 px, across their join), so it changes under a player as they cross and
##   never in one jump; the airs mix there (`room_air.gd`).
## - **Bridges and the void** take the room they are nearest: a walkway's own numbers are not read.
## - **A borrowed room keeps its own** (`MapRules.borrows`): its floor and walls are its template's, drawn
##   for that light, so it stands in a graveyard as the piece of crypt it is.
## - **One light, nothing to do:** a world whose rooms all name the same light (every crypt world) has no
##   `map`, and the light's pass is as it was: one `ambient` and one `shade`. So with the airs.
##
## View only: nothing in the game reads it. It knows the rooms by the grid's places and Feel's room hearing
## (`room_of`); the spectacle, which owns it, hands `map` to the spell light and gives the airs off.

const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const NearestRoomsScript := preload("res://gameplay/feel/nearest_rooms.gd")
const RoomAirScript := preload("res://gameplay/feel/room_air.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")

## The spells' light by day (a share of the dusk's), the light under which a place is a dark hall, what lies in
## the dark a spell uncovers there, and the least dark it is made up for (`glow_in`).
const GLOW_BY_DAY: float = 0.4
const GLOW_HALL: float = 0.1
const GLOW_HALL_DARK: float = 0.6
const GLOW_LEAST_DARK: float = 0.3

## The pieces (Feel's room hearing: each place's template).
var pieces: RoomHearingScript = null
## Each part of the world's dark (its room's `ambient` times its `shade`; alpha: its `light_fall`), over `map_rect` of the world;
## null: one light everywhere. Read only.
var map: ImageTexture = null
var map_rect: Rect2 = Rect2()
## How much brighter bodies are drawn (`RoomBase.body_lift`) where the rooms are lit alike: the first
## room's, as the spectacle's `ambient`.
var one_lift: float = 1.0
## The room lit alike everywhere, for `glow_at` (the first one's; null: none, plain daylight).
var one_room: RoomBase = null
## Each air of the world, where its rooms name more than one (none: one air everywhere). Read only.
var airs: Array[RoomAirScript] = []

## How far the dark halls are drawn dim (0 black, 1 dim; `DarkHallsSetting`), set by `set_dim`. Read only.
var dim: float = 0.0

var _table: RampTableScript = null
## Where the rooms' looks differ: each part's look and each look's lift (null: `one_lift` everywhere).
var _nearest: NearestRoomsScript = null
var _lifts: PackedFloat32Array = PackedFloat32Array()
var _looks: Array[RoomBase] = []
var _laid_places: int = -1
var _laid_world: int = -1


## Airs whose colours are rows of `table` (the spectacle's, shared with the motes).
func _init(table: RampTableScript) -> void:
	_table = table


## Once a frame, from `grid` (null: no places, one light): the rooms read again for a new world (a run's,
## a restore's). True when they were.
func lay(grid: RoomGrid) -> bool:
	var places: int = grid.places() if grid != null else 0
	var world: int = pieces.world() if pieces != null else 0
	if places == _laid_places and world == _laid_world:
		return false
	_laid_places = places
	_laid_world = world
	map = null
	map_rect = Rect2()
	airs.clear()
	_nearest = null
	_lifts.clear()
	_looks.clear()
	if pieces != null:
		_read(grid, places)
	return true


## Whether a body is drawn brighter anywhere in the world.
func lifts() -> bool:
	if _nearest == null:
		return one_lift > 1.0
	for lift: float in _lifts:
		if lift > 1.0:
			return true
	return false


## How much brighter a body at world point `at` is drawn than its room's dark leaves it.
func lift_at(at: Vector2) -> float:
	return _lifts[_nearest.at(at)] if _nearest != null else one_lift


## How the spells' light shows at world point `at` (gameplay/feel/spell_glow.gd): by how much it is made up for
## the dark it is drawn under, times its room's `spell_glow` (x), and how far it uncovers a dark hall (y, 0 to 1).
func glow_at(at: Vector2) -> Vector2:
	return glow_of(_looks[_nearest.at(at)] if _nearest != null else one_room, dim)


## `glow_at` in `room` (null: plain daylight), its dark hall drawn `share` of the way to dim.
static func glow_of(room: RoomBase, share: float) -> Vector2:
	if room == null:
		return Vector2(GLOW_BY_DAY, 0.0)
	return glow_in(DarkHallsSetting.ambient_of(room, share) * room.shade.get_luminance(), room.spell_glow)


## ... where the dark leaves `dark` of the art, in a place that shows it `asked` strong.
static func glow_in(dark: float, asked: float) -> Vector2:
	if dark < GLOW_HALL:
		return Vector2(asked / GLOW_HALL_DARK, minf(asked, 1.0))
	return Vector2(asked * lerpf(1.0, GLOW_BY_DAY, smoothstep(0.65, 1.0, dark)) / maxf(dark, GLOW_LEAST_DARK), 0.0)


## Gives off every air's motes owed since the last call, each where it drifts (`AirMotes.give_off_in`).
func give_off_in(now: float, pool: MotesScript, seen: ViewBoxesScript, bounds: Rect2, share: float) -> void:
	for air: RoomAirScript in airs:
		air.give_off_in(now, pool, seen, bounds, share)


## The world's rooms by the look each names; a map and airs only where they differ.
func _read(grid: RoomGrid, places: int) -> void:
	var rects: Array[Rect2] = []
	var number_of := PackedInt32Array()
	var looks: Array[RoomBase] = []
	for place in places:
		var room: RoomBase = pieces.room_of(place)
		if room == null or room.walkway:
			continue
		var number: int = _number_in(looks, room)
		if number == NearestRoomsScript.NUMBERS:
			push_warning("Room lights: more than %d looks in one world; the rest are lit as the first room." % number)
			number = 0
		elif number == looks.size():
			looks.append(room)
		rects.append(grid.place_rect(place))
		number_of.append(number)
	if looks.size() < 2:
		return
	var nearest := NearestRoomsScript.new(rects, number_of)
	_nearest = nearest
	var sources: Array[MoteSource] = []
	for look: RoomBase in looks:
		_lifts.append(look.body_lift)
		if not sources.has(look.air):
			sources.append(look.air)
	_looks = looks
	_paint()
	if sources.size() > 1:
		for source: MoteSource in sources:
			if source != null:
				airs.append(_air_of(source, looks, nearest))


## The dark halls drawn `share` of the way to dim. True when that changed.
func set_dim(share: float) -> bool:
	if share == dim:
		return false
	dim = share
	if _looks.any(func(look: RoomBase) -> bool: return look.dark_hall):
		_paint()
	return true


## The map of the looks' darks, where they differ.
func _paint() -> void:
	var darks := PackedColorArray()
	for look: RoomBase in _looks:
		var ambient: float = DarkHallsSetting.ambient_of(look, dim)
		darks.append(Color(look.shade.r * ambient, look.shade.g * ambient, look.shade.b * ambient, look.light_fall()))
	map = null
	map_rect = Rect2()
	if darks.count(darks[0]) < darks.size():
		map = ImageTexture.create_from_image(_nearest.softened(darks))
		map_rect = _nearest.covers()


## The first of `looks` with `room`'s light, its softness, its lift, its spells' light and air (how many there are: none).
static func _number_in(looks: Array[RoomBase], room: RoomBase) -> int:
	for i in looks.size():
		if looks[i].ambient == room.ambient and looks[i].dark_hall == room.dark_hall and looks[i].shade == room.shade and looks[i].soft_light == room.soft_light and looks[i].body_lift == room.body_lift and looks[i].spell_glow == room.spell_glow and looks[i].air == room.air:
			return i
	return looks.size()


func _air_of(source: MoteSource, looks: Array[RoomBase], nearest: NearestRoomsScript) -> RoomAirScript:
	var is_mine := PackedByteArray()
	for look: RoomBase in looks:
		is_mine.append(1 if look.air == source else 0)
	var air := RoomAirScript.new(_table, nearest, is_mine)
	air.use(source)
	return air

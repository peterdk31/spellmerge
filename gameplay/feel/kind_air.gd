extends RefCounted
## Each room kind's air motes (connected biomes CB12b, docs/milestones/connected-biomes.md): what a
## kind names to drift in its rooms' air (`RoomKind.air_motes`, a `MoteSource`), besides the room's
## own (`RoomBase.air`, gameplay/feel/air_motes.gd). Every room of a biome whose kind names air motes
## gives them off from inside its own place alone (the grid's place rectangle: a room's slab, 32 px
## clear of every other), within the part of the world in view (`AirMotes.area_of`), so a fountain's
## glimmer is born only in the fountain's room (a mote born at its edge may sway a few pixels past it
## over its short life, as the room's own dust does). Each room is an `AirMotes` of its
## own (its colours rows of the ramp table, its owed motes), made as the biome is laid, never in a
## frame.
##
## **Within the motes' limits:** together they hold at most SHARE of the motes' ring at once, split
## evenly between the rooms near the view; the pool's density (the "Particles" setting, CB6's split
## budget's rungs) thins them as every mote. View only: nothing in the game reads it; it knows the
## rooms only by the grid's places and Feel's room hearing (`kind_of`, `is_walkway`), and the motes
## only by their pool.
##
## **Near rooms only** (the performance pass of 2026-12-13: "Far away rooms should not impact
## performance"): with Feel's near places (`near_places.gd`, gathered for the same views' boxes), a
## frame looks only at the rooms on near places, and walks those with a part in view. A far room gives off nothing anyway (no part of it is in
## a view's box grown by `AirMotes.VIEW_MARGIN`, far inside the near places' margin); one that comes
## into view is handed the clock of the frame before (`AirMotes.rest`), as if it had been walked every frame.

const AirMotesScript := preload("res://gameplay/feel/air_motes.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")

## The most of the motes' ring every kind's air together may hold at once: half the room's air's.
const SHARE: float = AirMotesScript.RING_SHARE * 0.5

## The pieces (Feel's room hearing: each place's kind, which places are walkways).
var pieces: RoomHearingScript = null
var _table: RampTableScript = null
## By room with air motes: its air, its place on the grid and its rectangle.
var _airs: Array[AirMotesScript] = []
var _places: PackedInt32Array = PackedInt32Array()
var _rects: Array[Rect2] = []
var _laid_places: int = -1
var _laid_world: int = -1
## By place of the grid laid: its room's index in `_airs` (-1: none).
var _air_of_place: PackedInt32Array = PackedInt32Array()
## By room: the frame (`_frames`) it was last walked in.
var _walked: PackedInt32Array = PackedInt32Array()
## The frames `give_off_in` was called in, and the clock of the last one.
var _frames: int = 0
var _last_now: float = -1.0
## The rooms near this frame, by index (scratch).
var _near_rooms: PackedInt32Array = PackedInt32Array()
## `give_off`'s one box, as views (kept: nothing is made a frame).
var _one: ViewBoxesScript = ViewBoxesScript.new()


## Air whose colours are rows of `table` (the spectacle's, shared with the motes).
func _init(table: RampTableScript) -> void:
	_table = table


## Once a frame, from `grid` (null: no places): the rooms read again for a new biome (a new world,
## a restore's), each room whose kind names air motes made an air of its own.
func lay(grid: RoomGrid) -> void:
	var places: int = grid.places() if grid != null else 0
	var world: int = pieces.world() if pieces != null else 0
	if places == _laid_places and world == _laid_world:
		return
	_laid_places = places
	_laid_world = world
	_airs.clear()
	_places.resize(0)
	_rects.clear()
	_air_of_place.resize(places)
	_air_of_place.fill(-1)
	if pieces == null:
		_walked.resize(0)
		return
	for place in places:
		if pieces.is_walkway(place):
			continue
		var kind: RoomKind = pieces.kind_of(place)
		if kind == null or kind.air_motes == null:
			continue
		var air := AirMotesScript.new(_table)
		air.use(kind.air_motes)
		if air.look == null:
			continue
		_air_of_place[place] = _airs.size()
		_airs.append(air)
		_places.append(place)
		_rects.append(grid.place_rect(place))
	_walked.resize(_airs.size())
	_walked.fill(-1)
	_near_rooms.resize(_airs.size())


## Give off every room's motes owed since the last call, at Feel's clock `now`, into `pool` (null:
## none: the particles, the light or the ambient particles are off), each over its own room within
## `view` (the world's part on screen; empty: all of each room).
func give_off(now: float, pool: MotesScript, view: Rect2) -> void:
	_one.set_one(view)
	give_off_in(now, pool, _one)


## As `give_off`, each room within the views' boxes `seen` (each view's own; none: all of each room),
## `scale` times as many (EffectsQuality.air_share).
## With `near_places` (Feel's, gathered for `seen`'s boxes), only the rooms on near places (the class
## doc).
func give_off_in(now: float, pool: MotesScript, seen: ViewBoxesScript, scale: float = 1.0, near_places: NearPlacesScript = null) -> void:
	_frames += 1
	var before: float = _last_now
	_last_now = now
	var rooms: int = 0
	if near_places != null and not seen.is_empty() and near_places.near.size() == _air_of_place.size():
		for at in near_places.near_count:
			var place: int = near_places.near_list[at]
			var i: int = _air_of_place[place]
			if i >= 0:
				_near_rooms[rooms] = i
				rooms += 1
	else:
		for i in _airs.size():
			_near_rooms[rooms] = i
			rooms += 1
	# Only the rooms with a part in view are walked: the others would give off nothing.
	var near: int = 0
	for at in rooms:
		var i: int = _near_rooms[at]
		if seen.is_empty() or seen.total_area(AirMotesScript.VIEW_MARGIN, _rects[i]) > 0.0:
			_near_rooms[near] = i
			near += 1
	var share: float = SHARE * scale / float(maxi(near, 1))
	for at in near:
		var i: int = _near_rooms[at]
		if _walked[i] >= 0 and _walked[i] != _frames - 1:
			# Not walked last frame (out of view): as if it had been, it gave off nothing then.
			_airs[i].rest(before)
		_walked[i] = _frames
		_airs[i].give_off_in(now, pool, seen, _rects[i], share)


## The rooms with air motes, and room `i`'s place, rectangle and air (for tests).
func rooms() -> int:
	return _airs.size()


func place_of(i: int) -> int:
	return _places[i]


func rect_of(i: int) -> Rect2:
	return _rects[i]


func air_of(i: int) -> AirMotesScript:
	return _airs[i]

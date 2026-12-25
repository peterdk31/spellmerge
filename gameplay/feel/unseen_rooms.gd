extends RefCounted
## What a room nobody has entered holds, and what a room or bridge out of every view holds, is not
## drawn (the owner, 2026-11-21, after the report of worse performance: "hide unvisited rooms, and
## simply render the background everywhere", then "also hide rooms out of view").
##
## **The void:** a room covered whole by the void's dark (`unseen_dark.gd`, its `covers_whole`:
## since run loop RL10 only a secret room not found, or its reveal not begun; every unvisited room
## before), so its layout (its floor, walls and decor: the node `room_built` hands over), its
## floor marks' layer (`Marks.set_layer_shown`), its motes' chunks (`MoteRegions.set_region_shown`,
## the motes' pool's, never the void's, which drift over it) and its ground cover
## (`CoverRooms.view_of`) are switched off, and nothing is drawn there but the void's own black and
## its motes. Once its reveal begins they are drawn again, as they stand (the marks and motes kept on
## being written), under the opening blocks. What else stands in it (bodies, pickups, a rune's crack)
## is hidden one by one by the dark's mask (`unseen_standing.gd`, the looks' `unseen`; the owner,
## 2026-11-21, on #899).
##
## **Out of view:** a place whose rectangle grown by MARGIN meets none of the views' boxes
## (`ViewBoxes`, the spectacle's: one box, or a box a split view) has the same switched off. Godot
## would not draw them there either, but it walks every node of every room each frame to find that
## out; a room switched off is left out of that walk whole. **A hidden secret way** (a bridge to a
## secret room not found yet, `UnseenDark.build_of` HIDDEN) is switched off the same, so nothing of
## it shows over the void (its rim's dust among them), and the doorway it leaves from is the room's
## lip whole, as a socket nothing joins (the owner, 2026-12-08); found, its layout fades in as it
## builds (`UnseenDark.way_shown`).
## MARGIN holds what a place draws past its rectangle (its motes' reach, `MoteRegions.REACH`, and its lip) and a frame's move of the camera,
## so a place is on before it comes into a view. With no box (outside a tree) none is out of view.
##
## View only: it sets what is drawn and reads no state of the game; `visible` is no member of any
## simulation script, and a layout made again (a restore, a new biome) is handed over again by
## `room_built` and switched as it stands. Each frame it works out which places are off (a test of
## a rectangle against the views' boxes a place) and switches only those that changed; all of them
## again when something was made anew: the dark's stages laid, the places the motes are drawn by,
## the marks' layers, the cover's rooms, or a layout handed over.
##
## **Far places** (the performance pass of 2026-12-13): with Feel's near places (`near_places.gd`,
## a margin far past MARGIN), a place far from every view is out of view, so it is off without asking
## the dark, and its secret way's fade is written only once it comes near (it is off until then).
##
## **Dimmed** (run loop RL10, the owner, 2026-12-02): a room not entered that is not the void (not a
## secret room still hidden) is drawn under the dark's dim (`UnseenDark.is_dim`): its layout, its
## floor marks and its cover on, its motes' chunks off (the void's do not drift over it either: it
## is no longer in `void_covers`). Out of view it is off as any place.

const EventsScript := preload("res://core/events/events.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")
const MarksScript := preload("res://gameplay/feel/marks.gd")
const MoteRegionsScript := preload("res://gameplay/feel/mote_regions.gd")
const CoverRoomsScript := preload("res://gameplay/feel/cover_rooms.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")

## A place's drawing: on, or off (a hidden secret way's too, its layout with the rest: its floor in
## the doorway it leaves from would show past that room's lip as a doorway a free socket has not;
## the owner, 2026-12-08. Found, its layout fades in as it builds: `UnseenDark.way_shown`).
const SHOWN: int = 0
const OFF: int = 1
## A room drawn dimmed: its layout, marks and cover on, its motes off.
const DIMMED: int = 2
## How far past a view's box a place still counts as in view (world px; see above).
const MARGIN: float = 160.0

## By piece number (`room_built`'s, the grid's place): the layout handed over (null: none).
var _layouts: Array[CanvasItem] = []
## By place: its drawing (SHOWN, OFF, DIMMED). Read only (for tests: `is_hidden`).
var _hidden: PackedByteArray = PackedByteArray()
## What every switch was last laid for: the dark's changes, the regions' fits, the marks' layers,
## the cover's rooms and the layouts handed over (-1: not yet).
var _laid: PackedInt64Array = PackedInt64Array([-1, -1, -1, -1, -1])
## The same this frame, written in place (nothing is made a frame).
var _now: PackedInt64Array = PackedInt64Array([0, 0, 0, 0, 0])
## The motes' regions switched last (another pool's, a new "Particles" ring, are switched whole).
var _regions: MoteRegionsScript = null
## The places' wanted states this frame (1: off), worked out in place.
var _wanted: PackedByteArray = PackedByteArray()
var _handed: int = 0
## The places near the views (Feel's, gathered a frame; null: every place asked every frame).
var near_places: NearPlacesScript = null
## The near places' gathers as the last `step` saw them.
var _gathers_seen: int = -1
## Settled by the near places (the performance pass of 2026-12-14, "work only on change"): the near
## places' changes, the views' boxes and the places as the last near step saw them, while nothing
## else changed since (the dark, the marks, the motes' regions and the cover: `all`). A near step
## with no place gone far and all of those the same switches nothing, so it is not walked. A test sets
## `asks_every_frame` to walk it every frame as before.
var _settled: bool = false
var _settled_near: int = -1
var _settled_places: int = -1
var _settled_boxes: Array[Rect2] = []
var asks_every_frame: bool = false


## Hear `room_built` on `events` for the rooms' layouts.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_piece_laid)
		ViewLater.hear(events.piece_unlaid, _on_piece_unlaid)


func _on_room_built(_room_id: StringName, number: int, layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		_layouts.clear()
	if number < 0:
		return
	while _layouts.size() <= number:
		_layouts.append(null)
	_layouts[number] = layout_root as CanvasItem
	_handed += 1


## A piece laid again round the players (open-world OW10a, `piece_laid`): its new layout, as handed.
func _on_piece_laid(_room_id: StringName, number: int, layout_root: Node) -> void:
	if number < 0:
		return
	while _layouts.size() <= number:
		_layouts.append(null)
	_layouts[number] = layout_root as CanvasItem
	_handed += 1


## A piece freed (open-world OW10a, `piece_unlaid`): its layout goes, so it is kept no more.
func _on_piece_unlaid(number: int) -> void:
	if number >= 0 and number < _layouts.size():
		_layouts[number] = null


## Switch off what lies in each room `dark` covers whole and in each place of `grid` out of every
## box of `seen` (null or empty: none is), and on again what no longer is, in the layouts,
## `marks`' layers, the motes' `regions` and `cover`'s rooms (each may be null).
func step(dark: UnseenDarkScript, grid: RoomGrid, seen: ViewBoxesScript, marks: MarksScript, regions: MoteRegionsScript, cover: CoverRoomsScript) -> void:
	if dark == null:
		return
	var places: int = maxi(_layouts.size(), marks.layer_count() if marks != null else 0)
	if regions != null:
		places = maxi(places, regions.places)
	_now[0] = dark.void_changes()
	_now[1] = regions.fits if regions != null else 0
	_now[2] = marks.layer_count() if marks != null else 0
	_now[3] = cover.count() if cover != null else 0
	_now[4] = _handed
	var all: bool = _now != _laid or _hidden.size() != places or regions != _regions
	if all:
		for k in _now.size():
			_laid[k] = _now[k]
	_regions = regions
	_wanted.resize(places)
	var viewed: bool = seen != null and not seen.is_empty() and grid != null
	var grid_places: int = grid.places() if grid != null else 0
	# Far from every view (its margin is far past MARGIN): off, the dark not asked.
	var near_now: PackedByteArray = near_places.near if viewed and near_places != null and near_places.near.size() == grid_places else PackedByteArray()
	# By the near places only when no gather went by unseen (its places gone far are listed for it alone).
	var follows: bool = near_places != null and near_places.gathers == _gathers_seen + 1
	_gathers_seen = near_places.gathers if near_places != null else 0
	if follows and not all and grid_places > 0 and near_now.size() == grid_places and _hidden.size() == places:
		if not asks_every_frame and _settled and near_places.left_count == 0 and near_places.changes == _settled_near and places == _settled_places and _same_boxes(seen):
			return
		_step_near(dark, grid, seen, places, grid_places, marks, regions, cover)
		_settled = true
		_settled_near = near_places.changes
		_settled_places = places
		_keep_boxes(seen)
		return
	_settled = false
	for place in places:
		_wanted[place] = _want(place, dark, grid, seen, viewed, grid_places, near_now)
	if _hidden.size() != places:
		_hidden.resize(places)
	for place in places:
		if not all and _hidden[place] == _wanted[place]:
			continue
		_hidden[place] = _wanted[place]
		_switch(place, _wanted[place], marks, regions, cover)
	for place in mini(places, _layouts.size()):
		if place >= near_now.size() or near_now[place] != 0:
			_fade(place, dark.way_shown(place))


## True when `seen` holds the boxes `_keep_boxes` kept.
func _same_boxes(seen: ViewBoxesScript) -> bool:
	if seen.count != _settled_boxes.size():
		return false
	for k in seen.count:
		if seen.boxes[k] != _settled_boxes[k]:
			return false
	return true


## The boxes of `seen` kept for `_same_boxes` (in place: nothing is made once they are as many).
func _keep_boxes(seen: ViewBoxesScript) -> void:
	_settled_boxes.resize(seen.count)
	for k in seen.count:
		_settled_boxes[k] = seen.boxes[k]


## `step` by the near places (`near_places`, gathered for `grid`'s places): the near ones and those
## past the grid's places as `step` works them out, the ones gone far since the last gather off;
## every other place is far and was switched off as it went (nothing of it changes while far). Walks
## those, never every place of the world (the owner, 2026-12-13: "Far away rooms should not impact
## performance").
func _step_near(dark: UnseenDarkScript, grid: RoomGrid, seen: ViewBoxesScript, places: int, grid_places: int, marks: MarksScript, regions: MoteRegionsScript, cover: CoverRoomsScript) -> void:
	var near_now: PackedByteArray = near_places.near
	for at in near_places.left_count:
		_settle(near_places.left_list[at], OFF, marks, regions, cover)
	for at in near_places.near_count:
		var place: int = near_places.near_list[at]
		_settle(place, _want(place, dark, grid, seen, true, grid_places, near_now), marks, regions, cover)
	for place in range(grid_places, places):
		_settle(place, _want(place, dark, grid, seen, true, grid_places, near_now), marks, regions, cover)
	for at in near_places.near_count:
		var place: int = near_places.near_list[at]
		if place < _layouts.size():
			_fade(place, dark.way_shown(place))
	for place in range(grid_places, mini(places, _layouts.size())):
		_fade(place, dark.way_shown(place))


## Place `place`'s drawing switched to `want` when it is not that already.
func _settle(place: int, want: int, marks: MarksScript, regions: MoteRegionsScript, cover: CoverRoomsScript) -> void:
	if place >= _hidden.size() or _hidden[place] == want:
		return
	_wanted[place] = want
	_hidden[place] = want
	_switch(place, want, marks, regions, cover)


## What place `place`'s drawing wants now: off far from every view (`near_now`, by place) or under the
## dark's cover or out of every box of `seen` (when `viewed`), dimmed while dim, else shown.
func _want(place: int, dark: UnseenDarkScript, grid: RoomGrid, seen: ViewBoxesScript, viewed: bool, grid_places: int, near_now: PackedByteArray) -> int:
	if place < near_now.size() and near_now[place] == 0:
		return OFF
	if dark.covers_whole(place) or dark.build_of(place) == UnseenDarkScript.HIDDEN or (viewed and place < grid_places and not seen.intersects(grid.place_rect(place), MARGIN)):
		return OFF
	if dark.is_dim(place):
		return DIMMED
	return SHOWN


## Place `place`'s drawing switched to `state` (SHOWN, OFF, or DIMMED: all but its motes).
func _switch(place: int, state: int, marks: MarksScript, regions: MoteRegionsScript, cover: CoverRoomsScript) -> void:
	var shown: bool = state == SHOWN
	var ground: bool = shown or state == DIMMED
	if place < _layouts.size() and is_instance_valid(_layouts[place]):
		_layouts[place].visible = state != OFF
	if marks != null:
		marks.set_layer_shown(place, ground)
	if regions != null:
		regions.set_region_shown(place + 1, shown)
	var room: Node = cover.node_of(place) if cover != null else null
	if room is CanvasItem:
		(room as CanvasItem).visible = ground


## Layout `place` drawn `shown` of the way (a secret way fading in as it builds, `UnseenDark.way_shown`),
## written only when it changes.
func _fade(place: int, shown: float) -> void:
	var layout: CanvasItem = _layouts[place]
	if is_instance_valid(layout) and layout.modulate.a != shown:
		layout.modulate.a = shown


## How much of place `place`'s layout is drawn now: 0 switched off, else its fade (1 whole); -1 for
## none handed over (for tests).
func drawn_of(place: int) -> float:
	if place < 0 or place >= _layouts.size() or not is_instance_valid(_layouts[place]):
		return -1.0
	return _layouts[place].modulate.a if _layouts[place].visible else 0.0


## Whether place `place`'s drawing is switched off now (for tests).
func is_hidden(place: int) -> bool:
	return place >= 0 and place < _hidden.size() and _hidden[place] != SHOWN and _hidden[place] != DIMMED


## Place `place`'s drawing now (SHOWN, OFF, DIMMED; SHOWN for one it does not know).
func state_of(place: int) -> int:
	return _hidden[place] if place >= 0 and place < _hidden.size() else SHOWN

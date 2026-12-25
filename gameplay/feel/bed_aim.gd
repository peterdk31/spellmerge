extends Node2D
## What a seat's aim says about the flower beds (docs/milestones/castle-gardens.md, "How you see it before
## you cast"): each seat's aim line, from its hand to the first wall, the first prop a shot ends on (a hedge, a
## crate), its room's edge (a shot ends in a doorway) or REACH, along which the open flowers lean and glow (`lines`, `strengths`: handed to the covers' shader by `cover_rooms.gd`), and the icon of
## each element its shot would take, drawn beyond its aim mark, first met first.
##
## The beds are the ones shown (`CoverBeds.lends`), never the simulation's, and the walls the room's own
## (`RoomGridView.clip_to_void_walls`): a Wall card's stones do not end the line. With no bed in the world and
## nothing fading, `step` is one comparison. Pure view: nothing in the game reads it; nothing is allocated a
## frame once each element's icon has been asked for.

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")

## Over the bodies, as the bars.
const Z: int = 22
## How far along its aim a seat is shown the flowers, in pixels: about half a picture.
const REACH: float = 360.0
## The icons: how far from the hand the first is (the aim mark's 38, `StaffLook.RETICLE_DISTANCE`, and
## room for it), from one to the next, and their side, in pixels.
const ICONS_AT: float = 54.0
const ICONS_APART: float = 16.0
const ICON_SIZE: float = 16.0
## Seconds a line or an icon takes to come or go, and how far an icon slides as it does (px).
const FADE: float = 0.14
const SLIDE: float = 5.0
## The most elements a seat's icons show.
const ELEMENTS: int = 4

## `(id: StringName) -> Texture2D`: a card's icon, for the elements' (Feel's `_card_icon`).
var icon_of: Callable = Callable()
## By seat: its line (from x, y to z, w; world pixels) and how strongly it shows (0 to 1). `version` counts
## their changes: each is told in the other of two pairs of arrays, so the pair the materials hold is never
## the one written. Read only.
var lines: PackedVector4Array = PackedVector4Array()
var strengths: PackedFloat32Array = PackedFloat32Array()
var version: int = 0

var _next_lines: PackedVector4Array = PackedVector4Array()
var _next_strengths: PackedFloat32Array = PackedFloat32Array()
## The props near that hits can meet, and each one's hurt box from its feet, listed at the gathering `_changes`.
var _props: Array[Actor] = []
var _boxes: Array[Rect2] = []
var _changes: int = -1

## By seat: where the first icon is, along which way the others follow; and by seat and place, the element
## shown there and how much of it.
var _at: PackedVector2Array = PackedVector2Array()
var _way: PackedVector2Array = PackedVector2Array()
var _elements: Array[StringName] = []
var _shares: PackedFloat32Array = PackedFloat32Array()
var _icons: Dictionary[StringName, Texture2D] = {}
## Whether something shows or fades.
var _showing: bool = false
## Scratch: what `FloorLends.crossed` finds, and the elements a line meets with how far along it.
var _met_at: PackedFloat64Array = PackedFloat64Array()
var _met: PackedByteArray = PackedByteArray()
var _found: Array[StringName] = []
var _found_at: PackedFloat64Array = PackedFloat64Array()
var _found_count: int = 0


func _init() -> void:
	lines.resize(ActorsScript.SEATS)
	strengths.resize(ActorsScript.SEATS)
	_next_lines.resize(ActorsScript.SEATS)
	_next_strengths.resize(ActorsScript.SEATS)
	_at.resize(ActorsScript.SEATS)
	_way.resize(ActorsScript.SEATS)
	_elements.resize(ActorsScript.SEATS * ELEMENTS)
	_elements.fill(&"")
	_shares.resize(ActorsScript.SEATS * ELEMENTS)
	_found.resize(ELEMENTS)
	_found_at.resize(ELEMENTS)


func _ready() -> void:
	top_level = true
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## A frame of `delta` seconds: every seat's line against `beds` (the rooms shown that have some,
## `CoverRooms.beds`), stopped by `grid`'s walls and the props among the bodies `near` (null: none).
func step(delta: float, table: ActorsView, beds: Array[FloorLends], grid: RoomGrid, near: NearBodiesScript) -> void:
	if beds.is_empty() and not _showing:
		return
	_showing = false
	if near != null and near.changes != _changes:
		_changes = near.changes
		_find_props(table, near)
	# Only now is the pair told before last held by no material drawn: each was handed the later one since.
	for seat in ActorsScript.SEATS:
		_next_lines[seat] = lines[seat]
		_next_strengths[seat] = strengths[seat]
	var changed: bool = false
	for seat in ActorsScript.SEATS:
		var body: Actor = null if beds.is_empty() or table == null else table.node_of(table.actor_of_seat(seat)) as Actor
		_found_count = 0
		var aims: bool = body != null and body.is_inside_tree() and not body.seen.is_down() and not body.seen.is_dying() and body.seen.aim != Vector2.ZERO
		if aims:
			var hand: Vector2 = body.seen.place_seen() + body.hand_offset
			var end: Vector2 = hand + body.seen.aim * REACH
			if grid != null:
				end = _clip_to_room(grid, hand, grid.view.clip_to_void_walls(hand, end))
			end = _clip_to_props(hand, end)
			var line := Vector4(hand.x, hand.y, end.x, end.y)
			changed = changed or (strengths[seat] > 0.0 and line != lines[seat])
			_next_lines[seat] = line
			_at[seat] = hand + body.seen.aim * ICONS_AT
			_way[seat] = body.seen.aim
			for lends in beds:
				_meet(lends, hand, end)
		var strength: float = move_toward(strengths[seat], 1.0 if _found_count > 0 else 0.0, delta / FADE)
		changed = changed or strength != strengths[seat]
		_next_strengths[seat] = strength
		_fade_icons(seat, delta)
		_showing = _showing or strength > 0.0
	if changed:
		_tell()
		queue_redraw()


## The lines and strengths written are the ones told now; the pair told before is written at the next step.
func _tell() -> void:
	version += 1
	var told_lines: PackedVector4Array = lines
	var told_strengths: PackedFloat32Array = strengths
	lines = _next_lines
	strengths = _next_strengths
	_next_lines = told_lines
	_next_strengths = told_strengths


func _find_props(table: ActorsView, near: NearBodiesScript) -> void:
	_props.clear()
	_boxes.clear()
	if table == null:
		return
	for at in near.count:
		var body: Actor = table.node_of(near.ids[at]) as Actor
		if body != null and body.prop != null and body.seen.hurt_radius() >= 0.0:
			_props.append(body)
			_boxes.append(body.prop.hurt_rect())


## `end`, or where the way there from `hand` leaves the place `hand` is in.
static func _clip_to_room(grid: RoomGrid, hand: Vector2, end: Vector2) -> Vector2:
	var place: int = grid.place_at(hand)
	if place == RoomGrid.NO_PLACE:
		return end
	var rect: Rect2 = grid.place_rect(place)
	var way: Vector2 = end - hand
	var first: float = 1.0
	for axis in 2:
		if not is_zero_approx(way[axis]):
			first = minf(first, ((rect.end[axis] if way[axis] > 0.0 else rect.position[axis]) - hand[axis]) / way[axis])
	return hand.lerp(end, first)


## `end`, or where the way there from `hand` first meets a prop a shot ends on as it stands now (a cut
## hedge's state is not `hittable`: shots fly over it).
func _clip_to_props(hand: Vector2, end: Vector2) -> Vector2:
	var first: float = 1.0
	for at in _props.size():
		if not is_instance_valid(_props[at]) or not _props[at].is_inside_tree():
			continue
		var seen: BodyView = _props[at].seen
		var box: Rect2 = _boxes[at]
		box.position += seen.place_seen()
		var share: float = _enters(box, hand, end)
		if share < first and _stops_shots(_props[at].prop, seen.state_id()):
			first = share
	return hand.lerp(end, first)


static func _stops_shots(prop: PropBase, state_id: StringName) -> bool:
	var at: int = prop.states.state_at(state_id) if prop.states != null else -1
	return at < 0 or prop.states.list[at].hittable


## The share of the way from `from` to `to` at which it enters `box` (0 inside it; INF: never).
static func _enters(box: Rect2, from: Vector2, to: Vector2) -> float:
	var way: Vector2 = to - from
	var enter: float = 0.0
	var leave: float = 1.0
	for axis in 2:
		if is_zero_approx(way[axis]):
			if from[axis] < box.position[axis] or from[axis] > box.end[axis]:
				return INF
			continue
		var one: float = (box.position[axis] - from[axis]) / way[axis]
		var other: float = (box.end[axis] - from[axis]) / way[axis]
		enter = maxf(enter, minf(one, other))
		leave = minf(leave, maxf(one, other))
	return enter if enter <= leave else INF


## The elements of `lends` the way from `hand` to `end` meets, among those found, nearest first, each once.
func _meet(lends: FloorLends, hand: Vector2, end: Vector2) -> void:
	for n in lends.crossed(hand, end, _met_at, _met):
		var element: StringName = lends.elements[_met[n] - 1]
		var share: float = _met_at[n]
		var held: int = _found.find(element)
		if held >= 0 and held < _found_count:
			if _found_at[held] <= share:
				continue
		elif _found_count < ELEMENTS:
			held = _found_count
			_found_count += 1
		else:
			continue
		while held > 0 and _found_at[held - 1] > share:
			_found[held] = _found[held - 1]
			_found_at[held] = _found_at[held - 1]
			held -= 1
		_found[held] = element
		_found_at[held] = share


## Seat `seat`'s icons on their way to what its line meets: a place whose element is another's now goes
## first, then comes as that one's.
func _fade_icons(seat: int, delta: float) -> void:
	for place in ELEMENTS:
		var slot: int = seat * ELEMENTS + place
		var wanted: StringName = _found[place] if place < _found_count else &""
		if wanted != &"" and _shares[slot] == 0.0:
			_elements[slot] = wanted
		var share: float = move_toward(_shares[slot], 1.0 if wanted != &"" and wanted == _elements[slot] else 0.0, delta / FADE)
		if share != _shares[slot]:
			_shares[slot] = share
			queue_redraw()
		_showing = _showing or share > 0.0


## The elements seat `seat`'s icons show or are coming to show, in order (for tests).
func shown_of(seat: int) -> Array[StringName]:
	var shown: Array[StringName] = []
	for place in ELEMENTS:
		if _shares[seat * ELEMENTS + place] > 0.0:
			shown.append(_elements[seat * ELEMENTS + place])
	return shown


func _draw() -> void:
	for seat in ActorsScript.SEATS:
		for place in ELEMENTS:
			var share: float = _shares[seat * ELEMENTS + place]
			var icon: Texture2D = _icon(_elements[seat * ELEMENTS + place]) if share > 0.0 else null
			if icon == null:
				continue
			var middle: Vector2 = _at[seat] + _way[seat] * (ICONS_APART * float(place) - SLIDE * (1.0 - share))
			var corner: Vector2 = ((middle - Vector2(ICON_SIZE, ICON_SIZE) * 0.5) * ArtDetail.DETAIL).round() / ArtDetail.DETAIL
			draw_texture_rect(icon, Rect2(corner, Vector2(ICON_SIZE, ICON_SIZE)), false, Color(1.0, 1.0, 1.0, share))


## The card icon of `element` (null for none), asked for once.
func _icon(element: StringName) -> Texture2D:
	if not _icons.has(element):
		_icons[element] = icon_of.call(element) as Texture2D if icon_of.is_valid() else null
	return _icons[element]

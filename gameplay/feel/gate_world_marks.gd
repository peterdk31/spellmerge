extends Node2D
## The gates' need marks in the world (open-world OW4 follow-up, the owner's answer of 2026-12-10): a
## small mark over each key door and rock, and in front of each gate's band across a bridge, on the
## side it is come to from, clear of the band's own look (open-world OW5 and OW5b: still water, thorn
## vines, a heavy block, a dark way, a hole; BAND_GAP), the same mark the Y map draws
## (`gate_marks.gd`: a key in brass, a gem in its element's tint, waves, thorns, a block, a lamp, a pit),
## dimmed while no seat holds what passes it, lit once any seat does, and gone once its gate is passed.
## What it shows is told by the bus (`key_door_shown`, `secret_rock_shown`, `gate_band_shown`: where
## each door or band is and the room it shuts) and read from the shared marks
## (`GateMarks.shows`, `held`, its pixels and shades), which work out who holds the answer as the seats'
## bags and staffs change, never here and never every frame. Nothing in the game reads it.
##
## **Secrets stay secret** (the owner, 2026-12-10): a rock before a room that is hidden until found
## (`KindSymbol.hidden_until_opened`: a secret room) shows no mark until it is found, and a player's
## secret sense never shows one; nothing is drawn where its door or rock is not (`unseen`: an
## unvisited room drawn dimmed still shows the key doors into it, as their padlocks; a rock, in the
## doorway of a room seen, as the rock).
##
## **Over the dark** (the owner, 2026-12-10): drawn above an unvisited room's dim, so its look is
## its own wherever it stands.
##
## **Smooth** (docs/STYLE.md): a mark fades in as it shows, its colours blend from its dimmed look to
## its lit one (and back) over LIGHT_SECONDS, and as its gate is passed it fades out rising RISE pixels
## over SHOW_SECONDS; never a jump. After a restore (-1 told with `open` or `broken` true) what is told
## next is drawn as it stands. A child of Feel, top level (world space).

const GateMarksScript := preload("res://gameplay/feel/gate_marks.gd")
const KindSymbolScript := preload("res://gameplay/feel/kind_symbol.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")

## Over the dim of an unvisited room (`UnseenDark.DIM_Z`), so a door into one reads dimmed or lit as
## plainly as any (the owner, 2026-12-10: "draw over the dark"), and over the world's effects; under
## the void's black (`UnseenDark.Z`) and the labels.
const Z: int = UnseenDarkScript.Z - 1
## How far over its door's middle a mark's middle stands (world pixels): just over a key door's
## padlock and its shackle, over a rock's middle.
const LIFT: float = 12.0
## How far in front of its band a band's mark stands, on the side it is come to from (world pixels
## from the band's edge to the mark's), so it never hides the gate's own look (the redraw of
## 2026-12-11).
const BAND_GAP: float = 3.0
## How far a mark rises as it fades out (world pixels).
const RISE: float = 4.0
## Seconds a mark takes to fade in or out, and to blend between dimmed and lit.
const SHOW_SECONDS: float = 0.3
const LIGHT_SECONDS: float = 0.4
## The kinds of what a mark stands over.
const OVER_DOOR: int = 0
const OVER_ROCK: int = 1
const OVER_BAND: int = 2

## The shared marks (Feel's: the Y map reads the same; null: nothing is drawn).
var marks: GateMarksScript = null
## True when room `room`'s mark stays hidden however it is held: a secret not found yet (Feel's, from
## the rooms it hears; an empty Callable: none hidden).
var secret_hidden: Callable = Callable()
## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: drawn
## everywhere).
var unseen: UnseenMaskScript = null

## Marks by number (in the order told; `_index_of` finds one): what it is over, its door's, rock's or
## band's number, a band's gate (empty for a door or a rock), its room, area, told open, how shown
## (0 ... 1) and how lit (0 dimmed ... 1 lit).
var _over: PackedByteArray = PackedByteArray()
var _number: PackedInt32Array = PackedInt32Array()
var _band_gate: Array[StringName] = []
var _room: PackedInt32Array = PackedInt32Array()
var _area: Array[Rect2] = []
## By mark: where its middle stands from its area's middle (over a door or rock; in front of a band).
var _offset: PackedVector2Array = PackedVector2Array()
var _open: PackedByteArray = PackedByteArray()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _light: PackedFloat32Array = PackedFloat32Array()
## After a restore's forgetting, what is told next is drawn as it stands (by OVER_DOOR, OVER_ROCK,
## OVER_BAND).
var _as_they_stand: PackedByteArray = PackedByteArray([0, 0, 0])


func _ready() -> void:
	top_level = true
	z_index = Z


func bind(events: EventBus) -> void:
	if events == null:
		return
	ViewLater.hear(events.key_door_shown, _on_key_door_shown)
	ViewLater.hear(events.secret_rock_shown, _on_secret_rock_shown)
	ViewLater.hear(events.gate_band_shown, _on_gate_band_shown)


## How many marks it knows (for tests).
func count() -> int:
	return _room.size()


## Mark `at`'s room, how shown (0 gone ... 1) and how lit (0 dimmed ... 1 lit) (for tests; -1 out).
func room_of(at: int) -> int:
	return _room[at] if at >= 0 and at < _room.size() else -1


func shown_of(at: int) -> float:
	return _shown[at] if at >= 0 and at < _shown.size() else -1.0


func light_of(at: int) -> float:
	return _light[at] if at >= 0 and at < _light.size() else -1.0


## The mark over key door `door` or rock `rock` (by their told numbers; -1: none).
func door_mark(door: int) -> int:
	return _index_of(OVER_DOOR, door)


func rock_mark(rock: int) -> int:
	return _index_of(OVER_ROCK, rock)


## The mark over band `band` of the gate `gate` (-1: none).
func band_mark(gate: StringName, band: int) -> int:
	return _index_of(OVER_BAND, band, gate)


## True when mark `at` wants to show: its gate there and not passed (`GateMarks.shows`), its door
## shut, not a secret still hidden, and not in the void.
func wants_shown(at: int) -> bool:
	var room: int = _room[at]
	if marks == null or _open[at] != 0 or not marks.shows(room):
		return false
	if secret_hidden.is_valid() and bool(secret_hidden.call(room)):
		return false
	if unseen == null:
		return true
	var middle: Vector2 = _area[at].get_center()
	# A key door, and a rock in its room's own mouth, is seen from outside the room it shuts while
	# that room is drawn dimmed (`LockLooks.door_seen`, `rock_seen`): hidden only in the void. A
	# secret's rock (in the doorway of the room its bridge hangs off) shows no mark until found
	# (`secret_hidden`, above).
	return not unseen.hides_void(middle)


## 1 when some seat holds what passes mark `at`'s gate (`GateMarks.held`), else 0.
func wanted_light(at: int) -> float:
	return 1.0 if marks != null and marks.held(_room[at]) else 0.0


## True while some mark still moves toward what it wants.
func is_moving() -> bool:
	for at in _room.size():
		if _shown[at] != (1.0 if wants_shown(at) else 0.0) or _light[at] != wanted_light(at):
			return true
	return false


## Every mark `seconds` on toward what it wants (Feel's frame; tests step it by hand).
func advance(seconds: float) -> void:
	var moved: bool = false
	for at in _room.size():
		var shown: float = move_toward(_shown[at], 1.0 if wants_shown(at) else 0.0, seconds / SHOW_SECONDS)
		var light: float = move_toward(_light[at], wanted_light(at), seconds / LIGHT_SECONDS)
		if shown != _shown[at] or light != _light[at]:
			moved = true
			_shown[at] = shown
			_light[at] = light
	if moved:
		queue_redraw()


func _process(delta: float) -> void:
	# A restore tells everything within the frame it happens in (the doors, the gates, the bags, in
	# any order): its marks stand as all of it says; what comes after is played.
	for at in _room.size():
		if _as_they_stand[_over[at]] != 0:
			_shown[at] = 1.0 if wants_shown(at) else 0.0
			_light[at] = wanted_light(at)
	_as_they_stand.fill(0)
	advance(delta)


func _on_key_door_shown(door: int, area: Rect2, open: bool, room: int) -> void:
	_told(OVER_DOOR, door, area, open, room)


func _on_secret_rock_shown(rock: int, area: Rect2, _element: StringName, broken: bool, room: int) -> void:
	_told(OVER_ROCK, rock, area, broken, room)


## A band is never open of itself: its mark goes as its gate is passed (`GateMarks.shows`). Its -1
## forgets its gate's bands; the next told are drawn as they stand (a restore tells them at once).
func _on_gate_band_shown(band: int, gate: StringName, area: Rect2, way: Vector2, _state: int, room: int) -> void:
	var depth: float = absf(area.size.dot(way))
	var half: float = float(GateMarksScript.MARK_SIDE) * 0.5
	# The way runs toward the gated room: the mark stands on the other side, where it is come to from.
	_told(OVER_BAND, band, area, band < 0, room, gate, -way * (depth * 0.5 + BAND_GAP + half))


func _told(over: int, number: int, area: Rect2, open: bool, room: int, gate: StringName = &"", offset: Vector2 = Vector2(0.0, -LIFT)) -> void:
	if number < 0:
		_forget(over, gate)
		_as_they_stand[over] = 1 if open else 0
		queue_redraw()
		return
	var at: int = _index_of(over, number, gate)
	if at < 0:
		at = _room.size()
		_over.append(over)
		_number.append(number)
		_band_gate.append(gate)
		_room.append(room)
		_area.append(area)
		_offset.append(offset)
		_open.append(0)
		_shown.append(0.0)
		_light.append(0.0)
	_room[at] = room
	_area[at] = area
	_offset[at] = offset
	_open[at] = 1 if open else 0
	if _as_they_stand[over] != 0:
		_shown[at] = 1.0 if wants_shown(at) else 0.0
		_light[at] = wanted_light(at)
	queue_redraw()


## Every mark over `over` forgotten (a band's: those of `gate`).
func _forget(over: int, gate: StringName = &"") -> void:
	for at in range(_room.size() - 1, -1, -1):
		if _over[at] != over or _band_gate[at] != gate:
			continue
		_over.remove_at(at)
		_number.remove_at(at)
		_band_gate.remove_at(at)
		_room.remove_at(at)
		_area.remove_at(at)
		_offset.remove_at(at)
		_open.remove_at(at)
		_shown.remove_at(at)
		_light.remove_at(at)


func _index_of(over: int, number: int, gate: StringName = &"") -> int:
	for at in _room.size():
		if _over[at] == over and _number[at] == number and _band_gate[at] == gate:
			return at
	return -1


## Where mark `at`'s top-left corner is drawn: LIFT over its door's or rock's middle, or in front of
## its band, risen as it fades out.
func corner_of(at: int) -> Vector2:
	var area: Rect2 = _area[at]
	var side: float = float(GateMarksScript.MARK_SIDE)
	var rise: float = 0.0 if _open[at] == 0 and (marks == null or marks.shows(_room[at])) else RISE * (1.0 - _shown[at])
	# At rest on whole pixels, as the art; rising, by sub-pixels (docs/STYLE.md, "Smooth").
	var rest: Vector2 = (area.get_center() + _offset[at] - Vector2(side * 0.5, side * 0.5)).round()
	return rest - Vector2(0.0, rise)


func _draw() -> void:
	if marks == null:
		return
	for at in _room.size():
		if _shown[at] > 0.0:
			_draw_mark(at)


## Mark `at`'s picture, outlined, each pixel blended from its dimmed shade to its lit one by its light,
## all as transparent as it is not shown.
func _draw_mark(at: int) -> void:
	var room: int = _room[at]
	var pixels: PackedByteArray = marks.pixels_of(room)
	var side: int = GateMarksScript.MARK_SIDE
	if pixels.size() != side * side:
		return
	var dim: PackedColorArray = marks.shades_of(room, 0)
	var lit: PackedColorArray = marks.shades_of(room, GateMarksScript.LIT)
	var corner: Vector2 = corner_of(at)
	var alpha: float = _shown[at]
	var light: float = _light[at]
	var outline := Color(Palette.OUTLINE, Palette.OUTLINE.a * alpha)
	# The outline: each empty pixel around the picture beside a drawn one, once (a pixel drawn twice
	# would show darker while the mark is partly transparent).
	for r in range(-1, side + 1):
		for x in range(-1, side + 1):
			if _filled(pixels, x, r):
				continue
			for edge: Vector2i in KindSymbolScript.EDGES:
				if _filled(pixels, x + edge.x, r + edge.y):
					draw_rect(Rect2(corner + Vector2(x, r), Vector2.ONE), outline)
					break
	for r in side:
		for x in side:
			var pixel: int = pixels[r * side + x]
			if pixel == RoomKind.SYMBOL_NONE:
				continue
			var colour: Color = KindSymbolScript.colour_of(pixel, dim, 0).lerp(KindSymbolScript.colour_of(pixel, lit, 0), light)
			colour.a *= alpha
			draw_rect(Rect2(corner + Vector2(x, r), Vector2.ONE), colour)


static func _filled(pixels: PackedByteArray, x: int, r: int) -> bool:
	var side: int = GateMarksScript.MARK_SIDE
	return x >= 0 and x < side and r >= 0 and r < side and pixels[r * side + x] != RoomKind.SYMBOL_NONE

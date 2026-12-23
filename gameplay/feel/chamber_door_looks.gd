extends Node2D
## A chamber run's doors as the view draws them (docs/milestones/chamber-runs.md, CH1d: plain and
## readable; their finished look is CH3's). A door is a stone frame standing on the lip at its
## socket. Shut, its inside is dark. As its room is cleared its light climbs from the threshold in the
## light of the kind of room behind it, that kind's symbol (`RoomKind.symbol`, `kind_symbol.gd`) rises
## in the doorway by rows (not over the frame: at the picture's edge that is cut off), and the floor to
## vote on is outlined in front of it. Each wizard standing
## there has a lamp on that floor in its hat colour, and as the count runs the outline of the door that
## leads fills in the light's bright shade, all the way round when the party goes; held by a revive, it
## stands still in the fire's.
##
## It shows what the bus says (`chamber_door_shown`, `chamber_vote_shown`, Flow's `ChamberDoors`) and
## nothing else; nothing in the game reads it.
##
## **Smooth** (docs/STYLE.md): every change runs over CHANGE_SECONDS from what is drawn to what was told
## (`_process`, which redraws only then). After a restore (door -1 told with `lit` true) what is told
## next is drawn as it stands.
##
## A child of Feel, top level (world space), on the floor under the bodies.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const KindSymbolScript := preload("res://gameplay/feel/kind_symbol.gd")

const ROOM_KIND_FOLDER: StringName = &"room_kinds"
## Over the floor, under the labels, as the gather doors.
const Z: int = 2
## A change's whole length, in seconds.
const CHANGE_SECONDS: float = 0.4
## A frame: how wide and tall it stands, its posts' width and how far it stands
## in over the lip but for a door up (whose foot is on it), in pixels.
const FRAME: Vector2 = Vector2(48.0, 52.0)
const POST: float = 6.0
const IN: float = 12.0
## Screen pixels a symbol pixel, and the symbol's gap over the threshold.
const SYMBOL_SCALE: int = 4
const SYMBOL_GAP: float = 6.0
## The voting floor's outline and a lamp's side, in pixels.
const LINE: float = 2.0
const LAMP: float = 6.0
const LAMP_GAP: float = 4.0
## The hat ramps, by number.
const HATS: Array[StringName] = [&"player_1", &"player_2", &"player_3", &"player_4"]

## One door as told and as drawn: `light` 0 shut to 1 lit, `lamps` each seat's, `fill` the count's.
class Door:
	extends RefCounted
	var number: int = 0
	var area: Rect2 = Rect2()
	var way: Vector2 = Vector2.ZERO
	var shades: PackedColorArray = PackedColorArray()
	var symbol: PackedByteArray = PackedByteArray()
	var lit: bool = false
	var seats: int = 0
	var light: float = 0.0
	var lamps: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var fill: float = 0.0


## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: everywhere).
var unseen: UnseenMaskScript = null
## The registry the kinds are read from (Feel's).
var registry: RegistryScript = null

var _doors: Array[Door] = []
## The count told: its door (-1: none), its share, held.
var _leader: int = -1
var _share: float = 0.0
var _held: bool = false
## How far the count's outline has gone over to the held shade (0 to 1).
var _hold: float = 0.0
## Each seat's hat ramp's shades (`see`).
var _hats: Array[PackedColorArray] = []
var _as_they_stand: bool = false
var _stone: PackedColorArray = Palette.shades_of(&"stone")
var _held_shades: PackedColorArray = Palette.shades_of(&"fire")


func _init() -> void:
	for seat in ActorsScript.SEATS:
		_hats.append(Palette.shades_of(HATS[seat]))


func _ready() -> void:
	top_level = true
	z_index = Z


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.chamber_door_shown, _on_door_shown)
		ViewLater.hear(events.chamber_vote_shown, _on_vote_shown)


## Whose hat is which, from the table's view (Feel's, once a frame); read only while a door is drawn.
func see(actor_table: ActorsScript) -> void:
	if _doors.is_empty() or actor_table == null:
		return
	var table: ActorsView = actor_table.view
	for seat in ActorsScript.SEATS:
		var id: int = table.home_of_seat(seat)
		if id != ActorsScript.NONE:
			_hats[seat] = Palette.shades_of(HATS[clampi(table.ramp_of(id), 0, ActorsScript.SEATS - 1)])


## How many doors are drawn, how lit door `door` is, how full its count, how far held, and how bright seat `seat`'s
## lamp at it (for tests; -1: no such door).
func doors() -> int:
	return _doors.size()


func light_of(door: int) -> float:
	var found: Door = _door(door)
	return found.light if found != null else -1.0


func fill_of(door: int) -> float:
	var found: Door = _door(door)
	return found.fill if found != null else -1.0


func hold() -> float:
	return _hold


func lamp_of(door: int, seat: int) -> float:
	var found: Door = _door(door)
	return found.lamps[seat] if found != null else -1.0


## Every change `delta` seconds on toward what was told. True while something still moved.
func advance(delta: float) -> bool:
	var by: float = delta / CHANGE_SECONDS
	var hold: float = move_toward(_hold, 1.0 if _held else 0.0, by)
	var moved: bool = hold != _hold
	_hold = hold
	for door: Door in _doors:
		var light: float = move_toward(door.light, 1.0 if door.lit else 0.0, by)
		var fill: float = move_toward(door.fill, _fill_wanted(door), by)
		moved = moved or light != door.light or fill != door.fill
		door.light = light
		door.fill = fill
		for seat in door.lamps.size():
			var lamp: float = move_toward(door.lamps[seat], _lamp_wanted(door, seat), by)
			moved = moved or lamp != door.lamps[seat]
			door.lamps[seat] = lamp
	return moved


func _process(delta: float) -> void:
	# A restore tells everything within the frame it happens in; what comes after is played.
	_as_they_stand = false
	if not _doors.is_empty() and advance(delta):
		queue_redraw()


func _door(number: int) -> Door:
	for door: Door in _doors:
		if door.number == number:
			return door
	return null


func _lamp_wanted(door: Door, seat: int) -> float:
	return 1.0 if door.seats & (1 << seat) != 0 else 0.0


func _fill_wanted(door: Door) -> float:
	return _share if door.number == _leader else 0.0


func _on_door_shown(number: int, area: Rect2, way: Vector2, kind: StringName, lit: bool, seats: int) -> void:
	if number < 0:
		_doors.clear()
		_leader = -1
		_share = 0.0
		_held = false
		_hold = 0.0
		_as_they_stand = lit
		queue_redraw()
		return
	var door: Door = _door(number)
	if door == null:
		door = Door.new()
		door.number = number
		door.area = area
		door.way = way
		var shown: RoomKind = registry.get_resource(ROOM_KIND_FOLDER, kind) as RoomKind if registry != null else null
		door.shades = KindSymbolScript.shades_of(shown)
		door.symbol = shown.symbol_pixels() if shown != null else PackedByteArray()
		_doors.append(door)
	door.lit = lit
	door.seats = seats
	if _as_they_stand:
		advance(CHANGE_SECONDS)
	queue_redraw()


func _on_vote_shown(number: int, share: float, held: bool) -> void:
	_leader = number
	_share = share
	_held = held
	if _as_they_stand:
		advance(CHANGE_SECONDS)
	queue_redraw()


func _draw() -> void:
	for door: Door in _doors:
		if unseen != null and unseen.hides(door.area.get_center()):
			continue
		_draw_frame(door)
		if door.light > 0.0:
			_draw_floor(door)
			_draw_lamps(door)


## The frame's box: standing upright on the lip, whichever way the door leads.
static func frame_box(area: Rect2, way: Vector2) -> Rect2:
	var lip: Vector2 = area.get_center() + way * absf(area.size.dot(way)) * 0.5
	var over: float = 0.0 if way.y < 0.0 else IN
	return Rect2(lip + way * (absf(FRAME.dot(way)) * 0.5 - over) - FRAME * 0.5, FRAME)


func _draw_frame(door: Door) -> void:
	var box: Rect2 = frame_box(door.area, door.way)
	draw_rect(box.grow(1.0), Palette.OUTLINE)
	draw_rect(box, _stone[1])
	# Its lit edges (upper left).
	draw_rect(Rect2(box.position, Vector2(box.size.x, 1.0)), _stone[2])
	draw_rect(Rect2(box.position, Vector2(1.0, box.size.y)), _stone[2])
	var inside := Rect2(box.position + Vector2(POST, POST), box.size - Vector2(POST * 2.0, POST))
	draw_rect(inside, Palette.OUTLINE)
	var tall: float = roundf(inside.size.y * door.light)
	if tall > 0.0:
		var glow := Rect2(inside.position + Vector2(0.0, inside.size.y - tall), Vector2(inside.size.x, tall))
		draw_rect(glow, door.shades[0])
		draw_rect(Rect2(glow.position, Vector2(glow.size.x, 1.0)), door.shades[1])
	var side: int = RoomKind.SYMBOL_SIDE * SYMBOL_SCALE
	var at: Vector2 = Vector2(box.get_center().x - side * 0.5, box.end.y - SYMBOL_GAP - side).round()
	KindSymbolScript.draw(self, door.symbol, door.shades, at, roundi(door.light * RoomKind.SYMBOL_SIDE), SYMBOL_SCALE)


## The voting floor's outline, and the count's share of it filled, clockwise from its upper left.
func _draw_floor(door: Door) -> void:
	_draw_round(door.area, 1.0, Color(door.shades[0], door.light))
	_draw_round(door.area, door.fill, door.shades[2].lerp(_held_shades[2], _hold))


func _draw_round(area: Rect2, share: float, colour: Color) -> void:
	var left: float = share * 2.0 * (area.size.x + area.size.y)
	var corner: Vector2 = area.position
	for side: Vector2 in [Vector2(area.size.x, 0.0), Vector2(0.0, area.size.y), Vector2(-area.size.x, 0.0), Vector2(0.0, -area.size.y)]:
		var run: float = minf(left, side.length())
		if run <= 0.0:
			return
		var to: Vector2 = corner + side.normalized() * run
		draw_line(corner, to, colour, LINE)
		corner += side
		left -= run


## A lamp a seat at the door, each in its own place on the floor's edge away from the door.
func _draw_lamps(door: Door) -> void:
	var along := Vector2(absf(door.way.y), absf(door.way.x))
	var middle: Vector2 = door.area.get_center() - door.way * (absf(door.area.size.dot(door.way)) * 0.5 - LAMP)
	for seat in door.lamps.size():
		var side: float = LAMP * door.lamps[seat]
		if side <= 0.0:
			continue
		var at: Vector2 = middle + along * (float(seat) - 1.5) * (LAMP + LAMP_GAP)
		draw_rect(Rect2(at - Vector2.ONE * (side * 0.5 + 1.0), Vector2.ONE * (side + 2.0)), Palette.OUTLINE)
		draw_rect(Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), _hats[seat][2])

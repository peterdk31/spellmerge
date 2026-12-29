extends Node2D
## A chamber run's doors in the world (docs/milestones/chamber-runs.md, CH1d and CH3). A door is a stone
## frame standing on the lip at its socket (`chamber_door_frame.gd`). Shut, its inside is dark. As its room is cleared the light of
## the kind of room behind it climbs from the threshold and falls out over the floor in front, the floor
## a wizard votes on, whose edge it draws. The kind's icon, the wizards' lamps and the count are on the
## door's sign (`chamber_door_signs.gd`, on every view), which hangs in the doorway; the floor's edge
## fills with the count too, for who stands on it.
##
## It keeps each door as told and as drawn (`Door`), the sign's too, so the two always agree. It shows
## what the bus says (`chamber_door_shown`, `chamber_vote_shown`, Flow's `ChamberDoors`) and nothing
## else; nothing in the game reads it.
##
## **Smooth** (docs/STYLE.md): every change runs over CHANGE_SECONDS from what is drawn to what was told
## (`_process`, which redraws only then). After a restore (door -1 told with `lit` true) what is told
## next is drawn as it stands.
##
## **Sounds** (`sound`, Feel's): LIT_SOUND once as a room's doors light, all of them together, and
## VOTE_SOUND as a wizard's lamp lights at one, there. Nothing told after a restore sounds.
##
## **Who is over whom:** the voting floor's light and lines lie on the floor, under every body, over the
## floor's marks (Z: this node, a child of Feel, top level). A frame stands among the bodies, sorted by
## where it stands: `see` puts each in the wizards' world, where it goes with the world or its door.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const KindSymbolScript := preload("res://gameplay/feel/kind_symbol.gd")
const KindIconScript := preload("res://gameplay/feel/kind_icon.gd")
const FrameScript := preload("res://gameplay/feel/chamber_door_frame.gd")

const ROOM_KIND_FOLDER: StringName = &"room_kinds"
## Over the floor and its marks, under the bodies: those of the world are drawn after Feel's at one z.
const Z: int = 0
## A change's whole length, in seconds.
const CHANGE_SECONDS: float = 0.4
## The voting floor's outline, in pixels, and how strong the light on it is.
const LINE: float = 2.0
const WASH: float = 0.2
const WASH_LEAD: float = 0.1
## The sounds (`audio/sfx`).
const LIT_SOUND: StringName = &"door_lit"
const VOTE_SOUND: StringName = &"door_vote"
## The hat ramps, by number.
const HATS: Array[StringName] = [&"player_1", &"player_2", &"player_3", &"player_4"]

## One door as told and as drawn: `light` 0 shut to 1 lit, `lamps` each seat's, `fill` the count's,
## `lead` how far it leads the count, `dim` how far another does.
class Door:
	extends RefCounted
	var number: int = 0
	var area: Rect2 = Rect2()
	var way: Vector2 = Vector2.ZERO
	var shades: PackedColorArray = PackedColorArray()
	## Its icon's place on the sheet, and whether its sign wears the fight mark.
	var icon: Rect2 = Rect2()
	var fight_first: bool = false
	var lit: bool = false
	var seats: int = 0
	var light: float = 0.0
	var lamps: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var fill: float = 0.0
	var lead: float = 0.0
	var dim: float = 0.0
	## Its frame (null: not standing yet; freed with the world it stood in).
	var frame: FrameScript = null


## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: everywhere).
var unseen: UnseenMaskScript = null
## The registry the kinds are read from (Feel's).
var registry: RegistryScript = null
## Plays a sound (Feel's `_play`: its id, and where; none given: silent).
var sound: Callable = Callable()

var _doors: Array[Door] = []
## The count told: its door (-1: none), its share, held.
var _leader: int = -1
var _share: float = 0.0
var _held: bool = false
## How far the count's outline has gone over to the held shade (0 to 1).
var _hold: float = 0.0
## By seat: where its wizard is drawn (INF: none; `see`).
var _wizards: PackedVector2Array = PackedVector2Array([Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF])
## Each seat's hat ramp's shades (`see`).
var _hats: Array[PackedColorArray] = []
var _as_they_stand: bool = false
## This room's doors were heard lighting.
var _heard_lit: bool = false
var _held_shades: PackedColorArray = Palette.shades_of(&"fire")


func _init() -> void:
	for seat in ActorsScript.SEATS:
		_hats.append(Palette.shades_of(HATS[seat]))


func _ready() -> void:
	top_level = true
	z_index = Z


func _exit_tree() -> void:
	_free_frames()


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.chamber_door_shown, _on_door_shown)
		ViewLater.hear(events.chamber_vote_shown, _on_vote_shown)


## Whose hat is which and where its wizard is drawn, from the table's view (Feel's, once a frame); read
## only while a door is drawn.
func see(actor_table: ActorsScript) -> void:
	if _doors.is_empty() or actor_table == null:
		return
	var table: ActorsView = actor_table.view
	var world: Node = null
	for seat in ActorsScript.SEATS:
		var id: int = table.home_of_seat(seat)
		var body := table.node_of(id) as Node2D
		_wizards[seat] = table.place_of(body) if body != null and body.is_inside_tree() else Vector2.INF
		if world == null and _wizards[seat].is_finite():
			world = body.get_parent()
		if id != ActorsScript.NONE:
			_hats[seat] = Palette.shades_of(HATS[clampi(table.ramp_of(id), 0, ActorsScript.SEATS - 1)])
	if world != null:
		stand_in(world)


## Every door's frame stands in `world`, among its bodies: one that stands nowhere yet is put there.
func stand_in(world: Node) -> void:
	for door: Door in _doors:
		if is_instance_valid(door.frame):
			continue
		door.frame = FrameScript.new()
		door.frame.name = "ChamberDoorFrame%d" % door.number
		door.frame.stand(door.area, door.way, door.shades)
		_show_frame(door)
		world.add_child(door.frame)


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


## What the signs and the Y map draw: the doors as drawn.
func all() -> Array[Door]:
	return _doors


## Door `number` (null: none such).
func find_door(number: int) -> Door:
	return _door(number)


## True while nobody has seen its place yet.
func is_unseen(shown: Door) -> bool:
	return unseen != null and unseen.hides(shown.area.get_center())


## Seat `seat`'s hat's shades.
func hat_of(seat: int) -> PackedColorArray:
	return _hats[seat]


## Where seat `seat`'s wizard is drawn (world pixels; INF: none).
func wizard_of(seat: int) -> Vector2:
	return _wizards[seat]


## The shade a held count is drawn in.
func held_shade() -> Color:
	return _held_shades[2]


## Every change `delta` seconds on toward what was told. True while something still moved.
func advance(delta: float) -> bool:
	var by: float = delta / CHANGE_SECONDS
	var hold: float = move_toward(_hold, 1.0 if _held else 0.0, by)
	var moved: bool = hold != _hold
	_hold = hold
	for door: Door in _doors:
		var light: float = move_toward(door.light, 1.0 if door.lit else 0.0, by)
		var fill: float = move_toward(door.fill, _fill_wanted(door), by)
		var lead: float = move_toward(door.lead, 1.0 if door.number == _leader else 0.0, by)
		var dim: float = move_toward(door.dim, 1.0 if _leader >= 0 and door.number != _leader else 0.0, by)
		moved = moved or light != door.light or fill != door.fill or lead != door.lead or dim != door.dim
		door.light = light
		door.fill = fill
		door.lead = lead
		door.dim = dim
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
		_free_frames()
		_doors.clear()
		_leader = -1
		_share = 0.0
		_held = false
		_hold = 0.0
		_as_they_stand = lit
		_heard_lit = false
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
		door.icon = KindIconScript.region_of(shown)
		door.fight_first = KindIconScript.wears_mark(shown)
		_doors.append(door)
	_sound_of(door, lit, seats)
	door.lit = lit
	door.seats = seats
	if _as_they_stand:
		advance(CHANGE_SECONDS)
	queue_redraw()


## The sounds of `door` going over to `lit` and `seats`.
func _sound_of(door: Door, lit: bool, seats: int) -> void:
	if lit and not _heard_lit:
		_heard_lit = true
		if sound.is_valid() and not _as_they_stand:
			sound.call(LIT_SOUND)
	if seats & ~door.seats != 0 and sound.is_valid() and not _as_they_stand:
		sound.call(VOTE_SOUND, door.area.get_center())


func _on_vote_shown(number: int, share: float, held: bool) -> void:
	_leader = number
	_share = share
	_held = held
	if _as_they_stand:
		advance(CHANGE_SECONDS)
	queue_redraw()


func _draw() -> void:
	for door: Door in _doors:
		if is_instance_valid(door.frame):
			_show_frame(door)
		if door.light > 0.0 and not is_unseen(door):
			_draw_floor(door)


## `door`'s frame as it is drawn now: its light, and nothing while nobody has seen its place.
func _show_frame(door: Door) -> void:
	door.frame.visible = not is_unseen(door)
	door.frame.show_light(door.light)


func _free_frames() -> void:
	for door: Door in _doors:
		if is_instance_valid(door.frame):
			door.frame.queue_free()
		door.frame = null


## The voting floor in the door's light, its outline, and the count's share of that filled, clockwise
## from its upper left.
func _draw_floor(door: Door) -> void:
	draw_rect(door.area, Color(door.shades[1], door.light * (WASH + WASH_LEAD * door.lead)))
	_draw_round(door.area, 1.0, Color(door.shades[1], door.light))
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

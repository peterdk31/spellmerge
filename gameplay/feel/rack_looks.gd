class_name RackLooks
extends Node2D
## The hub's rack as the view draws it (`rack_told`; kept staffs KS4, docs/milestones/kept-staffs.md, "The rack"): each
## staff the save keeps standing in its peg's hook (the rack itself is a prop's own art, content/props/staff_rack), and
## on the lower board of a peg whose staff is taken along a pip in the colour of the player who has it.
##
## Smooth (docs/STYLE.md): a staff taken along rises off its hook and fades, one hung back comes down the same way, and a
## pip grows and shrinks with it. One that came home since the hub was last seen, sent there (`staff_sent_home`) or hung there by
## a boss's fall (`staff_given`), comes down on its hook as a wizard first steps up to the rack
## (`place_near_changed`: the end panels may hide it before), one after another, sparks about it as it lands. One grown with Heartwood (KS6) hops on its hook while warm sparks rise from it. One a player looks at in the rack's menu (`rack_looked`) stands
## lifted, a light in their colour behind it. A child of Feel, top level; view only, on the view's clock.

const ArmoryLooks := preload("res://gameplay/feel/armory_looks.gd")
const EventsScript := preload("res://core/events/events.gd")

const VIEW_ONLY: bool = true
## The staffs stand behind the boards and their hooks; the pips lie on the lower board, among the bodies.
const Z: int = -1
const PIP_Z: int = 1
## The pegs, as tools/rack_art.py draws them: how many, how far apart, and the lower board's middle over the foot.
const PEGS: int = RunMeta.MOST_RACK
const PEG_GAP: float = 13.0
const LOW_BOARD: float = 12.0
## The staff's frame pointing up, in world units (content/wizard/README.md), and where its lower edge is over the foot.
const FRAME: float = 48.0
const UP_COLUMN: int = 12
const FRAME_FOOT: float = 11.0
## How long a staff takes to come or go (seconds), and how high it rises.
const MOVES: float = 0.35
const RISE: float = 14.0
const PIP: float = 4.0
## The hub place a wizard at the rack stands at.
const PLACE: StringName = PropBase.PLACE_STAFF_RACK
## Staffs that came home: how long after a wizard is at the rack the first comes down, and each after the one before (seconds).
const ARRIVES_AFTER: float = 0.4
const ARRIVES_APART: float = 0.7
## A staff grown: how long it shows (seconds), how high it hops, and its sparks: how many, how far they rise, their colour.
const GROWS: float = 0.7
const HOP: float = 3.0
const SPARKS: int = 7
const SPARKS_RISE: float = 30.0
const SPARK: Color = Color("ffa23c")

## A staff looked at: how high it is lifted, how long that takes (seconds), and the light behind its head: how wide and bright.
const LIFT: float = 5.0
const LIFTS: float = 0.15
const LIGHT: float = 11.0
const LIGHT_ALPHA: float = 0.3
const HEAD_UP: float = 24.0

## The staff of an id (its look); invalid: none drawn. Feel's.
var staff_of: Callable = Callable()
var _stands: bool = false
var _at: Vector2 = Vector2.ZERO
## By peg: the picture of its staff (null: none hangs there), the seat that took it (-1: nobody, kept while its pip goes), whether
## it is taken, and how far it is on its hook (0 to 1).
var _heads: Array[Texture2D] = []
var _seats: PackedInt32Array = PackedInt32Array()
var _taken: PackedByteArray = PackedByteArray()
var _on: PackedFloat32Array = PackedFloat32Array()
## By peg: the staff itself, and how much of its growing is still to show (1 to 0).
var _kept: Array[KeptStaff] = []
var _growing: PackedFloat32Array = PackedFloat32Array()
## By peg: how long until its staff comes down on its hook (seconds; 0: it is there, or coming); and those that came home since
## the hub was last seen.
var _waits: PackedFloat32Array = PackedFloat32Array()
var _came_home: Array[KeptStaff] = []
## By seat, whether its wizard stands at the rack.
var _near: PackedByteArray = PackedByteArray([0, 0, 0, 0])
## By peg: how far its staff is lifted (0 to 1) and the colour that lights it now (it eases to another seat's); by seat, the peg it looks at (-1: none).
var _lifted: PackedFloat32Array = PackedFloat32Array()
var _lights: PackedColorArray = PackedColorArray()
var _looks: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _pips: Node2D = Node2D.new()


func _init() -> void:
	_heads.resize(PEGS)
	_seats.resize(PEGS)
	_seats.fill(-1)
	_taken.resize(PEGS)
	_on.resize(PEGS)
	_kept.resize(PEGS)
	_growing.resize(PEGS)
	_waits.resize(PEGS)
	_lifted.resize(PEGS)
	_lights.resize(PEGS)


func _ready() -> void:
	top_level = true
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pips.z_index = PIP_Z - Z
	add_child(_pips)
	_pips.draw.connect(_draw_pips)


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.rack_told, _on_rack_told)
		ViewLater.hear(events.rack_looked, _on_rack_looked)
		ViewLater.hear(events.place_near_changed, _on_place_near_changed)
		ViewLater.hear(events.main_menu_requested, func(_player: int) -> void: _came_home.clear())
		ViewLater.hear(events.staff_given, func(staff: KeptStaff) -> void: _came_home.append(staff))
		ViewLater.hear(events.staff_sent_home, func(_player: int, staff: KeptStaff, _instead: KeptStaff, _sling: Vector2) -> void: _came_home.append(staff))


## How many staffs hang there, and how far that of peg `peg` is on its hook (tests).
func hung() -> int:
	return _heads.size() - _heads.count(null) - _taken.count(1) if _stands else 0


func on_hook(peg: int) -> float:
	return _on[peg]


func growing(peg: int) -> float:
	return _growing[peg]


func lifted(peg: int) -> float:
	return _lifted[peg]


func light_of(peg: int) -> Color:
	return _lights[peg]


func _on_place_near_changed(player: int, place: StringName, _place_at: Vector2) -> void:
	if player >= 0 and player < _near.size():
		_near[player] = 1 if place == PLACE else 0


func _on_rack_looked(player: int, peg: int) -> void:
	if player >= 0 and player < _looks.size():
		_looks[player] = peg


func _on_rack_told(stands: bool, at: Vector2, staffs: Array[KeptStaff], takes: PackedInt32Array) -> void:
	# As the hub comes into view they hang there already, but those that came home since; after that each comes and goes.
	var coming: int = 0
	var at_once: bool = not _stands
	_stands = stands
	_at = at.round()
	for peg in PEGS:
		var kept: KeptStaff = staffs[peg] if peg < staffs.size() else null
		var look: StaffBase = staff_of.call(kept.id) as StaffBase if kept != null and staff_of.is_valid() else null
		_heads[peg] = look.still_head() if look != null else null
		var seat: int = takes.find(peg)
		_taken[peg] = 1 if seat >= 0 else 0
		if seat >= 0:
			_seats[peg] = seat
			_waits[peg] = 0.0
		var was: KeptStaff = _kept[peg]
		if not at_once and kept != null and kept.is_from(was) and kept.spent > was.spent:
			_growing[peg] = 1.0
		_kept[peg] = kept
		if at_once:
			_on[peg] = 0.0 if seat >= 0 else 1.0
			_waits[peg] = 0.0
			if stands and seat < 0 and kept != null and _came_home.any(kept.is_from):
				_on[peg] = 0.0
				_waits[peg] = ARRIVES_AFTER + ARRIVES_APART * coming
				coming += 1
	if stands:
		_came_home.clear()
	_redraw()


func _redraw() -> void:
	queue_redraw()
	_pips.queue_redraw()


func step(delta: float) -> void:
	if not _stands:
		return
	var moved: bool = false
	for peg in PEGS:
		var to: float = 0.0 if _taken[peg] == 1 else 1.0
		if _waits[peg] > 0.0:
			if _near.count(1) == 0:
				continue
			_waits[peg] -= maxf(delta, 0.0)
			if _waits[peg] > 0.0:
				continue
			_waits[peg] = 0.0
			# It lands as one grown does, its sparks about it.
			_growing[peg] = 1.0
		if _on[peg] != to:
			_on[peg] = move_toward(_on[peg], to, maxf(delta, 0.0) / MOVES)
			moved = true
		var seat: int = _looks.find(peg)
		var up: float = 1.0 if seat >= 0 else 0.0
		if seat >= 0 and _lights[peg] != ArmoryLooks.SEAT_LIGHTS[seat]:
			var light: Color = ArmoryLooks.SEAT_LIGHTS[seat]
			var on: float = 1.0 if _lifted[peg] == 0.0 else maxf(delta, 0.0) / LIFTS
			_lights[peg] = light if on >= 1.0 or _lights[peg].is_equal_approx(light) else _lights[peg].lerp(light, on)
			moved = true
		if _lifted[peg] != up:
			_lifted[peg] = move_toward(_lifted[peg], up, maxf(delta, 0.0) / LIFTS)
			moved = true
		if _growing[peg] > 0.0:
			_growing[peg] = maxf(_growing[peg] - maxf(delta, 0.0) / GROWS, 0.0)
			moved = true
	if moved:
		_redraw()


static func peg_x(peg: int) -> float:
	return (float(peg) - float(PEGS - 1) * 0.5) * PEG_GAP


func _draw() -> void:
	if not _stands:
		return
	for peg in PEGS:
		var head: Texture2D = _heads[peg]
		var on: float = smoothstep(0.0, 1.0, _on[peg])
		if head == null or on <= 0.0:
			continue
		var detail: float = float(ArtDetail.of(head))
		var foot: Vector2 = _at + Vector2(peg_x(peg), -FRAME_FOOT - RISE * (1.0 - on) - HOP * sin(PI * _growing[peg]) - LIFT * smoothstep(0.0, 1.0, _lifted[peg]))
		if _lifted[peg] > 0.0:
			var light: Color = _lights[peg]
			for ring in 3:
				draw_circle(foot - Vector2(0.0, HEAD_UP), LIGHT * (1.0 - 0.25 * ring), Color(light, LIGHT_ALPHA * on * _lifted[peg]))
		draw_texture_rect_region(head, Rect2(foot - Vector2(FRAME * 0.5, FRAME), Vector2(FRAME, FRAME)), Rect2(Vector2(UP_COLUMN, 0) * FRAME * detail, Vector2(FRAME, FRAME) * detail), Color(1.0, 1.0, 1.0, on))


func _draw_sparks(peg: int) -> void:
	var gone: float = 1.0 - _growing[peg]
	for spark in SPARKS:
		# Each at a place of its own about the staff, a little after the one before.
		var on: float = clampf(gone * 1.5 - 0.5 * float(spark) / float(SPARKS), 0.0, 1.0)
		var side: float = 2.0 * sin(PI * on)
		if side <= 0.0:
			continue
		var at: Vector2 = _at + Vector2(peg_x(peg) + 9.0 * sin(float(spark) * 2.4), -FRAME_FOOT - 8.0 - SPARKS_RISE * on)
		_pips.draw_rect(Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), SPARK)


func _draw_pips() -> void:
	if not _stands:
		return
	for peg in PEGS:
		if _growing[peg] > 0.0:
			_draw_sparks(peg)
	for peg in PEGS:
		var side: float = PIP * (1.0 - smoothstep(0.0, 1.0, _on[peg]))
		if _heads[peg] == null or _seats[peg] < 0 or side <= 0.0:
			continue
		var box := Rect2(_at + Vector2(peg_x(peg), -LOW_BOARD) - Vector2(side, side) * 0.5, Vector2(side, side))
		_pips.draw_rect(box.grow(1.0), ArmoryLooks.OUTLINE)
		_pips.draw_rect(box, ArmoryLooks.SEAT_COLOURS[_seats[peg]])
		_pips.draw_rect(Rect2(box.position, Vector2(side, side * 0.25)), ArmoryLooks.SEAT_LIGHTS[_seats[peg]])

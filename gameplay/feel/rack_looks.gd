class_name RackLooks
extends Node2D
## The hub's rack as the view draws it (`rack_told`; kept staffs KS4, docs/milestones/kept-staffs.md, "The rack"): each
## staff the save keeps standing in its peg's hook (the rack itself is a prop's own art, content/props/staff_rack), and
## on the lower board of a peg whose staff is taken along a pip in the colour of the player who has it.
##
## Smooth (docs/STYLE.md): a staff taken along rises off its hook and fades, one hung back comes down the same way, and a
## pip grows and shrinks with it. One grown with Heartwood (KS6) hops on its hook while warm sparks rise from it. A child of Feel, top level; view only, on the view's clock.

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
## A staff grown: how long it shows (seconds), how high it hops, and its sparks: how many, how far they rise, their colour.
const GROWS: float = 0.7
const HOP: float = 3.0
const SPARKS: int = 7
const SPARKS_RISE: float = 30.0
const SPARK: Color = Color("ffa23c")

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
var _pips: Node2D = Node2D.new()


func _init() -> void:
	_heads.resize(PEGS)
	_seats.resize(PEGS)
	_seats.fill(-1)
	_taken.resize(PEGS)
	_on.resize(PEGS)
	_kept.resize(PEGS)
	_growing.resize(PEGS)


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


## How many staffs hang there, and how far that of peg `peg` is on its hook (tests).
func hung() -> int:
	return _heads.size() - _heads.count(null) - _taken.count(1) if _stands else 0


func on_hook(peg: int) -> float:
	return _on[peg]


func growing(peg: int) -> float:
	return _growing[peg]


func _on_rack_told(stands: bool, at: Vector2, staffs: Array[KeptStaff], takes: PackedInt32Array) -> void:
	# As the hub comes into view they hang there already; after that each comes and goes.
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
		var was: KeptStaff = _kept[peg]
		if not at_once and kept != null and kept.is_from(was) and kept.spent > was.spent:
			_growing[peg] = 1.0
		_kept[peg] = kept
		if at_once:
			_on[peg] = 0.0 if seat >= 0 else 1.0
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
		if _on[peg] != to:
			_on[peg] = move_toward(_on[peg], to, maxf(delta, 0.0) / MOVES)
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
		var foot: Vector2 = _at + Vector2(peg_x(peg), -FRAME_FOOT - RISE * (1.0 - on) - HOP * sin(PI * _growing[peg]))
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

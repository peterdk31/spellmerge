class_name StaffTassel
extends Node2D
## The two loose ends of a player's grip wrap (docs/milestones/player-looks.md): short ribbons tied
## under the grip that hang, trail behind the way the staff goes and swing on as it stops, the
## follow-through a rigid staff has not. In the wrap's Spark with the Outline round them, behind the staff, so the
## player's colour stays the head's alone (docs/STYLE.md).
##
## Each end is a chain of POINTS joints in the world (so it trails), kept LINK pixels apart; it lies on
## the floor when the staff does. Drawn only; nothing allocates once it is made.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

const POINTS: int = 5
## A link of each end (px): the ends differ, so they never lie on each other.
const LINK: Array[float] = [2.1, 1.6]
## How a joint falls (px/s²), what is left of its speed after a second's 60th, and the steps' length.
const FALL: float = 330.0
const KEPT: float = 0.9
const STEP: float = 1.0 / 60.0
## How many steps a frame at most, and how often a step pulls the joints back to their links.
const STEPS_MOST: int = 4
const PULLS: int = 2
## A place this far from the last is a jump: the ends come along (px).
const JUMP: float = 24.0
## They flutter this much (px/s²), each to its own beat.
const FLUTTER: float = 60.0
const FLUTTER_RATE: float = 4.1
## docs/STYLE.md: Outline, Spark base and shadow.
const OUTLINE_COLOR: Color = Color("14121f")
const COLOURS: Array[Color] = [Color("f2c230"), Color("b8801f")]
const OUTLINE_WIDTH: float = 2.0
const WIDTH: float = 1.0

var _at: Array[PackedVector2Array] = []
var _before: Array[PackedVector2Array] = []
## The joints as drawn, in this node's frame.
var _drawn: Array[PackedVector2Array] = []
var _tied: Vector2 = Vector2.INF
var _owed: float = 0.0
var _time: float = 0.0


func _init() -> void:
	name = "Tassel"
	for end in LINK.size():
		var joints := PackedVector2Array()
		joints.resize(POINTS)
		_at.append(joints)
		_before.append(joints.duplicate())
		_drawn.append(joints.duplicate())


## `delta` seconds on, tied at `knot` and the floor under it at `floor_y` (the world's), the body it hangs
## on drawn at `origin`; it shows by `share` (0 to 1: a staff in a form has none).
func step(delta: float, knot: Vector2, floor_y: float, origin: Vector2, share: float) -> void:
	_time += delta
	modulate.a = share
	visible = share > 0.0
	if not _tied.is_finite():
		_hang(knot)
	elif _tied.distance_squared_to(knot) > JUMP * JUMP:
		_carry(knot - _tied)
	_owed = minf(_owed + delta, STEP * STEPS_MOST)
	while _owed >= STEP * 0.999:
		_owed -= STEP
		for end in LINK.size():
			_swing(end, knot, floor_y)
	_tied = knot
	if not visible:
		return
	for end in LINK.size():
		# As it hangs from its knot, tied to where the knot is now, whatever part of a step is owed: on a
		# faster screen it goes with the staff between its steps.
		var on: Vector2 = knot - _at[end][0] - origin
		for i in POINTS:
			_drawn[end][i] = _at[end][i] + on
	queue_redraw()


## How far its longest end reaches from its knot now (px), for tests.
func reach() -> float:
	return _drawn[0][0].distance_to(_drawn[0][POINTS - 1])


## Its longest end's last joint from its knot (px), for tests.
func end_offset() -> Vector2:
	return _drawn[0][POINTS - 1] - _drawn[0][0]


func _hang(knot: Vector2) -> void:
	for end in LINK.size():
		for i in POINTS:
			_at[end][i] = knot + Vector2(0.0, LINK[end] * i)
			_before[end][i] = _at[end][i]


func _carry(by: Vector2) -> void:
	for end in LINK.size():
		for i in POINTS:
			_at[end][i] += by
			_before[end][i] += by


func _swing(end: int, knot: Vector2, floor_y: float) -> void:
	var flutter: float = sin(_time * FLUTTER_RATE + float(end) * 1.9) * FLUTTER
	var push: Vector2 = Vector2(flutter, FALL) * STEP * STEP
	for i in range(1, POINTS):
		var was: Vector2 = _at[end][i]
		_at[end][i] = was + (was - _before[end][i]) * KEPT + push * (0.6 + 0.4 * float(i) / float(POINTS - 1))
		_before[end][i] = was
	_at[end][0] = knot
	for pull in PULLS:
		for i in range(1, POINTS):
			var above: Vector2 = _at[end][i - 1]
			var held: Vector2 = above + (_at[end][i] - above).limit_length(LINK[end])
			held.y = minf(held.y, floor_y)
			_at[end][i] = held


func _draw() -> void:
	for end in LINK.size():
		draw_polyline(_drawn[end], OUTLINE_COLOR, OUTLINE_WIDTH)
	for end in LINK.size():
		draw_polyline(_drawn[end], COLOURS[end], WIDTH)

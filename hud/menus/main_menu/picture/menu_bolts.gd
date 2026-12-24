extends Node2D
## The merged spell's lightning to the four staffs' heads (the menu's picture): one crooked line each, which
## writhes from one shape into the next a few times a second. Drawing only.

## How often a line takes another shape, and with "Flashes" off.
const TIMES_A_SECOND: float = 9.0
const CALM_TIMES_A_SECOND: float = 1.5
const EDGE: Color = Color("3f6b10")
const BODY: Color = Color("b4e82a")
const HEART: Color = Color("eeffa6")
## The strokes laid over each other: a colour and its width.
const STROKES: Array[Array] = [[EDGE, 7.0], [BODY, 4.5], [HEART, 2.0]]
const HALO: Color = Color(0.706, 0.91, 0.165, 0.10)
const STEPS: int = 24
## A line's rolls: its points', then its wide bends', its bow, its branches' sides and their joints'.
const BENDS: int = STEPS + 1
const BOW: int = BENDS + STEPS / 4 + 1
const SIDES: int = BOW + 1
const JOINTS: int = SIDES + 2
const DICE: int = JOINTS + 6

## Where the lines start (the spell's heart), and where each ends (the staffs' heads).
var start: Vector2 = Vector2.ZERO
var ends: PackedVector2Array = PackedVector2Array()
var calm: bool = false
## Which shape they are leaving, how far they are toward the next (0 to 1), and both shapes' rolls: DICE a
## line, STEPS + 1 of its points' and then its bends' and branches'.
var _roll: int = 5
var _toward: float = 0.0
var _eased: float = 0.0
var _from: PackedFloat32Array = PackedFloat32Array()
var _to: PackedFloat32Array = PackedFloat32Array()
## One line's points, a branch's, and every line's and branch's stretches as pairs of points: drawn together,
## a colour at a time, so the lightning is a handful of draw calls.
var _line: PackedVector2Array = PackedVector2Array()
var _branch: PackedVector2Array = PackedVector2Array()
var _trunks: PackedVector2Array = PackedVector2Array()
var _twigs: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_line.resize(STEPS + 1)
	_branch.resize(4)


func step(delta: float) -> void:
	if _to.size() != ends.size() * DICE:
		_from.resize(ends.size() * DICE)
		_to.resize(ends.size() * DICE)
		_throw(_to, _roll)
		_next()
	_toward += delta * (CALM_TIMES_A_SECOND if calm else TIMES_A_SECOND)
	if _toward >= 1.0:
		_toward = fposmod(_toward, 1.0)
		_next()
	_eased = smoothstep(0.0, 1.0, _toward)
	queue_redraw()


## The next shape is thrown; the one they had come to is now the one they leave.
func _next() -> void:
	for i in _to.size():
		_from[i] = _to[i]
	_roll += 1
	_throw(_to, _roll)


## Every line's rolls (-1 to 1) for the shape `roll`: the same every time.
func _throw(into: PackedFloat32Array, roll: int) -> void:
	for i in into.size():
		into[i] = fposmod(sin(i * 37.3 + roll * 12.9) * 43758.5453, 2.0) - 1.0


func _draw() -> void:
	_trunks.clear()
	_twigs.clear()
	for i in ends.size():
		var way: Vector2 = ends[i] - start
		var side: Vector2 = way.orthogonal().normalized()
		var bow: float = _dice(i, BOW) * way.length() * 0.10
		for k in STEPS + 1:
			var along: float = float(k) / STEPS
			var off: float = sin(along * PI) * (bow + _dice(i, k) * 11.0 + _dice(i, BENDS + k / 4) * 9.0)
			_line[k] = start + way * along + side * off
		draw_polyline(_line, HALO, 26.0)
		draw_polyline(_line, HALO, 14.0)
		_add(_line, _trunks)
		for fork in 2:
			var from: int = 6 + fork * 8
			var turn: float = 0.85 * _dice(i, SIDES + fork)
			_branch[0] = _line[from]
			for k in 3:
				_branch[k + 1] = _branch[k] + way.normalized().rotated(turn + _dice(i, JOINTS + fork * 3 + k) * 0.7) * way.length() * 0.085
			_add(_branch, _twigs)
	for shade: Array in STROKES:
		draw_multiline(_twigs, shade[0], float(shade[1]) * 0.6)
		draw_multiline(_trunks, shade[0], shade[1])


## The stretches of `line` added to `pairs`.
func _add(line: PackedVector2Array, pairs: PackedVector2Array) -> void:
	for k in line.size() - 1:
		pairs.append(line[k])
		pairs.append(line[k + 1])


## Line `line`'s roll `which` (below DICE), as far as it has come.
func _dice(line: int, which: int) -> float:
	var at: int = line * DICE + which
	return lerpf(_from[at], _to[at], _eased)

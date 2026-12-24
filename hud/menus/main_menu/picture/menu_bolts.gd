extends Node2D
## The merged spell's lightning to the four staffs' heads (the menu's picture): one crooked line each, drawn
## anew a few times a second. Drawing only.

## How often a line is drawn anew, and with "Flashes" off.
const TIMES_A_SECOND: float = 9.0
const CALM_TIMES_A_SECOND: float = 1.5
const EDGE: Color = Color("3f6b10")
const BODY: Color = Color("b4e82a")
const HEART: Color = Color("eeffa6")
## The strokes laid over each other: a colour and its width.
const STROKES: Array[Array] = [[EDGE, 7.0], [BODY, 4.5], [HEART, 2.0]]
const HALO: Color = Color(0.706, 0.91, 0.165, 0.10)
const STEPS: int = 24

## Where the lines start (the spell's heart), and where each ends (the staffs' heads).
var start: Vector2 = Vector2.ZERO
var ends: PackedVector2Array = PackedVector2Array()
var calm: bool = false
var _wait: float = 0.0
var _roll: int = 5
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
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0 / (CALM_TIMES_A_SECOND if calm else TIMES_A_SECOND)
		_roll += 1
		queue_redraw()


func _draw() -> void:
	_trunks.clear()
	_twigs.clear()
	for i in ends.size():
		var way: Vector2 = ends[i] - start
		var side: Vector2 = way.orthogonal().normalized()
		var bow: float = _dice(i, 99) * way.length() * 0.10
		for k in STEPS + 1:
			var along: float = float(k) / STEPS
			var off: float = sin(along * PI) * (bow + _dice(i, k) * 11.0 + _dice(i, 200 + k / 4) * 9.0)
			_line[k] = start + way * along + side * off
		draw_polyline(_line, HALO, 26.0)
		draw_polyline(_line, HALO, 14.0)
		_add(_line, _trunks)
		for fork in 2:
			var from: int = 6 + fork * 8
			var turn: float = 0.85 * (1.0 if _dice(i, 50 + fork) > 0.0 else -1.0)
			_branch[0] = _line[from]
			for k in 3:
				_branch[k + 1] = _branch[k] + way.normalized().rotated(turn + _dice(i, 60 + fork * 5 + k) * 0.7) * way.length() * 0.085
			_add(_branch, _twigs)
	for shade: Array in STROKES:
		draw_multiline(_twigs, shade[0], float(shade[1]) * 0.6)
		draw_multiline(_trunks, shade[0], shade[1])


## The stretches of `line` added to `pairs`.
func _add(line: PackedVector2Array, pairs: PackedVector2Array) -> void:
	for k in line.size() - 1:
		pairs.append(line[k])
		pairs.append(line[k + 1])


## -1 to 1: which line, which point of it, this roll.
func _dice(line: int, point: int) -> float:
	return fposmod(sin(line * 91.7 + point * 37.3 + _roll * 12.9) * 43758.5453, 2.0) - 1.0

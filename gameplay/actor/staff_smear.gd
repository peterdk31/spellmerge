class_name StaffSmear
extends Node2D
## The broad smear a staff leaves where it is swung fast (`StaffBearer`): the whole of what its upper half swept in the last
## moment, brightest along the way its head went, thinning behind. In its parent's own art pixels.
##
## Drawn only; nothing here allocates once it is set up.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## So many places are kept, so many of them a frame (a swing turns far in one).
const KEPT: int = 96
const A_FRAME: int = 8
## Seconds a place shows, and the part of the staff that smears (px from the hand).
const SHOWS: float = 0.2
## How fast a swing begins to smear and smears whole (radians a second).
const FAST: Vector2 = Vector2(6.0, 14.0)
const EDGE: Color = Color(1.0, 0.97, 0.80)
const BODY: Color = Color(1.0, 0.76, 0.28)
const CLEAR: float = 0.82

## From the staff's hand: how near and how far it smears (art px).
var near: float = 70.0
var far: float = 270.0

var _place := PackedVector2Array()
var _turn := PackedFloat32Array()
var _age := PackedFloat32Array()
var _strong := PackedFloat32Array()
var _next: int = 0
var _quad := PackedVector2Array()
var _tints := PackedColorArray()
var _was := Vector2.ZERO
var _was_turned: float = 0.0
var _shows: bool = false


func _init() -> void:
	_place.resize(KEPT)
	_turn.resize(KEPT)
	_age.resize(KEPT)
	_age.fill(INF)
	_strong.resize(KEPT)
	_quad.resize(4)
	_tints.resize(4)


## The staff's hand is at `at`, turned by `turned`, `delta` seconds on; `strong` how fast it goes (0 to 1).
func step(at: Vector2, turned: float, strong: float, delta: float) -> void:
	# A swing under way that is this fast smears whole, whatever its trail has come to.
	if strong > 0.0 and delta > 0.0:
		strong = maxf(strong, smoothstep(FAST.x, FAST.y, absf(angle_difference(_was_turned, turned)) / delta))
	_shows = strong > 0.0
	for i in KEPT:
		_age[i] += delta
		_shows = _shows or (_age[i] < SHOWS and _strong[i] > 0.0)
	if delta > 0.0:
		for n in A_FRAME:
			var share: float = float(n + 1) / float(A_FRAME)
			_place[_next] = _was.lerp(at, share)
			_turn[_next] = lerp_angle(_was_turned, turned, share)
			_age[_next] = delta * (1.0 - share)
			_strong[_next] = strong
			_next = (_next + 1) % KEPT
		_was = at
		_was_turned = turned
	visible = _shows
	if _shows:
		queue_redraw()


func _draw() -> void:
	for i in KEPT - 1:
		var a: int = (_next + i) % KEPT
		var b: int = (a + 1) % KEPT
		var left_a: float = _left(a)
		var left_b: float = _left(b)
		if left_a <= 0.0 and left_b <= 0.0:
			continue
		var way_a: Vector2 = Vector2.UP.rotated(_turn[a])
		var way_b: Vector2 = Vector2.UP.rotated(_turn[b])
		_band(a, b, way_a, way_b, near, far * 0.86, Color(BODY, 0.0), Color(BODY, CLEAR * left_a), Color(BODY, 0.0), Color(BODY, CLEAR * left_b))
		_band(a, b, way_a, way_b, far * 0.86, far, Color(BODY, CLEAR * left_a), Color(EDGE, left_a), Color(BODY, CLEAR * left_b), Color(EDGE, left_b))


func _left(i: int) -> float:
	var left: float = clampf(1.0 - _age[i] / SHOWS, 0.0, 1.0)
	return left * left * _strong[i]


func _band(a: int, b: int, way_a: Vector2, way_b: Vector2, from: float, to: float, in_a: Color, out_a: Color, in_b: Color, out_b: Color) -> void:
	_quad[0] = _place[a] + way_a * from
	_quad[1] = _place[a] + way_a * to
	_quad[2] = _place[b] + way_b * to
	_quad[3] = _place[b] + way_b * from
	_tints[0] = in_a
	_tints[1] = out_a
	_tints[2] = out_b
	_tints[3] = in_b
	draw_primitive(_quad, _tints, PackedVector2Array())

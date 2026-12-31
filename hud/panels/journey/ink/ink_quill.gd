extends Node2D
## The quill that draws the map by itself: it lies on the paper by the inkpot, flies to the gate of the place about to
## wake, goes over the place in strokes as it wakes, its nib where the ink comes to, and goes back to lie down.

const PartsScript := preload("res://hud/panels/journey/ink/ink_parts.gd")

const REST: Vector2 = Vector2(1030.0, 232.0)
const REST_TURN: float = 0.22
## Its strokes are over when the place is this far awake: the colour runs on by itself.
const DRAWN_BY: float = 0.66
## How quickly it goes where it is wanted (a second), writing and flying.
const WRITES: float = 26.0
const FLIES: float = 6.0
## How high it hangs over the gate before it sets down, px, and its scribble within a stroke.
const HANGS: float = 34.0
const SCRIBBLE: Vector2 = Vector2(7.0, 5.0)

var _parts: PartsScript = null
var _strokes: PackedVector2Array = PackedVector2Array()
var _at: Vector2 = REST
var _turn: float = REST_TURN
var _lift: float = 0.0


## It is to draw stretch `place`; `writes`: that place is still asleep.
func lay(parts: PartsScript, place: int, writes: bool) -> void:
	_parts = parts
	_strokes = PartsScript.strokes_of(place) if writes else PackedVector2Array()


## The place it draws is `awake` (0 to 1).
func show_at(time: float, awake: float, delta: float) -> void:
	var to: Vector2 = REST
	var turn: float = REST_TURN + 0.012 * sin(time * 1.3)
	var lift: float = 0.0
	var speed: float = FLIES
	if not _strokes.is_empty() and awake <= 0.0:
		to = _strokes[0]
		lift = HANGS + 4.0 * sin(time * 2.6)
		turn = 0.10 * sin(time * 1.9)
	elif not _strokes.is_empty() and awake < DRAWN_BY:
		to = _stroke_at(awake / DRAWN_BY) + Vector2(sin(time * 31.0), sin(time * 43.0)) * SCRIBBLE
		lift = 0.0
		speed = WRITES
		turn = clampf((to.x - _at.x) * 0.006, -0.35, 0.35)
	elif _at.distance_to(REST) > 30.0:
		lift = HANGS
	_at = _at.lerp(to, 1.0 - exp(-speed * delta))
	_turn = lerp_angle(_turn, turn, 1.0 - exp(-10.0 * delta))
	_lift = lerpf(_lift, lift, 1.0 - exp(-(WRITES if speed == WRITES else FLIES) * delta))
	queue_redraw()


## A smooth line through the strokes' ends, `share` of the way along it.
func _stroke_at(share: float) -> Vector2:
	var legs: int = _strokes.size() - 1
	var along: float = clampf(share, 0.0, 1.0) * float(legs)
	var leg: int = mini(int(along), legs - 1)
	var before: Vector2 = _strokes[maxi(leg - 1, 0)]
	var after: Vector2 = _strokes[mini(leg + 2, legs)]
	return _strokes[leg].cubic_interpolate(_strokes[leg + 1], before, after, along - float(leg))


func _draw() -> void:
	# The candle is far off to its left: the shadow falls to the right, further off the higher it is.
	_parts.draw(self, &"quill_shadow", _at + Vector2(6.0 + _lift * 0.9, 4.0 + _lift * 0.5), _turn + 0.10, Vector2.ONE, Color(1.0, 1.0, 1.0, 0.38))
	_parts.draw(self, &"quill", _at - Vector2(0.0, _lift), _turn)

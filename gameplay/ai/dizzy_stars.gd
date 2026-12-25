class_name DizzyStars
extends Node2D
## Stars that go round the heads of bodies struck in the face, wherever they go, for a while (`over`). Told again of one
## they are over already, they stay longer. Its owner steps it.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The most bodies at once, and the stars over each.
const MOST: int = 4
const STARS: int = 4
## They go round so far over the feet (px), so wide and so deep, so often a second, and come and go so fast (shares a second).
const OVER: float = 40.0
const ROUND: Vector2 = Vector2(15.0, 5.0)
const RATE: float = 1.1
const EASES: float = 5.0
const COLOURS: Array[Color] = [Color(0.95, 0.76, 0.19), Color(1.0, 0.953, 0.651)]

var _bodies: Array[Actor] = []
var _left: PackedFloat32Array = PackedFloat32Array()
var _there: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0


func _init() -> void:
	top_level = true
	z_as_relative = false
	z_index = RoomBase.LIT_Z


func over(body: Actor, seconds: float) -> void:
	var at: int = _bodies.find(body)
	if at >= 0:
		_left[at] = seconds
	elif _bodies.size() < MOST:
		_bodies.append(body)
		_left.append(seconds)
		_there.append(0.0)


func count() -> int:
	return _bodies.size()


## How much of them is seen over `body` (0 to 1).
func shown_over(body: Actor) -> float:
	var at: int = _bodies.find(body)
	return _there[at] if at >= 0 else 0.0


func step(delta: float) -> void:
	if _bodies.is_empty():
		return
	_time += delta
	for n in range(_bodies.size() - 1, -1, -1):
		_left[n] -= delta
		_there[n] = move_toward(_there[n], 1.0 if _left[n] > 0.0 else 0.0, EASES * delta)
		if not is_instance_valid(_bodies[n]) or (_left[n] <= 0.0 and _there[n] <= 0.0):
			_bodies.remove_at(n)
			_left.remove_at(n)
			_there.remove_at(n)
	queue_redraw()


func _draw() -> void:
	for n in _bodies.size():
		if not is_instance_valid(_bodies[n]):
			continue
		var middle: Vector2 = BodyView.drawn_of(_bodies[n]) - Vector2(0.0, OVER)
		for k in STARS:
			var turn: float = TAU * (_time * RATE + float(k) / STARS)
			var size: float = roundf(lerpf(2.0, 3.5, 0.5 + 0.5 * sin(turn)) * _there[n] * 2.0) * 0.5
			var at: Vector2 = ((middle + Vector2(cos(turn), sin(turn)) * ROUND) * 2.0).round() * 0.5
			var colour := Color(COLOURS[k % 2], _there[n])
			draw_rect(Rect2(at - Vector2(size, 0.5), Vector2(size * 2.0, 1.0)), colour)
			draw_rect(Rect2(at - Vector2(0.5, size), Vector2(1.0, size * 2.0)), colour)
			draw_rect(Rect2(at - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), colour)

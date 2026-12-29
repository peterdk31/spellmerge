class_name ThrownBack
extends Node2D
## The shots a body's front stopped (`FrontGuard`), dead and pale, flung back off it: each hops away from where it was
## stopped in an arc, turning over, and shrinks to nothing, over three short strokes at the spot. So a shot that was
## stopped is told from one that hit at a glance (the owner, 2026-12-29). Put under an actor with a front, it sees by
## its view row when one is stopped (`BodyView.guard_stops`).
##
## Drawn only: a dead shot touches nothing. One canvas item, drawn anew only while one flies; nothing is allocated.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## At most so many at once (the oldest goes for a new one), and seconds between two at least: a held beam throws a few.
const MOST: int = 8
const EVERY: float = 0.07
## Seconds one flies, how fast it goes (px a second), how high it hops (px) and how far off straight back (radians).
const FLIES: float = 0.62
const FAST: float = 150.0
const HOPS: float = 34.0
const ASIDE: float = 0.55
## Its size (px), and the share of its flight after which it shrinks.
const SIZE: float = 4.5
const SHRINKS: float = 0.3
## The strokes at the spot: seconds, and how far they reach (px).
const STROKES: float = 0.13
const REACHES: float = 17.0

@export var body: Color = Color(0.80, 0.80, 0.85)
@export var light: Color = Color(1.0, 0.99, 0.95)
@export var rim: Color = Color(0.122, 0.086, 0.122)

var _actor: Actor = null
var _seen: int = 0
var _rests: float = 0.0
var _next: int = 0
var _live: int = 0
var _ages: PackedFloat32Array = PackedFloat32Array()
var _from: PackedVector2Array = PackedVector2Array()
var _way: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	_actor = get_parent() as Actor
	top_level = true
	_ages.resize(MOST)
	_ages.fill(FLIES)
	_from.resize(MOST)
	_way.resize(MOST)
	if _actor != null:
		_seen = _actor.seen.guard_stops()


func _process(delta: float) -> void:
	if _actor == null:
		return
	_rests -= delta
	var stops: int = _actor.seen.guard_stops()
	if stops != _seen and _rests <= 0.0:
		_throw(_actor.seen.guard_stop_at(), stops)
	_seen = stops
	if _live == 0:
		return
	_live = 0
	for at in MOST:
		if _ages[at] < FLIES:
			_ages[at] += delta
			_live += 1
	queue_redraw()


func _throw(from: Vector2, number: int) -> void:
	_rests = EVERY
	var back: Vector2 = from - (BodyView.drawn_of(_actor) + _actor.body_offset)
	# Each a little to another side, by its number.
	_way[_next] = back.normalized().rotated(ASIDE * sin(number * 2.4))
	_from[_next] = from
	_ages[_next] = 0.0
	_next = (_next + 1) % MOST
	_live += 1


func _draw() -> void:
	for at in MOST:
		if _ages[at] >= FLIES:
			continue
		if _ages[at] < STROKES:
			_draw_strokes(_from[at], _way[at], _ages[at] / STROKES)
		_draw_dead(at)


func _draw_dead(at: int) -> void:
	var age: float = _ages[at]
	var share: float = age / FLIES
	var big: float = SIZE * (1.0 - smoothstep(SHRINKS, 1.0, share))
	var here: Vector2 = place(at, age)
	# Where it just was, fainter the longer ago.
	for back in range(3, 0, -1):
		var was: float = age - 0.03 * back
		if was > 0.0:
			draw_circle(place(at, was), big * (1.0 - 0.22 * back), Color(light, 0.42 - 0.1 * back))
	draw_circle(here, big + 1.0, rim)
	draw_circle(here, big, body)
	draw_circle(here + Vector2.from_angle(age * 16.0) * big * 0.35, big * 0.5, light)


func _draw_strokes(spot: Vector2, way: Vector2, share: float) -> void:
	var far: float = REACHES * (1.0 - (1.0 - share) * (1.0 - share))
	for side in range(-1, 2):
		var out: Vector2 = way.rotated(0.85 * side)
		var from: Vector2 = spot + out * lerpf(4.0, far, share)
		var to: Vector2 = spot + out * maxf(far, 5.0)
		draw_line(from, to, rim, 3.0)
		draw_line(from, to, light, 1.5)


## Where dead shot `at` is `age` seconds after it was stopped.
func place(at: int, age: float) -> Vector2:
	var share: float = age / FLIES
	return _from[at] + _way[at] * FAST * age * (1.0 - 0.35 * share) + Vector2(0.0, -4.0 * HOPS * share * (1.0 - share))


## How many fly now, for tests.
func flying() -> int:
	return _live

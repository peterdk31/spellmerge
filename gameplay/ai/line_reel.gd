class_name LineReel
extends RefCounted
## The reel of a body that throws a line (`LineLook`): how it turns, and what its line does there. Drawn only.
##
## - It turns as fast as its line runs, rights itself with a swing once that rests, and is wound on in jerks against
##   what will not come.
## - Its line leaves it at its rim and goes to the tip; as it winds in, it sparks there and streaks run round the rim.
## - **Run wild**: it spins free for a moment, line spills out of it, and from then on the loops hang there, late
##   after it, and it never quite rests.
##
## Its place to draw at has the way it faces and its radius in it: (1, 0) is its rim on the side it faces.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## How soon it turns as fast as its line runs (its share a second), and the spring that rights it at rest.
const CATCHES: float = 30.0
const RIGHTS: float = 70.0
const DAMPS: float = 7.0
const LONGEST: float = 1.0 / 28.0
## Run wild: how long it spins (s) and how fast (degrees a second), how far it rocks from then on (degrees).
const WILD_SECONDS: float = 1.0
const WILD: float = -1800.0
const ROCKS: float = 13.0
## The loops that hang out of it: how many, how deep the first is and each next one more, how wide they belly, and how
## long the loose end is (px); how far they are left behind at most (px), and how soon they follow (its share a second).
const LOOPS: int = 3
const LOOP: float = 20.0
const LOOP_MORE: float = 13.0
const LOOP_WIDE: float = 9.0
const END: float = 52.0
const LATE: float = 16.0
const FOLLOWS: float = 7.0
## Where its line leaves it.
const LEAVES: Vector2 = Vector2(0.45, -0.8)
## How far its line to the tip sags at rest, how it trembles as it is loaded, px, and how often a second.
const SAGS: float = 5.0
const SINGS: float = 1.1
const SING_RATE: float = 34.0
const POINTS: int = 13
## Its sparks: how many, how long each lasts (s) and how fast it flies (px a second).
const SPARKS: int = 16
const SPARK_LIFE: float = 0.22
const SPARK_SPEED: float = 90.0

## How far it has turned (degrees, 0 to 360) and how wild it has run (1: its line is out).
var turned: float = 0.0
var wild: float = 0.0
var _speed: float = 0.0
var _winding: float = 0.0
var _clock: float = 0.0
## Where its loops hang from in the world, and how far behind it that is.
var _hung: Vector2 = Vector2.INF
var _late: Vector2 = Vector2.ZERO
var _points: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_points.resize(POINTS)


## At rest at once, as wild as `is_wild` says.
func settle(is_wild: bool) -> void:
	turned = 0.0
	_speed = 0.0
	_winding = 0.0
	wild = 1.0 if is_wild else 0.0
	_hung = Vector2.INF


## Its line runs `turning` degrees a second (0: it rests, but for `strains` degrees it is wound on), winding in as hard as
## `winds_in` (0 to 1); it is `at` in the world.
func step(delta: float, turning: float, strains: float, winds_in: float, runs_wild: bool, at: Vector2) -> void:
	_clock += delta
	_winding = maxf(move_toward(_winding, 0.0, delta * 8.0), winds_in)
	if runs_wild and wild < 1.0:
		wild = minf(wild + delta / WILD_SECONDS, 1.0)
		turning = WILD
	_hung = at if _hung == Vector2.INF else _hung.lerp(at, 1.0 - exp(-FOLLOWS * delta))
	_late = (_hung - at).limit_length(LATE)
	if turning != 0.0:
		_speed = lerpf(_speed, turning, minf(delta * CATCHES, 1.0))
		turned = fposmod(turned + _speed * delta, 360.0)
		return
	var to: float = strains + wild * ROCKS * (sin(_clock * 2.1) + 0.5 * sin(_clock * 5.3))
	var left: float = delta
	while left > 0.0:
		var by: float = minf(left, LONGEST)
		_speed += (wrapf(to - turned, -180.0, 180.0) * RIGHTS - _speed * DAMPS) * by
		turned = fposmod(turned + _speed * by, 360.0)
		left -= by


## How startled its body is by it running wild (0 to 1).
func shock() -> float:
	return sin(wild * PI) if wild < 1.0 else 0.0


## Its line on `on`: what has spilled, and from its rim to the tip at `end`, which bends under `pulled` (below 0: back).
func draw_line(on: CanvasItem, place: Transform2D, end: Vector2, pulled: float, color: Color, shade: Color) -> void:
	if wild > 0.0:
		_draw_spilled(on, place, color, shade)
	var from: Vector2 = place * LEAVES
	var sags: float = SAGS * (1.0 - absf(pulled)) + SINGS * maxf(pulled, 0.0) * sin(_clock * SING_RATE)
	for n in POINTS:
		var along: float = float(n) / (POINTS - 1)
		_points[n] = from.lerp(end, along) + Vector2(0.0, sags * sin(along * PI))
	stroke(on, _points, color, shade, 1.0)


func _draw_spilled(on: CanvasItem, place: Transform2D, color: Color, shade: Color) -> void:
	var out: float = smoothstep(0.0, 1.0, wild)
	var side: float = signf(place.x.x)
	for loop in LOOPS:
		var from: Vector2 = place * Vector2(-0.5 + 0.1 * loop, 0.7)
		var to: Vector2 = place * Vector2(0.6 - 0.22 * loop, 0.7)
		var deep: float = (LOOP + LOOP_MORE * loop) * out
		var sways: float = 2.5 * sin(_clock * (1.7 + 0.4 * loop) + loop * 2.0)
		for n in POINTS:
			var along: float = float(n) / (POINTS - 1)
			var belly: float = sin(along * PI)
			var wide: float = (sways - cos(along * PI) * LOOP_WIDE * side) * belly
			_points[n] = from.lerp(to, along) + Vector2(wide, deep * pow(maxf(belly, 0.0), 0.7)) + _late * belly
		stroke(on, _points, color, shade, out)
	var hung: Vector2 = place * Vector2(0.3, 0.9)
	for n in POINTS:
		var along: float = float(n) / (POINTS - 1)
		_points[n] = hung + Vector2(sin(along * 9.0 + _clock * 1.3) * 5.0 * along * side, END * along * out) + _late * along * 1.4
	stroke(on, _points, color, shade, out)


## A thin line, edged so that it shows on any ground.
static func stroke(on: CanvasItem, points: PackedVector2Array, color: Color, shade: Color, alpha: float) -> void:
	on.draw_polyline(points, Color(shade, alpha * 0.8), 3.0)
	on.draw_polyline(points, Color(color, alpha), 1.0)


## What flies from it as it winds in, on `on`.
func draw_sparks(on: CanvasItem, place: Transform2D, spark: Color) -> void:
	if _winding <= 0.0:
		return
	# (The streaks of a spinning reel, round its rim.)
	for n in 3:
		var turn: float = _clock * 25.0 + n * TAU / 3.0
		on.draw_arc(place.origin, place.y.y, turn, turn + 0.9, 10, Color(spark, 0.8 * _winding), 1.5)
	var at: Vector2 = place * LEAVES
	on.draw_circle(at, 7.0 + 2.0 * sin(_clock * 40.0), Color(spark, 0.18 * _winding))
	for n in SPARKS:
		var clock: float = _clock + n * SPARK_LIFE / SPARKS
		var age: float = fmod(clock, SPARK_LIFE)
		var way: Vector2 = Vector2.from_angle(fmod((floorf(clock / SPARK_LIFE) * 7.0 + n) * 2.399, TAU))
		var flown: Vector2 = at + way * (3.0 + SPARK_SPEED * age) + Vector2(0.0, 160.0 * age * age)
		var side: float = lerpf(2.0, 0.5, age / SPARK_LIFE)
		on.draw_rect(Rect2((flown - Vector2(side, side) * 0.5).snappedf(0.5), Vector2(side, side)), Color(spark, _winding * (1.0 - age / SPARK_LIFE)))

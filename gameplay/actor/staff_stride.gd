class_name StaffStride
extends RefCounted
## How a big staff walks (`StaffManner.stride`): it sets its foot down and leaves it there while its body goes on over
## it, then swings the foot forward past itself for the next step. A foot on the floor never slides, whatever its body
## does (it turns, stops, is shoved), and its steps are as many as its way is long. A `CreatureLook` keeps one in place of
## the hop every other staff walks by (`StaffSprings`, a hop so often a second, its foot gliding along meanwhile).
##
## Everything is worked out from where the foot stands from its body, which only ever moves on from where it was, so
## nothing jumps. Drawn only.

## Slower than this (px a second) its body stands.
const WALKS: float = 5.0
## How long the foot is in the air for one step (s).
const SWINGS: float = 0.3
## Farther off than this many of its half strides, whichever way, it is let go of the floor at once (a dash, a shove).
const MOST: float = 1.4
## Moved farther than this in one step (px) its body was set down elsewhere.
const ELSEWHERE: float = 48.0
## Standing, its foot is brought back under it from farther than this (px), in a step so high (a share of the whole).
const UNDER: float = 1.0
const LAST_STEP: float = 0.5
## How fast its foot turns to somewhere else in the air, its body stopped or turned (px a second).
const TURNS: float = 90.0
## The least height it is taken to have (px).
const LOW: float = 24.0
## How fast it gives as its foot comes down, and stands up again (the pull and the damping of a spring).
const GIVES: Vector2 = Vector2(260.0, 20.0)
## How hard it comes down (its height's share a second, for each share `StaffManner.hop_squash` says).
const COMES_DOWN: float = 26.0

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## Where its foot is drawn from its body's feet (px), how high it is lifted (px), and how much shorter its body is as it
## gives (a share).
var foot: Vector2 = Vector2.ZERO
var lifted: float = 0.0
var gives: float = 0.0

var _manner: StaffManner = null
## Seconds left of its foot's step (0: it is on the floor), and how high this one goes (px).
var _left: float = 0.0
var _high: float = 0.0
## Where this step sets it down, from its body.
var _to: Vector2 = Vector2.ZERO
var _gives_speed: float = 0.0
## Where its body was drawn at the last step (INF: not yet).
var _at: Vector2 = Vector2.INF


func _init(its_manner: StaffManner) -> void:
	_manner = its_manner


## `at`: where its body is drawn now (the world), going `velocity`. One set down elsewhere takes its foot along.
func step(delta: float, at: Vector2, velocity: Vector2) -> void:
	var moved: Vector2 = at - _at if _at != Vector2.INF else Vector2.ZERO
	_at = at
	if moved.length_squared() > ELSEWHERE * ELSEWHERE:
		moved = Vector2.ZERO
	var walks: bool = velocity.length_squared() > WALKS * WALKS
	var ahead: Vector2 = velocity.normalized() * _manner.stride * 0.5 if walks else Vector2.ZERO
	if _left <= 0.0:
		foot -= moved
		if _is_behind(walks, ahead):
			_left = SWINGS
			_to = ahead
			_high = _manner.hop if walks else _manner.hop * LAST_STEP
	if _left > 0.0:
		# The rest of its way in the rest of its time, slow at both ends. (Told late to go elsewhere it is only on its way there
		# as it comes down, and its next step takes it on.)
		_to = _to.move_toward(ahead, TURNS * delta)
		var through: float = 1.0 - _left / SWINGS
		_left = maxf(_left - delta, 0.0)
		var on: float = 1.0 - _left / SWINGS
		var still: float = 1.0 - smoothstep(0.0, 1.0, through)
		foot = _to + (foot - _to) * ((1.0 - smoothstep(0.0, 1.0, on)) / still if still > 0.001 else 0.0)
		lifted = _high * sin(on * PI)
		if _left <= 0.0:
			lifted = 0.0
			_gives_speed += _manner.hop_squash * COMES_DOWN * _high / maxf(_manner.hop, 0.01)
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 120.0)
		_gives_speed += (-gives * GIVES.x - _gives_speed * GIVES.y) * dt
		gives += _gives_speed * dt
		left -= dt


## It stands with its foot under it, wherever it is by now (a snapshot restored).
func forget() -> void:
	foot = Vector2.ZERO
	lifted = 0.0
	gives = 0.0
	_left = 0.0
	_gives_speed = 0.0
	_at = Vector2.INF


## Whether its foot is in the air.
func is_stepping() -> bool:
	return _left > 0.0


## How far its body leans over its foot (radians), its head, `tall` px over its feet, staying over the body.
func leans(tall: float) -> float:
	return atan2(-foot.x, maxf(tall, LOW))


## Its body's height, a share: its head stays where it is while the foot is up or down the picture from there.
func stretch(tall: float) -> Vector2:
	var high: float = (1.0 + foot.y / maxf(tall, LOW)) * (1.0 - gives)
	return Vector2(1.0 + gives * 0.5, high)


func _is_behind(walks: bool, ahead: Vector2) -> bool:
	if not walks:
		return foot.length_squared() > UNDER * UNDER
	return foot.dot(ahead) < -ahead.length_squared() or foot.length_squared() > ahead.length_squared() * MOST * MOST

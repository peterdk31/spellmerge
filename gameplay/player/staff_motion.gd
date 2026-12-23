class_name StaffMotion
extends RefCounted
## How a player's staff moves about the place it stands at (docs/milestones/player-looks.md): springs
## that make a rigid staff lean into its walk, lag as it turns, kick as it casts, reel from a blow and
## fall over when it is downed. `StaffLook` tells it what happened (`turned`, `kicked`, `struck`,
## `bumped`, `lie`), steps it once a frame and draws the sprite by what it says (`place`, `tilt`,
## `stretch`, `fallen`, `roll`).
##
## **Control stays honest:** a standing staff is never drawn more than PLACE_MOST pixels from its hand
## (half its hurt circle) nor tilted more than TILT_MOST from the way it points, whatever happens at
## once (`tests/gameplay/player/test_staff_motion.gd`). `easy` (0 to 1) takes all of it away while an
## animation must be true to the point: a landing, a weapon's swing.
##
## Drawn only: nothing in the game reads it. Nothing here allocates.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The most a standing staff is drawn from its hand (px), and turned from the way it points (radians).
const PLACE_MOST: float = 4.0
const TILT_MOST: float = 0.3
## The most it is stretched or squashed by its motion (a share of its size).
const TALL_MOST: float = 0.16
## The walk (px/s) at which it leans fully.
const FULL_WALK: float = 90.0
## The springs, x how hard each pulls and y how much it is damped (a little under critical, so each
## swings once past its rest and settles): the tilt, the shift, the stretch.
const TILT_SPRING: Vector2 = Vector2(190.0, 14.0)
const SHIFT_SPRING: Vector2 = Vector2(320.0, 21.0)
const TALL_SPRING: Vector2 = Vector2(340.0, 17.0)
## Walking: how far the head leans across the way it points and into the way it goes (radians), and
## how hard it is left behind as the walk changes (radians/s, and stretch/s, for a whole walk).
const LEAN: float = 0.17
const PITCH: float = 0.13
const LEFT_BEHIND: float = 2.6
const PRESSED: float = 1.5
## Turning: the most the head is behind the way it now points (radians).
const TURN_MOST: float = 0.24
## A cast of full weight: how fast it throws the staff back (px/s) and its head up (radians/s).
const KICK: float = 95.0
const KICK_UP: float = 2.6
## A blow of full weight: how fast it throws the staff (px/s) and whips the head (radians/s).
const BLOW: float = 110.0
const WHIP: float = 5.0
## Its hover: how far it bobs walking and standing (px) and how far it sways standing (radians).
const BOB: float = 1.2
const BOB_IDLE: float = 1.8
const BOB_RATE: float = 2.5
const SWAY: float = 0.035
const SWAY_RATE: float = 1.3
## Weak (low on health) and empty (its player is in another body): how far it sags (px) and its head
## droops (radians), and how it wavers while weak.
const WEAK: Vector2 = Vector2(1.2, 0.09)
const EMPTY: Vector2 = Vector2(2.0, 0.24)
const WAVER: float = 0.05
const WAVER_RATE: float = 2.3
## How fast those come and go (shares a second).
const MOOD_RATE: float = 3.0
## No cast left it can pay: it coughs this long (s), its head shaking so far (radians) and so often.
const COUGH_TIME: float = 0.4
const COUGH: float = 0.13
const COUGH_RATE: float = 34.0
## Being downed and getting up again: the seconds of each. It falls faster and faster, meets the floor
## at FLOOR_AT of its fall and bounces BOUNCE of the way back up; it gets up a little past its height.
const FALL_TIME: float = 0.36
const RISE_TIME: float = 0.32
const FLOOR_AT: float = 0.6
const BOUNCE: float = 0.2
const PAST: float = 1.3
## The hop of a won fight: how high (px, over PLACE_MOST only once the fight is over), how often a
## second and for how long.
const CHEER_HOP: float = 7.0
const CHEER_RATE: float = 2.6
const CHEER_TIME: float = 2.3
## Slower and nearer than this a spring is at rest.
const REST: float = 0.0005

## Where the staff's grip is drawn from its hand (px), its tilt (radians) and how much taller (below
## 0: wider) it is, as last stepped.
var place: Vector2 = Vector2.ZERO
var tilt: float = 0.0
var tall: float = 0.0
## How far it has fallen (0 on its hand, 1 on the floor; a little below 0 as it gets up) and the turn
## left from the way it pointed to the way it lies, or back (radians).
var fallen: float = 0.0
var roll: float = 0.0
## How far it is down for what fades with it (its dimming, the revive ring): as `fallen`, but it
## never comes back in the bounce nor passes 0 or 1.
var down_share: float = 0.0
## How weak and how empty it looks now (0 to 1).
var weak: float = 0.0
var empty: float = 0.0
## Seconds left of a cough and of a cheer.
var cough_left: float = 0.0
var cheer_left: float = 0.0
## Seconds since it was made.
var time: float = 0.0

var _tilt: float = 0.0
var _tilt_speed: float = 0.0
var _shift: Vector2 = Vector2.ZERO
var _shift_speed: Vector2 = Vector2.ZERO
var _tall: float = 0.0
var _tall_speed: float = 0.0
var _walk: Vector2 = Vector2.ZERO
var _bob: float = BOB
## The fall or the rise under way: whether it lies (or will), its seconds, where it began and its turn.
var _lies: bool = false
var _lie_age: float = FALL_TIME
var _lie_from: float = 0.0
var _share_from: float = 0.0
var _lie_roll: float = 0.0


## `delta` seconds on. The staff points along `way` (its column's), its body goes at `velocity`, its
## moves are free to show by `easy` (0 to 1), it is in a dash or another move (`carried`: it has a look
## of its own), is low on health (`is_weak`) or has nobody in it (`is_empty`); `phase` sets its hover apart from
## the other players'.
func step(delta: float, way: Vector2, velocity: Vector2, easy: float, carried: bool, is_weak: bool, is_empty: bool, phase: float) -> void:
	time += delta
	weak = move_toward(weak, 1.0 if is_weak else 0.0, MOOD_RATE * delta)
	empty = move_toward(empty, 1.0 if is_empty else 0.0, MOOD_RATE * delta)
	cough_left = maxf(cough_left - delta, 0.0)
	cheer_left = maxf(cheer_left - delta, 0.0)
	_step_lie(delta)
	var walk: Vector2 = Vector2.ZERO if carried or _lies else (velocity / FULL_WALK).limit_length(1.0)
	if delta > 0.0:
		_change_walk(walk, way)
	var target: float = _lean(way, walk)
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 60.0)
		left -= dt
		_tilt_speed += ((target - _tilt) * TILT_SPRING.x - _tilt_speed * TILT_SPRING.y) * dt
		_tilt += _tilt_speed * dt
		_shift_speed += (-_shift * SHIFT_SPRING.x - _shift_speed * SHIFT_SPRING.y) * dt
		_shift += _shift_speed * dt
		_tall_speed += (-_tall * TALL_SPRING.x - _tall_speed * TALL_SPRING.y) * dt
		_tall += _tall_speed * dt
	if target == 0.0 and absf(_tilt) < REST and absf(_tilt_speed) < REST:
		_tilt = 0.0
		_tilt_speed = 0.0
	if _tall != 0.0 and absf(_tall) < REST and absf(_tall_speed) < REST * 10.0:
		_tall = 0.0
		_tall_speed = 0.0
	_bob = move_toward(_bob, BOB_IDLE if walk.is_zero_approx() else BOB, 2.0 * delta)
	_compose(way, easy, phase)


## The way it points went round by `angle` radians: the head swings after it.
func turned(angle: float) -> void:
	_tilt = clampf(_tilt - clampf(angle, -TURN_MOST, TURN_MOST), -TILT_MOST, TILT_MOST)


## A cast left along `way`, as heavy as `weight` (0 to 1).
func kicked(way: Vector2, weight: float) -> void:
	_shift_speed -= way * KICK * weight
	# Its head is thrown up, whichever side it points to.
	_tilt_speed -= signf(way.x) * KICK_UP * weight


## A blow that pushes it along `push` (a unit vector; zero for one from nowhere), as hard as `weight`
## (0 to 1), pointing along `way`: the grip goes with the blow and the head whips after it.
func struck(push: Vector2, weight: float, way: Vector2) -> void:
	_shift_speed += push * BLOW * weight
	_tilt_speed -= way.cross(push) * WHIP * weight
	if push.is_zero_approx():
		_tall_speed -= PRESSED * 2.0 * weight


## A landing, an arrival, a thing taken: squashed by `amount` (below 0: stretched), it springs back.
func bumped(amount: float) -> void:
	_tall_speed -= amount * TALL_SPRING.y


## What an animation broken off had it moved by (px): it goes back from there, never at once.
func let_go(offset: Vector2) -> void:
	_shift += offset.limit_length(PLACE_MOST)


func cough() -> void:
	cough_left = COUGH_TIME


func cheer() -> void:
	cheer_left = CHEER_TIME


## Falls over (`down`) or gets up, turning by `turn` radians on the way (from the way it was drawn
## to the way it is drawn now).
func lie(down: bool, turn: float) -> void:
	_lies = down
	_lie_age = 0.0
	_lie_from = fallen
	_share_from = down_share
	# What was left of the last one's turn goes on in this one.
	_lie_roll = wrapf(roll - turn, -PI, PI)
	roll = _lie_roll
	if down:
		cheer_left = 0.0
		cough_left = 0.0


## Lies (`down`) or stands at once: a body first seen, or one a snapshot put there.
func settle(down: bool) -> void:
	_lies = down
	_lie_age = FALL_TIME
	_lie_from = 1.0 if down else 0.0
	_lie_roll = 0.0
	fallen = _lie_from
	down_share = _lie_from
	roll = 0.0


## True while it lies or is on its way down.
func lies() -> bool:
	return _lies


## How far a fall has got at `share` (0 to 1) of its time: down, a bounce, still.
static func fall_at(share: float) -> float:
	if share < FLOOR_AT:
		return share * share / (FLOOR_AT * FLOOR_AT)
	var after: float = (share - FLOOR_AT) / (1.0 - FLOOR_AT)
	return 1.0 - BOUNCE * 4.0 * after * (1.0 - after)


## How far it has got up at `share` (0 to 1) of its time: a little past its height, then on it.
static func rise_at(share: float) -> float:
	var back: float = share - 1.0
	return 1.0 + (PAST + 1.0) * back * back * back + PAST * back * back


func _step_lie(delta: float) -> void:
	var length: float = FALL_TIME if _lies else RISE_TIME
	if _lie_age >= length:
		fallen = 1.0 if _lies else 0.0
		down_share = fallen
		roll = 0.0
		return
	_lie_age = minf(_lie_age + delta, length)
	var share: float = _lie_age / length
	fallen = lerpf(_lie_from, 1.0, fall_at(share)) if _lies else _lie_from * (1.0 - rise_at(share))
	down_share = lerpf(_share_from, 1.0 if _lies else 0.0, smoothstep(0.0, FLOOR_AT, share))
	roll = _lie_roll * (1.0 - smoothstep(0.0, FLOOR_AT, share))


## The walk went from what it was to `walk`: the head is left behind and the shaft gives.
func _change_walk(walk: Vector2, way: Vector2) -> void:
	var change: Vector2 = walk - _walk
	if change.is_zero_approx():
		_walk = walk
		return
	_tilt_speed -= _across(way, change) * LEFT_BEHIND
	_tall_speed += ((absf(walk.x) - absf(_walk.x)) - (absf(walk.y) - absf(_walk.y))) * PRESSED
	_walk = walk


## How far across the way it points `go` takes its head: into it, and nose first when it points along it.
static func _across(way: Vector2, go: Vector2) -> float:
	return way.cross(go) + go.x * absf(way.x) * PITCH / LEAN


func _lean(way: Vector2, walk: Vector2) -> float:
	return _across(way, walk) * LEAN


## What is drawn, of the springs, the hover and its mood, within its limits.
func _compose(way: Vector2, easy: float, phase: float) -> void:
	# On the floor none of it shows.
	var up: float = clampf(1.0 - fallen, 0.0, 1.0)
	var side: float = 1.0 if way.x >= 0.0 else -1.0
	var bob: float = sin(time * BOB_RATE + phase) * _bob
	var sag: float = maxf(WEAK.x * weak, EMPTY.x * empty)
	place = ((_shift * easy + Vector2(0.0, bob + sag * easy)).limit_length(PLACE_MOST)) * up
	if cheer_left > 0.0:
		var gone: float = CHEER_TIME - cheer_left
		place.y -= absf(sin(gone * CHEER_RATE * PI)) * CHEER_HOP * minf(cheer_left, 1.0) * up
	var still: float = clampf((_bob - BOB) / (BOB_IDLE - BOB), 0.0, 1.0)
	var turn: float = _tilt + sin(time * SWAY_RATE + phase) * SWAY * still
	turn += side * maxf(WEAK.y * weak, EMPTY.y * empty)
	turn += sin(time * WAVER_RATE + phase) * WAVER * weak * (1.0 - empty)
	turn += sin((COUGH_TIME - cough_left) * COUGH_RATE) * COUGH * cough_left / COUGH_TIME
	tilt = clampf(turn, -TILT_MOST, TILT_MOST) * easy * up
	tall = clampf(_tall, -TALL_MOST, TALL_MOST) * easy * up


## The sprite's stretch: taller and thinner, or wider and lower, its area kept.
func stretch() -> Vector2:
	return Vector2(1.0 / (1.0 + tall), 1.0 + tall)

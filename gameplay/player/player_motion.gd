class_name PlayerMotion
extends RefCounted
## How a player's staff moves about the place it stands at (docs/milestones/player-looks.md): springs
## that make a rigid staff lean into its walk, swing after a turn, stretch along its shaft, kick as it
## casts, reel from a blow and fall over when it is downed. `StaffLook` tells it what happened
## (`turned`, `kicked`, `struck`, `bumped`, `lie`, ...), steps it once a frame and draws the sprite by
## what it says (`place`, `tilt`, `long`, `fallen`, `roll`).
##
## **Control stays honest:** a standing staff's grip, its middle, is never drawn more than PLACE_MOST
## pixels from its hand (half its hurt circle). Its shape is free to do more about it: it swings up to
## TILT_MOST from the way it points and stretches up to LONG_MOST along its shaft, both springing back
## in a moment (`tests/gameplay/player/test_player_motion.gd`). `easy` (0 to 1) takes all of it away while
## an animation must be true to the point: a landing, a weapon's swing.
##
## Drawn only: nothing in the game reads it. Nothing here allocates; at rest its springs sleep.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The most a standing staff's grip is drawn from its hand (px), and it is turned from the way it points
## (radians) and stretched along its shaft (a share of its length; below 0: squashed).
const PLACE_MOST: float = 4.0
const TILT_MOST: float = 0.6
const LONG_MOST: float = 0.25
## The walk (px/s) at which it leans fully.
const FULL_WALK: float = 90.0
## The springs, x how hard each pulls and y how much it is damped (well under critical, so each swings
## past its rest and back before it settles): the tilt, the shift, the stretch.
const TILT_SPRING: Vector2 = Vector2(210.0, 11.0)
const SHIFT_SPRING: Vector2 = Vector2(320.0, 21.0)
const LONG_SPRING: Vector2 = Vector2(380.0, 14.0)
## The longest step the springs take at once (s).
const LONGEST: float = 1.0 / 50.0
## Walking: how far the head leans across the way it points and into the way it goes (radians), and nose
## down along it; how hard it is left behind as the walk changes (radians/s) and how hard the shaft gives
## (its length a second), for a whole walk.
const LEAN: float = 0.24
const PITCH: float = 0.2
const LEFT_BEHIND: float = 6.0
const PRESSED: float = 3.4
## Turning: the most the head is behind the way it now points (radians).
const TURN_MOST: float = 0.5
## A cast of full weight: how fast it throws the staff back (px/s), its head up (radians/s) and its shaft
## together (its length a second).
const KICK: float = 110.0
const KICK_UP: float = 6.0
const KICK_SHORT: float = 5.0
## A blow of full weight: how fast it throws the staff (px/s) and whips the head (radians/s).
const BLOW: float = 120.0
const WHIP: float = 9.0
## Its hover: how far it bobs walking and standing (px).
const BOB: float = 1.2
const BOB_IDLE: float = 1.8
const BOB_RATE: float = 2.5
## Weak (low on health) and empty (its player is in another body): how far it sags (px) and its head
## droops (radians), and how it wavers while weak.
const WEAK: Vector2 = Vector2(1.2, 0.12)
const EMPTY: Vector2 = Vector2(2.0, 0.26)
const WAVER: float = 0.07
const WAVER_RATE: float = 2.3
## How fast those come and go (shares a second).
const MOOD_RATE: float = 3.0
## No cast left it can pay: it coughs this long (s), its head shaking so far (radians) and so often.
const COUGH_TIME: float = 0.4
const COUGH: float = 0.16
const COUGH_RATE: float = 34.0
## Being downed and getting up again: the seconds of each. It falls faster and faster, meets the floor
## at FLOOR_AT of its fall and bounces BOUNCE of the way back up; it gets up a little past its height.
const FALL_TIME: float = 0.36
const RISE_TIME: float = 0.32
const FLOOR_AT: float = 0.6
const BOUNCE: float = 0.2
const PAST: float = 1.3
## A change of its walk this big (shares of a whole one) against where it was going a moment ago
## (CARRY_RATE a second) skids: a hard stop, a turn on the spot. At most once in SKID_EVERY seconds.
const SKID: float = 0.85
const CARRY_RATE: float = 9.0
const SKID_EVERY: float = 0.3
## The joy of a won run, by its face's style (`Face.Style`): how many hops, how high (px), how long each
## (s), and how many times it spins through them (below 0: the other way about).
const CHEERS: Array[Vector4] = [
	Vector4(3.0, 13.0, 0.42, 1.0),
	Vector4(2.0, 18.0, 0.6, 3.0),
	Vector4(2.0, 7.0, 0.8, -1.0),
	Vector4(4.0, 9.0, 0.3, 2.0),
]
## Slower and nearer than this a spring is at rest.
const REST: float = 0.002
## The steps its tilt (radians) and its stretch are drawn in: a tenth of an art pixel at its tip.
const TILT_STEP: float = 0.002
const LONG_STEP: float = 0.005

## Where the staff's grip is drawn from its hand (px), its tilt (radians) and how much longer along its
## shaft (below 0: shorter) it is, as last stepped.
var place: Vector2 = Vector2.ZERO
var tilt: float = 0.0
var long: float = 0.0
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
## Seconds left of a cough and of a cheer, and how far a cheer has spun it (radians).
var cough_left: float = 0.0
var cheer_left: float = 0.0
var spin: float = 0.0
## This step it skidded, going this way (zero: it did not); it touched the floor again in a cheer.
var skidded: Vector2 = Vector2.ZERO
var hopped: bool = false
## Seconds since it was made.
var time: float = 0.0

var _tilt: float = 0.0
var _tilt_speed: float = 0.0
var _shift: Vector2 = Vector2.ZERO
var _shift_speed: Vector2 = Vector2.ZERO
var _long: float = 0.0
var _long_speed: float = 0.0
## The springs are at rest: only what tells it something wakes them.
var _asleep: bool = false
## Whether a cast or a blow threw its grip and it is not back yet.
var _thrown: bool = false
var _walk: Vector2 = Vector2.ZERO
var _carry: Vector2 = Vector2.ZERO
var _skid_left: float = 0.0
var _bob: float = BOB
var _cheer: Vector4 = Vector4.ZERO
var _hop: int = 0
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
	skidded = Vector2.ZERO
	if is_weak or is_empty or weak > 0.0 or empty > 0.0:
		weak = move_toward(weak, 1.0 if is_weak else 0.0, MOOD_RATE * delta)
		empty = move_toward(empty, 1.0 if is_empty else 0.0, MOOD_RATE * delta)
	if cough_left > 0.0:
		cough_left = maxf(cough_left - delta, 0.0)
	if _lie_age < FALL_TIME or fallen != 0.0:
		_step_lie(delta)
	var walk: Vector2 = Vector2.ZERO
	if not carried and not _lies and velocity != Vector2.ZERO:
		walk = (velocity / FULL_WALK).limit_length(1.0)
	if delta > 0.0 and (walk != _walk or _carry != walk):
		_change_walk(delta, walk, way, carried)
	var target: float = 0.0
	if walk != Vector2.ZERO:
		target = (way.x * walk.y - way.y * walk.x) * LEAN + walk.x * absf(way.x) * PITCH
	if not _asleep or target != 0.0:
		_asleep = false
		_step_springs(delta, target)
	var bob: float = BOB_IDLE if walk == Vector2.ZERO else BOB
	if _bob != bob:
		_bob = move_toward(_bob, bob, 2.0 * delta)
	_compose(delta, way, easy, phase)


## True while only its hover moves it: nothing told it anything, and all it was told is over.
func is_at_rest() -> bool:
	return _asleep and not _lies and fallen == 0.0 and weak == 0.0 and empty == 0.0 and cough_left <= 0.0 and cheer_left <= 0.0 and _walk == Vector2.ZERO and _carry == Vector2.ZERO


## `delta` seconds on at rest: `step` for a body that stands, less all that is still.
func hover(delta: float, phase: float) -> void:
	time += delta
	_bob = move_toward(_bob, BOB_IDLE, 2.0 * delta)
	place = Vector2(0.0, sin(time * BOB_RATE + phase) * _bob)


func _step_springs(delta: float, target: float) -> void:
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, LONGEST)
		left -= dt
		_tilt_speed += ((target - _tilt) * TILT_SPRING.x - _tilt_speed * TILT_SPRING.y) * dt
		_tilt += _tilt_speed * dt
		if _thrown:
			_shift_speed -= (_shift * SHIFT_SPRING.x + _shift_speed * SHIFT_SPRING.y) * dt
			_shift += _shift_speed * dt
		_long_speed -= (_long * LONG_SPRING.x + _long_speed * LONG_SPRING.y) * dt
		_long += _long_speed * dt
	if _thrown and _shift.length_squared() < 0.001 and _shift_speed.length_squared() < 0.1:
		_thrown = false
		_shift = Vector2.ZERO
		_shift_speed = Vector2.ZERO
	if not _thrown and target == 0.0 and absf(_tilt) < REST and absf(_long) < REST and absf(_tilt_speed) < 0.05 and absf(_long_speed) < 0.05:
		_asleep = true
		_tilt = 0.0
		_tilt_speed = 0.0
		_long = 0.0
		_long_speed = 0.0


## The way it points went round by `angle` radians: the head swings after it.
func turned(angle: float) -> void:
	_asleep = false
	_tilt = clampf(_tilt - clampf(angle, -TURN_MOST, TURN_MOST), -TILT_MOST, TILT_MOST)


## A cast left along `way`, as heavy as `weight` (0 to 1).
func kicked(way: Vector2, weight: float) -> void:
	_asleep = false
	_thrown = true
	_shift_speed -= way * KICK * weight
	# Its head is thrown up, whichever side it points to.
	_tilt_speed -= signf(way.x) * KICK_UP * weight
	_long_speed -= KICK_SHORT * weight


## A blow that pushes it along `push` (a unit vector; zero for one from nowhere), as hard as `weight`
## (0 to 1), pointing along `way`: the grip goes with the blow and the head whips after it.
func struck(push: Vector2, weight: float, way: Vector2) -> void:
	_asleep = false
	_thrown = true
	_shift_speed += push * BLOW * weight
	_tilt_speed -= way.cross(push) * WHIP * weight
	_long_speed += (way.dot(push) if push != Vector2.ZERO else -1.0) * PRESSED * weight


## Pressed along its shaft by `amount` (below 0: drawn out), it springs back: a landing, an arrival, a
## thing taken.
func bumped(amount: float) -> void:
	_asleep = false
	_long = clampf(_long - amount, -LONG_MOST, LONG_MOST)


func cough() -> void:
	cough_left = COUGH_TIME


## The joy of a won run, each `style` of face its own (CHEERS).
func cheer(style: int) -> void:
	_cheer = CHEERS[clampi(style, 0, CHEERS.size() - 1)]
	cheer_left = _cheer.x * _cheer.z
	_hop = 0


## Falls over (`down`) or gets up, turning by `turn` radians on the way (from the way it was drawn
## to the way it is drawn now).
func lie(down: bool, turn: float) -> void:
	_lies = down
	_lie_age = 0.0
	_lie_from = fallen
	_share_from = down_share
	# What was left of the last one's turn (and of a spin) goes on in this one.
	_lie_roll = wrapf(roll + spin - turn, -PI, PI)
	roll = _lie_roll
	spin = 0.0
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
	spin = 0.0
	cheer_left = 0.0
	cough_left = 0.0
	weak = 0.0
	empty = 0.0
	_tilt = 0.0
	_tilt_speed = 0.0
	_shift = Vector2.ZERO
	_shift_speed = Vector2.ZERO
	_long = 0.0
	_long_speed = 0.0
	_thrown = false
	_carry = Vector2.ZERO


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
		_lie_age = FALL_TIME
		fallen = 1.0 if _lies else 0.0
		down_share = fallen
		roll = 0.0
		return
	_lie_age = minf(_lie_age + delta, length)
	var share: float = _lie_age / length
	fallen = lerpf(_lie_from, 1.0, fall_at(share)) if _lies else _lie_from * (1.0 - rise_at(share))
	down_share = lerpf(_share_from, 1.0 if _lies else 0.0, smoothstep(0.0, FLOOR_AT, share))
	roll = _lie_roll * (1.0 - smoothstep(0.0, FLOOR_AT, share))


## The walk went from what it was to `walk`: the head is left behind, the shaft gives, and a hard change
## skids.
func _change_walk(delta: float, walk: Vector2, way: Vector2, carried: bool) -> void:
	if walk != _walk:
		_asleep = false
		var change: Vector2 = walk - _walk
		_tilt_speed -= (way.cross(change) + change.x * absf(way.x)) * LEFT_BEHIND
		_long_speed += (absf(walk.dot(way)) - absf(_walk.dot(way))) * PRESSED
		_walk = walk
	_skid_left = maxf(_skid_left - delta, 0.0)
	if carried:
		_carry = Vector2.ZERO
		return
	if _skid_left <= 0.0 and (_carry - walk).length_squared() > SKID * SKID and _carry.length_squared() > 0.36 and walk.dot(_carry) <= 0.1:
		skidded = _carry
		_skid_left = SKID_EVERY
	_carry += (walk - _carry) * minf(CARRY_RATE * delta, 1.0)
	if (_carry - walk).length_squared() < 0.0004:
		_carry = walk


## What is drawn, of the springs, the hover and its mood, within its limits.
func _compose(delta: float, way: Vector2, easy: float, phase: float) -> void:
	place = Vector2(0.0, sin(time * BOB_RATE + phase) * _bob)
	var turn: float = _tilt
	if weak > 0.0 or empty > 0.0:
		place.y += maxf(WEAK.x * weak, EMPTY.x * empty) * easy
		turn += (1.0 if way.x >= 0.0 else -1.0) * maxf(WEAK.y * weak, EMPTY.y * empty)
		turn += sin(time * WAVER_RATE + phase) * WAVER * weak * (1.0 - empty)
	if cough_left > 0.0:
		turn += sin((COUGH_TIME - cough_left) * COUGH_RATE) * COUGH * cough_left / COUGH_TIME
	if _thrown or weak > 0.0 or empty > 0.0:
		place = (place + _shift * easy).limit_length(PLACE_MOST)
	var free: float = easy
	if fallen != 0.0:
		# On the floor none of it shows.
		var up: float = clampf(1.0 - fallen, 0.0, 1.0)
		place *= up
		free *= up
	# In steps too small to see, so that a body that all but holds its shape is not set anew.
	tilt = snappedf(clampf(turn, -TILT_MOST, TILT_MOST) * free, TILT_STEP)
	long = snappedf(clampf(_long, -LONG_MOST, LONG_MOST) * free, LONG_STEP)
	hopped = false
	if cheer_left > 0.0:
		_step_cheer(delta)


## The hops of a won run: up, round and down again, pressed on each landing.
func _step_cheer(delta: float) -> void:
	cheer_left = maxf(cheer_left - delta, 0.0)
	var whole: float = _cheer.x * _cheer.z
	var gone: float = whole - cheer_left
	var hop: int = int(gone / _cheer.z)
	if hop != _hop:
		_hop = hop
		hopped = true
		bumped(0.2)
	var share: float = fmod(gone, _cheer.z) / _cheer.z if cheer_left > 0.0 else 0.0
	place.y -= 4.0 * share * (1.0 - share) * _cheer.y
	spin = TAU * _cheer.w * smoothstep(0.0, 1.0, gone / whole) if cheer_left > 0.0 else 0.0


## The sprite's scale: longer and thinner, or shorter and thicker, along the way it points.
func stretch(way: Vector2) -> Vector2:
	if long == 0.0:
		return Vector2.ONE
	return Vector2(1.0 + long * (1.5 * way.x * way.x - 0.5), 1.0 + long * (1.5 * way.y * way.y - 0.5))

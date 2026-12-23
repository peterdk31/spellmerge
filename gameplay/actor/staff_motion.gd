class_name StaffMotion
extends RefCounted
## A living staff's whole body in motion (docs/milestones/enemy-looks.md, "The language"): it stands on
## its tip and leans, bends, squashes and slides about it, on springs, by its `StaffManner`'s numbers.
## Its look (`CreatureLook`) steps one with what the body does, tells it the moments (`release`: a cast
## left; `struck`: a hit; `land`: it has come in) and draws its sprite by it (`place`); the loose parts
## of a body (`StaffPart`) follow it through `BodyPose.motion`.
##
## Everything is a spring's or an eased value, so no state jumps to another. Drawn only, on the looks'
## clock; nothing here allocates.

## The longest step the springs take at once (s): a little over two frames at 60 a second.
const LONGEST: float = 1.0 / 28.0
## The most it bends (degrees), and the least and the most of its height it is drawn at.
const MOST_BEND: float = 20.0
## However many hits land, it leans no further than this (degrees) nor slides further (px), and no faster
## (a second).
const MOST_LEAN: float = 38.0
const MOST_LEAN_SPEED: float = 700.0
const MOST_SLIDE: float = 9.0
const MOST_SLIDE_SPEED: float = 160.0
const LEAST_TALL: float = 0.72
const MOST_TALL: float = 1.22
## How fast the wind-up shows (shares a second): faster than any wind-up grows, so it holds it back
## only as it is let go.
const CHARGE_RATE: float = 7.0
## From this share of the wind-up it trembles.
const TREMBLE_FROM: float = 0.6
const TREMBLE_RATE: Vector2 = Vector2(61.0, 47.0)
## A cast sooner than this after the last (s) kicks less, so a staff that pours does not shake itself apart.
const FULL_KICK: float = 0.35
## How fast it wakes once it has come in, and is dazed or walks (shares a second).
const EASE_RATE: float = 5.0
## A wind-up that ends with no cast (in UNCAST seconds) and a hit just before (HIT_BEFORE seconds) was
## broken: it reels for REEL_TIME seconds.
const UNCAST: float = 0.1
const HIT_BEFORE: float = 0.3
const REEL_TIME: float = 0.55
## How hard it springs up as it has come in (its height's share a second).
const LAND_POP: float = 2.6
## Its turns are drawn in steps of this (degrees), its height in these: a body all but still is set again
## only as it shows.
const TURN_STEP: float = 0.2
const TALL_STEP: float = 0.004
## Slower than these a step of two frames shows no jump (it turns some 4 degrees, and nothing of it goes
## further than about a pixel), so its look may step it every other frame: its turn (degrees a second), its
## height (shares a second), its slide (px a second) and its wind-up (shares a second).
const SLOW_LEAN: float = 130.0
const SLOW_TALL: float = 1.2
const SLOW_SLIDE: float = 50.0
const SLOW_CHARGE: float = 5.0
## The step of a slow body or part (s): two frames' at 60 a second, a little short of it.
const SLOW_STEP: float = 1.0 / 32.0

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

var manner: StaffManner = null
## Held as it stands (frozen): neither steps nor hits move it.
var held: bool = false
## Its lean (degrees, about its tip), its height's share over 1, and how far it slid (px), with their speeds.
var lean: float = 0.0
var lean_speed: float = 0.0
var tall: float = 0.0
var slide: Vector2 = Vector2.ZERO
## How far its top is bent past its lean (degrees).
var bend: float = 0.0
## How far its wind-up has come as it shows (0 to 1; eased in, and let go once it is over).
var charge: float = 0.0
## How dazed it is, how much it walks, and how awake it is (0 while it comes in), all eased.
var daze: float = 0.0
var walk: float = 0.0
var awake: float = 0.0
## Its hop now (px up), and its own clock (s).
var hop: float = 0.0
var time: float = 0.0
## The casts let go and the hits taken so far, with the last of each's way: a loose part kicks as they grow.
var casts: int = 0
var cast_way: Vector2 = Vector2.ZERO
## How hard the last cast kicked (0 to 1).
var cast_kick: float = 0.0
var hits: int = 0
var hit_way: Vector2 = Vector2.ZERO
## Slow enough (SLOW_LEAN...) for its look to step it at SLOW_STEP. Any moment wakes it.
var slow: bool = false

var _tall_speed: float = 0.0
var _slide_speed: Vector2 = Vector2.ZERO
var _since_cast: float = FULL_KICK
var _since_hit: float = HIT_BEFORE
## Whether it winds up, how many seconds ago a wind-up ended uncast (below 0: none did), and seconds
## left of a broken one's reel.
var _winding: bool = false
var _uncast: float = -1.0
var _reel_left: float = 0.0


func _init(its_manner: StaffManner) -> void:
	manner = its_manner


## A cast left along `way`: it whips into its aim and is knocked back.
func release(way: Vector2) -> void:
	cast_kick = clampf(_since_cast / FULL_KICK, 0.15, 1.0)
	_since_cast = 0.0
	_uncast = -1.0
	slow = false
	casts += 1
	cast_way = way
	lean_speed += manner.whip * way.x * cast_kick
	_tall_speed += 1.6 * cast_kick
	_slide_speed -= way * manner.recoil * cast_kick


## A hit struck it, going `way` (zero: from nowhere): it is knocked over that way.
func struck(way: Vector2) -> void:
	if held:
		return
	hits += 1
	slow = false
	_since_hit = 0.0
	hit_way = way
	lean_speed += manner.flinch * way.x
	_slide_speed += way * manner.shove
	# From above or below it is squashed or stretched instead; from nowhere, squashed.
	_tall_speed -= 2.2 * (way.y if way != Vector2.ZERO else 1.0)


## It has come in: it springs up.
func land() -> void:
	slow = false
	_tall_speed += LAND_POP


## Move on by `delta` seconds: the body goes at `velocity`, aims along `aim`, has come `progress`
## through its wind-up (below 0: winds up nothing), is `dazed`, stands planted or not, hops or
## not, and is still coming in (`arriving`: it is held upright).
func step(delta: float, velocity: Vector2, aim: Vector2, progress: float, dazed: bool, hops: bool, planted: bool, arriving: bool) -> void:
	if delta <= 0.0 or held:
		return
	time += delta
	_since_cast += delta
	awake = 0.0 if arriving else move_toward(awake, 1.0, EASE_RATE * delta)
	_since_hit += delta
	if (progress >= 0.0) != _winding or _uncast >= 0.0 or _reel_left > 0.0:
		_look_for_broken(delta, progress >= 0.0)
	daze = move_toward(daze, 1.0 if dazed or _reel_left > 0.0 else 0.0, EASE_RATE * delta)
	var walking: bool = velocity.length_squared() > 25.0
	walk = move_toward(walk, 1.0 if walking else 0.0, EASE_RATE * delta)
	# Back fast, then held: most of the way by its middle.
	var wound: float = 1.0 - (1.0 - progress) * (1.0 - progress) if progress > 0.0 else 0.0
	var charged: float = charge
	charge = move_toward(charge, wound, CHARGE_RATE * delta)
	var still: float = (1.0 - walk) * (1.0 - charge)
	var lean_to: float = 0.0
	var tall_to: float = 0.0
	if still > 0.0:
		var swayed: float = time * TAU * manner.sway_rate
		lean_to = manner.sway * still * sin(swayed)
		tall_to = manner.breath * still * sin(swayed * 1.7)
	hop = 0.0
	if not planted:
		lean_to += manner.lean * clampf(velocity.x / maxf(manner.full_speed, 1.0), -1.3, 1.3)
		if hops and walk > 0.0:
			var turn: float = time * CreatureLook.HOP_RATE * PI
			var up: float = absf(sin(turn))
			hop = up * manner.hop * walk
			lean_to += manner.rock * walk * cos(turn)
			tall_to += manner.hop_squash * walk * (1.4 * up - 0.9)
	lean_to -= manner.rear * aim.x * charge
	tall_to -= manner.crouch * charge
	var slide_to: Vector2 = -aim * manner.draw_back * charge if not planted else Vector2.ZERO
	if daze > 0.0:
		lean_to += manner.reel * daze * sin(time * 5.2)
		tall_to -= 0.07 * daze * (1.0 + 0.5 * sin(time * 10.4))
		if not planted:
			slide_to += Vector2(sin(time * 5.2 + 1.2), 0.0) * 1.5 * daze
	lean_speed = clampf(lean_speed, -MOST_LEAN_SPEED, MOST_LEAN_SPEED)
	_slide_speed = _slide_speed.limit_length(MOST_SLIDE_SPEED)
	var left: float = delta
	var spring: float = manner.spring
	var damping: float = manner.damping
	while left > 0.0:
		var dt: float = minf(left, LONGEST)
		lean_speed += ((lean_to - lean) * spring - lean_speed * damping) * dt
		lean += lean_speed * dt
		_tall_speed += ((tall_to - tall) * spring * 1.6 - _tall_speed * damping) * dt
		tall += _tall_speed * dt
		_slide_speed += ((slide_to - slide) * spring - _slide_speed * damping * 1.6) * dt
		slide += _slide_speed * dt
		left -= dt
	if absf(lean) > MOST_LEAN:
		lean = clampf(lean, -MOST_LEAN, MOST_LEAN)
		lean_speed = 0.0
	slide = slide.limit_length(MOST_SLIDE)
	tall = clampf(tall, LEAST_TALL - 1.0, MOST_TALL - 1.0)
	# Its top lags behind its foot, and bows back with the wind-up.
	bend = clampf(-lean_speed * manner.give - manner.bow * aim.x * charge, -MOST_BEND, MOST_BEND)
	slow = absf(lean_speed) < SLOW_LEAN and absf(_tall_speed) < SLOW_TALL and _slide_speed.length_squared() < SLOW_SLIDE * SLOW_SLIDE and absf(charge - charged) < SLOW_CHARGE * delta and awake >= 1.0 and _uncast < 0.0


## A wind-up broken by a hit makes it reel (UNCAST).
func _look_for_broken(delta: float, winding: bool) -> void:
	_reel_left = maxf(_reel_left - delta, 0.0)
	if _winding and not winding and _since_cast > UNCAST and _since_hit <= HIT_BEFORE:
		_uncast = 0.0
	elif winding:
		_uncast = -1.0
	_winding = winding
	if _uncast >= 0.0:
		_uncast += delta
		if _uncast >= UNCAST:
			_uncast = -1.0
			_reel_left = REEL_TIME


## How far it trembles now (px): the last of its wind-up.
func trembling() -> Vector2:
	if charge <= TREMBLE_FROM or manner.tremble <= 0.0:
		return Vector2.ZERO
	var share: float = (charge - TREMBLE_FROM) / (1.0 - TREMBLE_FROM)
	return Vector2(sin(time * TREMBLE_RATE.x), cos(time * TREMBLE_RATE.y)) * manner.tremble * share


## Its turn, bend and height as drawn (in steps: TURN_STEP, TALL_STEP). Planted, its foot is held in
## the ground: it only bends.
func turn_drawn(planted: bool) -> float:
	return 0.0 if planted else deg_to_rad(snappedf(lean * awake, TURN_STEP))


func bend_drawn(planted: bool) -> float:
	return deg_to_rad(snappedf((clampf(lean + bend, -MOST_BEND, MOST_BEND) if planted else bend) * awake, TURN_STEP))


## Its scale: its area kept as it squashes and stretches.
func stretch_drawn(planted: bool) -> Vector2:
	if planted:
		return Vector2.ONE
	var height: float = 1.0 + snappedf(tall * awake, TALL_STEP)
	return Vector2(1.0 / height, height)


## Where `point` (px from the tip it stands on, at rest) is drawn with the turn `turn`, the bend
## `skewed` and the scale `stretch`: a Node2D of them stood there turns about the tip.
static func place(point: Vector2, turn: float, skewed: float, stretch: Vector2) -> Vector2:
	return Transform2D(turn, stretch, skewed, Vector2.ZERO) * point


## Forget what moved it (a snapshot gave the body its state back): it stands.
func forget() -> void:
	slow = false
	held = false
	lean = 0.0
	lean_speed = 0.0
	tall = 0.0
	bend = 0.0
	slide = Vector2.ZERO
	charge = 0.0
	daze = 0.0
	awake = 1.0
	_uncast = -1.0
	_reel_left = 0.0
	_winding = false
	_tall_speed = 0.0
	_slide_speed = Vector2.ZERO

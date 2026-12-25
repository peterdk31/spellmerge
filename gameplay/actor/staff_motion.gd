class_name StaffMotion
extends RefCounted
## A living staff's whole body in motion (docs/milestones/enemy-looks.md, "The language"): it stands on
## its tip and leans, bends, squashes and slides about it, on springs, by its `StaffManner`'s numbers.
## Its look (`CreatureLook`) steps one with what the body does, tells it the moments (`release`: a cast
## left; `struck`: a hit; `land`: it has come in) and draws its sprite by it (`place`); the loose parts
## of a body (`StaffPart`) follow it through `BodyPose.motion`.
##
## Everything is a spring's or an eased value, so no state jumps to another. Drawn only, on the looks'
## clock; nothing here allocates. Its numbers are one row (`row`, `StaffSprings.Body`), which
## `StaffSprings.step` moves on, natively where the module has it; the members here read that row.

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
const TREMBLE_X: float = 61.0
const TREMBLE_Y: float = 47.0
## A cast sooner than this after the last (s) kicks less, so a staff that pours does not shake itself apart.
const FULL_KICK: float = 0.35
## How fast it wakes once it has come in, and is dazed or walks (shares a second).
const EASE_RATE: float = 5.0
## A wind-up that ends with no cast (in UNCAST seconds) and a hit just before (HIT_BEFORE seconds) was
## broken: it reels for REEL_TIME seconds.
const UNCAST: float = 0.1
const HIT_BEFORE: float = 0.3
const REEL_TIME: float = 0.55
## A walking body hops so many times a second.
const HOP_RATE: float = 2.5
## How hard it springs up as it has come in (its height's share a second).
const LAND_POP: float = 2.6
## Its turns are drawn in steps of this (degrees), its height in these: a body all but still is set again
## only as it shows.
const TURN_STEP: float = 0.2
const TALL_STEP: float = 0.004
## Slower than these a step of two frames shows no jump (at most some 4 degrees, and a pixel or two), so its look may step it every other frame: its turn (degrees a second), its
## height (shares a second), its slide (px a second) and its wind-up (shares a second).
const SLOW_LEAN: float = 130.0
const SLOW_TALL: float = 1.2
const SLOW_SLIDE: float = 50.0
const SLOW_CHARGE: float = 5.0
## The step of a slow body or part (s): two frames' at 60 a second, a little short of it.
const SLOW_STEP: float = 1.0 / 32.0

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## How long it takes to get up from lying in wait (s): within `AIBrain.RISE_TIME`, in which it does nothing else.
const RISES: float = 0.5

var manner: StaffManner = null
## Its state, by `StaffSprings.Body`, and its manner's numbers.
var row: PackedFloat64Array = PackedFloat64Array()
var numbers: PackedFloat64Array = PackedFloat64Array()
## How far it has got up from lying in wait (0 it lies, 1 it is up; `rise`), for the parts that come and go with
## that (`MomentPart`).
var risen: float = 1.0
## The staff its last cast that left was of, the one pressed since, and the element a bed lends the cast it winds up
## (&"": none).
var staff: int = -1
var pressed: int = -1
var lent: StringName = &""
## Held as it stands (frozen): neither steps nor hits move it.
var held: bool = false
## Whether its body is soaked (told only to a body with a flame that minds: `FlamePart.drowns`).
var wet: bool = false
## How it flies lying down (null: it stands, `StaffManner.lies`).
var flight: StaffFlight = null
## Its lean (degrees, about its tip) and its speed.
var lean: float:
	get:
		return row[StaffSprings.Body.LEAN]
	set(value):
		row[StaffSprings.Body.LEAN] = value
var lean_speed: float:
	get:
		return row[StaffSprings.Body.LEAN_SPEED]
	set(value):
		row[StaffSprings.Body.LEAN_SPEED] = value
## Its height's share over 1, and its speed.
var tall: float:
	get:
		return row[StaffSprings.Body.TALL]
	set(value):
		row[StaffSprings.Body.TALL] = value
var tall_speed: float:
	get:
		return row[StaffSprings.Body.TALL_SPEED]
	set(value):
		row[StaffSprings.Body.TALL_SPEED] = value
## How far it slid (px), and its speed.
var slide: Vector2:
	get:
		return Vector2(row[StaffSprings.Body.SLIDE_X], row[StaffSprings.Body.SLIDE_Y])
	set(value):
		row[StaffSprings.Body.SLIDE_X] = value.x
		row[StaffSprings.Body.SLIDE_Y] = value.y
var slide_speed: Vector2:
	get:
		return Vector2(row[StaffSprings.Body.SLIDE_SPEED_X], row[StaffSprings.Body.SLIDE_SPEED_Y])
	set(value):
		row[StaffSprings.Body.SLIDE_SPEED_X] = value.x
		row[StaffSprings.Body.SLIDE_SPEED_Y] = value.y
## How far its top is bent past its lean (degrees).
var bend: float:
	get:
		return row[StaffSprings.Body.BEND]
	set(value):
		row[StaffSprings.Body.BEND] = value
## How far its wind-up has come as it shows (0 to 1; eased in, and let go once it is over).
var charge: float:
	get:
		return row[StaffSprings.Body.CHARGE]
	set(value):
		row[StaffSprings.Body.CHARGE] = value
## How dazed it is, how much it walks, and how awake it is (0 while it comes in), all eased.
var daze: float:
	get:
		return row[StaffSprings.Body.DAZE]
	set(value):
		row[StaffSprings.Body.DAZE] = value
var walk: float:
	get:
		return row[StaffSprings.Body.WALK]
	set(value):
		row[StaffSprings.Body.WALK] = value
var awake: float:
	get:
		return row[StaffSprings.Body.AWAKE]
	set(value):
		row[StaffSprings.Body.AWAKE] = value
## Its hop now (px up), and its own clock (s).
var hop: float:
	get:
		return row[StaffSprings.Body.HOP]
	set(value):
		row[StaffSprings.Body.HOP] = value
var time: float:
	get:
		return row[StaffSprings.Body.TIME]
	set(value):
		row[StaffSprings.Body.TIME] = value
## The casts let go so far.
var casts: int:
	get:
		return int(row[StaffSprings.Body.CASTS])
## Slow enough (SLOW_LEAN...) for its look to step it at SLOW_STEP. Any moment wakes it.
var slow: bool:
	get:
		return row[StaffSprings.Body.SLOW] != 0.0
	set(value):
		row[StaffSprings.Body.SLOW] = 1.0 if value else 0.0


func _init(its_manner: StaffManner) -> void:
	manner = its_manner
	numbers = StaffSprings.numbers_of(manner)
	if manner.lies > 0.0:
		flight = StaffFlight.new(manner)
	row.resize(StaffSprings.Body.SIZE)
	row[StaffSprings.Body.SINCE_CAST] = FULL_KICK
	row[StaffSprings.Body.SINCE_HIT] = HIT_BEFORE
	row[StaffSprings.Body.UNCAST] = -1.0
	StaffSprings.gd_draw(row, numbers, false)


## A cast left along `way`: it whips into its aim and is knocked back.
func release(way: Vector2) -> void:
	var kick: float = clampf(row[StaffSprings.Body.SINCE_CAST] / FULL_KICK, 0.15, 1.0)
	row[StaffSprings.Body.CAST_KICK] = kick
	row[StaffSprings.Body.SINCE_CAST] = 0.0
	row[StaffSprings.Body.UNCAST] = -1.0
	slow = false
	staff = pressed
	# (Its loose parts kick as the count grows.)
	row[StaffSprings.Body.CASTS] += 1.0
	lean_speed += manner.whip * way.x * kick
	tall_speed += 1.6 * kick
	slide_speed -= way * manner.recoil * kick


## A hit struck it, going `way` (zero: from nowhere): it is knocked over that way.
func struck(way: Vector2) -> void:
	if held:
		return
	row[StaffSprings.Body.HITS] += 1.0
	slow = false
	row[StaffSprings.Body.SINCE_HIT] = 0.0
	row[StaffSprings.Body.HIT_WAY_X] = way.x
	lean_speed += manner.flinch * way.x
	slide_speed += way * manner.shove
	# From above or below it is squashed or stretched instead; from nowhere, squashed.
	tall_speed -= 2.2 * (way.y if way != Vector2.ZERO else 1.0)


## It has come in: it springs up.
func land() -> void:
	slow = false
	tall_speed += LAND_POP


## It lies in wait (`lying`), or gets up, over RISES seconds.
func rise(delta: float, lying: bool) -> void:
	if lying:
		risen = 0.0
	elif risen < 1.0:
		slow = false
		risen = minf(risen + delta / RISES, 1.0)


## Move on by `delta` seconds: the body goes at `velocity`, aims along `aim`, has come `progress`
## through its wind-up (below 0: winds up nothing), is `dazed`, stands planted or not, hops or
## not, and is still coming in (`arriving`: it is held upright).
func step(delta: float, velocity: Vector2, aim: Vector2, progress: float, dazed: bool, hops: bool, planted: bool, arriving: bool) -> void:
	if delta <= 0.0 or held:
		return
	var does: int = (StaffSprings.DAZED if dazed else 0) | (StaffSprings.HOPS if hops else 0) | (StaffSprings.PLANTED if planted else 0) \
			| (StaffSprings.ARRIVING if arriving else 0)
	StaffSprings.step(row, numbers, delta, velocity, aim, progress, does)
	if flight != null:
		# Upright as it comes in, wound up (soon: that is its warning) and dazed, when it hangs from its head.
		var reared: float = 1.0 if since_cast() < manner.stays_up else smoothstep(0.0, 0.6, charge)
		var up: float = maxf(1.0 - awake, maxf(manner.rears_up * reared, daze))
		flight.step(delta, velocity, aim, up, time)
		slow = slow and flight.slow()


## Seconds since its last cast left (INF: none has).
func since_cast() -> float:
	return row[StaffSprings.Body.SINCE_CAST] if casts > 0 else INF


## Seconds since a hit last struck it (INF: none has).
func since_hit() -> float:
	return row[StaffSprings.Body.SINCE_HIT] if row[StaffSprings.Body.HITS] > 0.0 else INF


## Its turn and its bend as drawn (radians), as of its last step.
func turn_drawn() -> float:
	return row[StaffSprings.Body.DRAWN_TURN]


func bend_drawn() -> float:
	return row[StaffSprings.Body.DRAWN_BEND]


## Its scale as drawn: its area kept as it squashes and stretches.
func stretch_drawn() -> Vector2:
	return Vector2(row[StaffSprings.Body.DRAWN_WIDE], row[StaffSprings.Body.DRAWN_TALL])


## How far it slid and trembles as drawn (px).
func moved_drawn() -> Vector2:
	return Vector2(row[StaffSprings.Body.DRAWN_X], row[StaffSprings.Body.DRAWN_Y])


## Where `point` (px from the tip it stands on, at rest) is drawn with the turn `turn`, the bend
## `skewed` and the scale `stretch`: a Node2D of them stood there turns about the tip.
static func place(point: Vector2, turn: float, skewed: float, stretch: Vector2) -> Vector2:
	return Transform2D(turn, stretch, skewed, Vector2.ZERO) * point


## Forget what moved it (a snapshot gave the body its state back): it stands.
func forget() -> void:
	held = false
	wet = false
	for at: int in [
		StaffSprings.Body.SLOW, StaffSprings.Body.LEAN, StaffSprings.Body.LEAN_SPEED, StaffSprings.Body.TALL, StaffSprings.Body.TALL_SPEED, StaffSprings.Body.BEND,
		StaffSprings.Body.CHARGE, StaffSprings.Body.DAZE, StaffSprings.Body.REEL_LEFT, StaffSprings.Body.WINDING,
	]:
		row[at] = 0.0
	slide = Vector2.ZERO
	slide_speed = Vector2.ZERO
	awake = 1.0
	risen = 1.0
	if flight != null:
		flight.forget()
	row[StaffSprings.Body.UNCAST] = -1.0
	StaffSprings.gd_draw(row, numbers, false)

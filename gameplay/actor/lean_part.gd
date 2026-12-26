class_name LeanPart
extends BodyPart
## One of the limbs of a body with several, each with a head of its own (the Bound Three's staffs), turning
## about where they are bound together. On a spring of its own, so it never jumps, it
##
## - leans by the cast its body winds up (`leans`);
## - pulls away from the others against what binds them, harder the less health the body has left, and three
##   times, each farther, as the body changes for good (`pull_of`, `pulls`);
## - dazed, swings wide, clashes with the others twice, and hangs limp (`wide`, `clash`, `droops`);
## - hangs limp until its head wakes (`wakes`, a stage of the body's entrance).
##
## Drawn only, as every part.

## What it does in each cast's wind-up and strike (one with no row here: nothing of its own).
@export var leans: Array[PartLean] = []
## Its spring: how hard it pulls, how much it is damped.
@export var spring: Vector2 = Vector2(190.0, 14.0)
## How far it pulls away at its hardest: degrees, and pixels out along itself.
@export var pulls: Vector2 = Vector2.ZERO
## Dazed (degrees from its rest): how far it swings out, where it meets the others, and how it hangs then.
@export var wide: float = 0.0
@export var clash: float = 0.0
@export var droops: float = 0.0
## What flies off where they clash (null: nothing; one of the limbs has it).
@export var clashes: MoteSource = null
## The stage of the entrance its head wakes in (empty: it is awake), and how far it hangs until then
## (degrees).
@export var wakes: StringName = &""
@export var limp: float = 0.0

## An aim less to the side than this keeps the side it leant to.
const SIDE_FROM: float = 0.15
const SHAKE_RATE_TURN: float = 61.0
## How fast `charge` comes and goes (shares a second).
const CHARGE_RATE: float = 6.0
const LONGEST_STEP: float = 1.0 / 120.0
## The body has begun to come loose at this share of the health it may lose (`LOOSE_AT` of all of it); then it
## pulls every so often (s), so far of its hardest.
const LOOSE_AT: float = 0.5
const LOOSE_FROM: float = 0.12
const PULL_EVERY: float = 2.4
const PULL_MOST: float = 0.65
## The pulls of a change, and the share of it after which the body holds its breath at the last one.
const CHANGE_PULLS: int = 3
const BREATH_FROM: float = 0.82
## The clash: swung wide by, met, back out, met again, then limp (s dazed); how much farther out the first is
## than the second, how much stiffer its spring is meanwhile, and how long the sparks fly.
const WIDE_BY: float = 0.3
const MEETS: Vector2 = Vector2(0.44, 0.74)
const LIMP_FROM: float = 0.84
const SECOND: float = 0.45
const STIFFER: float = 5.0
const SPARKS_FOR: float = 0.14
## Limp, it sways so far (degrees), so often (a second).
const WOOZY: Vector2 = Vector2(4.0, 0.7)

## How much its own cast is under way (0 to 1, eased), and how hard it winds up (0 to 1, by the wind-up).
var charge: float = 0.0
var wound: float = 0.0
## Whether the cast its body makes now is its own.
var casts: bool = false
## Degrees it is turned from its rest, and how fast.
var turned: float = 0.0
var turning: float = 0.0
var _out: float = 0.0
var _out_speed: float = 0.0
var _side: float = 1.0
var _clock: float = -1.0
var _dazed_for: float = 0.0
## Where a straight strike began, and how long ago (s; below 0: none).
var _struck_from: float = 0.0
var _struck_for: float = -1.0
## How far from its rest its strike along the aim lies (degrees, its body upright).
var _along: float = 0.0
var _sparks: Node2D = null


## How hard the limbs of `body` pull away from each other now (0 to 1): what binds them strains by as much.
static func pull_of(body: BodyPose) -> float:
	if body.pose == BodyPose.Pose.TRANSITION:
		# The change's own share (`PhaseLook.change`).
		var share: float = body.acted
		if share >= BREATH_FROM:
			return 1.0
		var through: float = share / BREATH_FROM * float(CHANGE_PULLS)
		var nth: int = mini(int(through), CHANGE_PULLS - 1)
		var into: float = through - float(nth)
		var far: float = float(nth + 1) / float(CHANGE_PULLS)
		var back: float = 0.0 if nth == CHANGE_PULLS - 1 else smoothstep(0.7, 0.98, into)
		return far * smoothstep(0.0, 0.6, into) * (1.0 - back)
	if body.acting != null or body.daze > 0.0:
		return 0.0
	var loose: float = clampf((1.0 - body.whole) / LOOSE_AT, 0.0, 1.0)
	if loose < LOOSE_FROM:
		return 0.0
	var at: float = fmod(body.time, PULL_EVERY) / PULL_EVERY
	return PULL_MOST * loose * smoothstep(0.5, 0.8, at) * (1.0 - smoothstep(0.84, 0.94, at))


## What it does in the cast its body winds up or follows through now (null: nothing of its own).
func lean_for(body: BodyPose) -> PartLean:
	if body.acting == null:
		return null
	for one: PartLean in leans:
		if one.cue == body.acting.cue:
			return one
	return null


func show_pose(body: BodyPose) -> void:
	var delta: float = maxf(body.time - _clock, 0.0) if _clock >= 0.0 else 0.0
	var first: bool = _clock < 0.0
	_clock = body.time
	if absf(body.aim.x) > SIDE_FROM and body.struck <= 0.0:
		_side = signf(body.aim.x)
	var pull: float = pull_of(body)
	var turn: float = pulls.x * pull
	var out: float = pulls.y * pull
	var stiff: float = 1.0
	wound = 0.0
	var one: PartLean = lean_for(body)
	# A straight strike begins just before the cast leaves, so it lands as it does.
	var strikes: bool = one != null and (body.struck > 0.0 or (one.strikes_in > 0.0 and body.acted >= one.strikes_from))
	casts = one != null and one.own
	if one != null:
		var ends: Vector2 = one.strike if strikes else one.wind
		var share: float = 1.0 if strikes else smoothstep(0.0, 0.6, body.acted)
		if strikes and one.along_aim:
			if _struck_for < 0.0:
				_along = _way_along(body.aim)
			turn += _along - body.tipped
		else:
			turn += (ends.x if _side > 0.0 else ends.y) * share
		out += one.reach.y if strikes else one.reach.x * share
		var shake: float = one.shaken * body.struck * body.struck if strikes else one.shakes * smoothstep(0.3, 1.0, body.acted)
		turn += shake * sin(body.time * SHAKE_RATE_TURN + phase * TAU)
		if one.own and not strikes:
			wound = body.acted
	charge = move_toward(charge, 1.0 if one != null and one.own else 0.0, CHARGE_RATE * delta)
	_dazed_for = _dazed_for + delta if body.daze > 0.0 else 0.0
	if body.daze > 0.0:
		turn = lerpf(turn, _dazed_turn(), body.daze)
		stiff = STIFFER if _dazed_for < LIMP_FROM else 1.0
	_spark(body.daze > 0.0 and (_sparks_at(MEETS.x) or _sparks_at(MEETS.y)))
	turn = lerpf(turn, limp, 1.0 - smoothstep(0.0, 1.0, body.came(wakes)))
	if first:
		turned = turn
		_out = out
	elif strikes and one.strikes_in > 0.0 and _strike(turn, one.strikes_in, delta):
		out = _out
	else:
		if not strikes:
			_struck_for = -1.0
		_swing(turn, out, delta, stiff)
	super.show_pose(body)
	if absf(_out) > 0.05:
		position += (Vector2.UP.rotated(rotation) * _out * _parent_detail).round()


func turned_by(_body: BodyPose) -> float:
	return turned


## Where it is while its body is dazed.
func _dazed_turn() -> float:
	var t: float = _dazed_for
	if t < WIDE_BY:
		return wide
	if t < MEETS.x:
		return clash
	if t < lerpf(MEETS.x, MEETS.y, 0.6):
		return lerpf(clash, wide, SECOND)
	if t < LIMP_FROM:
		return clash
	return droops + WOOZY.x * sin((t * WOOZY.y + phase) * TAU)


## How far it turns from its rest to lie along `aim`, straight down by the side it leans to.
func _way_along(aim: Vector2) -> float:
	var way: float = rad_to_deg(Vector2.UP.angle_to(aim))
	if way * _side < 0.0 and absf(way) > 90.0:
		way += 360.0 * _side
	return way - rad_to_deg(rest_rotation)


func _sparks_at(met: float) -> bool:
	return _dazed_for >= met and _dazed_for < met + SPARKS_FOR


func _spark(on: bool) -> void:
	if clashes == null or on == (_sparks != null):
		return
	_sparks = MoteSource.hang(self, clashes) if on else MoteSource.unhang(_sparks)


## A strike straight to `turn` in `seconds`, faster and faster. False once it is there: its spring has it.
func _strike(turn: float, seconds: float, delta: float) -> bool:
	if _struck_for < 0.0:
		_struck_from = turned
		_struck_for = 0.0
	if _struck_for >= seconds:
		return false
	_struck_for += delta
	var share: float = minf(_struck_for / seconds, 1.0)
	var now: float = lerpf(_struck_from, turn, share * share)
	turning = (now - turned) / delta if delta > 0.0 else 0.0
	turned = now
	if share >= 1.0:
		# The floor stops it.
		turning = 0.0
	return true


func _swing(turn: float, out: float, delta: float, stiff: float) -> void:
	var pull: float = spring.x * stiff
	var damp: float = spring.y * sqrt(stiff)
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, LONGEST_STEP)
		turning += ((turn - turned) * pull - turning * damp) * dt
		turned += turning * dt
		_out_speed += ((out - _out) * spring.x - _out_speed * spring.y) * dt
		_out += _out_speed * dt
		left -= dt


func forget_phases() -> void:
	super.forget_phases()
	_clock = -1.0
	turning = 0.0
	_out_speed = 0.0
	_struck_for = -1.0

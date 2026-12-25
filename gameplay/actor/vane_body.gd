class_name VaneBody
extends BodyPart
## The foot of a layered body that stands on a shaft and swings round it like a weathercock (the Lightning
## Rod: docs/milestones/boss-lightning-rod.md, "How it looks"). It works out, on springs, what the `VanePart`s
## on it show, so no look ever changes in one jump:
##
## - **Its turn** (`facing`): it swings round to the side its body aims at, past it and back, as a vane does. Seen
##   from the side it is as wide as drawn, half way round it is edge on. Aimed at up or down the screen it stays
##   turned to the side it was on, a little narrower (`QUARTER`).
## - **Its lean:** the shaft leans back from where the bird looks (`leans`), so one line runs from its tip through
##   its chest to its beak, whichever way it is turned.
## - **Its charge** (`BodyPose.charges`): each `VanePart` that names one rises with it, one after another.
## - **Its crow** (`crow`, 0 to 1): a wind-up whose gesture says so (`VaneGesture.crows`) throws its head back and
##   opens its beak.
## - **Flung round** (`VaneGesture.whirls`): it is whirled so many times round its shaft, and stops on its aim.
## - **Dazed** it comes loose and goes round and round its shaft, now faster and now slower.
##
## Its art faces left. Drawn only. Nothing here allocates.

## The springs of its turn (it overshoots and settles), of its crow and wing, and of its charge: how hard each
## pulls, how much it is damped.
const TURN: Vector2 = Vector2(85.0, 7.0)
const CROWS: Vector2 = Vector2(150.0, 14.0)
const RISES: Vector2 = Vector2(130.0, 10.0)
## The most charges that rise in a second: three at once still go up one after another.
const RISE_MOST: float = 6.0
## How far past its place a charge springs.
const OVER: float = 0.25
const SPRING_STEP: float = 1.0 / 120.0
## How far from side on it stands with its aim straight up or down the screen (radians), and how far to a side an
## aim must lean before it swings over.
const QUARTER: float = 0.62
const SWINGS_AT: float = 0.18
## The narrowest it is drawn, edge on: a sheet of copper has a thickness (so thin that
## changing sides is no jump).
const EDGE: float = 0.05
## Dazed, how fast it goes round (radians a second), and how far that swells and sinks.
const LOOSE: float = 3.4
const LOOSE_SWELL: float = 0.45
## How much faster it goes by as it is edge on.
const PAST: float = 2.6
## Standing, the wind plays with it: how far (radians), how often (a second).
const WIND: float = 0.13
const WIND_RATE: float = 0.21

## How far the shaft leans back from where the bird looks (degrees).
@export var leans: float = 24.0

## How far round it is (radians: 0 looks left, PI right).
var _round: float = 0.0
var _round_speed: float = 0.0
var _side: float = -1.0
## x its crow, y its wing's opening, and how fast they change.
var _crow: Vector2 = Vector2.ZERO
var _crow_speed: Vector2 = Vector2.ZERO
var _charge: float = 0.0
var _charge_speed: float = 0.0
var _pitch: float = 0.0
## How much of its gesture's whirl it has done (radians).
var _whirled: float = 0.0
var _daze: float = 0.0
var _last_time: float = 0.0
var _set: bool = false


func show_pose(body: BodyPose) -> void:
	var delta: float = clampf(body.time - _last_time, 0.0, 0.25)
	_last_time = body.time
	var to: float = _wanted(body)
	if not _set:
		_set = true
		_round = to
		_charge = float(body.charges)
	var left: float = delta
	var own := body.acting as VaneGesture
	var crow := Vector2.ZERO
	if own != null:
		var far: float = smoothstep(own.crows_in.x, own.crows_in.y, body.acted) if body.struck <= 0.0 else 1.0
		crow = Vector2(own.crows, own.opens) * far
	crow *= 1.0 - body.daze
	var charge: float = float(body.charges)
	if own != null and body.struck <= 0.0 and body.acted < own.charges_at:
		charge = minf(charge, roundf(_charge))
	_whirl(own, body)
	while left > 0.0:
		var dt: float = minf(left, SPRING_STEP)
		if body.daze > 0.5:
			# Loose on its shaft: it goes on round, and comes to rest the shorter way after.
			# Edge on it flicks past: it is seen from its sides, as a loose vane is.
			var thin: float = 1.0 - absf(across())
			var speed: float = LOOSE * (1.0 + LOOSE_SWELL * sin(body.time * 2.1)) * (1.0 + PAST * thin * thin)
			_round_speed = lerpf(_round_speed, speed, minf(dt * 14.0, 1.0))
		else:
			_round_speed += (angle_difference(_round, to) * TURN.x - _round_speed * TURN.y) * dt
		_round += _round_speed * dt
		_crow_speed += ((crow - _crow) * CROWS.x - _crow_speed * CROWS.y) * dt
		_crow += _crow_speed * dt
		_charge_speed += ((charge - _charge) * RISES.x - _charge_speed * RISES.y) * dt
		_charge_speed = clampf(_charge_speed, -RISE_MOST, RISE_MOST)
		_charge += _charge_speed * dt
		left -= dt
	_daze = body.daze
	_pitch = lerpf(_pitch, body.aim.y * (1.0 - body.daze), 1.0 - exp(-delta * 7.0))
	super.show_pose(body)


## What its gesture flings it round by since the last look, on top of its spring.
func _whirl(own: VaneGesture, body: BodyPose) -> void:
	if own == null or own.whirls == 0 or body.struck > 0.0:
		_whirled = 0.0
		return
	var left: float = 1.0 - clampf(body.acted / own.whirls_for, 0.0, 1.0)
	var done: float = TAU * float(own.whirls) * (1.0 - left * left)
	_round += done - _whirled
	_whirled = done


func turned_by(_body: BodyPose) -> float:
	return leans * across()


## How it is turned: 1 looks left as drawn, -1 right, 0 edge on.
func across() -> float:
	return cos(_round)


## How wide it is drawn for its turn (below 0: mirrored), never narrower than `EDGE`.
func facing() -> float:
	return across() if absf(across()) >= EDGE else EDGE * (1.0 if across() >= 0.0 else -1.0)


## How far it crows (0 to 1, a little past it as it springs open).
func crow() -> float:
	return maxf(_crow.x, 0.0)


## How far its wing is thrown open.
func opened() -> float:
	return _crow.y


## How far the charge `at` (1 the first) has come (0 to 1, past it as it springs up; at rest it is
## at its place, however many came after it).
func charged(at: int) -> float:
	var up: float = maxf(_charge - float(at - 1), 0.0)
	if up <= 1.0:
		return up
	var past: float = up - 1.0
	return 1.0 + (past if past < OVER else OVER * maxf(1.0 - (past - OVER) / (1.0 - OVER), 0.0))


## How far up (below 0) or down the screen it looks.
func pitch() -> float:
	return _pitch


func dazed() -> float:
	return _daze


func _wanted(body: BodyPose) -> float:
	if absf(body.aim.x) > SWINGS_AT:
		_side = signf(body.aim.x)
	var off: float = QUARTER * clampf(absf(body.aim.y) - absf(body.aim.x) * 0.5, 0.0, 1.0)
	off += WIND * (1.0 - body.going) * sin(body.time * WIND_RATE * TAU) if body.pose == BodyPose.Pose.IDLE else 0.0
	return off if _side < 0.0 else PI - off

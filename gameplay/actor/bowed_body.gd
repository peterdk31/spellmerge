class_name BowedBody
extends BodyPart
## The foot of a body whose shaft is bowed over (docs/milestones/wizards-castle.md, the Snuffer): the lowest length of it.
## It works out what the `BowedPart`s on it show, so its bend is its whole manner:
##
## - **Its turn** (`facing`): its art faces left, and it swings round to the side it aims at, narrowed to an edge halfway.
## - **Its bend** (`bend`, degrees over the whole shaft; above 0 it straightens, below it bows deeper): it sags the longer
##   it waits, gives at each step, straightens as a gesture's `BodyGesture.bends` draws it back and is let go of all at
##   once, hangs as it is dazed, and lifts its cap off, stoops with it and rises again as it puts a light out.
## - **How bare it is** (`bare`, 0 to 1): its cap is off its head (`Snuffing`).
##
## Drawn only. Nothing here allocates.

## Degrees it sags as it waits, and the seconds it takes to; how far it breathes, and how often a second.
@export var sags: float = 14.0
@export var sags_in: float = 5.0
@export var breathes: float = 3.0
@export var breath_rate: float = 0.22
## Degrees it straightens and sinks again with each step.
@export var steps: float = 9.0
@export var steps_rate: float = 1.1
## Degrees it hangs as it is dazed.
@export var hangs: float = 46.0
## Degrees it is straightened by as it lies where its blow came down (`BodyGesture.lands`).
@export var lands: float = 34.0
## Putting out a light: degrees it straightens as it lifts its cap off, and it stoops with that as it comes down.
@export var lifts: float = 34.0
@export var stoops: float = 30.0

## The springs of its turn: how hard it pulls, how much it is damped.
const TURN: Vector2 = Vector2(150.0, 17.0)
const SPRING_STEP: float = 1.0 / 120.0
## How far to a side an aim must lean before it swings over, and the narrowest it is drawn, edge on.
const SWINGS_AT: float = 0.18
const EDGE: float = 0.08
## How fast its waiting is forgotten once it does something (shares a second), and its cap comes off and on.
const WAKES: float = 2.5
const BARES: float = 5.0

var _side: float = 1.0
var _turned: float = 1.0
var _turn_speed: float = 0.0
var _waited: float = 0.0
var _bend: float = 0.0
var _bare: float = 0.0
var _landed: float = 0.0
var _clock: float = -1.0
## Seconds since it was last drawn, for its parts' springs.
var _delta: float = 0.0


func show_pose(body: BodyPose) -> void:
	take_rest()
	_delta = clampf(body.time - _clock, 0.0, 0.1) if _clock >= 0.0 else 0.0
	_clock = body.time
	_swing_round(body)
	_find_bend(body)
	rest_scale.x = rest_scale.y * _turned_wide()
	super.show_pose(body)


## The side it is turned to: 1 left as it is drawn, -1 right, between them as it swings round.
func facing() -> float:
	return _turned


## Degrees its shaft is straightened by (below 0: bowed deeper).
func bend() -> float:
	return _bend


## How far its cap is off its head, 0 to 1.
func bare() -> float:
	return _bare


## How far it lies where its blow came down, 0 to 1.
func landed() -> float:
	return _landed


## Seconds since it was last drawn.
func since() -> float:
	return _delta


func _turned_wide() -> float:
	return _turned if absf(_turned) >= EDGE else EDGE * (-1.0 if _turned < 0.0 else 1.0)


func _swing_round(body: BodyPose) -> void:
	if absf(body.aim.x) > SWINGS_AT:
		_side = -signf(body.aim.x)
	if _delta <= 0.0:
		return
	var left: float = _delta
	while left > 0.0:
		var dt: float = minf(left, SPRING_STEP)
		_turn_speed += ((_side - _turned) * TURN.x - _turn_speed * TURN.y) * dt
		_turned += _turn_speed * dt
		left -= dt


func _find_bend(body: BodyPose) -> void:
	var waits: bool = body.pose == BodyPose.Pose.IDLE and body.snuff_stage == Snuffing.Stage.NONE and body.going < 0.2 and body.acting == null
	_waited = minf(_waited + _delta / maxf(sags_in, 0.01), 1.0) if waits else maxf(_waited - _delta * WAKES, 0.0)
	var to: float = -sags * smoothstep(0.0, 1.0, _waited)
	to += breathes * (1.0 - body.going) * sin(body.time * breath_rate * TAU)
	to += steps * body.going * sin(body.swish_time * steps_rate * TAU)
	# (A gesture bends it away from its aim, whichever side that is; its art is mirrored with it.)
	to += body.bent * _side
	to -= hangs * body.daze
	to += _stoop(body)
	_landed = body.landed
	_bend = lerpf(to, lands, _landed)
	var off: bool = body.snuff_stage == Snuffing.Stage.LOWERS or body.snuff_stage == Snuffing.Stage.COVERS or (body.snuff_stage == Snuffing.Stage.RAISES and body.snuff_share < CapPart.HOME)
	_bare = move_toward(_bare, 1.0 if off else 0.0, BARES * _delta)


## What putting out a light bends it by.
func _stoop(body: BodyPose) -> float:
	var share: float = body.snuff_share
	match body.snuff_stage:
		Snuffing.Stage.LOWERS:
			return lifts * smoothstep(0.0, 0.4, share) - (lifts + stoops) * smoothstep(0.45, 1.0, share)
		Snuffing.Stage.COVERS:
			return -stoops * (1.0 + 0.12 * sin(share * TAU * 2.0))
		Snuffing.Stage.RAISES:
			return lerpf(-stoops, lifts * 0.6, smoothstep(0.0, 0.5, share)) * (1.0 - smoothstep(0.6, 1.0, share))
	return 0.0


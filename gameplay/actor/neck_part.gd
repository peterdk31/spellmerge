class_name NeckPart
extends BodyPart
## A neck of a body with several heads (the Bound Three: docs/BOSS-DESIGN.md, "the Braid"), turning about
## where it leaves the shaft, with its head (`HeadPart`) and what else it holds on its end. It leans by the
## cast its body winds up (`leans`), on a spring of its own, so it never jumps; while the body is dazed it
## swings in and knocks against the others; and until its head wakes (`wakes`, a stage of the body's
## entrance) it hangs limp.
##
## Drawn only, as every part.

## What it does in each cast's wind-up and strike (one with no row here: nothing of its own).
@export var leans: Array[NeckLean] = []
## Its spring: how hard it pulls, how much it is damped.
@export var spring: Vector2 = Vector2(170.0, 14.0)
## Dazed: how far it swings to meet the others (degrees), so many knocks a second.
@export var knock: float = 0.0
@export var knocks: float = 1.5
## The stage of the entrance its head wakes in (empty: it is awake), and how far it hangs until then
## (degrees).
@export var wakes: StringName = &""
@export var limp: float = 0.0

## An aim less to the side than this keeps the side it leant to.
const SIDE_FROM: float = 0.15
const SHAKE_RATE_TURN: float = 61.0
## How fast `charge` comes and goes (shares a second).
const CHARGE_RATE: float = 6.0
## How much the knocking dies down to over a long daze, and how fast.
const KNOCK_LEFT: float = 0.45
const KNOCK_DIES: float = 0.9
const LONGEST_STEP: float = 1.0 / 60.0

## How much its head's own cast is under way (0 to 1, eased), and how hard it winds up (0 to 1, by the
## wind-up).
var charge: float = 0.0
var wound: float = 0.0
## Degrees it is turned from its rest by its spring, and how fast.
var turned: float = 0.0
var turning: float = 0.0
var _out: float = 0.0
var _out_speed: float = 0.0
var _side: float = 1.0
var _clock: float = -1.0
var _dazed_for: float = 0.0


## What it does in the cast its body winds up or follows through now (null: nothing of its own).
func lean_for(body: BodyPose) -> NeckLean:
	if body.acting == null:
		return null
	for one: NeckLean in leans:
		if one.cue == body.acting.cue:
			return one
	return null


func show_pose(body: BodyPose) -> void:
	var delta: float = maxf(body.time - _clock, 0.0) if _clock >= 0.0 else 0.0
	var first: bool = _clock < 0.0
	_clock = body.time
	if absf(body.aim.x) > SIDE_FROM:
		_side = signf(body.aim.x)
	var turn: float = 0.0
	var out: float = 0.0
	var one: NeckLean = lean_for(body)
	wound = 0.0
	if one != null:
		var struck: bool = body.struck > 0.0
		var ends: Vector2 = one.strike if struck else one.wind
		var share: float = 1.0 if struck else smoothstep(0.0, 0.55, body.acted)
		turn = (ends.x if _side > 0.0 else ends.y) * share
		out = (one.reach.y if struck else one.reach.x * share)
		if not struck:
			turn += one.shakes * smoothstep(0.3, 1.0, body.acted) * sin(body.time * SHAKE_RATE_TURN + phase * TAU)
			wound = body.acted if one.own else 0.0
	charge = move_toward(charge, 1.0 if one != null and one.own else 0.0, CHARGE_RATE * delta)
	_dazed_for = _dazed_for + delta if body.daze > 0.0 else 0.0
	if body.daze > 0.0 and knock != 0.0:
		var hard: float = lerpf(KNOCK_LEFT, 1.0, exp(-_dazed_for * KNOCK_DIES))
		turn = lerpf(turn, knock * hard * absf(sin(_dazed_for * knocks * PI)), body.daze)
	var asleep: float = 1.0 - body.came(wakes)
	turn = lerpf(turn, limp, smoothstep(0.0, 1.0, asleep))
	if first:
		turned = turn
		_out = out
	_swing(turn, out, delta)
	super.show_pose(body)
	if absf(_out) > 0.05:
		position += (Vector2.UP.rotated(rotation) * _out * _parent_detail).round()


func turned_by(_body: BodyPose) -> float:
	return turned


func _swing(turn: float, out: float, delta: float) -> void:
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, LONGEST_STEP)
		turning += ((turn - turned) * spring.x - turning * spring.y) * dt
		turned += turning * dt
		_out_speed += ((out - _out) * spring.x - _out_speed * spring.y) * dt
		_out += _out_speed * dt
		left -= dt


func forget_phases() -> void:
	super.forget_phases()
	_clock = -1.0
	turning = 0.0
	_out_speed = 0.0

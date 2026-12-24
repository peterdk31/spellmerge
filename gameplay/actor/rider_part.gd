class_name RiderPart
extends BodyPart
## A part that is alive and only sits there (the Castaway's crab): it scuttles a little to and fro on what it
## sits on while its body stands idle, hops as that is hit (`BodyPose.drummed`) or its body strikes, and
## clings on, low, while its body goes or is dazed. All on springs, so it never jumps from place to place.
##
## Drawn only.

## Its hop's spring: how hard it is pulled down, how much it is damped.
const FALLS: Vector2 = Vector2(240.0, 9.0)
const SPRING_STEP: float = 1.0 / 120.0
## Seconds between two walks, the share of that it walks, and how many steps it takes a walk.
const WALKS_EVERY: float = 3.4
const WALKS_FOR: float = 0.24
const STEPS: float = 5.0

## How far to either side it walks (px), and how round what it sits on is: how far down it is there.
@export var scuttles: float = 14.0
@export var drops: float = 5.0
## How hard it hops as what it sits on is hit, and as its body strikes (px a second).
@export var hop: float = 46.0
@export var strike_hop: float = 120.0
## The stage of its body's entrance that throws it up (empty: none does), and how hard (px a second).
@export var thrown_by: StringName = &""
@export var throw: float = 420.0

var _high: float = 0.0
var _high_speed: float = 0.0
var _side: float = 0.0
var _drummed: int = 0
var _struck: float = 0.0
var _last: float = -1.0
var _thrown: bool = true


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var delta: float = clampf(body.time - _last, 0.0, 0.25) if _last >= 0.0 else 0.0
	if _last < 0.0:
		_drummed = body.drummed
	_last = body.time
	if body.drummed != _drummed:
		_drummed = body.drummed
		if _high < 1.0:
			# Sitting: a beam held on its seat knocks it every step, and must not carry it off.
			_high_speed = maxf(_high_speed, hop)
	if body.struck > _struck:
		_high_speed = maxf(_high_speed, strike_hop)
	_struck = body.struck
	if thrown_by != &"":
		var on: bool = body.came(thrown_by) > 0.1
		if on and not _thrown:
			_high_speed = throw
		_thrown = on
	var calm: float = (1.0 - body.going) * (1.0 - body.daze) * (1.0 if body.pose == BodyPose.Pose.IDLE else 0.0)
	_side = lerpf(_side, side_at(body.time + phase * WALKS_EVERY) * calm, 1.0 - exp(-delta * 9.0))
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, SPRING_STEP)
		_high_speed -= (_high * FALLS.x + _high_speed * FALLS.y) * dt
		_high = maxf(_high + _high_speed * dt, 0.0)
		if _high == 0.0:
			_high_speed = maxf(_high_speed, 0.0)
		left -= dt
	var step: float = absf(sin(walked(body.time + phase * WALKS_EVERY) * STEPS * PI)) * calm
	position += Vector2(_side * scuttles, _side * _side * drops - _high - step).round() * _parent_detail


## Where on its walk it is at `seconds` (-1 to 1): it walks to another place, then sits.
static func side_at(seconds: float) -> float:
	var turn: float = floorf(seconds / WALKS_EVERY)
	return lerpf(_place(turn - 1.0), _place(turn), smoothstep(0.0, 1.0, walked(seconds)))


## How far through its walk it is at `seconds` (1: it sits).
static func walked(seconds: float) -> float:
	return minf(fposmod(seconds, WALKS_EVERY) / (WALKS_EVERY * WALKS_FOR), 1.0)


static func _place(turn: float) -> float:
	return sin(turn * 2.4) * (1.0 if fposmod(turn, 3.0) > 0.5 else 0.0)


## How high off its place it hops now (for tests).
func hops() -> float:
	return _high

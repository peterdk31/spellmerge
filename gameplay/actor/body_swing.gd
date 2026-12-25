class_name BodySwing
extends RefCounted
## How a body that is itself the swung weapon goes round with its blow (`BodyGesture.swings`): it turns as its cast's
## staff animation turns the staff (`StaffPoses`), so its head and the blade it draws in the air are at the same place
## at the same time: once round for a scythe, to and fro three times for claws. A `BodyPose` keeps one.
##
## All its angles are degrees from upright, and go on past a whole turn, so nothing ever turns back to count from none.

## A staff's head so far behind the body, the way it swings, comes and takes the body along; farther, the body runs on
## to it.
const WAITS: float = 120.0
## How fast what is left between the body and its staff closes as they go together (shares a second).
const JOINS: float = 34.0
## The fastest it goes round (degrees a second): what a stop held up it makes up for, and never jumps.
const FASTEST: float = 4500.0
## A staff that seems to have gone round this far the way it swings in one step came back a little instead.
const BACK: float = 330.0
## How the body runs on to its staff in the blow's first part: faster and faster.
const RUNS: float = 1.6

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## Where the staff's head points, as the look read it last (NAN: no staff animation plays), and the way its swing goes
## (1 clockwise, -1 back).
var staff: float = NAN
var side: float = 1.0
## The body's turn.
var turn: float = 0.0

var _staff_turn: float = 0.0
var _from: float = 0.0
var _joined: bool = false
## Whether its staff was read off the blow itself last, and whether that just changed.
var _blade: bool = false
var _changed: bool = false


## Its staff points along `heading` (radians) and swings `way`, read off the blow itself (`blade`) or off its staff
## animation, which is a little behind that.
func read(heading: float, way: int, blade: bool) -> void:
	staff = rad_to_deg(wrapf(heading + PI * 0.5, -PI, PI))
	side = -1.0 if way < 0 else 1.0
	_changed = blade != _blade
	_blade = blade


## No staff animation plays.
func lose() -> void:
	staff = NAN


func has_staff() -> bool:
	return not is_nan(staff)


## A body wound up on its staff: how far round that is, the way it came (from upright, the short way).
func wound() -> float:
	_staff_turn = _staff_turn + _turned_since() if _joined else staff
	_joined = true
	return _staff_turn


## The body, wound back at `at`, sets off after its staff, `into` (0 to 1) the last of its wind-up.
func run(at: float, into: float) -> float:
	if _joined:
		_staff_turn += _turned_since()
	else:
		_joined = true
		_from = at
		var ahead: float = fposmod((staff - at) * side, 360.0)
		_staff_turn = at + side * (ahead if ahead < 360.0 - WAITS else ahead - 360.0)
	turn = lerpf(_from, _from + side * maxf((_staff_turn - _from) * side, 0.0), pow(into, RUNS))
	return turn


## The blow itself, `delta` on from the body's turn `at`: with the staff. One that `whirls` goes the one way only: it
## waits for a staff still to come round, and held up by a stop of its hit it goes on round to where its staff is by then.
func ride(at: float, whirls: bool, delta: float) -> float:
	if not _joined:
		_joined = true
		_staff_turn = at + rad_to_deg(angle_difference(deg_to_rad(at), deg_to_rad(staff)))
	# How far off its staff it was, and not how far the staff has gone since: it never trails a fast one.
	# (What lies between where the blow is and where the animation has it closes the same way.)
	var was: float = _staff_turn
	_staff_turn += _swung_since() if whirls else _turned_since()
	var off: float = (at - (_staff_turn if _changed else was)) * exp(-delta * JOINS)
	if whirls and (at - _staff_turn) * side > 0.0:
		turn = at
	else:
		turn = move_toward(at, _staff_turn + off, FASTEST * delta)
	return turn


## It has let go of its staff.
func let_go() -> void:
	_joined = false


func _turned_since() -> float:
	return rad_to_deg(angle_difference(deg_to_rad(_staff_turn), deg_to_rad(staff)))


## The same for one that goes round the one way only.
func _swung_since() -> float:
	var on: float = fposmod(_turned_since() * side, 360.0)
	return side * (on if on < BACK else on - 360.0)

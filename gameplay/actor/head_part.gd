class_name HeadPart
extends BodyPart
## The head of a limb (`LeanPart`, its parent) of a body with several, or of the staff of a body with one
## (every cast is its own then): cut out of the staff's own picture (a region of it), it nods on after its
## staff, glows as it winds up its own cast in place of the flash over the whole body, and gives off its
## motes while its cast lasts and as it wakes. Its eyes are parts on it (`EyesPart`), or the body's face
## rides it (`carries_face`), shut while it sleeps.
##
## Drawn only, as every part.

## Degrees it nods on for each 100 degrees a second its staff turns.
@export var nods: float = 4.0
## The motes it gives off in its own cast (null: none).
@export var burns: MoteSource = null
## How it glows by its cast's wind-up's end (added to its art, times the wind-up's pulse).
@export var glows: Color = Color(0.5, 0.5, 0.5)

## The glow's pulses by the square of the wind-up, and how deep they go.
const PULSES: float = 4.0
const DEEP: float = 0.35
const NOD_MOST: float = 16.0
const AWAKE_FROM: float = 0.35
## Its own cast shows on it from this much of its limb's `charge`.
const BURNS_FROM: float = 0.3
## How fast its glow comes and dies away (shares a second).
const GLOW_RATE: float = 7.0

var _limb: LeanPart = null
var _motes: Node2D = null
## How much its own cast is under way and how hard it winds up: its limb's, or its body's.
var _charge: float = 0.0
var _casts: bool = false
var _wound: float = 0.0
var _glow: float = 0.0
var _clock: float = -1.0
var _asleep: bool = false


func take_rest() -> void:
	super.take_rest()
	_limb = get_parent() as LeanPart


func shows_windup() -> bool:
	return true


## Over 0 from its own cast's wind-up on, until it has let go of it, the most in the cast made now: the wind-up is
## drawn at the `middle` (in its own space) of the head with the most.
func casting() -> float:
	return _charge + (1.0 if _casts else 0.0)


func middle() -> Vector2:
	return offset


## True in its own cast.
func is_fierce() -> bool:
	return _charge > BURNS_FROM


func is_asleep() -> bool:
	return _asleep


func face_sleeps() -> bool:
	return _asleep


func show_pose(body: BodyPose) -> void:
	var delta: float = maxf(body.time - _clock, 0.0) if _clock >= 0.0 else 0.0
	_clock = body.time
	_take_charge(body, delta)
	super.show_pose(body)
	var by: float = _wound * (1.0 - DEEP * (0.5 + 0.5 * cos(_wound * _wound * PULSES * TAU)))
	_glow = move_toward(_glow, by, GLOW_RATE * delta)
	var shown := Color(1.0 + glows.r * _glow, 1.0 + glows.g * _glow, 1.0 + glows.b * _glow)
	if self_modulate != shown:
		self_modulate = shown
	var woken: float = body.came(_limb.wakes) if _limb != null else 1.0
	_asleep = woken < AWAKE_FROM
	var burning: bool = burns != null and (is_fierce() or (woken < 1.0 and not _asleep))
	if burning != (_motes != null):
		_motes = MoteSource.hang(self, burns) if burning else MoteSource.unhang(_motes)


func turned_by(_body: BodyPose) -> float:
	return clampf(-_limb.turning * nods * 0.01, -NOD_MOST, NOD_MOST) if _limb != null else 0.0


func _take_charge(body: BodyPose, delta: float) -> void:
	if _limb != null:
		_charge = _limb.charge
		_casts = _limb.casts
		_wound = _limb.wound
		return
	_casts = body.acting != null
	_charge = move_toward(_charge, 1.0 if body.acting != null else 0.0, LeanPart.CHARGE_RATE * delta)
	_wound = body.acted if body.acting != null and body.struck <= 0.0 else 0.0


func forget_phases() -> void:
	super.forget_phases()
	_clock = -1.0

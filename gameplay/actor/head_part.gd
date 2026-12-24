class_name HeadPart
extends BodyPart
## A head on a neck (`NeckPart`, its parent) of a body with several. It stays level as its neck turns
## (`levels`), nods on after it, and its art shows what it feels, a frame each (`Look`): its own tired look,
## fierce in its own cast, asleep until it wakes, dazed with its body, its eyes shut as it is hit and as it
## blinks. It glows as it winds up its cast, in place of the flash over the whole body, and gives off its
## own motes: `rests` all the time, `burns` from its cast's wind-up on.
##
## Drawn only, as every part.

## Its frames, in this order: it looks right, or left.
enum Look { RIGHT, LEFT, FIERCE_RIGHT, FIERCE_LEFT, DAZED, ASLEEP }

## How much of its neck's turn it takes back (0 to 1).
@export_range(0.0, 1.0, 0.01) var levels: float = 0.7
## Degrees it nods on for each 100 degrees a second its neck turns.
@export var nods: float = 4.0
## The motes it gives off, and those it gives off in its own cast (null: none).
@export var rests: MoteSource = null
@export var burns: MoteSource = null
## How it glows by its cast's wind-up's end (added to its art, times the wind-up's pulse).
@export var glows: Color = Color(0.5, 0.5, 0.5)

## It blinks for so long, every so often (s).
const BLINK: float = 0.12
const BLINKS_EVERY: float = 3.7
## It looks the other way once the body aims this far to the side.
const LOOKS_FROM: float = 0.2
## The glow's pulses by the square of the wind-up, and how deep they go.
const PULSES: float = 4.0
const DEEP: float = 0.35
const NOD_MOST: float = 16.0
const AWAKE_FROM: float = 0.35

var _left: bool = false
var _neck: NeckPart = null
var _motes: Node2D = null
var _burning: bool = false
var _awake: bool = false


func take_rest() -> void:
	super.take_rest()
	_neck = get_parent() as NeckPart


func shows_windup() -> bool:
	return true


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	if absf(body.aim.x) > LOOKS_FROM:
		_left = body.aim.x < 0.0
	var look: Look = look_now(body)
	if frame != look:
		frame = look
	var wound: float = _neck.wound if _neck != null else 0.0
	var by: float = wound * (1.0 - DEEP * (0.5 + 0.5 * cos(wound * wound * PULSES * TAU)))
	var shown := Color(1.0 + glows.r * by, 1.0 + glows.g * by, 1.0 + glows.b * by)
	if self_modulate != shown:
		self_modulate = shown
	_give_off(body)


func turned_by(_body: BodyPose) -> float:
	if _neck == null:
		return 0.0
	return -_neck.turned * levels + clampf(_neck.turning * nods * 0.01, -NOD_MOST, NOD_MOST)


## What it shows now.
func look_now(body: BodyPose) -> Look:
	if not is_awake(body):
		return Look.ASLEEP
	if body.daze > 0.5:
		return Look.DAZED
	if body.hurting or fmod(body.time + phase * BLINKS_EVERY, BLINKS_EVERY) < BLINK:
		return Look.ASLEEP
	var fierce: bool = (_neck != null and _neck.charge > 0.3) or body.pose == BodyPose.Pose.TRANSITION
	if fierce:
		return Look.FIERCE_LEFT if _left else Look.FIERCE_RIGHT
	return Look.LEFT if _left else Look.RIGHT


func is_awake(body: BodyPose) -> bool:
	return _neck == null or body.came(_neck.wakes) >= AWAKE_FROM


func _give_off(body: BodyPose) -> void:
	var burning: bool = _neck != null and _neck.charge > 0.3
	var awake: bool = is_awake(body)
	if burning == _burning and awake == _awake:
		return
	_burning = burning
	_awake = awake
	if _motes != null:
		remove_child(_motes)
		_motes.free()
		_motes = null
	var source: MoteSource = burns if burning and burns != null else rests
	if source == null or not awake:
		return
	_motes = Node2D.new()
	_motes.name = "Motes"
	MoteSource.put(_motes, source, NodePath(".."), true)
	add_child(_motes)


func frame_for(_pose: int) -> int:
	return frame

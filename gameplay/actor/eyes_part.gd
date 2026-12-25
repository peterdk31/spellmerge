class_name EyesPart
extends BodyPart
## The eyes of one head of a body with several (on its `HeadPart`): two frames, open, then narrowed. They
## narrow in their own head's cast only, so they show whose turn it is, and as the body is hurt, dazed,
## changes for good or still sleeps.
## A sheet with more frames looks where its body is about to strike (`gazes`): as a wind-up begins they blink once
## (`shut`), and then they are on the lane before anything else of the body moves, until the cast has left.
##
## Drawn only, as every part.

## The first of its eight frames that look round (right, then clockwise; 0: it has none), and the one with them shut.
@export var gazes: int = 0
@export var shut: int = 0

## Seconds a blink lasts.
const BLINK: float = 0.09

## The way to the other eye, for a gesture they look at each other in (`BodyGesture.eyes_meet`).
@export var meets: Vector2 = Vector2.ZERO
## Its body has come apart: it shuts so many seconds after, and opens again (`BodyPose.parted`).
const FINDS_OUT: Vector2 = Vector2(0.45, 0.8)

## When the wind-up under way began (`BodyPose.time`; below 0: none is).
var _winds_from: float = -1.0
var _head: HeadPart = null


func take_rest() -> void:
	super.take_rest()
	_head = get_parent() as HeadPart


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var narrow: bool = body.daze > 0.5 or body.pose == BodyPose.Pose.HURT or body.pose == BodyPose.Pose.TRANSITION
	if _head != null:
		narrow = narrow or _head.is_fierce() or _head.is_asleep()
	var shown: int = 1 if narrow else 0
	if gazes > 0:
		var meeting: bool = body.acting != null and body.acting.eyes_meet
		var strikes: bool = meeting or body.pose == BodyPose.Pose.WINDUP or body.pose == BodyPose.Pose.CAST
		if not strikes or body.daze > 0.5:
			_winds_from = -1.0
		else:
			_winds_from = body.time if _winds_from < 0.0 else _winds_from
			shown = shut if body.time - _winds_from < BLINK else _gaze(body.aim.angle() - global_rotation)
			if meeting and shown != shut:
				shown = _gaze(meets.angle())
		if body.parted >= FINDS_OUT.x and body.parted < FINDS_OUT.y:
			shown = shut
	if frame != shown:
		frame = shown


## The frame that looks `way` (radians, from its own right).
func _gaze(way: float) -> int:
	return gazes + posmod(roundi(way / (TAU / 8.0)), 8)


func frame_for(_pose: int) -> int:
	return frame

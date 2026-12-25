class_name EyesPart
extends BodyPart
## The eyes of one head of a body with several (on its `HeadPart`): two frames, open, then narrowed. They
## narrow in their own head's cast only, so they show whose turn it is, and as the body is hurt, dazed,
## changes for good or still sleeps.
##
## Drawn only, as every part.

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
	if frame != shown:
		frame = shown


func frame_for(_pose: int) -> int:
	return frame

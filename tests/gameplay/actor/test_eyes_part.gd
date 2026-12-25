extends "res://tests/support/suite.gd"
## The eyes that look where their body strikes (`EyesPart.gazes`): as a wind-up begins they blink, then they are on
## the lane until the cast has left. Eyes with no such frames only open and narrow.
const STEP: float = 1.0 / 60.0
const GAZES: int = 4
const SHUT: int = 3


func _eyes(gazes: int) -> EyesPart:
	var eyes := EyesPart.new()
	eyes.texture = ImageTexture.create_from_image(Image.create_empty(96, 8, false, Image.FORMAT_RGBA8))
	eyes.hframes = 12
	eyes.last_frame = SHUT
	eyes.gazes = gazes
	eyes.shut = SHUT
	root.add_child(own(eyes) as Node)
	return eyes


func _shown(eyes: EyesPart, pose: BodyPose, seconds: float) -> int:
	pose.time += seconds
	eyes.show_pose(pose)
	return eyes.frame


func test_they_blink_then_look_down_the_lane() -> void:
	var eyes: EyesPart = _eyes(GAZES)
	var pose := BodyPose.new()
	check_equal(_shown(eyes, pose, STEP), 0, "open")
	pose.pose = BodyPose.Pose.WINDUP
	for eighth in 8:
		pose.pose = BodyPose.Pose.IDLE
		_shown(eyes, pose, STEP)
		pose.pose = BodyPose.Pose.WINDUP
		pose.aim = Vector2.from_angle(eighth * TAU / 8.0)
		check_equal(_shown(eyes, pose, STEP), SHUT, "a blink first")
		check_equal(_shown(eyes, pose, EyesPart.BLINK + STEP), GAZES + eighth, "then the lane, %d eighths round" % eighth)
	pose.pose = BodyPose.Pose.CAST
	check_equal(_shown(eyes, pose, STEP), GAZES + 7, "still on it as the cast leaves, with no second blink")
	pose.pose = BodyPose.Pose.IDLE
	check_equal(_shown(eyes, pose, STEP), 0, "and open again")


func test_eyes_with_no_such_frames_do_not() -> void:
	var eyes: EyesPart = _eyes(0)
	var pose := BodyPose.new()
	pose.pose = BodyPose.Pose.WINDUP
	check_equal(_shown(eyes, pose, STEP), 0, "open through a wind-up")

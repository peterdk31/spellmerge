extends "res://tests/support/suite.gd"
## A gesture that lands (`BodyGesture.lands`): wherever it is aimed its head lies along the aim as the cast
## leaves and while it follows through, its staff bent back until then, and one cut short strikes nothing.
const STEP: float = 1.0 / 60.0


func _smack() -> BodyGesture:
	var one := BodyGesture.new()
	one.back = 36.0
	one.lands = 0.24
	one.bends = 30.0
	one.follows = 0.5
	return one


## The pose after `ticks` of a wind-up of a second.
func _wound(aim: Vector2, one: BodyGesture, ticks: int) -> BodyPose:
	var pose := BodyPose.new()
	pose.aim = aim.normalized()
	for tick in ticks:
		pose.gesture(one, STEP, (tick + 1) / 60.0)
	return pose


## How far the head's direction is from the aim (degrees).
func _off(pose: BodyPose) -> float:
	return absf(rad_to_deg(angle_difference(deg_to_rad(pose.tipped) - PI * 0.5, pose.aim.angle())))


func test_its_head_lies_along_the_aim_as_the_cast_leaves() -> void:
	for aim: Vector2 in [Vector2(1.0, 0.0), Vector2(-1.0, 0.0), Vector2(1.0, 1.0), Vector2(-0.2, 1.0), Vector2(0.0, 1.0), Vector2(-1.0, -0.6)]:
		var one: BodyGesture = _smack()
		var pose: BodyPose = _wound(aim, one, 45)
		check(_off(pose) > 60.0, "%s: held back before it falls (%.0f degrees off)" % [aim, _off(pose)])
		check(absf(pose.bent) > 20.0, "%s: bent back (%.0f)" % [aim, pose.bent])
		check(is_zero_approx(pose.landed), "%s: not down yet" % aim)
		pose = _wound(aim, one, 58)
		check(_off(pose) < 0.5, "%s: it lies there before the cast leaves (%.1f degrees off)" % [aim, _off(pose)])
		check(pose.landed > 0.99, "%s: and is down" % aim)
		var lies: float = pose.tipped
		for tick in 24:
			pose.aim = pose.aim.rotated(0.1)
			pose.gesture(null, STEP)
			check(absf(pose.tipped - lies) < 0.5, "%s: the floor holds it through its follow-through, wherever it looks" % aim)
		for tick in 120:
			pose.gesture(null, STEP)
		check(absf(pose.tipped) < 1.0 and absf(pose.bent) < 1.0 and is_zero_approx(pose.landed), "%s: and it stands again" % aim)


func test_one_cut_short_falls_on_nothing() -> void:
	var pose: BodyPose = _wound(Vector2.RIGHT, _smack(), 40)
	for tick in 30:
		pose.gesture(null, STEP)
		check(_off(pose) > 60.0, "it only comes upright again")
	check(is_zero_approx(pose.landed), "it was never down")


## Aimed up the picture it ends as it stands, so it is seen to fall away: shorter on the way, whole as it lies.
func test_one_aimed_up_falls_away() -> void:
	var one: BodyGesture = _smack()
	check(_wound(Vector2.UP, one, 52).away > 0.2, "shorter half way down")
	check(_wound(Vector2.UP, one, 60).away < 0.05, "whole as it lies")
	check_equal(_wound(Vector2.RIGHT, one, 52).away, 0.0, "to the side its turn shows it")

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


## One that turns round its hand strikes from there: the hand stays where it is while the body swings over, and the
## body lies in the lane it struck, whoever it aims at by then.
func test_one_that_points_round_its_hand_stays_in_its_lane() -> void:
	var one := BodyGesture.new()
	one.points = true
	one.points_round = Vector2(11.0, -62.0)
	one.follows = 0.5
	var pose: BodyPose = _wound(Vector2(-0.3, 1.0), one, 60)
	check(_off(pose) < 4.0, "it lies along its aim (%.1f degrees off)" % _off(pose))
	check(pose.tips_round.distance_to(one.points_round) < 1.0, "it turns round its hand (%s)" % pose.tips_round)
	var lies: float = pose.tipped
	var farthest: float = 0.0
	for tick in 12:
		pose.aim = pose.aim.rotated(0.2)
		pose.gesture(null, STEP)
		farthest = maxf(farthest, absf(pose.tipped - lies))
	check(farthest < 5.0, "and stays there as its target walks round it (%.1f degrees at most)" % farthest)


func _swat(blow: float) -> BodyGesture:
	var one := BodyGesture.new()
	one.back = 30.0
	one.strike = 60.0
	one.thrust = 12.0
	one.slams = 0.1
	one.blow = blow
	one.jolt = 3.0
	one.follows = 0.3
	return one


## A blow (`BodyGesture.blow`) is there as its cast leaves, jars, is held and comes back slower than it came.
func test_a_blow_is_there_as_the_cast_leaves_and_comes_back_heavily() -> void:
	for side: float in [1.0, -1.0]:
		var pose: BodyPose = _wound(Vector2(side, 0.0), _swat(0.14), 50)
		check(pose.tipped * side < -25.0, "held back until it comes (%.0f)" % pose.tipped)
		check(not pose.is_striking(), "it does not strike yet")
		pose = _wound(Vector2(side, 0.0), _swat(0.14), 59)
		check(pose.is_striking(), "it strikes")
		check(absf(pose.tipped * side - 60.0) < 2.0, "over before the cast leaves (%.0f)" % pose.tipped)
		check(pose.thrown.distance_to(Vector2(12.0 * side, 0.0)) < 1.0, "and out (%s)" % pose.thrown)
		pose.gesture(null, STEP)
		check(pose.quivers > 1.0, "jarred as it lands (%.1f)" % pose.quivers)
		for tick in 17:
			pose.gesture(null, STEP)
			check(pose.tipped * side > 50.0, "held through its follow-through (%.0f)" % pose.tipped)
		var fastest: float = 0.0
		for tick in 180:
			var was: float = pose.tipped
			pose.gesture(null, STEP)
			fastest = maxf(fastest, absf(pose.tipped - was))
		check(fastest < 8.0, "it comes back slowly (%.1f degrees a frame at the most)" % fastest)
		check(absf(pose.tipped) < 1.0 and pose.thrown.length() < 0.5, "and stands again")


## Without one it is thrown over once the cast has left, as what flies on without it is.
func test_one_with_no_blow_is_thrown_over_after() -> void:
	check(_wound(Vector2.RIGHT, _swat(0.0), 59).tipped < -25.0, "still held back as the cast leaves")


## A kick's foot lies along its aim, whichever way that is.
func test_a_kick_goes_foot_first() -> void:
	for aim: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2(0.1, 1.0), Vector2(-1.0, 0.5)]:
		var one: BodyGesture = _swat(0.14)
		one.foot_first = true
		var pose: BodyPose = _wound(aim, one, 59)
		var foot: Vector2 = Vector2.DOWN.rotated(deg_to_rad(pose.tipped))
		check(absf(foot.angle_to(aim)) < 0.05, "%s: its foot points along it (%s)" % [aim, foot])


## A body that is the weapon goes round with its staff the whole way, a stop of its hit and all, and is upright after
## with no turn back.
func test_a_whirl_goes_once_round_with_its_staff() -> void:
	for side: int in [1, -1]:
		var one: BodyGesture = _swat(0.14)
		one.swings = true
		# (As a scythe's: longer than its staff animation goes on.)
		one.follows = 0.4
		var pose := BodyPose.new()
		pose.aim = Vector2.RIGHT
		var heading: float = -PI * 0.5
		for tick in 60:
			pose.swing.read(heading, side, false)
			pose.gesture(one, STEP, (tick + 1) / 60.0)
		var went: float = 0.0
		for tick in 12:
			if tick < 10:
				heading += TAU / 10.0 * side
			pose.swing.read(heading, side, true)
			var was: float = pose.tipped
			if tick == 3 or tick == 4:
				# (A stop of its hit: the body is not stepped, its staff goes on.)
				continue
			pose.gesture(null, STEP)
			went += (pose.tipped - was) * side
			check((pose.tipped - was) * side > -0.01, "it never turns back (%.1f)" % (pose.tipped - was))
		check(went > 290.0, "it goes the whole way round (%.0f degrees)" % went)
		check(_off_upright(pose.tipped) < 8.0, "and ends where its staff does (%.0f off)" % _off_upright(pose.tipped))
		pose.swing.lose()
		var last: float = pose.tipped
		var let_go_at: float = _off_upright(last)
		for tick in 200:
			pose.gesture(null, STEP)
			var turned: float = absf(rad_to_deg(angle_difference(deg_to_rad(last), deg_to_rad(pose.tipped))))
			check(turned < 25.0, "it lets go with no jump (%.1f)" % turned)
			check(_off_upright(pose.tipped) < maxf(let_go_at, 6.0) + 0.5, "nor is it thrown over again (%.0f degrees over)" % _off_upright(pose.tipped))
			last = pose.tipped
		check(absf(pose.tipped) < 1.0, "upright is upright, however often it went round (%.1f)" % pose.tipped)


## With no `back` it is wound up on its staff itself, and follows it to and fro.
func test_a_slash_follows_its_staff_to_and_fro() -> void:
	var one: BodyGesture = _swat(0.0)
	one.back = 0.0
	one.swings = true
	var pose := BodyPose.new()
	pose.aim = Vector2.RIGHT
	for tick in 60:
		pose.swing.read(deg_to_rad(-50.0), 1, false)
		pose.gesture(one, STEP, (tick + 1) / 60.0)
	check(absf(pose.tipped - 40.0) < 4.0, "wound up on its staff (%.0f)" % pose.tipped)
	for tick in 16:
		var heading: float = deg_to_rad(-50.0 * cos(tick / 15.0 * 3.0 * PI))
		pose.swing.read(heading, 1, true)
		pose.gesture(null, STEP)
		var off: float = absf(rad_to_deg(angle_difference(heading, deg_to_rad(pose.tipped) - PI * 0.5)))
		check(off < 12.0, "with it at every step (%.0f degrees off)" % off)


## With no staff to follow (a review, a cast cut short) it strikes as any does.
func test_a_swing_with_no_staff_still_strikes() -> void:
	var one: BodyGesture = _swat(0.14)
	one.swings = true
	check(absf(_wound(Vector2.RIGHT, one, 59).tipped - 60.0) < 2.0, "over to its strike")


func test_a_blow_cut_short_strikes_nothing() -> void:
	var pose: BodyPose = _wound(Vector2.RIGHT, _swat(0.14), 40)
	for tick in 60:
		pose.gesture(null, STEP)
		check(pose.tipped < 15.0 and not pose.is_striking(), "it only comes upright again (%.0f)" % pose.tipped)


## How far from upright `degrees` is, however often it went round.
func _off_upright(degrees: float) -> float:
	return absf(wrapf(degrees, -180.0, 180.0))

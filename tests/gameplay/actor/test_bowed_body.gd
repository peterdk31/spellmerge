extends "res://tests/support/suite.gd"
## A body whose shaft is bowed over (`BowedBody`, `BowedPart`, `CapPart`): it swings round to its aim with no jump, sags
## as it waits and straightens as it is drawn back, and its cap leaves its head, comes down upright over the flame, whose
## light draws in under it, and lands where it came from.

const STEP: float = 1.0 / 60.0
const FLAME := Vector2(-74.0, -69.0)
## The farthest its cap goes in a frame (px).
const MOST_A_FRAME: float = 14.0

var foot: BowedBody
var length: BowedPart
var cap: CapPart
var light: Marker2D
var body: BodyPose


func before_each() -> void:
	var middle := own(Node2D.new()) as Node2D
	root.add_child(middle)
	foot = BowedBody.new()
	foot.breathes = 0.0
	middle.add_child(foot)
	length = BowedPart.new()
	length.bends = 1.0
	length.position = Vector2(0.0, -80.0)
	foot.add_child(length)
	cap = CapPart.new()
	cap.tilt = -20.0
	cap.position = Vector2(-20.0, -60.0)
	length.add_child(cap)
	light = own(Marker2D.new()) as Marker2D
	light.add_to_group(LightSpot.GROUP)
	light.set_meta(LightSpot.REACH, 200.0)
	root.add_child(light)
	light.global_position = FLAME
	body = BodyPose.new()
	body.aim = Vector2.LEFT
	body.snuff_at = FLAME
	_step(1)


func _step(frames: int, seen: Callable = Callable()) -> void:
	for i in frames:
		body.time += STEP
		for part: BodyPart in [foot, length, cap]:
			part.show_pose(body)
		if seen.is_valid():
			seen.call()


func _snuff(stage: Snuffing.Stage, seconds: float, seen: Callable = Callable()) -> void:
	body.snuff_stage = stage
	for i in roundi(seconds / STEP):
		body.snuff_share = float(i) * STEP / seconds
		_step(1, seen)


func test_it_swings_round_to_its_aim_without_a_jump() -> void:
	_step(60)
	check(foot.facing() > 0.95, "its art faces left as it is drawn: %.2f" % foot.facing())
	body.aim = Vector2.RIGHT
	var seen: Array[float] = [foot.facing(), 0.0, 1.0]
	_step(60, func() -> void:
		seen[1] = maxf(seen[1], absf(foot.facing() - seen[0]))
		seen[2] = minf(seen[2], absf(foot.scale.x))
		seen[0] = foot.facing())
	check(foot.facing() < -0.95 and foot.scale.x < 0.0, "it is turned round: %.2f" % foot.facing())
	check(seen[1] < 0.25, "%.2f in a frame at the most" % seen[1])
	check(seen[2] >= BowedBody.HALF * 0.99, "and never narrower than about half: %.2f" % seen[2])


func test_what_leans_on_it_does_not_flip_as_it_turns_over() -> void:
	# (Its head hangs plumb on a shaft that bends, as the Snuffer's does.)
	length.plumb = 0.5
	cap.rights = 20.0
	_step(120)
	body.aim = Vector2.RIGHT
	# (Its art leans with it, so what is seen is the way its own middle leans.)
	var leans: Callable = func() -> float: return (cap.global_transform.basis_xform(Vector2.UP.rotated(deg_to_rad(cap.tilt)))).angle()
	var seen: Array[float] = [leans.call(), 0.0]
	_step(90, func() -> void:
		var now: float = leans.call()
		seen[1] = maxf(seen[1], absf(rad_to_deg(angle_difference(seen[0], now))))
		seen[0] = now)
	check(seen[1] < 9.0, "%.1f degrees in a frame at the most" % seen[1])
	check(cap.global_transform.determinant() < 0.0, "and it has turned over")


func test_it_sags_as_it_waits_and_is_drawn_straight() -> void:
	_step(30)
	var early: float = foot.bend()
	_step(360)
	check(foot.bend() < early - 5.0, "it sags: %.1f from %.1f" % [foot.bend(), early])
	check(length.off() < -5.0, "and its shaft with it: %.1f" % length.off())
	for aim: Vector2 in [Vector2.LEFT, Vector2.RIGHT] as Array[Vector2]:
		body.aim = aim
		body.pose = BodyPose.Pose.WINDUP
		# (`BodyPose` bends it away from its aim.)
		body.bent = -50.0 * signf(aim.x)
		_step(90)
		check(foot.bend() > 30.0, "drawn back aiming %s it straightens: %.1f" % [aim, foot.bend()])


func test_its_cap_goes_over_the_flame_and_home() -> void:
	_step(60)
	var home: Vector2 = cap.global_position
	var far: Array[float] = [0.0]
	var last: Array[Vector2] = [home]
	var watch: Callable = func() -> void:
		far[0] = maxf(far[0], cap.global_position.distance_to(last[0]))
		last[0] = cap.global_position
	_snuff(Snuffing.Stage.LOWERS, 0.8, watch)
	check(foot.bare() > 0.9, "its head is bare")
	check(LightSpot.reach_of(light) < 60.0, "the light has drawn in: %.0f" % LightSpot.reach_of(light))
	_snuff(Snuffing.Stage.COVERS, 1.0, watch)
	check(cap.global_position.distance_to(FLAME + Vector2(0.0, cap.sits)) < 1.0, "it sits over the flame: %s" % cap.global_position)
	check(absf(angle_difference(cap.global_rotation, deg_to_rad(-cap.tilt))) < deg_to_rad(6.0), "upright: %.1f" % rad_to_deg(cap.global_rotation))
	_snuff(Snuffing.Stage.RAISES, 0.6, watch)
	body.snuff_stage = Snuffing.Stage.NONE
	_step(60, watch)
	check(cap.global_position.distance_to(home) < 14.0, "it is home: %s, from %s" % [cap.global_position, home])
	check(far[0] < MOST_A_FRAME, "never a jump: %.1f px in a frame" % far[0])
	check_equal(foot.bare(), 0.0, "its head is covered")
	check_equal(LightSpot.reach_of(light), 200.0, "and what shines there next shines whole")


func test_called_off_the_light_burns_up_again() -> void:
	_snuff(Snuffing.Stage.LOWERS, 0.8)
	_snuff(Snuffing.Stage.RAISES, 0.6)
	body.snuff_stage = Snuffing.Stage.NONE
	_step(30)
	check_equal(LightSpot.reach_of(light), 200.0, "it burns as before")

extends "res://tests/support/suite.gd"
## A body with a canopy (`CanopyBody`): its springs, its phases, its gestures, how it leaves (`FloatingOff`),
## and the gestures that point, stab and dig (`BodyGesture`, `BodyPose.gesture`).
const STEP: float = 1.0 / 60.0

var _pole: BodyPart
var _canopy: CanopyBody
var _pose: BodyPose


func before_each() -> void:
	_pole = own(BodyPart.new()) as BodyPart
	_pole.texture = load("res://content/bosses/castaway/pole@2x.png") as Texture2D
	_pole.goes_along = true
	_canopy = CanopyBody.new()
	_canopy.texture = load("res://content/bosses/castaway/canopy@2x.png") as Texture2D
	_canopy.position = Vector2(0.0, -118.0)
	var shading := ShaderMaterial.new()
	shading.shader = CanopyBody.SHADER
	_canopy.material = shading
	_pole.add_child(_canopy)
	root.add_child(_pole)
	_pose = BodyPose.new()


func _show(ticks: int) -> void:
	for tick in ticks:
		_pose.time += STEP
		_canopy.show_pose(_pose)


func _told(name: StringName) -> Vector4:
	return (_canopy.material as ShaderMaterial).get_shader_parameter(name)


func test_a_gesture_shuts_it_and_it_pops_open_past_its_rest() -> void:
	_show(30)
	var rest: Vector2 = _canopy.ribs()
	var shut := CanopyGesture.new()
	shut.ribs = CanopyBody.SHUT
	shut.furl = 1.5
	_pose.acting = shut
	var last: Vector2 = rest
	var jump: float = 0.0
	for tick in 60:
		_pose.acted = tick / 60.0
		_show(1)
		jump = maxf(jump, _canopy.ribs().distance_to(last))
		last = _canopy.ribs()
	check(_canopy.ribs().distance_to(CanopyBody.SHUT) < 0.1, "wound up it is shut (%s)" % _canopy.ribs())
	_pose.acting = null
	var most: float = 0.0
	for tick in 120:
		_show(1)
		most = maxf(most, _canopy.ribs().x)
		jump = maxf(jump, _canopy.ribs().distance_to(last))
		last = _canopy.ribs()
	check(most > rest.x + 0.02, "let go it pops past its rest (%.2f over %.2f)" % [most, rest.x])
	check(absf(_canopy.ribs().x - rest.x) < 0.02, "and settles")
	check(jump < 0.35, "with no jump (%.2f a frame)" % jump)


func test_at_rest_its_shader_hears_only_its_breath() -> void:
	_show(300)
	var look: Vector4 = _told(&"look")
	var sway: Vector4 = _told(&"sway")
	var changes: int = 0
	var last: Vector4 = _told(&"shape")
	for tick in 60:
		_show(1)
		if _told(&"shape") != last:
			changes += 1
			last = _told(&"shape")
	check(_told(&"look") == look and _told(&"sway") == sway, "it hangs still")
	check(changes < 45, "and breathes by whole steps (%d of 60 frames)" % changes)


func test_a_phase_wears_it_over_time_and_a_snapshot_at_once() -> void:
	_show(1)
	var look := PhaseLook.new()
	look.canopy = CanopyLook.new()
	look.canopy.grown = 1.0
	look.canopy.torn = 0.5
	_canopy.take_phase(look)
	_show(30)
	var half: float = _canopy.worn_now().x
	check(half > 0.1 and half < 0.9, "half a second in it is growing over (%.2f)" % half)
	_show(100)
	check_equal(_canopy.worn_now(), Vector4(1.0, 0.5, 0.0, 0.0), "then it is")
	_canopy.forget_phases()
	check_equal(_canopy.worn_now().x, 0.0, "a body made anew is as its scene says")
	_canopy.take_phase(look, true)
	check_equal(_canopy.worn_now().x, 1.0, "and one from a snapshot is so at once")


func test_it_leans_to_its_aim_while_its_guard_is_up() -> void:
	_pose.aim = Vector2.RIGHT
	_show(120)
	check(_canopy.tipped() > 0.2, "toward its aim (%.2f)" % _canopy.tipped())
	_pose.guard = 0.0
	_show(120)
	check(absf(_canopy.tipped()) < 0.03, "upright with its guard down (%.2f)" % _canopy.tipped())


func test_a_sail_bellies_the_way_it_goes() -> void:
	_canopy.look.sails = true
	_pose.pose = BodyPose.Pose.MOVE
	_pose.drive = Vector2(-1.0, 0.0)
	_show(90)
	check(_canopy.tipped() < -0.5, "laid over before the wind (%.2f)" % _canopy.tipped())


func test_it_spins_up_and_down() -> void:
	var twirl := CanopyGesture.new()
	twirl.spin = 2.0
	_pose.acting = twirl
	_pose.acted = 1.0
	_show(30)
	var before: float = _canopy.turned()
	_show(3)
	check(fposmod(_canopy.turned() - before, TAU) > 0.4, "it spins")
	_pose.acting = null
	_show(60)
	before = _canopy.turned()
	_show(10)
	check(absf(angle_difference(before, _canopy.turned())) < 0.01, "and stands still again")


func test_dying_the_whole_body_floats_off_over_the_edge() -> void:
	_canopy.floats_off = true
	_show(5)
	check(own(_pole.depart()) != null, "its pole goes along: nothing of its own flies")
	var going: PartLeaving = _canopy.depart()
	check(going is FloatingOff, "in its parasol")
	root.add_child(going)
	going.global_position = _canopy.global_position
	var from: float = going.global_position.x
	var boat := going.get_child(0) as Node2D
	var last: float = boat.rotation
	var jump: float = 0.0
	var steps: int = 0
	while going.step(STEP) and steps < 1000:
		jump = maxf(jump, absf(boat.rotation - last))
		last = boat.rotation
		steps += 1
	check(absf(absf(last) - PI) < 0.3, "upside down (%.2f)" % last)
	check(jump < 0.2, "it tips, never jumps (%.2f a frame)" % jump)
	check(absf(going.global_position.x - from) > 600.0, "out of the picture (%.0f px)" % (going.global_position.x - from))
	check(absf(steps * STEP - FloatingOff.SECONDS) < 0.1, "and is over (%.1f s)" % (steps * STEP))
	going.free()


func test_dying_laid_flat_the_swell_is_on_the_floor_and_nothing_jumps() -> void:
	_canopy.floats_off = true
	_pose.aim = Vector2.DOWN
	_show(60)
	_pole.rotation = PI * 0.5
	_show(1)
	var going := own(_canopy.depart()) as FloatingOff
	root.add_child(going)
	going.global_transform = _canopy.global_transform
	going.feet = 30.0
	var before: Vector4 = _told(&"shape")
	going.step(STEP)
	var boat := going.get_child(0) as Node2D
	var canopy := boat.get_child(1) as Sprite2D
	var after: Vector4 = (canopy.material as ShaderMaterial).get_shader_parameter(&"shape")
	check(after.distance_to(before) < 0.02, "its canopy is as it was (%s, %s)" % [before, after])
	check(absf(boat.rotation - PI * 0.5) < 0.05, "and so is its pole (%.2f)" % boat.rotation)
	while going.step(STEP) and absf(boat.rotation) < PI - 0.12:
		pass
	check(absf(going.global_position.y - 30.0) < 25.0, "it floats on the floor it stood on (%.0f)" % going.global_position.y)


func _wind(one: BodyGesture, seconds: float) -> void:
	var ticks: int = roundi(seconds / STEP)
	for tick in ticks:
		_pose.gesture(one, STEP, (tick + 1.0) / ticks)


func test_a_gesture_points_its_head_along_its_aim_and_stabs() -> void:
	var stab := BodyGesture.new()
	stab.points = true
	stab.draw = 14.0
	stab.thrust = 40.0
	stab.follows = 0.3
	for aim: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2(-0.3, 1.0).normalized(), Vector2(0.3, 1.0).normalized()]:
		_pose = BodyPose.new()
		_pose.aim = aim
		_wind(stab, 0.9)
		var head: Vector2 = Vector2.UP.rotated(deg_to_rad(_pose.tipped))
		check(head.dot(aim) > 0.98, "%s: its head points at it (%.0f)" % [aim, _pose.tipped])
		check(absf(_pose.tipped) <= 181.0 and (aim.x == 0.0 or signf(_pose.tipped) == signf(aim.x)), "%s: round by its own side" % aim)
		check(_pose.thrown.dot(aim) < -8.0, "%s: drawn back" % aim)
		var most: float = 0.0
		for tick in 120:
			_pose.gesture(null, STEP)
			most = maxf(most, _pose.thrown.dot(aim))
		check(most > 25.0, "%s: thrown out (%.0f px)" % [aim, most])
		check(_pose.thrown.length() < 0.5 and absf(_pose.tipped) < 0.5, "%s: and it stands again" % aim)


func test_an_aim_past_straight_down_does_not_flip_its_head_round() -> void:
	var stab := BodyGesture.new()
	stab.points = true
	_pose.aim = Vector2(0.1, 1.0).normalized()
	_wind(stab, 0.9)
	var before: float = _pose.tipped
	_pose.aim = Vector2(-0.1, 1.0).normalized()
	for tick in 20:
		_pose.gesture(stab, STEP, 1.0)
	check(absf(_pose.tipped - before) < 30.0, "on by the way it went (%.0f to %.0f)" % [before, _pose.tipped])


func test_a_wind_up_cut_short_stabs_nothing() -> void:
	var stab := BodyGesture.new()
	stab.points = true
	stab.thrust = 40.0
	_pose.aim = Vector2.RIGHT
	for tick in 20:
		_pose.gesture(stab, STEP, tick / 40.0)
	var most: float = 0.0
	for tick in 60:
		_pose.gesture(null, STEP)
		most = maxf(most, _pose.thrown.length())
	check(most < 1.0, "staggered out of it half way, it strikes no one (%.1f px)" % most)


func test_a_gesture_digs_its_foot_in_and_lets_go() -> void:
	var plant := BodyGesture.new()
	plant.digs = 14.0
	_wind(plant, 1.0)
	check(_pose.dug > 13.0, "driven in (%.1f)" % _pose.dug)
	for tick in 120:
		_pose.gesture(null, STEP)
	check_equal(_pose.dug, 0.0, "and out, whole again")


func test_a_stuck_strike_tugs_and_comes_free() -> void:
	var stab := BodyGesture.new()
	stab.thrust = 44.0
	stab.follows = 0.62
	stab.tugs = 2
	var pose := BodyPose.new()
	pose.aim = Vector2.DOWN
	for tick in 30:
		pose.gesture(stab, STEP, 1.0)
	var turns: int = 0
	var last: float = 0.0
	var way: float = 1.0
	var ticks: int = 0
	while ticks < 120:
		pose.gesture(null, STEP, 0.0)
		ticks += 1
		if pose.struck <= 0.0:
			break
		var moved: float = pose.thrown.y - last
		if moved * way < -0.05:
			turns += 1
			way = -way
		last = pose.thrown.y
	check(turns >= 3, "it heaves back and is held, and heaves again (%d turns)" % turns)
	check(absf(ticks * STEP - 0.62) < 0.05, "for as long as it follows through (%.2f s)" % (ticks * STEP))

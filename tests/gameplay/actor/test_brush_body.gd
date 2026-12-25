extends "res://tests/support/suite.gd"
## A body of strands (`BrushBody`), its sweep (`BodySweep`), what it leaves as it dies (`BrushLeaving`,
## `PartToppling`) and the gestures of a layered body (`BodyGesture`, `BodyPose.gesture`).
const STEP: float = 1.0 / 60.0

var _brush: BrushBody
var _pose: BodyPose


func before_each() -> void:
	_brush = own(BrushBody.new()) as BrushBody
	_brush.texture = load("res://content/bosses/old_broom/bristles@2x.png") as Texture2D
	var shading := ShaderMaterial.new()
	shading.shader = load("res://content/bosses/old_broom/bristles.gdshader") as Shader
	_brush.material = shading
	_brush.sweep = BodySweep.new()
	_brush.add_child(_brush.sweep)
	root.add_child(_brush)
	_pose = BodyPose.new()


func _show(ticks: int, moved: Vector2 = Vector2.ZERO) -> void:
	for tick in ticks:
		_pose.time += STEP
		_brush.take_rest()
		_brush.rest_position += moved * STEP
		_brush.show_pose(_pose)


func test_strands_trail_a_body_that_goes_and_come_back_to_rest() -> void:
	_show(10)
	check(_brush.tips().length() < 0.5, "at rest they hang still")
	_pose.going = 1.0
	_show(20, Vector2(300.0, 0.0))
	check(_brush.tips().x < -4.0, "they trail behind it (%s)" % _brush.tips())
	_pose.going = 0.0
	_show(150)
	check(_brush.tips().length() < 0.5, "and settle once it stands (%s)" % _brush.tips())


func test_a_body_put_somewhere_else_at_once_does_not_whip_them() -> void:
	_show(5)
	_brush.rest_position += Vector2(4000.0, 0.0)
	_show(1)
	check(_brush.tips().length() < 0.5, "a body moved at once is no sweep (%s)" % _brush.tips())


func test_the_fire_takes_the_strands_one_by_one_and_heats_its_sweep() -> void:
	var look := PhaseLook.new()
	look.sets_alight = true
	_show(1)
	_brush.take_phase(look)
	_show(30)
	check(_brush.alight() > 0.05 and _brush.alight() < 0.6, "half a second in, some of it burns (%.2f)" % _brush.alight())
	_show(120)
	check(is_equal_approx(_brush.alight(), 1.0) and is_equal_approx(_brush.sweep.heat, 1.0), "then all of it, and its strokes are hot")
	_brush.forget_phases()
	check(_brush.alight() == 0.0, "a body made anew does not burn")
	_brush.take_phase(look, true)
	check(_brush.alight() == 1.0, "and one shown from a snapshot burns at once")


func test_its_light_is_out_until_it_burns() -> void:
	var lamp := own(BodyLamp.new()) as BodyLamp
	var unseen := own(BrushBody.new()) as BrushBody
	unseen.lamp = lamp
	root.add_child(unseen)
	check(lamp.level == 0.0, "out before its look is ever stepped (%.1f)" % lamp.level)


func test_a_hit_in_a_wind_up_shows_on_its_strands() -> void:
	_show(2)
	_pose.pose = BodyPose.Pose.WINDUP
	_pose.progress = 0.5
	_show(5)
	_pose.hurting = true
	_show(1)
	var state: Vector4 = (_brush.material as ShaderMaterial).get_shader_parameter(&"state")
	check(state.w > 0.8, "it goes pale though it still winds up (%.1f)" % state.w)


func test_it_comes_down_once_a_press() -> void:
	_show(30)
	var before: int = _brush.sweep.slams
	_pose.pose = BodyPose.Pose.WALL
	_show(40)
	check(_brush.sweep.slams == before + 1, "held down, it came down once (%d)" % (_brush.sweep.slams - before))
	_pose.pose = BodyPose.Pose.IDLE


func test_dying_it_leaves_its_strands_and_they_are_gone_in_time() -> void:
	_show(2)
	var going: PartLeaving = _brush.depart()
	check(going is BrushLeaving, "its strands come apart")
	root.add_child(going)
	var steps: int = 0
	while going.step(STEP) and steps < 1000:
		steps += 1
	check(absf(steps * STEP - BrushLeaving.SECONDS) < 0.1, "over in its seconds (%.2f)" % (steps * STEP))
	going.free()


func test_a_tall_part_topples_to_the_side_it_leaned_and_lies() -> void:
	var post := own(BodyPart.new()) as BodyPart
	post.texture = _brush.texture
	check(post.depart() == null, "a part flies off unless it is said to topple")
	post.topples = 30.0
	var going: PartLeaving = post.depart()
	root.add_child(going)
	going.rotation = -0.05
	var last: float = going.rotation
	var jump: float = 0.0
	var steps: int = 0
	while going.step(STEP) and steps < 1000:
		jump = maxf(jump, absf(going.rotation - last))
		last = going.rotation
		steps += 1
	check(is_equal_approx(last, -PI * 0.5), "it lies on the side it leaned to (%.2f)" % last)
	check(jump < 0.25, "it falls, never jumps (%.2f a frame)" % jump)
	check(is_equal_approx(going.global_position.y, 30.0), "on the floor (%.1f)" % going.global_position.y)
	check(steps < 400, "and is gone in time (%d)" % steps)
	going.free()


func test_what_hangs_from_a_toppling_part_goes_down_with_it() -> void:
	var post := own(BodyPart.new()) as BodyPart
	post.texture = _brush.texture
	post.topples = 0.0
	var head := BodyPart.new()
	head.texture = _brush.texture
	head.last_texture = GradientTexture1D.new()
	head.goes_along = true
	head.position = Vector2(3.0, -20.0)
	var loose := BodyPart.new()
	loose.texture = _brush.texture
	post.add_child(head)
	post.add_child(loose)
	var going: PartLeaving = own(post.depart()) as PartLeaving
	check_equal(going.get_child_count(), 1, "only the part that says so")
	var copy := going.get_child(0) as Sprite2D
	check_equal(copy.position, head.position, "where it hung")
	check(copy.texture == head.last_texture, "in the art it goes in")


func test_a_gesture_tips_back_strikes_through_and_lets_go() -> void:
	var flick := BodyGesture.new()
	flick.back = 12.0
	flick.strike = 10.0
	flick.lift = 4.0
	_pose.aim = Vector2.RIGHT
	var last: float = 0.0
	var jump: float = 0.0
	for tick in 48:
		_pose.progress = tick / 48.0
		_pose.gesture(flick, STEP)
		jump = maxf(jump, absf(_pose.tipped - last))
		last = _pose.tipped
	check(_pose.tipped < -8.0 and _pose.lifted > 2.0, "wound up it is tipped back and raised (%.1f, %.1f)" % [_pose.tipped, _pose.lifted])
	_pose.progress = 0.0
	var most: float = 0.0
	for tick in 120:
		_pose.gesture(null, STEP)
		most = maxf(most, _pose.tipped)
		jump = maxf(jump, absf(_pose.tipped - last))
		last = _pose.tipped
	check(most > 5.0, "the cast throws it over (%.1f)" % most)
	check(absf(_pose.tipped) < 0.2 and absf(_pose.lifted) < 0.2, "and it comes to rest")
	check(jump < 4.0, "with no jump (%.1f degrees a frame)" % jump)

extends "res://tests/support/suite.gd"
## How a player's staff moves (docs/milestones/player-looks.md): drawn no further from its hand and no
## further turned from its aim than `StaffMotion` says, whatever happens at once (control stays
## honest); nothing jumps when states cross (a hit in a dash, a down in a cast, an animation
## broken off, a revive in the fall); a blow throws it the way it went and is marked on the side it
## came from; the wrap's ends trail and never stretch; every mark ends.
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const FRAME: float = 1.0 / 60.0
## The most a drawn staff may go (px) and turn (radians) in one frame, in no animation of a spell.
const STEP_MOST: float = 2.5
const TURN_MOST: float = 0.3

var _world: WizardFixture


func before_each() -> void:
	_world = WizardFixture.new(root, true)


func after_each() -> void:
	_world.free_all()


## `count` drawn frames of the world.
func _frames(count: int) -> void:
	for i in count:
		_world.frames.tick(FRAME)
		_world.fake.step(FRAME)
		for body in _world.wizards:
			body.step(FRAME)
			body.set_local_place(body.position + body.velocity * FRAME)
		_world.projectiles.step(FRAME)
		_world.combat.step(FRAME)


## The wizard under test, aiming right.
func _staff() -> Actor:
	var body: Actor = _world.wizard(0, Vector2(100.0, 100.0))
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	return body


func _sprite(body: Actor) -> Sprite2D:
	return body.get_node(^"Sprite") as Sprite2D


## The way the drawn staff points: its column's, and its turn on top.
func _points(body: Actor) -> float:
	return _sprite(body).frame_coords.x * TAU / StaffLook.DIRECTIONS + _sprite(body).rotation


## `count` frames, none of which moves the drawn staff or turns it more than a frame may.
func _smooth_frames(body: Actor, count: int, what: String) -> void:
	for i in count:
		var at: Vector2 = _sprite(body).position
		var way: float = _points(body)
		var light: Color = _sprite(body).modulate
		_frames(1)
		var went: float = _sprite(body).position.distance_to(at)
		var turned: float = absf(angle_difference(way, _points(body)))
		check(went <= STEP_MOST, "%s, frame %d: it goes on, never jumps (%.2f px)" % [what, i, went])
		check(turned <= TURN_MOST, "%s, frame %d: it turns, never jumps (%.2f rad)" % [what, i, turned])
		var now: Color = _sprite(body).modulate
		check(absf(now.a - light.a) < 0.35 and absf(now.r - light.r) < 0.12, "%s, frame %d: it fades, never pops (%s, %s)" % [what, i, light, now])


func test_everything_at_once_never_takes_it_further_than_its_limits() -> void:
	var motion := StaffMotion.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var furthest: float = 0.0
	for i in 4000:
		var way: Vector2 = Vector2.from_angle(rng.randf() * TAU)
		match rng.randi() % 5:
			0: motion.kicked(way, 1.0)
			1: motion.struck(Vector2.from_angle(rng.randf() * TAU), 1.0, way)
			2: motion.turned(rng.randf_range(-PI, PI))
			3: motion.bumped(rng.randf_range(-1.0, 1.0))
			4: motion.cough()
		motion.step(FRAME, way, Vector2.from_angle(rng.randf() * TAU) * 300.0, 1.0, false, i % 200 < 100, i % 300 < 100, 0.0)
		furthest = maxf(furthest, motion.place.length())
		if motion.place.length() > StaffMotion.PLACE_MOST + 0.001 or absf(motion.tilt) > StaffMotion.TILT_MOST + 0.001 or absf(motion.tall) > StaffMotion.TALL_MOST + 0.001:
			check(false, "step %d: at %s, tilted %.2f, stretched %.2f" % [i, motion.place, motion.tilt, motion.tall])
			return
	check(furthest > StaffMotion.PLACE_MOST * 0.9, "and it was thrown to its limit (%.1f px)" % furthest)


func test_the_limit_is_half_the_hurt_circle() -> void:
	var body: Actor = _world.wizard(0)
	check(StaffMotion.PLACE_MOST <= body.hurtbox.radius * 0.5, "what is hit is under what is drawn")


func test_the_drawn_staff_keeps_to_the_limits_through_a_fight() -> void:
	var body: Actor = _staff()
	var foe: Actor = _world.wizard(1, Vector2(60.0, 100.0))
	for i in 240:
		_world.input.send_virtual_aim(0, Vector2.from_angle(float(i / 7) * 1.1))
		_world.hold(0, &"move_right", 1.0 if i / 20 % 2 == 0 else 0.0)
		_world.hold(0, &"move_left", 1.0 if i / 20 % 2 == 1 else 0.0)
		if i % 23 == 0:
			body.damaged.emit(foe.id, 30.0, &"")
		if i % 11 == 0:
			_world.bus.cast_fizzled.emit(body.id, 0)
		_frames(1)
		var off: float = _sprite(body).position.distance_to(body.hand_offset)
		check(off <= StaffMotion.PLACE_MOST + 0.001, "frame %d: %.2f px from the hand" % [i, off])
		check(absf(_sprite(body).rotation) <= StaffMotion.TILT_MOST + 0.001, "frame %d: turned %.2f" % [i, _sprite(body).rotation])


func test_an_animation_true_to_its_point_has_none_of_it() -> void:
	var motion := StaffMotion.new()
	motion.struck(Vector2.RIGHT, 1.0, Vector2.UP)
	motion.step(FRAME, Vector2.UP, Vector2(90.0, 0.0), 0.0, false, true, false, 0.0)
	check_equal(motion.tilt, 0.0, "no tilt")
	check_equal(motion.tall, 0.0, "no stretch")
	check(absf(motion.place.x) < 0.001 and absf(motion.place.y) <= StaffMotion.BOB_IDLE, "its hover alone: %s" % motion.place)


func test_a_stop_a_start_and_a_hit_are_smooth() -> void:
	var body: Actor = _staff()
	var foe: Actor = _world.wizard(1, Vector2(60.0, 100.0))
	_frames(5)
	_world.hold(0, &"move_right")
	_smooth_frames(body, 20, "a start")
	check(_sprite(body).rotation > 0.01, "walking right it leans into it")
	body.damaged.emit(foe.id, 30.0, &"")
	_smooth_frames(body, 20, "a hit in the walk")
	_world.release(0, &"move_right")
	_smooth_frames(body, 40, "a stop")


func test_a_hit_in_a_dash_is_smooth() -> void:
	var body: Actor = _staff()
	var foe: Actor = _world.wizard(1, Vector2(160.0, 100.0))
	_frames(5)
	_world.bus.caster_move_requested.emit(body.caster_number(), &"dash", Vector2(55.0, 0.0), 0.25, SpellTag.make(body.id, 0, 0, 0))
	_smooth_frames(body, 6, "a dash")
	check(body.mover.is_moving(), "in the dash")
	body.damaged.emit(foe.id, 30.0, &"")
	_smooth_frames(body, 40, "a hit in it and its end")


func test_a_down_in_a_swing_and_a_revive_in_the_fall_are_smooth() -> void:
	var body: Actor = _staff()
	_world.wizard(1, Vector2(300.0, 100.0))
	_world.input.send_virtual_aim(0, Vector2.UP)
	_world.fake.staff_poses[body.id] = [Vector2.UP, Vector3(0.0, 3.0, 0.0)]
	_frames(20)
	_world.fake.staff_poses.erase(body.id)
	_world.hurt(body, body.health.max_health)
	_smooth_frames(body, 9, "the fall")
	check(body.is_down(), "it is down")
	WizardFixture.downed(body).revive(1)
	_smooth_frames(body, 40, "a revive in the fall")
	check(not body.is_down(), "it is up")
	check(_sprite(body).position.distance_to(body.hand_offset) <= StaffMotion.PLACE_MOST, "back on its hand")
	_world.hurt(body, body.health.max_health)
	_smooth_frames(body, 60, "down again to the floor")
	WizardFixture.downed(body).revive(1)
	_smooth_frames(body, 60, "and up from it")


func test_an_animation_broken_off_goes_back_from_where_it_was() -> void:
	var body: Actor = _staff()
	_frames(5)
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3(0.0, 3.0, -2.0)]
	_frames(10)
	_world.fake.staff_poses.erase(body.id)
	_smooth_frames(body, 30, "broken off")


## A strike on a point far off (and turned from the aim) broken off by a dash: home in FORM_OFF, never at once.
func test_a_strike_broken_off_comes_home_from_the_point_it_struck() -> void:
	var body: Actor = _staff()
	_frames(5)
	# Landed: its tip 60 px off, along its own way.
	_world.fake.staff_poses[body.id] = [Vector2.DOWN, Vector3.ZERO, 0.0, 0.0, &"", Color.WHITE, 1.0, Vector2(0.0, 60.0)]
	_frames(3)
	var struck: float = _sprite(body).position.distance_to(body.hand_offset)
	check(struck > 20.0, "far from the hand as it strikes (%.1f px)" % struck)
	_world.fake.staff_poses.erase(body.id)
	for i in 7:
		var at: Vector2 = _sprite(body).position
		var way: float = _points(body)
		_frames(1)
		check(_sprite(body).position.distance_to(at) < struck * 0.4, "frame %d: %.1f px of %.1f" % [i, _sprite(body).position.distance_to(at), struck])
		check(absf(angle_difference(way, _points(body))) < PI * 0.5 * 0.4, "frame %d: it turns back" % i)
	check(_sprite(body).position.distance_to(body.hand_offset) <= StaffMotion.PLACE_MOST, "home")


## A friend's hold lights it a little; revived, let go or downed anew its light never drops at once.
func test_a_hold_and_a_revive_never_drop_its_light() -> void:
	var body: Actor = _staff()
	_world.wizard(1, Vector2(300.0, 100.0))
	_frames(5)
	_world.hurt(body, body.health.max_health)
	_frames(40)
	var dark: float = _sprite(body).modulate.r
	for i in 30:
		_world.bus.revive_progress.emit(0, float(i) / 30.0)
		_smooth_frames(body, 1, "a hold")
	check(_sprite(body).modulate.r > dark + 0.1, "it lights up in a friend's hold")
	_world.bus.revive_progress.emit(0, 0.0)
	_smooth_frames(body, 30, "the hold let go")
	check(absf(_sprite(body).modulate.r - dark) < 0.01, "dark again")
	for i in 30:
		_world.bus.revive_progress.emit(0, float(i) / 30.0)
		_frames(1)
	WizardFixture.downed(body).revive(1)
	_smooth_frames(body, 8, "revived")
	_world.hurt(body, body.health.max_health)
	_smooth_frames(body, 40, "and down again")


func test_what_fades_with_a_fall_never_comes_back_in_its_bounce() -> void:
	var motion := StaffMotion.new()
	motion.lie(true, 0.0)
	var last: float = 0.0
	var bounced: bool = false
	for i in 40:
		var fell: float = motion.fallen
		motion.step(FRAME, Vector2.RIGHT, Vector2.ZERO, 1.0, false, false, false, 0.0)
		bounced = bounced or motion.fallen < fell
		check(motion.down_share >= last, "step %d: the light only goes" % i)
		last = motion.down_share
	check(bounced, "though the staff bounced")
	check_equal(motion.fallen, 1.0, "it lies")
	check_equal(last, 1.0, "and is dark")


func test_a_blow_throws_it_the_way_it_went() -> void:
	for push: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var still := StaffMotion.new()
		var hit := StaffMotion.new()
		hit.struck(push, 1.0, Vector2.RIGHT)
		for i in 4:
			still.step(FRAME, Vector2.RIGHT, Vector2.ZERO, 1.0, false, false, false, 0.0)
			hit.step(FRAME, Vector2.RIGHT, Vector2.ZERO, 1.0, false, false, false, 0.0)
		check((hit.place - still.place).dot(push) > 1.0, "pushed %s: %s" % [push, hit.place - still.place])


func test_a_blow_is_marked_and_the_mark_ends() -> void:
	var body: Actor = _staff()
	var foe: Actor = _world.wizard(1, Vector2(60.0, 100.0))
	_frames(3)
	var marks: StaffMarks = null
	for child in body.get_children():
		if child is StaffMarks:
			marks = child as StaffMarks
	check(marks != null and not marks.is_playing(), "nothing at rest")
	body.damaged.emit(foe.id, 12.0, &"")
	check(marks.is_playing(), "a blow shows")
	check(absf(angle_difference(marks._blow_angle, PI)) < 0.01, "on the left, where the foe stands")
	_frames(ceili(StaffMarks.BLOW_TIME * 60.0) + 1)
	check(not marks.is_playing(), "and is gone")
	body.damaged.emit(-1, 12.0, &"")
	check(not marks.is_playing(), "a blow from nobody has no side")


func test_a_press_it_cannot_pay_coughs_once_for_its_own_body() -> void:
	var body: Actor = _staff()
	var other: Actor = _world.wizard(1, Vector2(300.0, 100.0))
	_frames(3)
	var motion: StaffMotion = WizardFixture.look(body)._motion
	_world.bus.cast_fizzled.emit(other.id, 0)
	check_equal(motion.cough_left, 0.0, "not for another's")
	_world.bus.cast_fizzled.emit(body.id, 0)
	check(motion.cough_left > 0.0, "it coughs")
	_frames(5)
	var left: float = motion.cough_left
	_world.bus.cast_fizzled.emit(body.id, 0)
	check_equal(motion.cough_left, left, "a held button does not start it over")
	_frames(30)
	check_equal(motion.cough_left, 0.0, "and it ends")


func test_low_health_and_an_empty_body_show_and_go() -> void:
	var body: Actor = _staff()
	var motion: StaffMotion = WizardFixture.look(body)._motion
	_frames(30)
	check_equal(motion.weak, 0.0, "well")
	body.health.health = body.health.max_health * 0.2
	_frames(40)
	check_equal(motion.weak, 1.0, "weak")
	check(body.get_node(^"Face").get(&"lids") as float < 1.0, "its eyes heavy")
	body.health.health = body.health.max_health
	_frames(40)
	check_equal(motion.weak, 0.0, "well again")


func test_the_wraps_ends_trail_and_never_stretch() -> void:
	var tassel := StaffTassel.new()
	root.add_child(tassel)
	var knot := Vector2(100.0, 100.0)
	var longest: float = StaffTassel.LINK[0] * float(StaffTassel.POINTS - 1)
	for i in 60:
		tassel.step(FRAME, knot, 120.0, knot, 1.0)
	check(absf(tassel.end_offset().x) < 3.0 and tassel.end_offset().y > longest * 0.8, "still it hangs: %s" % tassel.end_offset())
	for i in 30:
		knot.x += 1.5
		tassel.step(FRAME, knot, 120.0, knot, 1.0)
		check(tassel.reach() <= longest + 1.6, "it never stretches (%.1f)" % tassel.reach())
	check(tassel.end_offset().x < -3.0, "going right it trails left: %s" % tassel.end_offset())
	knot += Vector2(400.0, 0.0)
	tassel.step(FRAME, knot, 520.0, knot, 1.0)
	check(tassel.reach() <= longest + 1.6, "a jump takes it along")
	tassel.step(FRAME, knot, 120.0, knot, 0.0)
	check(not tassel.visible, "and a staff in a form has none")
	tassel.free()

extends "res://tests/support/suite.gd"
## How a player's staff moves (docs/milestones/player-looks.md): drawn no further from its hand and no
## further turned from its aim than `PlayerMotion` says, whatever happens at once (control stays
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
		var size: Vector2 = _sprite(body).scale
		_frames(1)
		var went: float = _sprite(body).position.distance_to(at)
		var turned: float = absf(angle_difference(way, _points(body)))
		check(went <= STEP_MOST, "%s, frame %d: it goes on, never jumps (%.2f px)" % [what, i, went])
		check(turned <= TURN_MOST, "%s, frame %d: it turns, never jumps (%.2f rad)" % [what, i, turned])
		var grew: Vector2 = (_sprite(body).scale / size - Vector2.ONE).abs()
		check(maxf(grew.x, grew.y) < 0.35, "%s, frame %d: it stretches, never snaps (%s)" % [what, i, grew])
		var now: Color = _sprite(body).modulate
		check(absf(now.a - light.a) < 0.35 and absf(now.r - light.r) < 0.12, "%s, frame %d: it fades, never pops (%s, %s)" % [what, i, light, now])


func test_everything_at_once_never_takes_it_further_than_its_limits() -> void:
	var motion := PlayerMotion.new()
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
		if motion.place.length() > PlayerMotion.PLACE_MOST + 0.001 or absf(motion.tilt) > PlayerMotion.TILT_MOST + 0.001 or absf(motion.long) > PlayerMotion.LONG_MOST + 0.001:
			check(false, "step %d: at %s, tilted %.2f, stretched %.2f" % [i, motion.place, motion.tilt, motion.long])
			return
	check(furthest > PlayerMotion.PLACE_MOST * 0.9, "and it was thrown to its limit (%.1f px)" % furthest)


func test_the_limit_is_half_the_hurt_circle() -> void:
	var body: Actor = _world.wizard(0)
	check(PlayerMotion.PLACE_MOST <= body.hurtbox.radius * 0.5, "what is hit is under what is drawn")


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
		check(off <= PlayerMotion.PLACE_MOST + 0.001, "frame %d: %.2f px from the hand" % [i, off])
		check(absf(_sprite(body).rotation) <= PlayerMotion.TILT_MOST + 0.001, "frame %d: turned %.2f" % [i, _sprite(body).rotation])


func test_an_animation_true_to_its_point_has_none_of_it() -> void:
	var motion := PlayerMotion.new()
	motion.struck(Vector2.RIGHT, 1.0, Vector2.UP)
	motion.step(FRAME, Vector2.UP, Vector2(90.0, 0.0), 0.0, false, true, false, 0.0)
	check_equal(motion.tilt, 0.0, "no tilt")
	check_equal(motion.long, 0.0, "no stretch")
	check(absf(motion.place.x) < 0.001 and absf(motion.place.y) <= PlayerMotion.BOB_IDLE, "its hover alone: %s" % motion.place)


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
	check(_sprite(body).position.distance_to(body.hand_offset) <= PlayerMotion.PLACE_MOST, "back on its hand")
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
	check(_sprite(body).position.distance_to(body.hand_offset) <= PlayerMotion.PLACE_MOST, "home")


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
	var motion := PlayerMotion.new()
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
		var still := PlayerMotion.new()
		var hit := PlayerMotion.new()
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
	check(marks != null and not marks.playing, "nothing at rest")
	body.damaged.emit(foe.id, 12.0, &"")
	check(marks.playing, "a blow shows")
	check(absf(angle_difference(marks._blow_angle, PI)) < 0.01, "on the left, where the foe stands")
	_frames(ceili(StaffMarks.BLOW_TIME * 60.0) + 1)
	check(not marks.playing, "and is gone")
	body.damaged.emit(-1, 12.0, &"")
	check(not marks.playing, "a blow from nobody has no side")


func test_a_press_it_cannot_pay_coughs_once_for_its_own_body() -> void:
	var body: Actor = _staff()
	var other: Actor = _world.wizard(1, Vector2(300.0, 100.0))
	_frames(3)
	var motion: PlayerMotion = WizardFixture.look(body)._motion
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
	var motion: PlayerMotion = WizardFixture.look(body)._motion
	_frames(30)
	check_equal(motion.weak, 0.0, "well")
	body.health.health = body.health.max_health * 0.2
	_frames(40)
	check_equal(motion.weak, 1.0, "weak")
	check(body.get_node(^"Face").get(&"lids") as float < 1.0, "its eyes heavy")
	body.health.health = body.health.max_health
	_frames(40)
	check_equal(motion.weak, 0.0, "well again")


func test_the_wraps_ends_trail_and_rest() -> void:
	var tassel := StaffTassel.new()
	root.add_child(tassel)
	var knot := Vector2(0.0, -10.0)
	tassel.step(FRAME, knot, Vector2.ZERO, 1.0)
	check(tassel.is_asleep(), "still it hangs, and costs nothing")
	var length: float = StaffTassel.UPPER + StaffTassel.LOWER
	for i in 40:
		tassel.step(FRAME, knot, Vector2(90.0, 0.0), 1.0)
		check(tassel.end_offset().length() <= length + 0.01, "it never stretches")
	check(tassel.end_offset().x < -3.0, "going right it trails left: %s" % tassel.end_offset())
	var swung: float = -100.0
	for i in 240:
		tassel.step(FRAME, knot, Vector2.ZERO, 1.0)
		swung = maxf(swung, tassel.end_offset().x)
	check(swung > 0.5, "as it stops it swings on: %.1f px" % swung)
	check(tassel.is_asleep(), "and rests")
	check(tassel.end_offset().is_equal_approx(Vector2(0.0, length)), "hanging")
	tassel.step(FRAME, knot, Vector2.ZERO, 0.0)
	check(not tassel.visible, "and a staff in a form has none")
	tassel.free()


func test_a_standing_staffs_springs_come_to_rest() -> void:
	var motion := PlayerMotion.new()
	motion.kicked(Vector2.RIGHT, 1.0)
	motion.struck(Vector2.UP, 1.0, Vector2.RIGHT)
	for i in 180:
		motion.step(FRAME, Vector2.RIGHT, Vector2.ZERO, 1.0, false, false, false, 0.0)
	check(motion._asleep, "nothing to step while it stands")
	motion.turned(0.4)
	motion.step(FRAME, Vector2.RIGHT, Vector2.ZERO, 1.0, false, false, false, 0.0)
	check(motion.tilt < -0.2, "a turn wakes it: %.2f" % motion.tilt)


func test_a_hard_stop_swings_past_and_skids_once_and_a_soft_one_does_not() -> void:
	var motion := PlayerMotion.new()
	var skids: int = 0
	for i in 30:
		motion.step(FRAME, Vector2.RIGHT, Vector2(90.0, 0.0), 1.0, false, false, false, 0.0)
		skids += 1 if motion.skidded != Vector2.ZERO else 0
	check_equal(skids, 0, "a start does not skid")
	var most: float = 0.0
	var least: float = 0.0
	for i in 60:
		motion.step(FRAME, Vector2.RIGHT, Vector2.ZERO, 1.0, false, false, false, 0.0)
		if motion.skidded != Vector2.ZERO:
			skids += 1
			check(motion.skidded.x > 0.5, "on the way it went: %s" % motion.skidded)
		most = maxf(most, motion.tilt)
		least = minf(least, motion.tilt)
	check_equal(skids, 1, "a hard stop skids once")
	check(most > 0.25 and least < -0.05, "its head swings on, and back past its rest: %.2f, %.2f" % [most, least])
	motion = PlayerMotion.new()
	for i in 90:
		motion.step(FRAME, Vector2.RIGHT, Vector2(90.0 * (1.0 - float(i) / 90.0), 0.0), 1.0, false, false, false, 0.0)
		check(motion.skidded == Vector2.ZERO, "slowing down gently it does not (%d)" % i)


func test_each_staffs_joy_is_its_own_and_ends_where_it_began() -> void:
	var seen: Array[int] = []
	for style in PlayerMotion.CHEERS.size():
		var motion := PlayerMotion.new()
		motion.cheer(style)
		var hops: int = 0
		var highest: float = 0.0
		var last_spin: float = 0.0
		for i in 150:
			motion.step(FRAME, Vector2.RIGHT, Vector2.ZERO, 1.0, false, false, false, 0.0)
			hops += 1 if motion.hopped else 0
			highest = minf(highest, motion.place.y)
			check(absf(angle_difference(last_spin, motion.spin)) < 0.6, "style %d, frame %d: it spins, never jumps" % [style, i])
			last_spin = motion.spin
		check(highest < -5.0, "style %d hops (%.1f px)" % [style, highest])
		check_equal(motion.spin, 0.0, "it ends the way it pointed")
		check(motion.place.length() <= PlayerMotion.PLACE_MOST, "on its hand")
		seen.append(hops)
	check_equal(seen, [3, 2, 2, 4] as Array[int], "each its own")


## The grains are a fixed pool: a flood of them takes the oldest one's place, and every one ends.
func test_the_marks_are_one_fixed_pool_and_all_end() -> void:
	var marks := StaffMarks.new()
	root.add_child(marks)
	marks.dress(Color.WHITE, Vector2.ZERO)
	for i in 10:
		marks.ring(Vector2.ZERO)
		marks.sparks(Vector2.ZERO, Vector2.ZERO)
		marks.skid(Vector2.ZERO, Vector2.RIGHT)
	check_equal(marks._at.size(), StaffMarks.GRAINS, "never more")
	for i in 61:
		marks.step(FRAME, Vector2.ZERO)
	check(not marks.playing, "all over within a second")
	marks.free()


## A staff at rest is only hovered (`StaffLook._hover`): drawn just as the whole step draws it, and anything ends it.
func test_a_staff_at_rest_only_hovers_and_anything_wakes_it() -> void:
	var body: Actor = _staff()
	var foe: Actor = _world.wizard(1, Vector2(60.0, 100.0))
	var look: StaffLook = WizardFixture.look(body)
	_frames(60)
	check(look._resting, "it rests")
	var sprite: Sprite2D = _sprite(body)
	var face: Face = body.get_node(^"Face") as Face
	var shown := func() -> Array:
		return [sprite.position, sprite.rotation, sprite.scale, sprite.skew, sprite.modulate, sprite.frame_coords, face.body_offset, face.modulate, face.lids, look._tassel.position, look._tassel.rotation, look._tassel.visible]
	for i in 30:
		_frames(1)
		check(look._resting, "it rests on")
		var hovered: Array = shown.call()
		# The whole step at the same moment.
		look._resting = false
		look.step(0.0)
		var whole: Array = shown.call()
		for at in whole.size():
			var same: bool = hovered[at].is_equal_approx(whole[at]) if hovered[at] is Vector2 or hovered[at] is Color else hovered[at] == whole[at]
			check(same, "frame %d, %d: as the whole step draws it (%s, %s)" % [i, at, hovered[at], whole[at]])
	var wakes: Dictionary[String, Callable] = {
		"a blow": func() -> void: body.damaged.emit(foe.id, 12.0, &""),
		"a cough": func() -> void: _world.bus.cast_fizzled.emit(body.id, 0),
		"a thing taken": func() -> void: _world.bus.item_picked_up.emit(body.id, &"relic", &"x", Vector2.ZERO),
		"a win": func() -> void: _world.bus.run_ended.emit(true),
		"a turn": func() -> void: _world.input.send_virtual_aim(0, Vector2.UP),
		"a guard": func() -> void: body.health.protect(0.3),
		"low health": func() -> void: body.health.health = body.health.max_health * 0.2,
		"another staff": func() -> void: body.caster._show(1),
		"a step": func() -> void: _world.hold(0, &"move_right"),
	}
	for what in wakes:
		wakes[what].call()
		_frames(2)
		check(not look._resting, "%s wakes it" % what)
		_world.release(0, &"move_right")
		body.health.health = body.health.max_health
		_frames(240)
		check(look._resting, "and after %s it rests again" % what)


## One dash a frame or two after another, the same way and others: its stretch runs on from the first one's.
func test_a_dash_right_after_another_is_smooth() -> void:
	var body: Actor = _staff()
	_frames(5)
	for way: Vector2 in [Vector2(55.0, 0.0), Vector2(55.0, 0.0), Vector2(0.0, 55.0), Vector2(-55.0, 0.0)]:
		_world.bus.caster_move_requested.emit(body.caster_number(), &"dash", way, 0.2, SpellTag.make(body.id, 0, 0, 0))
		_smooth_frames(body, 14, "a dash %s" % way)
	_smooth_frames(body, 40, "the last one's end")


## A strike broken off, and downed on its way home: the turn it had left goes on in the fall.
func test_a_down_on_the_way_home_is_smooth() -> void:
	var body: Actor = _staff()
	_world.wizard(1, Vector2(300.0, 100.0))
	_frames(5)
	_world.fake.staff_poses[body.id] = [Vector2.UP, Vector3(0.0, 3.0, 0.0)]
	_frames(10)
	_world.fake.staff_poses.erase(body.id)
	_frames(1)
	var way: float = _points(body)
	_world.hurt(body, body.health.max_health)
	_frames(1)
	check(absf(angle_difference(way, _points(body))) < 0.5, "it does not snap: %.2f rad" % angle_difference(way, _points(body)))


## A snapshot from the middle of a dash and a blow: it stands, with nothing of them left to play out.
func test_a_restored_body_plays_nothing_out() -> void:
	var body: Actor = _staff()
	var foe: Actor = _world.wizard(1, Vector2(60.0, 100.0))
	var look: StaffLook = WizardFixture.look(body)
	_frames(5)
	_world.bus.caster_move_requested.emit(body.caster_number(), &"dash", Vector2(55.0, 0.0), 0.25, SpellTag.make(body.id, 0, 0, 0))
	_frames(5)
	body.damaged.emit(foe.id, 30.0, &"")
	_frames(1)
	check(look._marks.playing and look.is_dash_look(), "in the middle of both")
	body.mover.stop()
	look.sync()
	_frames(1)
	check(not look._marks.playing, "no ring, no bow")
	check(not look.is_dash_look() and look._motion.long == 0.0 and look._motion.tilt == 0.0, "and it stands")

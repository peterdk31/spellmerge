extends "res://tests/support/suite.gd"
## `MomentPart` (gameplay/actor/moment_part.gd): a loose part that is there in some moments only: asleep, up, with a
## cast, with what a bed lends; and that it never comes or goes in one jump.

const STEP: float = 1.0 / 60.0
## The most of itself a part may come or go in one step.
const MOST_A_STEP: float = 0.35


func _part(set_up: Callable) -> MomentPart:
	var body := own(Sprite2D.new()) as Sprite2D
	var part := MomentPart.new()
	set_up.call(part)
	body.add_child(part)
	part.take_rest()
	return part


func _motion() -> StaffMotion:
	return StaffMotion.new(StaffManner.new())


## How much of `part` shows: its share seen by its share of its size.
func _shows(part: MomentPart) -> float:
	return part.self_modulate.a * part.scale.x / part.rest_scale.x if part.visible else 0.0


func test_what_it_lies_as_goes_as_what_it_is_comes() -> void:
	var bush: MomentPart = _part(func(part: MomentPart) -> void: part.there = MomentPart.There.LYING)
	var robe: MomentPart = _part(func(part: MomentPart) -> void: part.there = MomentPart.There.UP)
	var motion: StaffMotion = _motion()
	motion.rise(STEP, true)
	for part: MomentPart in [bush, robe]:
		part.move_by(motion)
	check(is_equal_approx(_shows(bush), 1.0) and _shows(robe) == 0.0, "asleep it is a bush")
	var was := Vector2(1.0, 0.0)
	for i in 40:
		motion.rise(STEP, false)
		for part: MomentPart in [bush, robe]:
			part.move_by(motion)
		var now := Vector2(_shows(bush), _shows(robe))
		check((now - was).abs()[(now - was).abs().max_axis_index()] < MOST_A_STEP, "it jumps from %s to %s" % [was, now])
		was = now
	check(_shows(bush) == 0.0 and is_equal_approx(_shows(robe), 1.0), "up it is none")
	check(not bush.stands() and robe.stands(), "a copy of it, or an elite's ring, takes the body that stands")


func test_it_comes_or_goes_with_a_cast_of_its_staff() -> void:
	var rainbow: MomentPart = _part(func(part: MomentPart) -> void:
		part.at_cast = MomentPart.AtCast.COMES
		part.of_staff = 1)
	var leaves: MomentPart = _part(func(part: MomentPart) -> void: part.at_cast = MomentPart.AtCast.GOES)
	var motion: StaffMotion = _motion()
	for part: MomentPart in [rainbow, leaves]:
		part.move_by(motion)
	check(_shows(rainbow) == 0.0 and is_equal_approx(_shows(leaves), 1.0), "no cast yet")
	motion.staff = 0
	motion.release(Vector2.RIGHT)
	for i in 20:
		motion.step(STEP, Vector2.ZERO, Vector2.RIGHT, -1.0, false, false, false, false)
		for part: MomentPart in [rainbow, leaves]:
			part.move_by(motion)
	check(_shows(rainbow) == 0.0, "another staff's cast brings no rainbow")
	check(_shows(leaves) < 0.05, "the leaves are off")
	motion.staff = 1
	motion.release(Vector2.RIGHT)
	for i in 20:
		motion.step(STEP, Vector2.ZERO, Vector2.RIGHT, -1.0, false, false, false, false)
		rainbow.move_by(motion)
	check(is_equal_approx(_shows(rainbow), 1.0), "its own does")
	for i in 120:
		motion.step(STEP, Vector2.ZERO, Vector2.RIGHT, -1.0, false, false, false, false)
		for part: MomentPart in [rainbow, leaves]:
			part.move_by(motion)
	check(_shows(rainbow) == 0.0 and is_equal_approx(_shows(leaves), 1.0), "and all is as it was")


func test_a_heart_lights_in_what_a_bed_lends_and_keeps_its_colour() -> void:
	var heart: MomentPart = _part(func(part: MomentPart) -> void: part.lent = &"fire")
	var body := heart.get_parent() as Sprite2D
	var motion: StaffMotion = _motion()
	motion.lent = &"frost"
	for i in 30:
		motion.time += STEP
		heart.move_by(motion)
	check(_shows(heart) == 0.0, "not in frost")
	motion.lent = &"fire"
	body.modulate = Color(2.0, 1.6, 1.0)
	for i in 30:
		motion.time += STEP
		heart.move_by(motion)
	check(is_equal_approx(_shows(heart), 1.0), "in fire")
	var seen: Color = heart.self_modulate * body.modulate
	check(seen.is_equal_approx(Color.WHITE), "its body's glow does not wash it out: %s" % seen)

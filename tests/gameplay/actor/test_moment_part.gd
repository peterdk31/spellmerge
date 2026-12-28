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
	motion.pressed = 0
	motion.release(Vector2.RIGHT)
	for i in 20:
		motion.step(STEP, Vector2.ZERO, Vector2.RIGHT, -1.0, false, false, false, false)
		for part: MomentPart in [rainbow, leaves]:
			part.move_by(motion)
	check(_shows(rainbow) == 0.0, "another staff's cast brings no rainbow")
	check(_shows(leaves) < 0.05, "the leaves are off")
	motion.pressed = 1
	rainbow.move_by(motion)
	check(_shows(rainbow) == 0.0, "pressed, it has not left yet")
	motion.release(Vector2.RIGHT)
	for i in 20:
		motion.step(STEP, Vector2.ZERO, Vector2.RIGHT, -1.0, false, false, false, false)
		rainbow.move_by(motion)
	check(is_equal_approx(_shows(rainbow), 1.0), "its own does")
	motion.pressed = 0
	motion.release(Vector2.RIGHT)
	motion.step(STEP, Vector2.ZERO, Vector2.RIGHT, -1.0, false, false, false, false)
	rainbow.move_by(motion)
	check(is_equal_approx(_shows(rainbow), 1.0), "and stays while another staff casts")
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


func test_petals_open_in_the_beds_colour_and_never_change_it_while_seen() -> void:
	var own_art := PlaceholderTexture2D.new()
	var frost := PlaceholderTexture2D.new()
	var petal: MomentPart = _part(func(part: MomentPart) -> void:
		part.texture = own_art
		part.grows = true
		part.lent_art = {&"frost": frost} as Dictionary[StringName, Texture2D])
	var motion: StaffMotion = _motion()
	petal.move_by(motion)
	motion.lent = &"frost"
	motion.charge = 0.02
	petal.move_by(motion)
	check(petal.texture == frost, "it opens in frost's")
	motion.charge = 0.8
	motion.lent = &""
	petal.move_by(motion)
	check(petal.visible and petal.texture == frost, "and keeps it while it is seen")
	motion.charge = 0.0
	petal.move_by(motion)
	motion.charge = 0.02
	petal.move_by(motion)
	check(petal.texture == own_art, "with no bed it is its own")


func test_what_lies_in_wait_shivers_now_and_then() -> void:
	var tuft: MomentPart = _part(func(part: MomentPart) -> void:
		part.there = MomentPart.There.LYING
		part.flutter = 9.0
		part.flutter_rate = 5.0)
	var motion: StaffMotion = _motion()
	var springs := StaffSprings.new()
	tuft.swing_in(springs)
	var most: float = 0.0
	var still: int = 0
	for i in 300:
		motion.rise(STEP, true)
		motion.step(STEP, Vector2.ZERO, Vector2.RIGHT, -1.0, false, false, false, true)
		tuft.move_by(motion)
		springs.swing(0, 1, motion.row, 1.0)
		most = maxf(most, absf(rad_to_deg(tuft.rotation)))
		still += 1 if absf(rad_to_deg(tuft.rotation)) < 0.3 else 0
	check(most > 5.0, "it shivers: %.1f degrees" % most)
	check(still > 100, "and rests between: %d of 300 steps" % still)


## What `grows_back` (the Shepherd's wool) is gone with the cast, comes again out of nothing at its full strength, and
## is whole at the end of `cast_out`, never by a jump.
func test_wool_thrown_grows_back() -> void:
	var wool: MomentPart = _part(func(part: MomentPart) -> void:
		part.at_cast = MomentPart.AtCast.GOES
		part.grows_back = true
		part.cast_in = 0.1
		part.cast_for = 0.5
		part.cast_out = 2.0)
	var motion: StaffMotion = _motion()
	wool.move_by(motion)
	motion.pressed = 0
	motion.release(Vector2.RIGHT)
	var last: float = 0.0
	for i in roundi(3.0 / STEP):
		motion.step(STEP, Vector2.ZERO, Vector2.RIGHT, -1.0, false, false, false, false)
		wool.move_by(motion)
		var size: float = wool.scale.x / wool.rest_scale.x if wool.visible else 0.0
		if i == roundi(0.4 / STEP):
			check(_shows(wool) == 0.0, "gone")
		if i > roundi(0.4 / STEP):
			check(size >= last - 0.0001 and size - last < 0.03, "it only grows, and by little (%.3f to %.3f)" % [last, size])
			check(size < 0.05 or wool.self_modulate.a > 0.99, "and is no ghost of itself")
		last = size
	check(is_equal_approx(_shows(wool), 1.0), "whole again")

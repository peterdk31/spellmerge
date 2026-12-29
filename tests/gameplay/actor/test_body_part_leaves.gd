extends "res://tests/support/suite.gd"
## How a part of a body that is two at times comes and goes: it is not drawn while the other half wears it
## (`BodyPart.comes_off`), it pulls itself out of the ground head down (`upended`), and as its body dies it comes down
## on its point and stays (`plants`), or drops out and rolls away (`rolls`).

const STEP: float = 1.0 / 60.0
const FEET: float = 240.0
const POINT: float = 60.0
const RADIUS: float = 5.0


func _part(at: Vector2 = Vector2(300.0, FEET - 50.0)) -> BodyPart:
	var over := own(Node2D.new()) as Node2D
	over.position = at
	var part := BodyPart.new()
	part.texture = ImageTexture.create_from_image(Image.create_empty(8, 80, false, Image.FORMAT_RGBA8))
	over.add_child(part)
	root.add_child(over)
	return part


## What `part` leaves, standing where it stood.
func _left(part: BodyPart) -> PartLeaving:
	var going: PartLeaving = own(part.depart()) as PartLeaving
	root.add_child(going)
	going.global_transform = part.global_transform
	going.feet = FEET
	return going


func test_the_half_that_came_off_is_not_drawn_on_its_body() -> void:
	var part := _part()
	part.comes_off = true
	var pose := BodyPose.new()
	part.show_pose(pose)
	check(part.visible, "whole, it is there")
	pose.halved = true
	part.show_pose(pose)
	check(not part.visible, "its other half wears it")
	pose.halved = false
	part.show_pose(pose)
	check(part.visible, "back again")


func test_a_blade_comes_down_on_its_point_and_stays() -> void:
	var part := _part()
	part.plants = POINT
	var going := _left(part)
	check(going is PartPlanting, "it is planted")
	var highest: float = INF
	var last: Vector2 = going.global_position
	var farthest: float = 0.0
	var age: float = 0.0
	while going.step(STEP) and age < 10.0:
		age += STEP
		highest = minf(highest, going.global_position.y)
		farthest = maxf(farthest, going.global_position.distance_to(last))
		last = going.global_position
		if is_equal_approx(age, 1.0) or absf(age - 1.0) < STEP * 0.5:
			var tip: Vector2 = going.global_transform * Vector2(0.0, -POINT)
			check(tip.y > FEET and tip.y < FEET + 20.0, "its point is in the ground (%.0f)" % (tip.y - FEET))
			check(going.global_position.y < FEET, "and the rest of it over it")
	check(highest < FEET - 90.0, "flung up first")
	check(farthest < 14.0, "in no jump (%.1f px a frame)" % farthest)
	check(going.modulate.a < 0.05 and age < 6.0, "faded as it goes (%.1f s)" % age)


func test_a_pin_drops_and_rolls_away() -> void:
	var part := _part()
	part.rolls = RADIUS
	var going := _left(part)
	check(going is PartRolling, "it rolls")
	var age: float = 0.0
	var lowest: float = -INF
	while going.step(STEP) and age < 10.0:
		age += STEP
		lowest = maxf(lowest, going.global_position.y)
	check(is_equal_approx(lowest, FEET - RADIUS), "it lies on the floor, never in it (%.1f)" % lowest)
	check(going.global_position.x > 340.0 and going.rotation > PI, "and rolled off to the side")
	check(going.modulate.a < 0.05 and age < 6.0, "faded as it goes")


func test_upended_it_tugs_itself_out_and_lands_on_its_foot() -> void:
	var part := _part()
	part.comes = &"rise"
	part.upended = 80.0
	part.buried = 30.0
	var pose := BodyPose.new()
	pose.floor_y = FEET
	var last := Vector2.INF
	var highest: float = INF
	var farthest: float = 0.0
	for n in 181:
		pose.time = n * STEP
		pose.under = 1.0 - n / 180.0
		part.show_pose(pose)
		var middle: Vector2 = part.transform * Vector2(0.0, -40.0)
		if n == 0:
			check(absf(angle_difference(part.rotation, PI)) < 0.3, "head down at first (%.2f)" % part.rotation)
		else:
			farthest = maxf(farthest, middle.distance_to(last))
		last = middle
		highest = minf(highest, middle.y)
	check(highest < -80.0, "it leaps (%.0f)" % highest)
	check(farthest < 14.0, "in no jump (%.1f px a frame)" % farthest)
	check(part.position.length() < 0.01 and absf(part.rotation) < 0.001, "and stands on its foot")


func test_goes_along_leaves_nothing_of_its_own() -> void:
	var part := _part()
	part.goes_along = true
	var going := own(part.depart()) as PartLeaving
	check(not going.step(STEP), "gone at once")


func test_all_a_bodys_parts_in_the_ground_wear_one_cut() -> void:
	var pose := BodyPose.new()
	pose.dug = 1.0
	pose.floor_y = FEET
	var parts: Array[BodyPart] = [_part(), _part()]
	for part: BodyPart in parts:
		part.buried = 40.0
		part._under_ground(pose)
	check(parts[0].ground_cut() != null and parts[0].ground_cut() == parts[1].ground_cut(), "one material, so one draw call")
	check_equal((parts[0].ground_cut() as ShaderMaterial).get_shader_parameter(&"floor_y"), FEET + BodyPart.FLOOR_UNDER, "at the floor's line")
	pose.dug = 0.0
	for part: BodyPart in parts:
		part._under_ground(pose)
		check(part.material == null and part.ground_cut() == null, "out of it, as it was")
	var other := BodyPose.new()
	check(other.floor_cut() != pose.floor_cut(), "another body has its own")

extends "res://tests/support/suite.gd"
## A part brought to a body (`BodyPart.bring`, `PhaseLook.brought`): it stands where the partner stood,
## falls over away from the body, lies there, and lands in its own place, in no jump.

const STEP: float = 1.0 / 60.0
const SECONDS: float = 2.0
const FOOT := Vector2(300.0, 200.0)
const WIDE: int = 80


func _brought_to(at: Vector2) -> BodyPart:
	var over := own(Node2D.new()) as Node2D
	over.position = at
	var part := BodyPart.new()
	part.texture = ImageTexture.create_from_image(Image.create_empty(WIDE, 8, false, Image.FORMAT_RGBA8))
	part.position = Vector2(0.0, -40.0)
	part.rotation = -0.5
	over.add_child(part)
	root.add_child(over)
	part.take_rest()
	part.bring(FOOT, SECONDS)
	return part


func test_it_falls_from_where_the_partner_stood_and_lands_in_its_place() -> void:
	for side: float in [-1.0, 1.0]:
		var part := _brought_to(FOOT + Vector2(-side * 150.0, 0.0))
		var pose := BodyPose.new()
		part.show_pose(pose)
		check(part.is_brought(), "on its way")
		check(part.global_position.distance_to(FOOT + Vector2(0.0, -WIDE * 0.5)) < 1.0, "it stands over the partner's foot (%s)" % part.global_position)
		var last: Vector2 = part.global_position
		var farthest: float = 0.0
		var steps: int = 0
		while part.is_brought() and steps < 300:
			pose.time += STEP
			part.show_pose(pose)
			farthest = maxf(farthest, part.global_position.distance_to(last))
			last = part.global_position
			steps += 1
			if is_equal_approx(pose.time, SECONDS * 0.4) or steps == int(SECONDS * 0.4 / STEP):
				check(last.distance_to(FOOT + Vector2(side * WIDE * 0.5, 0.0)) < 1.0, "it lies on the floor, away from the body (%s)" % last)
		check(absf(steps * STEP - SECONDS) < 0.05, "there as its time is up (%.2f s)" % (steps * STEP))
		check(farthest < 12.0, "in no jump (%.1f px in one frame)" % farthest)
		check_equal(part.position, Vector2(0.0, -40.0), "in its own place")
		check(is_equal_approx(part.rotation, -0.5), "turned as it was made")


func test_a_snapshot_shows_it_in_its_place() -> void:
	var part := _brought_to(FOOT + Vector2(150.0, 0.0))
	part.brought_already()
	part.show_pose(BodyPose.new())
	check(not part.is_brought() and part.position == Vector2(0.0, -40.0), "there at once")

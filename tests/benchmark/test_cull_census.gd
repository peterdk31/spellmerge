extends "res://tests/support/suite.gd"
## The cull census (bench/cull_census.gd) on a made-up scene: an item off the picture is culled, one
## in it drawn, a world-sized one big, a batch's instances off the picture counted, and a node that
## processes far off the picture counted (the instances' places only with a renderer, which keeps them).

const CullCensus := preload("res://bench/cull_census.gd")
const Batches := preload("res://core/projectiles/batches.gd")


class Stepper:
	extends Node2D

	func _process(_delta: float) -> void:
		pass


func test_it_counts_culled_drawn_big_and_off_picture_work() -> void:
	var scene := own(Node2D.new()) as Node2D
	root.add_child(scene)
	var texture := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	var near := Sprite2D.new()
	near.texture = texture
	near.position = Vector2(100.0, 100.0)
	scene.add_child(near)
	var far := Sprite2D.new()
	far.texture = texture
	far.position = Vector2(100000.0, 100000.0)
	scene.add_child(far)
	var wide := Sprite2D.new()
	wide.texture = texture
	wide.scale = Vector2(1000.0, 1000.0)
	wide.position = Vector2(100.0, 100.0)
	scene.add_child(wide)
	var batch := MultiMeshInstance2D.new()
	batch.multimesh = Batches.multimesh()
	batch.multimesh.instance_count = 3
	batch.multimesh.set_instance_transform_2d(0, Transform2D(0.0, Vector2(50.0, 50.0)))
	batch.multimesh.set_instance_transform_2d(1, Transform2D(0.0, Vector2(-5000.0, 50.0)))
	batch.multimesh.set_instance_transform_2d(2, Transform2D(0.0, Vector2(50.0, 9000.0)))
	batch.texture = texture
	scene.add_child(batch)
	var stepper := Stepper.new()
	stepper.position = Vector2(-50000.0, 0.0)
	scene.add_child(stepper)
	await process_frame
	var census: Dictionary = CullCensus.report(root.get_tree(), "test")
	check(int(census[&"culled"]) >= 1, "the far sprite is culled: %s" % census)
	check(int(census[&"drawn"]) >= 2, "the near and the wide sprites are drawn: %s" % census)
	check(int(census[&"big"]) >= 1, "the wide sprite is big: %s" % census)
	check_equal(int(census[&"batch_instances"]), 3, "the batch's instances are counted")
	if DisplayServer.get_name() != "headless":
		# The headless renderer keeps no instance's transform to read back.
		check(int(census[&"instances_off"]) >= 2, "two of the batch's instances are off the picture: %s" % census)
	check(int(census[&"steps_off"]) >= 1, "the far stepper is counted: %s" % census)

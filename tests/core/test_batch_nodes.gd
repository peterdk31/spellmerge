extends "res://tests/support/suite.gd"
## The projectile manager's batch nodes are the view's (perf plan change 4, T4-5;
## core/projectiles/projectile_batch_nodes.gd): a card body numbered in the tick's steps makes no node
## there, and its pair of batches is made, placed and styled at the drawing's start; outside the steps
## at once.

const Manager := preload("res://core/projectiles/projectile_manager.gd")
const ARC: Shader = preload("res://core/projectiles/shot_arc.gdshader")
const BEAM: Shader = preload("res://core/projectiles/shot_beam.gdshader")

var _pm: Manager


func before_each() -> void:
	_pm = Manager.new()
	root.add_child(_pm)


func after_each() -> void:
	TreeLater.run()
	if is_instance_valid(_pm):
		_pm.free()


func _children() -> int:
	return _pm.get_child_count()


func test_a_body_numbered_outside_the_steps_has_its_batches_at_once() -> void:
	var before: int = _children()
	var body: int = _pm.register_body(ARC, Manager.MESH_QUAD)
	check(body > 0, "numbered")
	check_equal(_children(), before + 2, "its pair of batches made")
	check(_pm._nodes[Manager.body_batch(body, false)] != null and _pm._nodes[Manager.body_batch(body, true)] != null, "both kept")


func test_a_body_numbered_in_the_steps_waits_for_the_drawing() -> void:
	var before: int = _children()
	TreeLater.holding = true
	var body: int = _pm.register_body(BEAM, Manager.MESH_QUAD)
	_pm.set_body_ground(body, true, false)
	_pm.shot_view.texture = PlaceholderTexture2D.new()
	check(body > 0, "numbered in the steps")
	check_equal(_children(), before, "no node made in the steps")
	check(_pm._batch_nodes_due, "the nodes are due")
	TreeLater.run()
	_pm.update_draw(0.0)
	check_equal(_children(), before + 2, "made at the drawing's start")
	var batch: int = Manager.body_batch(body, false)
	check(_pm._nodes[batch] != null, "kept")
	if _pm._nodes[batch] != null:
		check_equal(_pm._nodes[batch].z_index, _pm._body_z(body, false), "on the floor, as its look says")
	check(not _pm._batch_nodes_due, "nothing due after")
	check(_pm._nodes[Manager.BATCH_BOLT].texture != null, "the art set")


func test_a_bodys_shape_set_in_the_steps_reaches_its_shader_at_the_drawing() -> void:
	var body: int = _pm.register_body(ARC, Manager.MESH_QUAD)
	var material := _pm._nodes[Manager.body_batch(body, false)].material as ShaderMaterial
	TreeLater.holding = true
	_pm.set_body_shape(body, Vector2(3.0, 0.5), Vector2(1.0, 2.0))
	check_equal(material.get_shader_parameter(&"look_shape"), null, "its shader untouched in the steps")
	TreeLater.run()
	_pm.update_draw(0.0)
	check_equal(material.get_shader_parameter(&"look_shape"), Vector2(3.0, 0.5), "handed at the drawing's start")

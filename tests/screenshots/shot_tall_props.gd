extends "res://tests/support/empty_stage.gd"
## What hits meet of the props (`PropBase.hurt_rect`; the owner, 2026-12-24), over their art: every
## prop that can be hit or blocks, its whole body's box dim, what hits meet bright, its ground blue
## (tall_props_boxes).


## The boxes, over the art.
class Boxes:
	extends Node2D
	var rows: Array[Rect2] = []
	var colours: PackedColorArray = PackedColorArray()

	func add(box: Rect2, colour: Color) -> void:
		rows.append(box)
		colours.append(colour)

	func _draw() -> void:
		for n in rows.size():
			draw_rect(rows[n], colours[n], false, 1.0)


func take() -> void:
	if not await open_stage():
		return
	var boxes := Boxes.new()
	boxes.z_index = 100
	world.add_child(boxes)
	var at := Vector2(40.0, 90.0)
	var bodies: Array[Actor] = []
	for resource: Resource in root.get_node("Registry").call("get_all", &"props"):
		var prop := resource as PropBase
		if prop == null or not prop.is_box():
			continue
		var wide: float = prop.extent().size.x + 22.0
		if at.x + wide > 620.0:
			at = Vector2(40.0, at.y + 100.0)
		at.x += wide * 0.5 - prop.extent().get_center().x
		bodies.append(PropBody.make(prop))
		stand(bodies.back() as Actor, at)
		boxes.add(Rect2(prop.body_rect().position + at, prop.body_rect().size), Color(1.0, 1.0, 1.0, 0.45))
		boxes.add(Rect2(prop.ground_rect().position + at, prop.ground_rect().size), Color(0.3, 0.7, 1.0))
		boxes.add(Rect2(prop.hurt_rect().position + at, prop.hurt_rect().size), Color(1.0, 0.3, 0.3))
		at.x += wide * 0.5 + prop.extent().get_center().x
	boxes.queue_redraw()
	await settle(30)
	save(await grab(), "tall_props_boxes")
	for body in bodies:
		body.queue_free()
	boxes.queue_free()
	await settle(5)
	await close_stage()

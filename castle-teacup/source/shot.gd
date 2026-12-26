extends "res://tests/screenshots/shot_castle_rooms.gd"
const AT := Vector2(297, 229)
func take() -> void:
	_flow = root.get_node("Flow")
	_room = &"corridor_trial"
	var party: int = 1
	if not await _enter(party):
		return
	for foe: Actor in _foes():
		foe.queue_free()
	_wizard(0).set_place(Vector2(292, 326))
	_light(PackedInt32Array([]))
	await _wait(200)
	for who: String in ["none", "dipper", "stirrer", "match"]:
		for step in 3:
			if who == "none" and step > 0:
				continue
			var s := Sprite2D.new()
			if who != "none":
				s.texture = ImageTexture.create_from_image(Image.load_from_file("/tmp/claude-0/s/532275069875/scratchpad/concept/%s_%d.png" % [who, step]))
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			s.scale = Vector2(0.5, 0.5)
			s.position = AT
			s.z_index = 1
			_wizard(0).get_parent().add_child(s)
			await _wait(8)
			print("AT ", who, step, " ", root.get_canvas_transform() * AT)
			await shot("cup_%s_%d" % [who, step])
			s.queue_free()

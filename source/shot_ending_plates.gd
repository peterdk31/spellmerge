extends "res://tests/support/screenshot.gd"
## Scratch: clean plates of the wizard's room for the ending's storyboard.

var _flow: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	SessionRules.machine().boss_intros = 0
	_flow = root.get_node("Flow")
	for seat in 4:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	EventBus.of(root).hub_requested.emit(0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null, 600):
		fail("no hub")
		return
	await settle(30)
	(root.get_node("Hud") as CanvasLayer if root.get_node("Hud") is CanvasLayer else root.get_node("Hud")).set("visible", false)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, &"king_trial"])
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"run" and _flow.get("biome") != null and _flow.call("get_wizard", 3) != null, 900):
		fail("no run")
		return
	await settle(40)
	for seat in 4:
		(_flow.call("get_wizard", seat) as Actor).health.invincible = true
	var king: Actor = null
	for node: Node in root.find_children("*", "Actor", true, false):
		if (node as Actor).data != null and (node as Actor).data.get(&"id") == &"favourite":
			king = node as Actor
	(_flow.call("get_wizard", 0) as Actor).set_place(king.global_position + Vector2(-40.0, 30.0))
	await settle(400)
	print("KING ", king, " at ", king.global_position if king != null else Vector2.ZERO)
	_place()
	(root.get_node("Hud") as CanvasLayer).visible = false
	_hide_layers(root.get_node("Hud"))
	await settle(60)
	king.set_place(Vector2(700, 440))
	for eyes: String in ["eyes", "brows"]:
		(load("res://art/faces/eyes@2x.svg" if eyes == "eyes" else "res://art/faces/brows@2x.svg") as Texture2D).get_image().save_png("user://screenshots/%s.png" % eyes)
	king.process_mode = Node.PROCESS_MODE_DISABLED
	king.visible = false
	king.set_place(Vector2(100, 100))
	await settle(40)
	var feel: Node = root.get_node("Feel")
	for at: Array in [["w", Vector2(440, 250)]]:
		_place()
		await settle(4)
		feel.set_process(false)
		var camera: Camera2D = root.get_viewport().get_camera_2d()
		camera.position = at[1] as Vector2
		camera.zoom = Vector2.ONE * 1.6
		camera.reset_smoothing()
		await settle(2)
		await shot("room_%s_four" % at[0])
		for seat in 4:
			(_flow.call("get_wizard", seat) as Actor).visible = false
		await settle(2)
		await shot("room_%s_none" % at[0])
		for seat in 4:
			(_flow.call("get_wizard", seat) as Actor).visible = true
		feel.set_process(true)


func _hide_layers(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
		elif child is CanvasItem:
			(child as CanvasItem).visible = false
		_hide_layers(child)


func _place() -> void:
	var at: Array[Vector2] = [Vector2(330, 330), Vector2(300, 285), Vector2(395, 362), Vector2(350, 250)]
	for seat in 4:
		(_flow.call("get_wizard", seat) as Actor).set_place(at[seat])

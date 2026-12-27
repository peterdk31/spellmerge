extends "res://tests/support/screenshot.gd"
## Scratch: the Snuffer's trial filmed, `--from=` frames in, `--film=` frames, every `--step`th.
func _init() -> void:
	pin_room = false

func take() -> void:
	var a: Dictionary[String, String] = {}
	for word: String in OS.get_cmdline_user_args():
		a[word.get_slice("=", 0).trim_prefix("--")] = word.get_slice("=", 1)
	var flow: Node = root.get_node("Flow")
	SessionRules.machine().boss_intros = 0
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	seed(5)
	flow.set("run_id_to_play", &"snuffer_trial")
	flow.call("start_run", 0)
	await settle(40)
	(root.get_node("Hud") as CanvasLayer).visible = false
	var wizard := flow.call("get_wizard", 0) as Actor
	wizard.health.invincible = true
	var origin: Vector2 = (flow.get("biome").room_rect(0) as Rect2).position
	wizard.set_place(origin + Vector2(380, 300))
	RenderingServer.render_loop_enabled = false
	var last: int = int(a.get("from", "100"))
	for n in last:
		if n == last - 5:
			RenderingServer.render_loop_enabled = true
		await process_frame
	DirAccess.make_dir_recursive_absolute("%s/snuffer" % SHOTS_DIR)
	var step: int = int(a.get("step", "2"))
	for n in int(a.get("film", "300")) / step:
		RenderingServer.render_loop_enabled = false
		for k in step - 1:
			await process_frame
		RenderingServer.render_loop_enabled = true
		(await grab()).save_jpg("%s/snuffer/%04d.jpg" % [SHOTS_DIR, n], 0.95)
		if n % 15 == 0:
			var rooms: Object = null
			for node: Node in root.find_children("*", "", true, false):
				if node.get_script() != null and (node.get_script() as Script).resource_path.ends_with("lit_shades.gd"):
					rooms = node.get("rooms")
			if rooms != null and (rooms.get("rooms") as Dictionary).has(0):
				var lit: Object = rooms.get("rooms")[0]
				prints("LIT", n, lit.get("strengths"), lit.get("reaches"))

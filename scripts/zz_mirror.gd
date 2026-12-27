extends "res://tests/support/screenshot.gd"
## Scratch: the corridor's window, laid as drawn and mirrored.
func _init() -> void:
	pin_room = false

func take() -> void:
	var flow: Node = root.get_node("Flow")
	SessionRules.machine().boss_intros = 0
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var had: Dictionary = {}
	for n in 20:
		seed(n + 1)
		flow.set("run_id_to_play", &"corridor_trial")
		flow.call("start_run", 0)
		await settle(4)
		var mirror: int = flow.get("biome").map.room_mirrors[0]
		if not had.has(mirror):
			had[mirror] = true
			(root.get_node("Hud") as CanvasLayer).visible = false
			var wizard := flow.call("get_wizard", 0) as Actor
			wizard.health.invincible = true
			var rect: Rect2 = flow.get("biome").room_rect(0)
			wizard.set_place(rect.position + Vector2(170.0 if mirror & 1 == 0 else rect.size.x - 170.0, 260))
			await settle(70)
			await shot("mirror_%d" % mirror)
		flow.call("stop_run")
		await settle(4)
		if had.size() > 1:
			return

extends "res://tests/support/screenshot.gd"
## Sketch: the wizard beside the Mourner and a wizard, on two floors.
func one(path: String, at: Vector2, root2: Node) -> Sprite2D:
	var scene := (load(path) as PackedScene).instantiate()
	var spirit: Sprite2D = scene.get_node("Sprite").get_child(0) as Sprite2D
	spirit.get_parent().remove_child(spirit)
	spirit.set_script(null)
	spirit.position = at + spirit.position
	for kid in spirit.get_children():
		(kid as Node).set_script(null)
	root2.add_child(spirit)
	spirit.z_index = 5
	return spirit

func take() -> void:
	RenderingServer.set_default_clear_color(Color(0.16, 0.14, 0.2))
	for n in root.get_children():
		if n is CanvasLayer or n is Node2D or n is Control: n.set("visible", false)
	var stage := Node2D.new(); root.add_child(stage)
	var cam := Camera2D.new(); stage.add_child(cam); cam.zoom = Vector2(1.6, 1.6); cam.make_current()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var g := ColorRect.new(); g.color = Color(0.22, 0.13, 0.12); g.position = Vector2(-420, -240); g.size = Vector2(840, 480); stage.add_child(g)
	var m := one("res://content/bosses/last_mourner/last_mourner.tscn", Vector2(-330, 118), stage)
	m.material.set_shader_parameter("clock", 1.3)
	var poses := [[0.0, 0.0, 0.0, Vector2.ZERO, Vector2.ZERO], [0.55, 1.0, 0.0, Vector2(-40, -24), Vector2(40, -24)], [1.0, 1.0, 0.0, Vector2(-40, -58), Vector2(40, -58)]]
	for i in 3:
		var w := one("res://content/bosses/the_wizard/the_wizard.tscn", Vector2(-165 + i * 205, 118), stage)
		w.material = w.material.duplicate()
		var s: ShaderMaterial = w.material
		s.set_shader_parameter("clock", 2.0 + i); s.set_shader_parameter("opened", poses[i][0]); s.set_shader_parameter("looks", poses[i][1])
		s.set_shader_parameter("lean", poses[i][2]); s.set_shader_parameter("hand_l", poses[i][3]); s.set_shader_parameter("hand_r", poses[i][4])
	await settle(5)
	save(await grab(), "wiz_look")

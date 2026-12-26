extends "res://tests/support/screenshot.gd"
## Sketch: the wizard with the Favourite in his hand, closed, planted, raised, and in black.
const FOOT_TO_HAND: float = 0.0
func one(path: String, at: Vector2, root2: Node) -> Sprite2D:
	var scene := (load(path) as PackedScene).instantiate()
	var spirit: Sprite2D = scene.get_node("Sprite").get_child(0) as Sprite2D
	spirit.get_parent().remove_child(spirit); spirit.set_script(null)
	spirit.position = at + spirit.position
	for kid in spirit.get_children(): (kid as Node).set_script(null)
	root2.add_child(spirit); spirit.z_index = 5
	return spirit

func wizard(at: Vector2, stage: Node, told: Dictionary) -> Sprite2D:
	var w := one("res://content/bosses/the_wizard/the_wizard.tscn", at, stage)
	for kid in w.get_children(): kid.free()
	w.scale = Vector2(0.5, 0.5)
	w.material = w.material.duplicate()
	var s := w.material as ShaderMaterial
	for key: String in told:
		if key != "face" and key != "bare": s.set_shader_parameter(key, told[key])
	if told.has("bare"): return w
	var king := Sprite2D.new(); king.texture = load("res://content/bosses/the_wizard/king_%s@2x.png" % told.get("face", "shut"))
	king.centered = false; king.offset = Vector2(-107, -292); king.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	king.position = Vector2(told["hand_r"]) * 2.0; king.rotation = told.get("staff", 0.0)
	king.modulate = Color(0.86, 0.82, 0.93)
	if told.get("black", 0.0) > 0.0: king.modulate = Color.BLACK
	w.add_child(king)
	var fist := Sprite2D.new(); fist.texture = w.texture; fist.material = s.duplicate(); (fist.material as ShaderMaterial).set_shader_parameter("fists", true); fist.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	w.add_child(fist)
	return w

func take() -> void:
	RenderingServer.set_default_clear_color(Color(0.16, 0.14, 0.2))
	for n in root.get_children():
		if n is CanvasLayer or n is Node2D or n is Control: n.set("visible", false)
	var stage := Node2D.new(); root.add_child(stage)
	var cam := Camera2D.new(); stage.add_child(cam); cam.zoom = Vector2(1.5, 1.5); cam.make_current()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var g := ColorRect.new(); g.color = Color(0.22, 0.13, 0.12); g.position = Vector2(-420, -240); g.size = Vector2(840, 480); stage.add_child(g)
	var m := one("res://content/bosses/last_mourner/last_mourner.tscn", Vector2(-345, 118), stage)
	m.scale = Vector2(0.5, 0.5); m.material.set_shader_parameter("clock", 1.3)
	var planted := {"hand_r": Vector2(68, 24), "staff": 0.06, "drape": 1.0, "grip_r": 1.0, "clock": 2.0}
	wizard(Vector2(-240, 118), stage, {"black": 1.0}.merged(planted))
	wizard(Vector2(-70, 118), stage, planted)
	wizard(Vector2(105, 118), stage, {"looks": 1.0, "opened": 0.6, "hand_l": Vector2(-44, -30)}.merged(planted))
	wizard(Vector2(275, 118), stage, {"looks": 1.0, "opened": 1.0, "hand_r": Vector2(62, -40), "drape": 0.0, "staff": 0.35, "hand_l": Vector2(-46, -40)}.merged(planted))
	await settle(5)
	save(await grab(), "wiz_look")

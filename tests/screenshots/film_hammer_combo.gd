extends "res://tests/support/screenshot.gd"
## WORK BRANCH ONLY: `--variant=march --scene=one|group|up`: player 1 holds the hammer and keeps close to the foes;
## every `every`th frame's crop, `user://screenshots/hc_<variant>_<scene>_<nnn>.png`.
const Variants := preload("res://tests/screenshots/hammer_variants.gd")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
const STRAY := preload("res://content/enemies/crypt_mite/crypt_mite.tres")
const HALF: Vector2i = Vector2i(104, 72)
const SCENES: Dictionary = {
	"one": [Vector2(24, 0)],
	"group": [Vector2(28, -8), Vector2(34, 14), Vector2(52, -16), Vector2(56, 6), Vector2(72, 20), Vector2(78, -6), Vector2(16, 26)],
	"miss": [],
	"still": [Vector2(-34, 2)],
	"up": [Vector2(0, -24), Vector2(-14, -46), Vector2(16, -50)],
}
var _input: Node = null
var _wizard: Actor = null


func _init() -> void:
	draw_between = OS.get_cmdline_user_args().has("--movie")


func take() -> void:
	var cards: Array[StringName] = [&"hammer"]
	var movie: bool = OS.get_cmdline_user_args().has("--movie")
	var variant: String = "today"
	var scene: String = "one"
	var frames: int = 220
	var every: int = 2
	var trace: bool = OS.get_cmdline_user_args().has("--trace")
	for arg: String in OS.get_cmdline_user_args():
		match arg.get_slice("=", 0):
			"--variant": variant = arg.get_slice("=", 1)
			"--cards": cards.assign(Array(arg.get_slice("=", 1).split(",")).map(func(id: String) -> StringName: return StringName(id)))
			"--scene": scene = arg.get_slice("=", 1)
			"--frames": frames = arg.get_slice("=", 1).to_int()
			"--every": every = arg.get_slice("=", 1).to_int()
	Variants.use(variant)
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	_input = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	_wizard.health.invincible = true
	var way: Vector2 = Vector2.UP if scene == "up" else Vector2.RIGHT
	var at: Vector2 = _wizard.global_position + (Vector2(0, 40) if scene == "up" else Vector2(-60, 0))
	_wizard.set_place(at)
	var foes: Array[Actor] = []
	for spot: Vector2 in SCENES[scene]:
		var foe := DUMMY.scene.instantiate() as Actor
		foe.data = DUMMY
		var mind: Node = foe.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		root.add_child(foe)
		foe.health.max_health = 100000.0
		foe.health.health = 100000.0
		foe.set_place(at + spot)
		foes.append(foe)
	_wizard.caster.set_staff(0, cards)
	_input.call("send_virtual_aim", 0, way)
	await settle(50)
	var middle: Vector2 = at + way * (34.0 if scene == "up" else 58.0) + Vector2(0.0, -12.0)
	print("FILM from %d at %s" % [Engine.get_frames_drawn(), on_screen(middle)])
	for frame in frames:
		var near: float = INF
		for foe: Actor in foes:
			near = minf(near, (foe.global_position - _wizard.global_position).dot(way))
		_input.call("send_virtual", 0, &"staff_1", 1.0 if frame >= 10 and (frame < 14 if scene == "still" else frame < frames - 70) else 0.0)
		_input.call("send_virtual", 0, &"move_up" if scene == "up" else &"move_right", 1.0 if near < INF and scene != "still" and near > 30.0 and frame < frames - 70 else 0.0)
		await physics_frame
		if trace:
			print("T %d w%s f%s aim%s" % [frame, (_wizard.global_position - at).round(), (foes[0].global_position - at).round() if not foes.is_empty() else Vector2.ZERO, _wizard.spells.aim_of(_wizard.id)])
			continue
		if movie or frame % every != 0:
			continue
		save(crop_round(await grab(), on_screen(middle), HALF), "hc_%s_%s_%03d" % [variant, scene, frame / every])
	quit(0)

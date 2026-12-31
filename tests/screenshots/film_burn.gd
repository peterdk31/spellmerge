extends "res://tests/support/screenshot.gd"
## Films of the burn on bodies, several looks of it drawn on the very same frames so they lie side by side: a picture
## every other frame into `user://film/<part>/<look>_<n>.png`.
##
## `-- --looks=<path of a front shader>,...`: beside today's; `--parts=stand,walk,fight,boss,end`; `--frames=`: so many a part.

const FOLDER: String = "user://film"
const EVERY: int = 2
const CLOSE := Vector2i(30, 44)
const CLOSE_MIDDLE := Vector2(0.0, -36.0)

var _combat: Node = null
var _wizard: Actor = null
var _paints: Array[ShaderMaterial] = []
var _names: PackedStringArray = PackedStringArray()
var _node: MultiMeshInstance2D = null
var _frames: int = 45


func _init() -> void:
	pin_room = false
	# Its few shaders are compiled as they are first drawn, before the film begins.
	warm_first = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	var looks: String = ""
	var parts: PackedStringArray = PackedStringArray(["stand", "walk"])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--looks="):
			looks = arg.get_slice("=", 1)
		elif arg.begins_with("--parts="):
			parts = arg.get_slice("=", 1).split(",", false)
		elif arg.begins_with("--frames="):
			_frames = int(arg.get_slice("=", 1))
	var flow: Node = root.get_node("Flow")
	_combat = root.get_node("Combat")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), PINNED_ROOM, &"", RoomKind.FILL_NONE))
	if not flow.call("start_run", 0):
		fail("no run")
		return
	await settle(90)
	root.get_node("Hud").set("visible", false)
	_wizard = flow.call("get_wizard", 0) as Actor
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2(0.8, -0.6))
	_take_looks(looks.split(",", false))
	for part in parts:
		DirAccess.make_dir_recursive_absolute("%s/%s" % [FOLDER, part])
		await call("_" + part)


func _take_looks(paths: PackedStringArray) -> void:
	var drawer: Node = root.get_node("Feel").call("status_looks") as Node
	for each: MultiMeshInstance2D in drawer.get("_nodes"):
		if (each.material as ShaderMaterial).shader.resource_path.ends_with("burn.gdshader"):
			_node = each
	var all: Array[StatusLook] = drawer.get("_looks")
	for look in all:
		if look != null and look.id == &"burn":
			look.above = 30.0
			look.aside = 11.0
	for each: ShaderMaterial in [_node.material]:
		each.set_shader_parameter(&"past", Vector2(30.0, 6.0))
	_paints.append(_node.material as ShaderMaterial)
	_names.append("today")
	for path in paths:
		var paint := _node.material.duplicate() as ShaderMaterial
		paint.shader = ResourceLoader.load(path) as Shader
		_paints.append(paint)
		_names.append(path.get_file().get_basename())


## This frame drawn once in each look; `crops` are the places cut out of it, side by side.
func _frame(part: String, n: int, crops: Array[Vector2], half: Vector2i) -> void:
	_set_drawing(true)
	for i in _paints.size():
		for what: StringName in [&"sim_time", &"detail"]:
			_paints[i].set_shader_parameter(what, _paints[0].get_shader_parameter(what))
		_node.material = _paints[i]
		RenderingServer.force_draw(false)
		var whole: Image = root.get_texture().get_image()
		var size: Vector2i = half * 2 * sheet_scale()
		var sheet := Image.create_empty(size.x * crops.size(), size.y, false, whole.get_format())
		for c in crops.size():
			sheet.blit_rect(crop_round(whole, on_screen(crops[c]), half), Rect2i(Vector2i.ZERO, size), Vector2i(size.x * c, 0))
		sheet.save_png("%s/%s/%s_%03d.png" % [FOLDER, part, _names[i], n])
	_node.material = _paints[0]
	_set_drawing(false)


func _foe(folder: StringName, id: StringName, at: Vector2, idle: bool = true) -> Actor:
	var data := root.get_node("Registry").call("get_resource", folder, id) as EnemyBase
	var body := data.scene.instantiate() as Actor
	body.data = data
	if idle:
		body.get_node(^"AIController").free()
	_wizard.get_parent().add_child(body)
	body.set_place(at)
	body.health.protect(100000.0)
	return body


func _burn(body: Node2D, seconds: float) -> void:
	_combat.call("apply_status", _wizard.id, body, &"burn", seconds, 4.0)


func _stand() -> void:
	var foe: Actor = _foe(&"enemies", &"splinter", _wizard.global_position + Vector2(70.0, 0.0))
	await settle(30)
	_burn(_wizard, 60.0)
	_burn(foe, 60.0)
	await settle(40)
	for n in _frames:
		await _frame("stand", n, [_wizard.global_position + CLOSE_MIDDLE, foe.global_position + CLOSE_MIDDLE], CLOSE)
		await settle(EVERY)
	foe.queue_free()


func _walk() -> void:
	var input: Node = root.get_node("PlayerInput")
	_burn(_wizard, 60.0)
	input.call("send_virtual", 0, &"move_left", 1.0)
	await settle(30)
	input.call("send_virtual", 0, &"move_left", 0.0)
	for n in _frames:
		var right: bool = n > 3 and n < 28
		input.call("send_virtual", 0, &"move_right", 1.0 if right else 0.0)
		await _frame("walk", n, [_wizard.global_position + CLOSE_MIDDLE], CLOSE)
		await settle(EVERY)


## From put on to burnt out.
func _end() -> void:
	var foe: Actor = _foe(&"enemies", &"rime_crook", _wizard.global_position + Vector2(70.0, 0.0))
	await settle(200)
	_burn(foe, 1.6)
	for n in _frames:
		await _frame("end", n, [foe.global_position + CLOSE_MIDDLE], CLOSE)
		await settle(EVERY + 1)
	foe.queue_free()


func _fight() -> void:
	var kinds: Array[StringName] = [&"splinter", &"rime_crook", &"ember_imp", &"bone_husk", &"storm_fork", &"spitter"]
	var foes: Array[Actor] = []
	var at: Vector2 = _wizard.global_position
	for i in 9:
		foes.append(_foe(&"enemies", kinds[i % kinds.size()], at + Vector2.from_angle(TAU * float(i) / 9.0 + 0.2) * Vector2(95.0, 60.0), false))
	await settle(60)
	for foe in foes:
		if is_instance_valid(foe):
			_burn(foe, 60.0)
	await settle(40)
	for n in _frames:
		await _frame("fight", n, [at + Vector2(0.0, -20.0)], Vector2i(130, 90))
		await settle(EVERY)
	for foe in foes:
		if is_instance_valid(foe):
			foe.queue_free()


func _boss() -> void:
	var boss: Actor = _foe(&"bosses", &"old_broom", _wizard.global_position + Vector2(0.0, -50.0))
	await settle(90)
	_burn(boss, 60.0)
	await settle(50)
	for n in mini(_frames, 2):
		await _frame("boss", n, [boss.global_position + Vector2(0.0, -56.0)], Vector2i(70, 90))
		await settle(20)
	boss.queue_free()

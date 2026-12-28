extends "res://tests/support/screenshot.gd"
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const BOLT: Shader = preload("res://content/spells/carriers/bolt/bolt.gdshader")
const ELEMENTS: Array[Resource] = [null,
	preload("res://content/spells/elements/fire/fire.tres"),
	preload("res://content/spells/elements/frost/frost.tres"),
	preload("res://content/spells/elements/lightning/lightning.tres"),
	preload("res://content/spells/elements/void/void.tres"),
]
var _shots: Node = null


func _init() -> void:
	warm_first = false


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	_shots = root.get_node("Projectiles")
	root.get_node("Feel").set("drive_engine", false)
	for p in 4:
		input.call("add_virtual_device", p)
	flow.call("start_run", 0)
	await settle(60)
	var row: Array[Actor] = []
	for p in 4:
		row.append(flow.call("get_wizard", p) as Actor)
	var foe: Actor = null
	for node: Node in root.find_children("*", "Actor", true, false):
		var other := node as Actor
		if other.data is EnemyBase:
			var mind: Node = other.get_node_or_null(^"AIController")
			if mind != null:
				mind.queue_free()
			if foe == null:
				foe = other
			else:
				other.set_place(other.place() + Vector2(0.0, 2000.0))
	var c: Vector2 = row[0].place()
	print("centre ", c, " foe ", foe)
	var stands: Array[Vector2] = [Vector2(48, 300), Vector2(45, 185), Vector2(590, 185), Vector2(570, 330)]
	for p in 4:
		Actor.set_place_of(row[p], stands[p])
		input.call("send_virtual_aim", p, Vector2.RIGHT if stands[p].x < 300.0 else Vector2.LEFT)
	foe.set_place(Vector2(555.0, 262.0))
	for layer: Node in root.find_children("*", "CanvasLayer", true, false):
		if str(layer.get_path()).contains("Hud"):
			(layer as CanvasLayer).visible = false
	await settle(60)
	for i in 5:
		_spawn(row[0].id, Vector2(110.0 + 90.0 * i, 303.0), 32.8, i)
	_spawn(row[1].id, Vector2(110.0, 180.0), 32.8, 1)
	_spawn(row[2].id, Vector2(520.0, 180.0), 32.8, 2)
	_spawn(row[3].id, Vector2(545.0, 325.0), 20.5, 3)
	_spawn(foe.id, Vector2(235.0, 165.0), 45.0, 0, ManagerScript.LOOK_ORB)
	_spawn(foe.id, Vector2(385.0, 165.0), 45.0, 4, ManagerScript.LOOK_ORB)
	await settle(24)
	for idea: String in OS.get_environment("IDEA").split(","):
		_set_idea(idea.to_int())
		await settle(2)
		await shot("big_%d" % idea.to_int())


func _set_idea(idea: int) -> void:
	for node: Node in _shots.find_children("*", "MultiMeshInstance2D", true, false):
		var m := (node as CanvasItem).material as ShaderMaterial
		if m != null:
			m.set_shader_parameter(&"big_idea", idea)


func _spawn(caster: int, at: Vector2, radius: float, e: int, extra: int = 0) -> void:
	var slot: int = _shots.call("spawn", caster, at, Vector2(3.0, 0.0), 600.0, radius, 0, 0, 0) as int
	_shots.call("set_carrier_card", slot, &"bolt", _shots.call("register_body", BOLT, ManagerScript.MESH_HEAD))
	if e > 0:
		_shots.call("set_core", slot, ELEMENTS[e].get("tint"))
	_shots.call("set_look", slot, (ManagerScript.pack_look(PackedInt32Array([int(ELEMENTS[e].get("look_layer"))])) if e > 0 else 0) | extra)

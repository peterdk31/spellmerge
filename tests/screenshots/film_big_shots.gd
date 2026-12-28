extends "res://tests/support/screenshot.gd"
## A player's biggest shots in a fight, for a film (`--write-movie`) or stills: SCENE picks what is cast (SCENES), each shot
## by player 1 from the left at foes that stand their ground. Prints the movie's frame it begins and ends at.
##
##   SCENE=globe godot --path . --write-movie x.avi --fixed-fps 60 --script res://tests/screenshots/film_big_shots.gd

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const MATERIALS: Array[StringName] = [&"fire", &"frost", &"lightning"]
## By name: its look (`big_way`), and its casts: how long after the last (seconds), the cards before and after the element.
const SCENES: Dictionary = {
	"globe": [0, 1.15, [&"bigger", &"bigger", &"bigger", &"bigger"], 3],
	"sun": [0, 1.25, [&"bigger", &"bigger", &"bigger", &"bigger", &"bigger"], 3],
	"grows": [0, 1.75, [&"growth", &"growth", &"slow", &"bigger", &"bigger"], 3],
	"element": [1, 1.0, [&"bigger", &"bigger", &"bigger", &"bigger"], 4],
	"crowd": [0, 0.9, [&"bigger", &"bigger", &"bigger", &"bigger", &"bigger"], 5],
	"read": [0, 1.0, [&"bigger", &"bigger", &"bigger", &"bigger", &"bigger"], 4],
}
## A crowd is met by both looks in turn: every other shot has one Bigger fewer.
const MIXED: StringName = &"crowd"

## An open room, so a big shot flies its whole way.
const ROOM: RoomBase = preload("res://content/rooms/crypt/boss_broom/boss_broom.tres")

var _flow: Node = null


func _init() -> void:
	pin_room = false
	warm_first = OS.has_feature("movie")


func take() -> void:
	var movie: bool = OS.has_feature("movie")
	var scene: String = OS.get_environment("SCENE")
	var told: Array = SCENES[scene]
	_flow = root.get_node("Flow")
	var input: Node = root.get_node("PlayerInput")
	var spells: Node = root.get_node("Spells")
	input.call("add_virtual_device", 0)
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), ROOM))
	_flow.call("start_run", 0)
	await settle(60)
	var wizard: Actor = _flow.call("get_wizard", 0) as Actor
	wizard.health.invincible = true
	for layer: Node in root.find_children("*", "CanvasLayer", true, false):
		if str(layer.get_path()).contains("Hud"):
			(layer as CanvasLayer).visible = false
	for id: StringName in [&"ember_imp", &"rime_crook", &"storm_fork"] if scene != "crowd" else [&"ember_imp", &"ember_imp", &"rime_crook", &"rime_crook", &"storm_fork", &"storm_fork"]:
		EventBus.of(root).apply_command(&"dev_spawn_requested", [0, id])
	print("he stands at ", wizard.place())
	await settle(100)
	var foes: Array[Actor] = []
	for node: Node in root.find_children("*", "Actor", true, false):
		var body := node as Actor
		if body.data is EnemyBase:
			foes.append(body)
			body.health.invincible = false
	_line_up(foes, scene)
	_set_way(int(told[0]))
	var staffs: Array[CompiledStaff] = []
	for element: StringName in MATERIALS + ([&"void"] as Array[StringName]):
		var cards: Array[StringName] = []
		cards.assign(told[2])
		if scene == MIXED and staffs.size() % 2 == 1:
			cards.pop_back()
		cards.append_array([element, &"bolt"] as Array[StringName])
		staffs.append(spells.call("compile_staff", cards, STAFF, 1.0, 20) as CompiledStaff)
	if movie:
		draw_between = true
		_set_drawing(true)
	print("FILM from %d" % Engine.get_frames_drawn())
	var frame: int = 0
	for n in int(told[3]):
		_line_up(foes, scene)
		Actor.set_place_of(wizard, Vector2(322.0, 262.0))
		input.call("send_virtual_aim", 0, Vector2.RIGHT)
		spells.call("install_staff", wizard.id, 3, staffs[n % staffs.size()])
		spells.call("cast_staff", wizard.id, 3, wizard.place(), Vector2.RIGHT, 1000.0)
		if scene == "read" and not foes[0].health.is_depleted():
			_foes_shoot(spells, foes[0])
		for tick in int(float(told[1]) * 60.0):
			await physics_frame
			frame += 1
			if not movie and frame % (6 if scene == "read" else 20) == 0:
				await _still(scene, frame)
	for tick in 25:
		await physics_frame
		frame += 1
		if not movie and frame % (6 if scene == "read" else 20) == 0:
			await _still(scene, frame)
	print("FILM to %d" % Engine.get_frames_drawn())


## The foes that live, back where they stood; a growing shot has farther to fly.
func _line_up(foes: Array[Actor], scene: String) -> void:
	var from: float = 540.0 if scene == "grows" else 500.0
	var apart: float = 17.0 if scene == "grows" else 38.0
	for n in foes.size():
		if is_instance_valid(foes[n]) and not foes[n].health.is_depleted():
			foes[n].set_place(Vector2(from + apart * (n % 3), 222.0 + 38.0 * (n / 3)))


## A foe's own fire and frost shots, straight through what the player has flying: is each seen over it?
func _foes_shoot(spells: Node, foe: Actor) -> void:
	for n in 8:
		var cards: Array[StringName] = [MATERIALS[n % 3], &"bolt"]
		spells.call("install_staff", foe.id, 3, spells.call("compile_staff", cards, STAFF, 1.0, 20) as CompiledStaff)
		spells.call("cast_staff", foe.id, 3, Vector2(470.0 + 14.0 * (n % 2), 222.0 + 11.0 * n), Vector2.LEFT, 1000.0)


func _still(scene: String, frame: int) -> void:
	save(await grab(), "film_%s_%03d" % [scene, frame])


## PROTOTYPE: which of the looks, on every batch that has them.
func _set_way(way: int) -> void:
	for node: Node in root.find_children("*", "MultiMeshInstance2D", true, false):
		var material := (node as CanvasItem).material as ShaderMaterial
		if material != null:
			material.set_shader_parameter(&"big_way", way)

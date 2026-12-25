extends "res://tests/support/screenshot.gd"
## The picture round of the gardens' new look (2026-12-25): each room calm (`look_<room>_calm`), with a
## fight in it (`_fight`: shots through the beds, foes winding up) and the whole of it from further off (`_whole`).
## `SHOTS_ROOM=knot,rake,grave`: those alone.

const PinnedRunScript := preload("res://bench/pinned_run.gd")
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DIBBER: String = "res://content/enemies/dibber/dibber.tres"
const HOE: String = "res://content/enemies/hoe/hoe.tres"
const CAN: String = "res://content/enemies/watering_can/watering_can.tres"
const TOPIARY: String = "res://content/enemies/topiary/topiary.tres"
const CUDGEL: String = "res://content/enemies/tomb_cudgel/tomb_cudgel.tres"
const MOTH: String = "res://content/enemies/moth_rod/moth_rod.tres"
## Each room: its data, where the wizard stands calm and fighting, the foes and their places.
const ROOMS: Dictionary[String, Array] = {
	"knot": ["res://content/rooms/gardens/gardens_knot/gardens_knot.tres", Vector2(340.0, 300.0), Vector2(330.0, 306.0),
		[[DIBBER, Vector2(190.0, 192.0)], [HOE, Vector2(410.0, 246.0)], [CAN, Vector2(540.0, 290.0)], [HOE, Vector2(420.0, 400.0)], [DIBBER, Vector2(500.0, 240.0)]]],
	"rake": ["res://content/rooms/gardens/rake_lawn/rake_lawn.tres", Vector2(330.0, 300.0), Vector2(330.0, 300.0),
		[[DIBBER, Vector2(190.0, 200.0)], [HOE, Vector2(440.0, 260.0)], [CAN, Vector2(530.0, 330.0)], [HOE, Vector2(400.0, 380.0)], [TOPIARY, Vector2(480.0, 190.0)]]],
	"grave": ["res://content/rooms/graveyard/grave_open/grave_open.tres", Vector2(330.0, 260.0), Vector2(330.0, 260.0),
		[[CUDGEL, Vector2(440.0, 220.0)], [MOTH, Vector2(480.0, 290.0)], [CUDGEL, Vector2(230.0, 290.0)]]],
}


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Cover"]):
		return
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	var asked: String = OS.get_environment("SHOTS_ROOM")
	for shot_name: String in ROOMS:
		if asked == "" or asked.split(",").has(shot_name):
			await _room(shot_name, ROOMS[shot_name])


func _room(asked: String, row: Array) -> void:
	var room: RoomBase = ResourceLoader.load(row[0]) as RoomBase
	var flow: Node = root.get_node("Flow")
	flow.set("run_id_to_play", PinnedRunScript.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not flow.call("start_run", 0) or not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null, 600):
		fail("%s did not start" % room.id)
		return
	var wizard := flow.call("get_wizard", 0) as Actor
	wizard.health.max_health = 1000.0
	wizard.health.health = 1000.0
	await settle(120)
	for body: Variant in (flow.get("_enemies") as Array) + (flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	wizard.set_place(row[1])
	await settle(160)
	var hud := root.get_node("Hud") as CanvasLayer
	hud.visible = false
	await shot("look_%s_calm" % asked)
	hud.visible = true
	await _fight(asked, wizard, row[2], row[3])
	hud.visible = false
	await _whole(asked, room)
	hud.visible = true
	flow.call("stop_run")
	await settle(10)


func _fight(asked: String, wizard: Actor, at: Vector2, places: Array) -> void:
	wizard.set_place(at)
	var foes: Array[Actor] = []
	for place: Array in places:
		var foe := RoomContents.make_body(ResourceLoader.load(place[0]) as EnemyBase) as Actor
		wizard.get_parent().add_child(foe)
		foe.set_place(place[1])
		foe.mover.speed = 0.0
		foes.append(foe)
	_install(wizard, [&"plus_two", &"bolt"])
	# The warnings are on ("Enemy attack warnings"), and two foes at least are well into a wind-up.
	(root.get_node("Feel").find_child("Lanes", true, false) as Node).call("set_shown", TelegraphLanes.Kind.ENEMY, true)
	var warned: Callable = func(from: float) -> bool: return foes.filter(func(foe: Actor) -> bool: return is_instance_valid(foe) and foe.seen.is_telegraphing() and foe.seen.telegraph_progress() > from).size() >= 2
	# Its shots go through the flowers on the right and at the nearest foe.
	await wait_for(warned.bind(0.3), 900)
	for way: Vector2 in [Vector2(1.0, -0.36), Vector2(1.0, 0.05), Vector2(1.0, 0.38)]:
		_cast(wizard, at + way.normalized() * 14.0, way.normalized())
		await settle(4)
	await settle(2)
	await shot("look_%s_fight" % asked)
	for foe in foes:
		if is_instance_valid(foe):
			foe.queue_free()
	await settle(90)


## The whole room in one picture. Feel is held for it: its party camera eases the zoom back every frame.
func _whole(shot_name: String, room: RoomBase) -> void:
	var feel: Node = root.get_node("Feel")
	feel.process_mode = Node.PROCESS_MODE_DISABLED
	var size: Vector2 = PieceShape.of_room(room).size
	var camera: Camera2D = root.get_viewport().get_camera_2d()
	camera.limit_enabled = false
	Actor.set_place_of(camera, size * 0.5)
	camera.offset = Vector2.ZERO
	camera.zoom = Vector2.ONE * (minf(640.0 / size.x, 360.0 / size.y) * float(PictureGrid.scale_in(root)))
	camera.reset_smoothing()
	await settle(3)
	await shot("look_%s_whole" % shot_name)
	feel.process_mode = Node.PROCESS_MODE_INHERIT


func _install(body: Actor, cards: Array) -> void:
	var spells: Node = root.get_node("Spells")
	var typed: Array[StringName] = []
	typed.assign(cards)
	spells.call("install_staff", body.id, 1, spells.call("compile_staff", typed, STAFF))


func _cast(body: Actor, at: Vector2, way: Vector2) -> void:
	root.get_node("Spells").call("cast_staff", body.id, 1, at, way, 100.0)

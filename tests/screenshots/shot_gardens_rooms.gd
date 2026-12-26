extends "res://tests/support/screenshot.gd"
## The castle gardens' rooms as they are played (CG3, docs/milestones/castle-gardens.md): the wizard on the
## gravel, foes on lawn and gravel, everyone's shots in the air. Saves `gardens_<room>`, and the whole room from
## further off as `gardens_<room>_whole`; `SHOTS_PART=crossing`, say: that room alone, `quiet` the ones without a fight.

const PinnedRunScript := preload("res://bench/pinned_run.gd")
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const FOES: Array[EnemyBase] = [
	preload("res://content/enemies/splinter/splinter.tres"),
	preload("res://content/enemies/storm_fork/storm_fork.tres"),
	preload("res://content/enemies/crypt_mite/crypt_mite.tres"),
	preload("res://content/enemies/spitter/spitter.tres"),
]
## Each room's picture: its name, the wizard's place and each foe's.
const ROOMS: Array[Array] = [
	["crossing", preload("res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres"), Vector2(372.0, 240.0), [Vector2(500.0, 210.0), Vector2(656.0, 226.0), Vector2(484.0, 290.0), Vector2(184.0, 306.0)]],
	["trial", preload("res://content/rooms/gardens/gardens_trial/gardens_trial.tres"), Vector2(480.0, 300.0), [Vector2(600.0, 180.0), Vector2(690.0, 296.0), Vector2(570.0, 330.0), Vector2(250.0, 270.0)]],
	["long_walk", preload("res://content/rooms/gardens/gardens_long_walk/gardens_long_walk.tres"), Vector2(230.0, 230.0), [Vector2(500.0, 210.0), Vector2(440.0, 250.0), Vector2(384.0, 120.0), Vector2(150.0, 300.0)]],
	["maze", preload("res://content/rooms/gardens/gardens_maze/gardens_maze.tres"), Vector2(372.0, 270.0), [Vector2(620.0, 300.0), Vector2(520.0, 340.0), Vector2(500.0, 120.0), Vector2(260.0, 300.0)]],
	["avenue", preload("res://content/rooms/gardens/gardens_avenue/gardens_avenue.tres"), Vector2(390.0, 214.0), [Vector2(620.0, 200.0), Vector2(540.0, 212.0), Vector2(404.0, 136.0), Vector2(228.0, 300.0)]],
	["kitchen", preload("res://content/rooms/gardens/gardens_kitchen/gardens_kitchen.tres"), Vector2(400.0, 256.0), [Vector2(560.0, 236.0), Vector2(620.0, 280.0), Vector2(448.0, 120.0), Vector2(230.0, 240.0)]],
	["knot", preload("res://content/rooms/gardens/gardens_knot/gardens_knot.tres"), Vector2(336.0, 300.0), [Vector2(520.0, 288.0), Vector2(600.0, 250.0), Vector2(416.0, 410.0), Vector2(200.0, 320.0)]],
	["corner", preload("res://content/rooms/gardens/gardens_corner/gardens_corner.tres"), Vector2(312.0, 416.0), [Vector2(440.0, 400.0), Vector2(690.0, 430.0), Vector2(180.0, 150.0), Vector2(520.0, 150.0)]],
	["pond", preload("res://content/rooms/gardens/gardens_pond/gardens_pond.tres"), Vector2(300.0, 300.0), [Vector2(540.0, 280.0), Vector2(416.0, 190.0), Vector2(620.0, 320.0), Vector2(340.0, 400.0)]],
]
## The rooms with nobody to fight, or whose picture is of the place alone.
const QUIET: Dictionary[String, RoomBase] = {
	"rest": preload("res://content/rooms/gardens/gardens_rest/gardens_rest.tres"),
	"fountain": preload("res://content/rooms/gardens/gardens_fountain/gardens_fountain.tres"),
	"shop": preload("res://content/rooms/gardens/gardens_shop/gardens_shop.tres"),
	"spellmerger": preload("res://content/rooms/gardens/gardens_spellmerger/gardens_spellmerger.tres"),
	"challenge": preload("res://content/rooms/gardens/gardens_challenge/gardens_challenge.tres"),
	"arbour": preload("res://content/rooms/gardens/gardens_arbour/gardens_arbour.tres"),
	"tools": preload("res://content/rooms/gardens/gardens_tools/gardens_tools.tres"),
	"terrace": preload("res://content/rooms/gardens/gardens_terrace/gardens_terrace.tres"),
	"nook": preload("res://content/rooms/gardens/gardens_nook/gardens_nook.tres"),
	"hollow": preload("res://content/rooms/gardens/gardens_hollow/gardens_hollow.tres"),
	"rake_lawn": preload("res://content/rooms/gardens/rake_lawn/rake_lawn.tres"),
	"shears_hall": preload("res://content/rooms/gardens/boss_shears/boss_shears.tres"),
}


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Cover"]):
		return
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var asked: String = OS.get_environment("SHOTS_PART")
	for row: Array in ROOMS:
		if asked == "" or asked == row[0]:
			await _room(row[0], row[1] as RoomBase, row[2], row[3])
	for shot_name: String in QUIET:
		if asked == "" or asked == shot_name or asked == "quiet":
			await _quiet(shot_name, QUIET[shot_name])


func _room(shot_name: String, room: RoomBase, at: Vector2, places: Array) -> void:
	var flow: Node = root.get_node("Flow")
	flow.set("run_id_to_play", PinnedRunScript.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not flow.call("start_run", 0):
		fail("the run did not start in %s" % room.id)
		return
	var wizard := flow.call("get_wizard", 0) as Actor
	await settle(120)
	for body: Variant in (flow.get("_enemies") as Array) + (flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	var foes: Array[Actor] = []
	for i in FOES.size():
		var foe: Actor = RoomContents.make_body(FOES[i]) as Actor
		wizard.get_parent().add_child(foe)
		foe.set_place(places[i])
		foes.append(foe)
	wizard.set_place(at)
	_install(wizard, [&"plus_two", &"bolt"])
	for foe in foes:
		_install(foe, [&"bolt"])
	await settle(20)
	for volley in 3:
		wizard.set_place(at)
		_cast(wizard, at + Vector2(15.0, -4.0), Vector2(1.0, 0.03))
		for i in foes.size():
			if not is_instance_valid(foes[i]):
				continue
			foes[i].set_place(places[i])
			var way: Vector2 = (places[i] as Vector2).direction_to(at)
			_cast(foes[i], (places[i] as Vector2) + way * 14.0, way)
		await settle(9)
	await shot("gardens_" + shot_name)
	await _whole(shot_name, room)
	flow.call("stop_run")
	await settle(10)


## The place alone, nobody in it but the wizard.
func _quiet(shot_name: String, room: RoomBase) -> void:
	var flow: Node = root.get_node("Flow")
	flow.set("run_id_to_play", PinnedRunScript.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not flow.call("start_run", 0):
		fail("the run did not start in %s" % room.id)
		return
	await settle(120)
	await _whole(shot_name, room)
	flow.call("stop_run")
	await settle(10)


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
	await shot("gardens_%s_whole" % shot_name)
	feel.process_mode = Node.PROCESS_MODE_INHERIT


func _install(body: Actor, cards: Array[StringName]) -> void:
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", body.id, 1, spells.call("compile_staff", cards, STAFF))


func _cast(body: Actor, from: Vector2, way: Vector2) -> void:
	root.get_node("Spells").call("cast_staff", body.id, 1, from, way, 100.0)

extends "res://tests/support/screenshot.gd"
## The castle gardens' rooms as they are played (CG3, docs/milestones/castle-gardens.md): the wizard on the
## gravel, foes on lawn and gravel, everyone's shots in the air. Saves `gardens_<room>`; `SHOTS_PART=crossing`
## or `trial`: that room alone.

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
]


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
	flow.call("stop_run")
	await settle(10)


func _install(body: Actor, cards: Array[StringName]) -> void:
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", body.id, 1, spells.call("compile_staff", cards, STAFF))


func _cast(body: Actor, from: Vector2, way: Vector2) -> void:
	root.get_node("Spells").call("cast_staff", body.id, 1, from, way, 100.0)

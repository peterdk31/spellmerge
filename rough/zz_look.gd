extends "res://tests/support/screenshot.gd"
const PinnedRunL := preload("res://bench/pinned_run.gd")
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const FOES: Array[Array] = [["splinter", Vector2(470, 130)], ["storm_fork", Vector2(566, 186)], ["crypt_mite", Vector2(420, 236)], ["spitter", Vector2(120, 200)]]

func _init() -> void:
	pin_room = false
	warm_first = false

func take() -> void:
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	var registry: Node = root.get_node("Registry")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var k: String = OS.get_environment("LOOK")
	var room: RoomBase = registry.call("get_resource", &"rooms", StringName("zz_look_" + k)) as RoomBase
	flow.set("run_id_to_play", PinnedRunL.pin(registry, room, &"", RoomKind.FILL_NONE))
	if not flow.call("start_run", 0):
		fail("no run")
		return
	var w := flow.call("get_wizard", 0) as Actor
	for layer: Node in root.get_node("Hud").find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	await settle(120)
	var bodies: Array[Actor] = []
	for row: Array in FOES:
		var base: Resource = registry.call("get_resource", &"enemies", StringName(row[0]))
		if base == null:
			print("no ", row[0]); continue
		var foe: Actor = RoomContents.make_body(base) as Actor
		w.get_parent().add_child(foe)
		foe.set_place(row[1])
		bodies.append(foe)
	w.set_place(Vector2(330, 184))
	spells.call("install_staff", w.id, 1, spells.call("compile_staff", [&"plus_two", &"bolt"] as Array[StringName], STAFF))
	for b in bodies:
		spells.call("install_staff", b.id, 1, spells.call("compile_staff", [&"bolt"] as Array[StringName], STAFF))
	await settle(20)
	for i in 3:
		w.set_place(Vector2(330, 184))
		spells.call("cast_staff", w.id, 1, Vector2(345, 180), Vector2(1, 0.03), 100.0)
		for n in bodies.size():
			bodies[n].set_place(FOES[n][1])
			var from: Vector2 = FOES[n][1]
			spells.call("cast_staff", bodies[n].id, 1, from + from.direction_to(Vector2(330, 200)) * 14.0, from.direction_to(Vector2(330, 196)), 100.0)
		await settle(9)
	for n in bodies.size():
		bodies[n].set_place(FOES[n][1])
	save(await grab(), "zz_look_" + k)

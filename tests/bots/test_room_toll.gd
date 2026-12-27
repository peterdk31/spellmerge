extends "res://tests/support/suite.gd"
## Tests for what a playtest says each room cost (tests/bots/room_toll.gd): the health lost and the downs by
## room and seat, and who took it; a heal is none, and a wizard on a bridge is still in its room.

const RoomTollScript := preload("res://tests/bots/room_toll.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")


func after_each() -> void:
	(root.get_node("Flow") as FlowScript).stop_run()
	root.get_node("PlayerInput").call("leave", 0)
	await commands_applied()


func test_each_room_keeps_its_own_toll() -> void:
	var flow := root.get_node("Flow") as FlowScript
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	check(flow.start_run(0), "a run starts")
	var map: BiomeMap = flow.biome.map
	var wizard := flow.get_wizard(0) as Actor
	var events: EventBus = EventBus.of(root)
	var toll := RoomTollScript.new()
	toll.hear(events, root.get_node("Actors") as RoomTollScript.ActorsScript)
	events.hit_landed.emit(-1, wizard, 5.0, Vector2.ZERO, &"shot", 0, &"bolt")
	check(toll.lines().is_empty(), "in no room yet")
	toll.step(PackedInt32Array([0]), map)
	events.hit_landed.emit(-1, wizard, 7.0, Vector2.ZERO, &"shot", 0, &"bolt")
	events.hit_landed.emit(-1, wizard, 9.0, Vector2.ZERO, &"heal", 0, &"mend")
	toll.step(PackedInt32Array([map.rooms()]), map)
	events.hit_landed.emit(wizard.id, wizard, 3.0, Vector2.ZERO, &"shot", 0, &"bolt")
	toll.step(PackedInt32Array([1]), map)
	events.hit_landed.emit(-1, wizard, 20.0, Vector2.ZERO, &"shot", 0, &"bolt")
	toll._on_player_downed(0)
	var barrel := Actor.new()
	barrel.prop = PropBase.new()
	barrel.prop.id = &"some_barrel"
	check_equal(toll._name_of(barrel, wizard), "some_barrel", "a prop that burst is no wizard")
	barrel.free()
	check_equal([toll.lost(0, 0), toll.lost(1, 0)], [10.0, 20.0], "each its own, the bridge's to the room it came from")
	check_equal([toll.downs(0, 0), toll.downs(1, 0)], [0, 1], "down in the second")
	var lines: PackedStringArray = toll.lines()
	check_equal(lines.size(), 2, "a line a room")
	check(lines[0].contains("P1 10") and lines[0].contains("nobody 7, itself 3"), "who took it, the hardest first: %s" % lines[0])
	check(lines[1].contains("P1 20 (down 1)"), "and who went down: %s" % lines[1])
	toll.clear()
	check(toll.lines().is_empty(), "a new run begins with none")

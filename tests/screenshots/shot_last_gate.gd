extends "res://tests/support/screenshot.gd"
## The world run's last gate open in each place's boss hall (open-world OW12; the owner, 2026-12-25: it
## opens where the last boss fell): for each place the world run as the game has it, every other boss
## said to be down, the hall's own killed where it stands as it wakes; the hall some seconds later, its
## rewards and whatever the boss leaves there (`last_gate_<place>`), and the large map with the gate's mark
## (`last_gate_<place>_map`).
##
## `-- --place=shore` takes one place's alone; `-- --players=4` plays them with four, all in the hall
## (`last_gate_<place>_4`).
##
## `-- --opening` adds the gate opening once more as they stand (`..._opening_<n>`, at OPENING seconds from its
## first crack), then with one wizard in it and with all but one (`..._in_<n>`); each says where the gate is
## in it (`GATE <picture> <x> <y>`), to cut a strip by.

## The most ticks the boss is waited for, and how long after its death the picture is taken.
const MOST: int = 2400
const AFTER: int = 660
const SEED: int = 7
const OPENING: PackedFloat32Array = [0.1, 0.4, 0.55, 0.75, 1.0, 1.7]

## How many play, and what ends each picture's name.
var _players: int = 1
var _ending: String = ""
var _opening: bool = false


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Projectiles", "Hud"]):
		return
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	SessionRules.machine().boss_intros = 0
	var only: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--place="):
			only = argument.get_slice("=", 1)
		elif argument.begins_with("--players="):
			_players = clampi(int(argument.get_slice("=", 1)), 1, 4)
		elif argument == "--opening":
			_opening = true
	for seat in range(1, _players):
		input.call("add_virtual_device", seat)
	_ending = "_%d" % _players if _players > 1 else ""
	# The run without its last place, the wizard's castle: one with it ends there, and has no gate.
	var run := (root.get_node("Registry").call(&"get_resource", &"runs", &"crypt") as RunDefinition).copied()
	run.id = &"crypt_without_the_castle"
	run.world.biomes_held = run.last_place()
	root.get_node("Registry").call(&"add", &"runs", run)
	root.get_node("Flow").set(&"run_id_to_play", run.id)
	for place in run.world_biomes():
		var named: StringName = run.biomes[place].biome
		if only.is_empty() or only == named:
			await _hall_of(place, named)


func _hall_of(place: int, named: StringName) -> void:
	var flow: Node = root.get_node("Flow")
	seed(SEED)
	if not flow.call(&"start_run", 0):
		fail("the run did not start")
		return
	await settle(20)
	var map: BiomeMap = (flow.get(&"biome") as BiomeWorld).map
	var life := flow.get(&"life") as RoomLife
	var hall: int = -1
	for room in map.rooms():
		if map.room_kinds[room] == &"boss":
			if map.biome_of(room) == place:
				hall = room
			else:
				life.set_flag(room, RoomLife.CLEARED, true)
	var grid := root.get_node("Projectiles").call(&"grid") as RoomGrid
	var wizard := flow.call(&"get_wizard", 0) as Actor
	var middle: Vector2 = (flow.get(&"biome") as BiomeWorld).room_rect(hall).get_center()
	wizard.set_local_place(middle)
	await settle(30)
	for seat in _players:
		(flow.call(&"get_wizard", seat) as Actor).set_local_place(grid.nearest_ground(middle + Vector2(-30.0 + 20.0 * seat, 80.0), 10.0))
	var fell: Callable = func() -> bool:
		for seat in _players:
			(flow.call(&"get_wizard", seat) as Actor).health.call(&"reset", 1000.0)
		for enemy: Node in (flow.get(&"_enemies") as Array).duplicate():
			var foe := enemy as Actor
			if foe != null and foe.spawn_waits:
				wizard.set_local_place(grid.nearest_ground(foe.local_place() + Vector2(0.0, 40.0), 10.0))
			elif foe != null and not foe.is_spawning() and not foe.is_dying() and foe.room == hall:
				foe.combat.call("hit", wizard.id, foe, 1.0e6, Vector2.RIGHT)
		return life.has(hall, RoomLife.CLEARED)
	if not await wait_for(fell, MOST):
		fail("%s: its boss did not fall" % named)
		return
	var gates := flow.get(&"gates") as GatherDoors
	var gate: Vector2 = gates.portal_area.get_center()
	for seat in _players:
		(flow.call(&"get_wizard", seat) as Actor).set_local_place(grid.nearest_ground(gate + Vector2(-70.0 if seat % 2 == 0 else 70.0, -10.0 + 20.0 * float(seat / 2)), 10.0))
	await settle(AFTER)
	print("last gate in %s: hall %s, gate %s of its middle, drops %s" % [named, map.room_templates[hall], gate - middle, (flow.get(&"graves") as Graves).drops])
	await shot("last_gate_%s%s" % [named, _ending])
	if _opening:
		await _open_again(flow, gate, "last_gate_%s%s" % [named, _ending])
	await _map(flow, named, hall)
	flow.call(&"stop_run")
	await settle(5)


## The gate at `gate` opening anew, picture by picture, then wizards stepping in.
func _open_again(flow: Node, gate: Vector2, named: String) -> void:
	var hole := (root.get_node("Feel").call(&"gather_doors") as Node).call(&"hole") as Node2D
	hole.call(&"open_at", hole.position, false)
	var frames: int = 0
	for n in OPENING.size():
		var until: int = roundi(OPENING[n] * 60.0)
		await settle(until - frames)
		frames = until
		await _gate_shot(hole, "%s_opening_%d" % [named, n])
	for inside: int in [1, _players - 1]:
		if inside < 1:
			continue
		for seat in inside:
			(flow.call(&"get_wizard", seat) as Actor).set_local_place(gate + Vector2(-12.0 + 24.0 * float(seat % 2), -4.0 + 16.0 * float(seat / 2)))
		await settle(60)
		await _gate_shot(hole, "%s_in_%d" % [named, inside])


func _gate_shot(hole: Node2D, named: String) -> void:
	save(await grab(), named)
	var at: Vector2 = on_screen(hole.global_position)
	print("GATE %s %d %d" % [named, roundi(at.x), roundi(at.y)])


## The large map, every room seen, the hall picked (as a player does with the d-pad), so it is in the frame.
func _map(flow: Node, named: StringName, hall: int) -> void:
	var seen := (flow.get(&"party_map") as PartyMap).seen
	for room in seen.size():
		seen[room] = PartyMap.ENTERED
	(flow.get(&"party_map") as PartyMap).seen = seen
	flow.call(&"_tell_seen", false)
	await settle(10)
	await _tap_map()
	EventBus.of(root).map_pick_changed.emit(0, hall, PackedInt32Array([-1, -1, -1, -1]))
	await settle(90)
	await shot("last_gate_%s_map%s" % [named, _ending])
	await _tap_map()
	await settle(30)


func _tap_map() -> void:
	for down: bool in [true, false]:
		var press := InputEventKey.new()
		press.physical_keycode = KEY_M
		press.pressed = down
		root.get_node("PlayerInput").call("handle_event", press)
		await settle(3)

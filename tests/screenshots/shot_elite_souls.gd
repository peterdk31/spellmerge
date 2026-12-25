extends "res://tests/support/screenshot.gd"
## Screenshots of an elite whose rolled staff carries the Staff Souls sigil (content/staff_rolls; the
## owner, 2026-12-04: "Yes, staffs and elites too"; gameplay/ai/README.md, "Souls"): on the split test
## map (tests/support/biome_maps.gd) the court a challenge room with one elite spitter holding a staff
## `EliteStaffs` rolls, the sigil added to it; its souls gather round it and fight P1, who stands a few
## cells off (`elite_souls_fight`, the whole screen; `elite_souls_4x`, a crop of the elite and its souls).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const RunScript := preload("res://gameplay/run/run.gd")
const WEST: int = 1
const EAST: int = 2


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Registry", "Entities"]):
		return
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var entities: Node = root.get_node("Entities")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[WEST] = &"fight"
	map.room_kinds[EAST] = &"challenge"
	var rules: Dictionary = RunScript.elite_rules(registry)
	var builder: StaffBuilder = RunScript.elite_builder(registry, (registry.call(&"run_content") as RunContent).cards)
	var rows: Array = EliteStaffs.rows_of(rules, builder, Sim.seeded(12), EAST, 3, 0)
	if rows.is_empty():
		fail("no staff rolled")
		return
	var row: Array = rows[0]
	var sigils: PackedStringArray = row[StaffRow.SIGILS]
	sigils.append("staff_souls")
	row[StaffRow.SIGILS] = sigils
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.of([&"spitter"], 0, 0, 0.0, 0.0, [&"faster"], [rows])]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("no wizard")
		return
	await settle(20)
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 48.0)
	await settle(10)
	flow.call("stand_all_now")
	# A lambda captures a local by value: the elite found is kept in an Array.
	var found: Array[Actor] = []
	if not await wait_for(func() -> bool:
		found.clear()
		for enemy: Node in flow.get(&"_enemies"):
			var body := enemy as Actor
			if body != null and body.room == EAST and body.is_elite() and not body.is_spawning():
				found.append(body)
		return not found.is_empty(), 240):
		fail("the elite did not stand")
		return
	var elite: Actor = found[0]
	# Staged: P1 stands still a few cells off (not kept from harm: an invincible wizard is no target).
	Actor.set_local_place_of(wizard, elite.local_place() + Vector2(-140, 30))
	var souls: Callable = func() -> int: return (entities.call("souls_of", elite.id) as Array).size()
	if not await wait_for(func() -> bool: return souls.call() >= 2, 900):
		fail("only %d souls came" % souls.call())
		return
	for i in 50:
		await physics_frame
	await shot("elite_souls_fight")
	await snap((elite.global_position + wizard.global_position) * 0.5 + Vector2(0.0, -8.0), "elite_souls_4x", Vector2i(100, 56), 4)
	flow.call("stop_run")
	await create_timer(0.3).timeout

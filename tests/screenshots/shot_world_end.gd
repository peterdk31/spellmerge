extends "res://tests/support/screenshot.gd"
## Screenshots of a world's run's end and a boss gate's invitation (open-world OW12,
## docs/milestones/open-world.md, decisions 16 and 17): a world of two crypt levels
## (tests/support/world_walk.gd, no fights) played as one map.
##
## Shots: P1 in the start biome's boss room, its boss down and the second biome's not, the last gate
## shut (a ring of stone, its lamps held red: last_gate_shut, crop last_gate_shut_crop); the second
## biome's boss down, the last gate open (last_gate_open, crop); P1 at the start biome's boss gate
## while P2 stands in the second biome: the gate opens with P1 alone and P2's view shows the prompt
## "<glyph> to join the boss" with its bar (boss_join_prompt, crop boss_join_prompt_crop); and every
## boss down, P1 in the last gate and P2 brought in from the other biome, materializing (last_gate_brought,
## crop), and the run's end reached: the departure, back in the hub (run_end_reached; the end panels'
## summary is the run area's, which a world made by hand has not: tests/gameplay/flow/test_run_end.gd).

const WorldWalk := preload("res://tests/support/world_walk.gd")
const SEED: int = 1
const CROP := Vector2i(80, 56)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Hud"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	if not await _last_gate():
		return
	input.call("add_virtual_device", 1)
	if not await _boss_prompt():
		return
	await _run_end()


func _seen_all(flow: Node, map: BiomeMap) -> void:
	for room in map.rooms():
		(flow.get("party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	flow.call("_tell_seen", false)


func _last_gate() -> bool:
	var flow: Node = root.get_node("Flow")
	var walk := WorldWalk.new(root)
	if not walk.begin(SEED):
		fail("the world did not start")
		return false
	await settle()
	var gates: GatherDoors = flow.get("gates") as GatherDoors
	var boss: int = walk.boss_room(0)
	flow.call("_enter_biome_room", boss)
	_seen_all(flow, walk.map)
	var portal: Vector2 = gates.portal_area.get_center()
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, portal + Vector2(0.0, 72.0))
	await settle(60)
	var image: Image = await grab()
	save(image, "last_gate_shut")
	save_crop(image, on_screen(portal), "last_gate_shut_crop", CROP)
	flow.call("_enter_biome_room", walk.boss_room(1))
	await settle(40)
	image = await grab()
	save(image, "last_gate_open")
	save_crop(image, on_screen(portal), "last_gate_open_crop", CROP)
	flow.call("stop_run")
	await settle(5)
	return true


func _boss_prompt() -> bool:
	var flow: Node = root.get_node("Flow")
	var walk := WorldWalk.new(root)
	if not walk.begin(SEED):
		fail("the second world did not start")
		return false
	await settle()
	var biome: BiomeWorld = flow.get("biome") as BiomeWorld
	var gates: GatherDoors = flow.get("gates") as GatherDoors
	var boss: int = walk.boss_room(0)
	var door: int = gates.door_rooms.find(boss)
	# Each seat in its own view, as two players far apart see it.
	root.get_node("Feel").call("set_split_mode", SplitScreenSetting.EQUAL)
	var far := flow.call("get_wizard", 1) as Actor
	if far == null:
		fail("no second wizard")
		return false
	Actor.set_place_of(far, biome.room_rect(walk.map.first_room(1)).get_center())
	await settle(30)
	Actor.set_place_of(flow.call("get_wizard", 0) as Actor, biome.bridge_rect(gates.door_bridges[door]).get_center())
	if not await wait_for(func() -> bool: return gates.is_open(boss), 300):
		fail("the boss gate did not open")
		return false
	var prompts: Control = root.get_node("Hud").call("get_boss_join_prompts") as Control
	if not await wait_for(func() -> bool: return bool(prompts.call("wants", 1)), 120):
		fail("P2 was not offered the boss")
		return false
	await settle(30)
	var image: Image = await grab()
	save(image, "boss_join_prompt")
	var hint: Control = prompts.call("prompt_of", 1) as Control
	save_crop(image, hint.get_global_rect().get_center() * (Vector2(image.get_size()) / root.get_visible_rect().size), "boss_join_prompt_crop", Vector2i(110, 40), 3)
	root.get_node("Feel").call("set_split_mode", SplitScreenSetting.DYNAMIC)
	flow.call("stop_run")
	await settle(5)
	return true


func _run_end() -> void:
	var flow: Node = root.get_node("Flow")
	var walk := WorldWalk.new(root)
	if not walk.begin(SEED):
		fail("the third world did not start")
		return
	await settle()
	var biome: BiomeWorld = flow.get("biome") as BiomeWorld
	var gates: GatherDoors = flow.get("gates") as GatherDoors
	Actor.set_place_of(flow.call("get_wizard", 1) as Actor, biome.room_rect(walk.map.first_room(1)).get_center())
	await settle(30)
	flow.call("_enter_biome_room", walk.boss_room(0))
	flow.call("_enter_biome_room", walk.boss_room(1))
	Actor.set_place_of(flow.call("get_wizard", 0) as Actor, gates.portal_area.get_center())
	var near := flow.call("get_wizard", 1) as Actor
	if not await wait_for(func() -> bool: return gates.portal_area.has_point(near.local_place()), 120):
		fail("P2 was not brought into the last gate")
		return
	await settle(20)
	var image: Image = await grab()
	save(image, "last_gate_brought")
	save_crop(image, on_screen(gates.portal_area.get_center()), "last_gate_brought_crop", CROP)
	if not await wait_for(func() -> bool: return flow.get("mode") == flow.get("MODE_HUB"), 600):
		fail("the run did not end through the last gate")
		return
	await settle(150)
	await shot("run_end_reached")

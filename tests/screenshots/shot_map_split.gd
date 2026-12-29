extends "res://tests/support/screenshot.gd"
## Four players apart in a big crypt, the screen in four: the bridges' signs in each view
## (map_split_shut), then each holding their own map of it (map_split; gameplay/feel/party_map_view.gd,
## mouth_symbols.gd). The biome is `shot_map_big_crypt.gd`'s, every room entered and every secret found.

const SEED: int = 4


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Events"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var bus: EventBus = EventBus.of(root)
	for seat in 4:
		input.call("add_virtual_device", seat)
	var crypt := registry.call("get_resource", &"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.call("run_content")
	var map: BiomeMap = BiomeGenerator.generate(crypt, content, registry.call("run_shapes", crypt), Sim.seeded(SEED), 1)
	if not map.is_made():
		fail("the crypt map was not made: %s" % "; ".join(map.not_made))
		return
	print("map_split: %d rooms past the start room, kinds %s" % [map.rooms() - 1, map.room_kinds])
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle()
	var every := PackedByteArray()
	every.resize(map.rooms())
	every.fill(2)
	bus.rooms_seen.emit(every, true)
	var found := PackedByteArray()
	found.resize(map.rooms())
	found.fill(1)
	bus.rooms_opened.emit(found, true)
	await settle(20)
	# Each player in a room of their own, far apart: the picture in four.
	root.get_node("Feel").call("set_split_mode", SplitScreenSetting.EQUAL)
	var grid := root.get_node("Projectiles").call("grid") as RoomGrid
	for seat in 4:
		(flow.call("get_wizard", seat) as Actor).set_place(grid.place_rect(mini(seat * 5, map.rooms() - 1)).get_center())
	await settle(150)
	await shot("map_split_shut")
	# (The hold is timed in real seconds; frames not drawn go by faster.)
	(root.get_node("Feel").call("party_map") as Object).set("peek_after", 0.0)
	# Only a seat played on this machine opens its map: each holds the button, then has a pad of its own.
	for seat in 4:
		input.call("send_virtual", seat, &"map", 1.0)
		(input.get("_devices") as Array)[seat] = seat
	await settle(60)
	if int((root.get_node("Feel").call("party_map") as Node).call("stage_of", 3)) == 0:
		fail("the maps did not open")
	await shot("map_split")
	flow.call("stop_run")
	await create_timer(0.3).timeout

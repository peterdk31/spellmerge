extends "res://tests/support/screenshot.gd"
## A screenshot of the large map of a big crypt biome (open-world OW2, docs/milestones/open-world.md,
## "Bigger biomes": 20 to 28 rooms, the treasure rooms, the Spellmerger, the shop and the challenge
## room off the way to the boss): the crypt's own map of seed SEED made by the run's generator, laid
## with no fights, every room shown as entered and every secret found (as told to the view), and the
## large map opened by a tap of M (hud/panels/map_full.gd, gameplay/feel/party_map_view.gd).
##
## Shot: map_big_crypt.

## The seed of the crypt map drawn (23 rooms past the start room).
const SEED: int = 4


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Hud", "Events"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var bus: EventBus = EventBus.of(root)
	var hud: Node = root.get_node("Hud")
	input.call("join", int(input.get("KEYBOARD")))
	var crypt := registry.call("get_resource", &"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.call("run_content")
	var map: BiomeMap = BiomeGenerator.generate(crypt, content, registry.call("run_shapes", crypt), Sim.seeded(SEED), 1)
	if not map.is_made():
		fail("the crypt map was not made: %s" % "; ".join(map.not_made))
		return
	print("map_big_crypt: %d rooms past the start room, kinds %s" % [map.rooms() - 1, map.room_kinds])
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
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(60)
	var full: RefCounted = hud.call("get_map_full") as RefCounted
	if not bool(full.call("is_open", 0)):
		fail("a tap of M did not open the large map")
		return
	await shot("map_big_crypt")
	_key(KEY_E, true)
	_key(KEY_E, false)
	await settle(20)
	flow.call("stop_run")
	await create_timer(0.3).timeout


func _key(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	root.get_node("PlayerInput").call("handle_event", press)

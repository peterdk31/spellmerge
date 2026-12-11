extends "res://tests/support/screenshot.gd"
## Screenshots of a world of two biomes played whole (open-world OW11b, docs/milestones/open-world.md,
## "C. The world"): a world of two crypt levels (tests/support/world_walk.gd, no fights) played as one
## map, the joins between its biomes (gameplay/flow/world_joins.gd).
##
## Shots: P1 at the main join's near room, the join sealed (its mouths' bars and rune) while the start
## biome's boss lives (world_join_sealed, crop world_join_sealed_crop); the boss down, the seal risen
## (world_join_open, crop); P1 walked across the join into the second biome's rest room
## (world_join_crossed); the large Y map of the whole world (world_map_full); with a hidden join (its
## seed), P1 beside it while hidden, its rooms' lip whole (world_hidden_join_closed, crop), and once both
## bosses are down, built out across the dark (world_hidden_join_shown, crop), and the Y map drawing it
## (world_hidden_join_map).

const WorldWalk := preload("res://tests/support/world_walk.gd")
const SEED: int = 1
const HIDDEN_SEED: int = 0
const CROP := Vector2i(120, 80)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Hud"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	if not await _main_join():
		return
	await _hidden_join()


func _main_join() -> bool:
	var flow: Node = root.get_node("Flow")
	var walk := WorldWalk.new(root)
	if not walk.start(SEED):
		fail("the world did not start")
		return false
	await settle()
	var biome: BiomeWorld = flow.get("biome") as BiomeWorld
	var map: BiomeMap = walk.map
	var join: int = walk.main_join()
	var near: int = map.end_room(join, 0) if map.biome_of(map.end_room(join, 0)) == 0 else map.end_room(join, 1)
	var mouth: Rect2 = biome.mouth_rect(join, 0 if map.end_room(join, 0) == near else 1)
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, biome.room_rect(near).get_center().lerp(mouth.get_center(), 0.7))
	await settle(60)
	var image: Image = await grab()
	save(image, "world_join_sealed")
	save_crop(image, on_screen(mouth.get_center()), "world_join_sealed_crop", CROP)
	flow.call("_enter_biome_room", walk.boss_room(0))
	await settle(40)
	image = await grab()
	save(image, "world_join_open")
	save_crop(image, on_screen(mouth.get_center()), "world_join_open_crop", CROP)
	# Across the join and into the rest room, as the walk goes on from the near room.
	var from: int = walk.places.size() - 1
	for at in walk.places.size():
		if walk.places[at].distance_to(biome.room_rect(near).get_center()) < 1.0:
			from = at
	for at in range(from, walk.places.size()):
		Actor.set_place_of(wizard, walk.places[at])
		await settle(1)
	await settle(40)
	await shot("world_join_crossed")
	for room in map.rooms():
		(flow.get("party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	flow.call("_tell_seen", false)
	await settle(10)
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(60)
	await shot("world_map_full")
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(30)
	flow.call("stop_run")
	await settle(5)
	return true


func _hidden_join() -> void:
	var flow: Node = root.get_node("Flow")
	var walk := WorldWalk.new(root)
	if not walk.begin(HIDDEN_SEED):
		fail("the hidden join's world did not start")
		return
	await settle()
	var biome: BiomeWorld = flow.get("biome") as BiomeWorld
	var map: BiomeMap = walk.map
	var hidden: int = map.bridge_joins.find(BiomeMap.JOIN_HIDDEN)
	if hidden < 0:
		fail("seed %d's world has no hidden join" % HIDDEN_SEED)
		return
	var room: int = map.end_room(hidden, 0)
	var rect: Rect2 = biome.bridge_rect(hidden)
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, biome.room_rect(room).get_center().lerp(rect.get_center(), 0.5))
	await settle(60)
	var image: Image = await grab()
	save(image, "world_hidden_join_closed")
	save_crop(image, on_screen(rect.get_center()), "world_hidden_join_closed_crop", CROP)
	flow.call("_enter_biome_room", walk.boss_room(0))
	flow.call("_enter_biome_room", walk.boss_room(1))
	await settle(60)
	image = await grab()
	save(image, "world_hidden_join_shown")
	save_crop(image, on_screen(rect.get_center()), "world_hidden_join_shown_crop", CROP)
	for at in map.rooms():
		(flow.get("party_map") as PartyMap).seen[at] = PartyMap.ENTERED
	flow.call("_tell_seen", false)
	await settle(10)
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(60)
	await shot("world_hidden_join_map")


func _key(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	root.get_node("PlayerInput").call("handle_event", press)

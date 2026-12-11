extends "res://tests/support/screenshot.gd"
## Screenshots of pocket worlds (open-world OW13, docs/milestones/open-world.md, "D. Pocket worlds"):
## a crypt world of one level (tests/support/world_walk.gd, no fights) played as one map.
##
## Shots: a secret room entered, its pocket's portal open on its floor (pocket_secret_portal, crop);
## P1 using a rift shard in the start room, the portal opening (pocket_shard_opening, crop) and open
## (pocket_shard_portal, crop); P1 walked in, standing in the pocket's first room with its way out
## (pocket_inside); in the pocket's chest room, its chests out (pocket_chest_room); at the chest room's
## way out (pocket_way_out, crop); back beside the entrance (pocket_back_out); and the large Y map with
## the pocket's rooms below the world (pocket_map).

const WorldWalk := preload("res://tests/support/world_walk.gd")
const SEED: int = 2
const CROP := Vector2i(64, 44)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Hud"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	if not await _secret_portal():
		return
	await _shard_pocket()


## The first seed (from 0) whose world of one level has a secret room's portal, and that room: [seed, room].
func _secret_seed() -> Array:
	for seed_value in 40:
		var world: WorldMap = WorldWalk.world_of(root.get_node("Registry"), seed_value, 1)
		for pocket in world.pockets():
			if not PocketMaker.is_shard(world.pocket_sources[pocket]):
				return [seed_value, world.pocket_sources[pocket]]
	return [-1, -1]


func _seen_all(flow: Node, map: BiomeMap) -> void:
	for room in map.rooms():
		if map.pocket_of(room) < 0:
			(flow.get("party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	flow.call("_tell_seen", false)


func _secret_portal() -> bool:
	var found: Array = _secret_seed()
	if found[0] < 0:
		fail("no seed with a secret room's portal")
		return false
	var flow: Node = root.get_node("Flow")
	var walk := WorldWalk.new(root)
	if not walk.begin(found[0], 1):
		fail("the world did not start")
		return false
	await settle()
	var biome: BiomeWorld = flow.get("biome") as BiomeWorld
	var room: int = found[1]
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, biome.room_rect(room).get_center() + Vector2(0.0, 40.0))
	await settle(20)
	flow.call("_enter_biome_room", room)
	_seen_all(flow, walk.map)
	var pockets: PocketWorlds = flow.get("pockets") as PocketWorlds
	var pocket: int = PocketWorlds.pocket_of_secret(walk.map, room)
	await settle(60)
	var image: Image = await grab()
	save(image, "pocket_secret_portal")
	save_crop(image, on_screen(pockets.entries[pocket]), "pocket_secret_portal_crop", CROP)
	flow.call("stop_run")
	await settle(5)
	return true


func _shard_pocket() -> void:
	var flow: Node = root.get_node("Flow")
	var walk := WorldWalk.new(root)
	if not walk.begin(SEED, 1):
		fail("the second world did not start")
		return
	await settle()
	var biome: BiomeWorld = flow.get("biome") as BiomeWorld
	var pockets: PocketWorlds = flow.get("pockets") as PocketWorlds
	var events: EventBus = EventBus.of(root)
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, biome.room_rect(0).get_center() + Vector2(-60.0, 30.0))
	await settle(20)
	var pocket: int = walk.map.pocket_sources.find(PocketMaker.shard_source(0))
	events.pocket_open_requested.emit(wizard.id, wizard.place(), &"curio", &"rift_shard")
	await settle(3)
	var image: Image = await grab()
	save(image, "pocket_shard_opening")
	var entry: Vector2 = pockets.entries[pocket]
	save_crop(image, on_screen(entry), "pocket_shard_opening_crop", CROP)
	Actor.set_place_of(wizard, entry + Vector2(0.0, 36.0))
	await settle(40)
	image = await grab()
	save(image, "pocket_shard_portal")
	save_crop(image, on_screen(entry), "pocket_shard_portal_crop", CROP)
	# In: step onto it.
	Actor.set_place_of(wizard, entry)
	var span: Vector2i = PocketWorlds.rooms_of(walk.map, pocket)
	if not await wait_for(func() -> bool: return wizard.room == span.x, 120):
		fail("the wizard did not go in")
		return
	await settle(60)
	await shot("pocket_inside")
	# Its rooms walked in turn to its chest room.
	var last: int = PocketWorlds.last_room(walk.map, pocket)
	var order := PackedInt32Array([span.x])
	var head: int = 0
	while head < order.size():
		for next: int in walk.map.neighbours(order[head]):
			if next >= span.x and next < span.y and not order.has(next):
				order.append(next)
		head += 1
	for room: int in order:
		Actor.set_place_of(wizard, biome.room_rect(room).get_center() + Vector2(0.0, 48.0))
		await settle(20)
	await settle(60)
	await shot("pocket_chest_room")
	var way_out: Vector2 = pockets.exits[last - pockets.first_room]
	Actor.set_place_of(wizard, way_out + Vector2(36.0, 0.0))
	await settle(30)
	image = await grab()
	save(image, "pocket_way_out")
	save_crop(image, on_screen(way_out), "pocket_way_out_crop", CROP)
	# The Y map, the pocket's rooms entered, below the world.
	_seen_all(flow, walk.map)
	await settle(10)
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(60)
	await shot("pocket_map")
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(20)
	Actor.set_place_of(wizard, way_out)
	if not await wait_for(func() -> bool: return walk.map.pocket_of(wizard.room) < 0, 120):
		fail("the wizard did not come out")
		return
	await settle(40)
	await shot("pocket_back_out")
	flow.call("stop_run")
	await settle(5)


func _key(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	root.get_node("PlayerInput").call("handle_event", press)

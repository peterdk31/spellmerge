extends "res://tests/support/screenshot.gd"
## Screenshots of the rest room's campfire and shop (open-world OW11; the owner, 2026-12-11: each later
## biome's rest room holds a campfire and a shop; content/room_kinds/rest.tres `holds`): a world of two
## crypt levels (tests/support/world_walk.gd, no fights), P1 walked across the main join into the second
## biome's rest room, its pool and its shelf laid at crypt_start's zones (rest_room); P1 at a shelf item,
## its hint over it with the price (rest_room_shop); P1 hurt, standing in the pool as it heals
## (rest_room_campfire).

const WorldWalk := preload("res://tests/support/world_walk.gd")
const SEED: int = 1


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Rewards", "Hud"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	var flow: Node = root.get_node("Flow")
	var rewards: Node = root.get_node("Rewards")
	var walk := WorldWalk.new(root)
	if not walk.start(SEED):
		fail("the world did not start")
		return
	var wizard := flow.call("get_wizard", 0) as Actor
	for at in walk.places.size():
		Actor.set_place_of(wizard, walk.places[at])
		await settle(1)
	var rest: int = walk.map.first_room(1)
	var biome: BiomeWorld = flow.get("biome") as BiomeWorld
	Actor.set_place_of(wizard, biome.room_rect(rest).get_center() + Vector2(0.0, 40.0))
	await settle(60)
	if wizard.room != rest:
		fail("P1 is not in the rest room")
		return
	await shot("rest_room")
	var items: Array = (rewards.call(&"shelf") as Array).filter(func(row: Dictionary) -> bool: return int(row["room"]) == rest)
	if items.is_empty():
		fail("the rest room's shelf is empty")
		return
	rewards.call(&"_add_coins", 0, 60)
	Actor.set_place_of(wizard, (items[2] as Dictionary)["at"] + Vector2(0.0, 10.0))
	await settle(40)
	await shot("rest_room_shop")
	var pool: Rect2 = SpecialPlaces.pool(biome.room_places(rest), biome.room_rect(rest).get_center())
	wizard.health.health = wizard.health.health * 0.3
	Actor.set_place_of(wizard, pool.get_center())
	await settle(30)
	await shot("rest_room_campfire")
	flow.call("stop_run")
	await settle(5)

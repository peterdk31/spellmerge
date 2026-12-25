extends "res://tests/support/screenshot.gd"
## Screenshots of the mini boss lair (the owner, 2026-12-08), on the split test map
## (tests/support/biome_maps.gd: the nave the start room, the crypt's lair west of it behind its
## cracked rock, a fight east) with the stand-in mini boss (tests/support/stand_in_mini_boss.gd):
##
## - P1 at the nave's west doorway, the rock just broken: the lair's warning sign (a skull in Bone's
##   light) risen on the bridge outside its doorway (lair_sign).
## - P1 in: the doorway sealed behind it, the stand-in standing, its health bar with its name at the
##   top (lair_sealed).
## - The stand-in down: the lair open again, P1's chest lying (lair_chest), and the reward menu open
##   on its choices, relics and staffs only (lair_reward).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const StandInMiniBoss := preload("res://tests/support/stand_in_mini_boss.gd")
const WEST: int = 1


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Registry", "Rewards", "Events"]):
		return
	settle_frames = 30
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var rewards: Node = root.get_node("Rewards")
	StandInMiniBoss.register(registry, StandInMiniBoss.make(registry))
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0] as Array[int], [&"crypt_lair", BiomeMaps.MIDDLE, BiomeMaps.LAST] as Array[StringName])
	map.room_kinds[WEST] = &"lair"
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of([StandInMiniBoss.ID] as Array[StringName]), RoomFight.of([&"ember_imp"] as Array[StringName])]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("no wizard")
		return
	var wizard := flow.call("get_wizard", 0) as Actor
	var locks: LockDoors = flow.get(&"locks") as LockDoors
	var west: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.WEST)
	Actor.set_place_of(wizard, west + Vector2(110.0, 20.0))
	await settle(20)
	EventBus.of(root).floor_touched.emit(0, locks.element_of(WEST), locks.rock_of(0).get_center(), 8.0, 0)
	await settle(70)
	if not locks.is_open(WEST):
		fail("the lair's rock did not break")
		return
	await shot("lair_sign")
	Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, WEST, RoomSocket.Facing.EAST) - RoomSocket.way(RoomSocket.Facing.EAST) * 72.0)
	await settle(50)
	var life: RoomLife = flow.get(&"life") as RoomLife
	if not life.has(WEST, RoomLife.SEALED):
		fail("the lair did not seal")
		return
	await shot("lair_sealed")
	for enemy: Node in (flow.get(&"_enemies") as Array).duplicate():
		var body := enemy as Actor
		if body != null and is_instance_valid(body) and body.room == WEST:
			body.health.empty(0)
	if not await wait_for(func() -> bool: return life.has(WEST, RoomLife.CLEARED), 240):
		fail("the lair was not cleared")
		return
	if not await wait_for(func() -> bool: return not (rewards.call(&"waiting_of", 0) as Array).is_empty(), 120):
		fail("no chest was rolled for the lair")
		return
	var at: Vector2 = (rewards.get(&"_offers")[0] as RewardOffer).at
	Actor.set_place_of(wizard, at + Vector2(0, 36))
	await settle(60)
	await shot("lair_chest")
	Actor.set_place_of(wizard, at + Vector2(0, 4))
	if not await wait_for(func() -> bool: return int(rewards.get(&"_reward_near")[0]) >= 0, 30):
		fail("the wizard never reached its chest")
		return
	await settle(4)
	tap(0, &"take")
	var hud: Node = root.get_node("Hud")
	if not await wait_for(func() -> bool: return hud.call("get_reward", 0).call("is_open"), 60):
		fail("the reward menu did not open")
		return
	await wait_for(func() -> bool: return not hud.call("get_reward", 0).call("is_moving"), 60)
	await settle(4)
	await shot("lair_reward")
	tap(0, &"back")
	await settle(8)
	flow.call("stop_run")
	await settle(4)

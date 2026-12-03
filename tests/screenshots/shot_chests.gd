extends "res://tests/support/screenshot.gd"
## Screenshots of the chests (docs/milestones/run-loop.md, RL3b): on the split test map (the nave the
## start room, the antechamber west a treasure room, the court east a fountain; tests/support/biome_maps.gd), its key taken, its
## door opened and the room entered, the wizard's own chest lying (treasure_chest), rolled by the real
## Rewards area from the treasure table; then the wizard at its chest, A pressed, the reward menu open
## on the first chest's choices, its first a sigil (decision 7: the first chest of a seat that has
## taken none holds one; first_chest_sigil).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const WEST: int = 1
const EAST: int = 2

var flow: Node
var registry: Node
var rewards: Node
var map: BiomeMap
var wizard: Actor


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Registry", "Rewards", "Events"]):
		return
	flow = root.get_node("Flow")
	registry = root.get_node("Registry")
	rewards = root.get_node("Rewards")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	map = BiomeMaps.split(registry)
	map.room_kinds[WEST] = &"treasure"
	map.room_kinds[EAST] = &"fountain"
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("no wizard")
		return
	await settle(30)
	wizard = flow.call("get_wizard", 0) as Actor
	# Its key (lying in the nave or the court, by the run's chance) taken; the door opens as the
	# wizard with it comes to it.
	var locks: LockDoors = flow.get(&"locks") as LockDoors
	if not locks.key_states.is_empty() and locks.key_states[0] == LockDoors.KEY_WAITING:
		# Its key drops in the court as the court is cleared (its fountain cleared as it is entered).
		Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, EAST, RoomSocket.Facing.WEST) - RoomSocket.way(RoomSocket.Facing.WEST) * 24.0)
		await settle(10)
	if locks.key_states.is_empty() or locks.key_states[0] != LockDoors.KEY_LYING:
		fail("the key does not lie anywhere: %s" % [locks.key_states])
		return
	Actor.set_place_of(wizard, locks.key_at[0])
	await settle(4)
	Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, WEST, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 40.0)
	await settle(6)
	Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, WEST, RoomSocket.Facing.EAST) - RoomSocket.way(RoomSocket.Facing.EAST) * 24.0)
	if not await wait_for(func() -> bool: return not (rewards.call(&"waiting_of", 0) as Array).is_empty(), 60):
		fail("no chest was rolled for the treasure room")
		return
	var chest: Dictionary = (rewards.call(&"waiting_of", 0) as Array)[0]
	if not bool(chest["lying"]):
		fail("the chest does not lie in the room")
		return
	# Stand a little off the chest, so both show.
	var at: Vector2 = (rewards.get(&"_offers")[0] as RewardOffer).at
	Actor.set_place_of(wizard, at + Vector2(0, 36))
	await settle(40)
	await shot("treasure_chest")
	if (chest["choices"] as Array).is_empty() or StringName((chest["choices"] as Array)[0]["kind"]) != ItemKinds.SIGIL:
		fail("the first chest's first choice is no sigil: %s" % [chest["choices"]])
		return
	# At its chest: A opens the menu on its choices.
	var hud: Node = root.get_node("Hud")
	Actor.set_place_of(wizard, at + Vector2(0, 4))
	if not await wait_for(func() -> bool: return int(rewards.get(&"_reward_near")[0]) >= 0, 30):
		fail("the wizard never reached its chest")
		return
	await settle(4)
	tap(0, &"take")
	if not await wait_for(func() -> bool: return hud.call("get_reward", 0).call("is_open"), 60):
		fail("the reward menu did not open")
		return
	await wait_for(func() -> bool: return not hud.call("get_reward", 0).call("is_moving"), 60)
	await settle(4)
	await shot("first_chest_sigil")
	tap(0, &"back")
	await settle(8)
	flow.call("stop_run")
	await settle(4)

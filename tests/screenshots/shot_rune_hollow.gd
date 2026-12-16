extends "res://tests/support/screenshot.gd"
## Screenshots of the Rune Hollow (meta progression MP5c, docs/milestones/meta-progression.md, "Where it
## comes from", 1): on the split test map (tests/support/biome_maps.gd) the court is a Rune Hollow in
## one of its own templates (arena 10, the sunken chapel), filled with elites. P1 comes to its gather
## door on the bridge, is brought in, and fights the elites (rune_hollow_fight); they are struck down,
## the room clears and its rune shrine rises where the reward spots meet, its runes burning while P1's
## pick waits at it (rune_hollow_shrine, and rune_hollow_shrine_3x, a crop); at the shrine A opens P1's
## pick, two power rewards and a pile of Runedust, the pile focused (rune_hollow_pick); taken, the
## shrine dims, spent (rune_hollow_spent_3x).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const WEST: int = 1
const EAST: int = 2
const HOLLOW: StringName = &"rune_hollow"
const TEMPLATES: Array[StringName] = [&"arena_01", &"arena_02", &"arena_10"]
const FOES: Array[StringName] = [&"spitter", &"ember_imp", &"spitter"]
const CARDS: Array[StringName] = [&"faster", &"bigger", &"pierce"]
## Where P1 stands from the shrine to look at it.
const STAND: Vector2 = Vector2(-34, 18)


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Registry", "Rewards", "Combat", "Feel"]):
		return
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var rewards: Node = root.get_node("Rewards")
	var combat: Node = root.get_node("Combat")
	var hud: Node = root.get_node("Hud")
	var input: Node = root.get_node("PlayerInput")
	input.call("add_virtual_device", 0)
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0], TEMPLATES)
	map.room_kinds[WEST] = &"fight"
	map.room_kinds[EAST] = HOLLOW
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.of(FOES, 0, 0, 0.0, 0.0, CARDS, [[], [], []])]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("no wizard")
		return
	await settle(20)
	var wizard := flow.call("get_wizard", 0) as Actor
	# To its gather door, on the bridge: the party is brought in together.
	Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 32.0)
	if not await wait_for(func() -> bool: return wizard.room == EAST, 600):
		fail("the gather door never brought P1 in (room %d)" % wizard.room)
		return
	flow.call("stand_all_now")
	var found: Array[Actor] = []
	if not await wait_for(func() -> bool:
		found.clear()
		for enemy: Node in flow.get(&"_enemies"):
			var body := enemy as Actor
			if body != null and body.room == EAST and body.is_elite() and not body.is_spawning():
				found.append(body)
		return found.size() == FOES.size(), 600):
		fail("the elites did not stand (%d)" % found.size())
		return
	# The fight: P1 a few cells off the first elite, casting at them as they close in.
	Actor.set_local_place_of(wizard, found[0].local_place() + Vector2(-130, 40))
	await settle(4)
	input.call("send_virtual", 0, &"staff_1", 1.0)
	for i in 70:
		await physics_frame
	await shot("rune_hollow_fight")
	input.call("send_virtual", 0, &"staff_1", 0.0)
	for foe: Actor in found:
		if is_instance_valid(foe):
			combat.call("hit", 0, foe, 9999)
		await settle(4)
	var shrines: RuneShrines = rewards.get(&"shrines") as RuneShrines
	if not await wait_for(func() -> bool: return shrines.rooms.has(EAST), 600):
		fail("no shrine stood once the Hollow was cleared")
		return
	var shrine_at: Vector2 = shrines.at[shrines.rooms.find(EAST)]
	var waiting: Array = rewards.call(&"waiting_of", 0) as Array
	if waiting.is_empty() or (waiting[0]["choices"] as Array).size() != 3:
		fail("P1's pick is not two power rewards and a pile: %s" % [waiting])
		return
	Actor.set_place_of(wizard, shrine_at + STAND)
	await settle(90)
	await shot("rune_hollow_shrine")
	await snap(wizard.global_position - STAND + Vector2(0, -12), "rune_hollow_shrine_3x", Vector2i(64, 40), 3)
	# At the shrine: A opens P1's own pick, the pile focused.
	Actor.set_place_of(wizard, shrine_at + Vector2(0, 6))
	if not await wait_for(func() -> bool: return int(rewards.get(&"_reward_near")[0]) >= 0, 60):
		fail("P1 never reached the shrine")
		return
	await settle(4)
	tap(0, &"take")
	var menu: Node = hud.call("get_reward", 0)
	if not await wait_for(func() -> bool: return menu.call("is_open"), 60):
		fail("the pick did not open")
		return
	await wait_for(func() -> bool: return not menu.call("is_moving"), 60)
	tap(0, &"move_right")
	await settle(6)
	tap(0, &"move_right")
	await wait_for(func() -> bool: return not menu.call("is_moving"), 60)
	await settle(10)
	await shot("rune_hollow_pick")
	tap(0, &"accept")
	if not await wait_for(func() -> bool: return (rewards.call(&"waiting_of", 0) as Array).is_empty(), 60):
		fail("the pile was not taken")
		return
	Actor.set_place_of(wizard, shrine_at + STAND)
	await settle(80)
	await snap(wizard.global_position - STAND + Vector2(0, -12), "rune_hollow_spent_3x", Vector2i(64, 40), 3)
	flow.call("stop_run")
	await create_timer(0.3).timeout

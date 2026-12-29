extends "res://tests/support/screenshot.gd"
## Screenshots of where staffs come from (docs/milestones/run-loop.md, RL5b), with the real areas:
## - elite_staff: on the split test map (tests/support/biome_maps.gd) the court a challenge room of two
##   elites holding the staffs `EliteStaffs` rolls (the spitter two, as at depth 5; the storm fork one;
##   an enemy draws no staff it holds, the owner's call of 2026-12-03), P1
##   in the room with them;
## - elite_staff_dropped: the elites gone, one staff of each lying where it fell (made sure here: in play
##   it is rare, `EliteSpoils`), P1 at one (its name in the pickup hint, in its tier's colour);
## - elite_staff_0, elite_staff_1: each elite close up;
## - staff_altar_plinth: close up, the staff and sigil altar's sigil and staff on their plinths;
## - staff_altar: in the hub, a shop of the crypt's ten spots stocked by the Rewards area from
##   content/rewards/shelf.tres until its staff and sigil altar holds a staff, P1 at the staff (its
##   head on the plinth, its price under it, its name in the hint);
## - staff_chest: a boss chest rolled by the Rewards area until it offers a staff, its menu open on
##   P1's choices (the staff's head, its roll's name and its numbers in words).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DevHub := preload("res://tests/support/dev_hub.gd")
const RunScript := preload("res://gameplay/run/run.gd")
const EventsScript := preload("res://core/events/events.gd")
const WEST: int = 1
const EAST: int = 2
## The crypt shop's spots and sign from its middle (content/rooms/crypt/crypt_shop/crypt_shop.tscn).
const SPOTS: Array[Vector2] = [
	Vector2(-88, -48), Vector2(-56, -48), Vector2(56, -48), Vector2(88, -48),
	Vector2(-88, 48), Vector2(-56, 48), Vector2(-16, -8), Vector2(16, -8), Vector2(56, 48), Vector2(88, 48),
]
const SIGN: Vector2 = Vector2(0, 40)
const ROOM: int = 900

var flow: Node
var registry: Node
var rewards: Node
var events: EventBus


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Registry", "Rewards", "Events", "Items"]):
		return
	flow = root.get_node("Flow")
	registry = root.get_node("Registry")
	rewards = root.get_node("Rewards")
	events = EventBus.of(root)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not await _elites():
		return
	flow.call("stop_run")
	await settle(10)
	if not await _altar():
		return
	if not await _chest():
		return
	flow.call("stop_run")
	await create_timer(0.3).timeout


func _elites() -> bool:
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[WEST] = &"fight"
	map.room_kinds[EAST] = &"challenge"
	var rules: Dictionary = RunScript.elite_rules(registry)
	var builder: StaffBuilder = RunScript.elite_builder(registry, (registry.call(&"run_content") as RunContent).cards)
	var sim := Sim.seeded(12)
	var staffs: Array = [EliteStaffs.rows_of(rules, builder, sim, EAST, EliteStaffs.SECOND_AT, 0), EliteStaffs.rows_of(rules, builder, sim, EAST, 3, 2)]
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.of([&"spitter", &"storm_fork"], 0, 0, 0.0, 0.0, [&"faster", &"homing"], staffs)]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return false
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("no wizard")
		return false
	await settle(20)
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 48.0)
	await settle(10)
	flow.call("stand_all_now")
	var elites: Array[Actor] = []
	if not await wait_for(func() -> bool:
		elites.clear()
		for enemy: Node in flow.get(&"_enemies"):
			var body := enemy as Actor
			if body != null and body.room == EAST and body.is_elite() and not body.is_spawning():
				elites.append(body)
		return elites.size() == 2, 240):
		fail("the elites did not stand")
		return false
	# P1 a few cells off the first elite, so both show and turn to fight with what they hold.
	Actor.set_local_place_of(wizard, elites[0].local_place() + Vector2(-96, 24))
	await settle(40)
	await shot("elite_staff")
	for at in elites.size():
		await snap(elites[at].global_position, "elite_staff_%d" % at, Vector2i(32, 32), 4)
	var fell: Vector2 = elites[0].local_place()
	var spoils := load("res://gameplay/rewards/elite_spoils.tres") as EliteSpoils
	var chance: float = spoils.staff_chance
	spoils.staff_chance = 1.0
	for body: Actor in elites:
		events.enemy_died.emit(0, body, body.position, -1)
	await settle(30)
	spoils.staff_chance = chance
	var lying: Array = (root.get_node("Items").call("lying") as Array).filter(func(row: GroundItem) -> bool: return row.stack.rolled != null)
	if lying.size() != elites.size():
		fail("the elites laid %d staffs, not one each" % lying.size())
		return false
	Actor.set_local_place_of(wizard, (lying[0] as GroundItem).at + Vector2(0, 6))
	await settle(40)
	await shot("elite_staff_dropped")
	return fell.is_finite()


func _altar() -> bool:
	if not DevHub.start(flow, registry):
		fail("the hub did not start")
		return false
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return false
	await settle(10)
	var wizard := flow.call("get_wizard", 0) as Actor
	var middle: Vector2 = wizard.place() + Vector2(0, -24)
	var spots := PackedVector2Array()
	for offset: Vector2 in SPOTS:
		spots.append((middle + offset).floor())
	var found: int = -1
	for room in 40:
		events.special_room_opened.emit(ROOM + room, RoomKind.FILL_SHOP, &"shelf", Rect2(), spots, (middle + SIGN).floor())
		var altars: Altars = rewards.get(&"altars") as Altars
		found = altars.item_stacks.find_custom(func(stack: ItemStack) -> bool: return stack != null)
		if found >= 0:
			break
		# A shop with no staff: gone with its world, as a new world clears the floor.
		events.room_entered.emit(&"", EventsScript.FIRST_ROOM)
	if found < 0:
		fail("no shop sold a staff in 40")
		return false
	var at: Vector2 = (rewards.get(&"altars") as Altars).item_at[found]
	wizard.inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 60))
	# Out of reach first: the altar's two spots, its sigil and the staff on their plinths, prices under.
	Actor.set_place_of(wizard, at + Vector2(0, 48))
	await settle(40)
	await snap(at + Vector2(-16, -12), "staff_altar_plinth", Vector2i(40, 28), 4)
	Actor.set_place_of(wizard, at + Vector2(0, 11))
	await settle(40)
	await shot("staff_altar")
	return true


func _chest() -> bool:
	var hud: Node = root.get_node("Hud")
	var offer: Dictionary = {}
	for room in 40:
		events.room_rewards_due.emit(ROOM + 100 + room, &"boss", PackedVector2Array())
		await settle(2)
		var waiting: Array = rewards.call(&"waiting_of", 0)
		if waiting.is_empty():
			continue
		var last: Dictionary = waiting.back()
		if (last["choices"] as Array).any(func(choice: Dictionary) -> bool: return StringName(choice["kind"]) == ItemKinds.STAFF):
			offer = last
			break
		# One with no staff taken (its first choice), so the staff's is the only one waiting.
		events.reward_pick_requested.emit(0, int(last["offer"]), 0)
		await settle(2)
	if offer.is_empty():
		fail("no boss chest offered a staff in 40")
		return false
	# It waits on the corner panel (no room of the hub holds it): opened on it, as the panels open it
	# on the seat's A with nothing else for A.
	hud.call("get_reward", 0).call("open_menu", int(offer["offer"]))
	if not await wait_for(func() -> bool: return hud.call("get_reward", 0).call("is_open"), 60):
		fail("the reward menu did not open")
		return false
	var choices: Array = offer["choices"]
	var staff: int = choices.find_custom(func(choice: Dictionary) -> bool: return StringName(choice["kind"]) == ItemKinds.STAFF)
	for step in staff:
		tap(0, &"move_right")
		await settle(6)
	await wait_for(func() -> bool: return not hud.call("get_reward", 0).call("is_moving"), 60)
	await settle(4)
	await shot("staff_chest")
	tap(0, &"back")
	await settle(8)
	return true

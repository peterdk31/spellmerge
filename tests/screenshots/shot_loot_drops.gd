extends "res://tests/support/screenshot.gd"
## Screenshots of a fight's drops (docs/milestones/run-loop.md, RL3a): on the split test map
## (tests/support/biome_maps.gd) P1 walks into the antechamber, whose fight stands six ember imps; each
## is struck down where it stands, and the cards its room's budget gives lie where they fell, each with
## its tier's look (RL1). For the picture the run's changes raise `loot_cards` to 6 (six cards for one
## player, the game's being 1) and `loot_luck` to 0.8, so the rarer tiers show too.
##
## Shots: loot_drops (the cleared room, its cards lying), loot_drops_3x (a 3x crop round them).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const IMP: StringName = &"ember_imp"
const WEST: int = 1
const FOES: int = 6


func take() -> void:
	if not need(["PlayerInput", "Flow", "Rewards", "Items", "Registry", "Combat"]):
		return
	var events: EventBus = EventBus.of(root)
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var combat: Node = root.get_node("Combat")
	var items: Node = root.get_node("Items")
	input.call("add_virtual_device", 0)
	var map: BiomeMap = BiomeMaps.split(registry)
	var enemies: Array[StringName] = []
	for i in FOES:
		enemies.append(IMP)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of(enemies, 99), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	# What the run area tells as a run begins (a test map has no run): the room's foes and the
	# run's changes.
	events.run_room_filled.emit(WEST, enemies, 1.0, 99, 0, 0.0, [] as Array[StringName], [], 1.0)
	events.run_stats_ruled.emit([StatChange.make(&"loot_cards", 5.0), StatChange.make(&"loot_luck", 0.8)] as Array[StatChange])
	await settle(20)
	var wizard := flow.call("get_wizard", 0) as Node2D
	var inside: Vector2 = BiomeMaps.socket_point(registry, map, WEST, RoomSocket.Facing.EAST) + Vector2(-48.0, 0.0)
	Actor.set_place_of(wizard, inside)
	await settle(4)
	flow.call("stand_all_now")
	await settle(50)
	var foes: Array = []
	for enemy: Variant in flow.get("_enemies"):
		if is_instance_valid(enemy) and enemy is Actor and (enemy as Actor).home_room == WEST:
			foes.append(enemy)
	if foes.size() != FOES:
		fail("the antechamber stood %d imps, not %d" % [foes.size(), FOES])
		return
	# Each struck down in a ring before P1, so every card lands in view.
	var centre: Vector2 = wizard.global_position + Vector2(-90.0, 30.0)
	for at in foes.size():
		var foe: Actor = foes[at]
		Actor.set_place_of(foe, centre + DMath.rotated(Vector2(56.0, 0.0), TAU * float(at) / float(FOES)))
	await settle(2)
	for foe: Actor in foes:
		combat.call("hit", 0, foe, 999)
		await settle(6)
	await settle(120)
	var lying: Array = items.call("lying")
	if lying.size() != 6:
		fail("%d cards lie, not 6" % lying.size())
		return
	var image: Image = await grab()
	save(image, "loot_drops")
	save_crop(image, on_screen(centre), "loot_drops_3x", Vector2i(220, 150), 3)
	flow.call("stop_run")
	await create_timer(0.3).timeout

extends "res://tests/support/screenshot.gd"
## Screenshots of the Runekeeper's Mending Drops (meta progression MP6b, docs/milestones/meta-progression.md,
## answer 45, "Into the bag"): on the split test map (tests/support/biome_maps.gd) P1 walks into the
## antechamber, whose fight stands four ember imps, and strikes them down where they stand with the
## `heal_drop` chance at 1, so each drops a Small Healing Potion, a walk-over drop the Items area lays
## a step from where it fell, drawn with the potion's own icon among the coins.
##
## Shots: heal_drop (the cleared room, the potions and the coins lying), heal_drop_3x (a 3x crop round
## the first potion).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const IMP: StringName = &"ember_imp"
const WEST: int = 1
const FOES: int = 4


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
	events.run_room_filled.emit(WEST, enemies, 1.0, 99, 0, 0.0, [] as Array[StringName], [], 1.0)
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
	var centre: Vector2 = wizard.global_position + Vector2(-80.0, 24.0)
	for at in foes.size():
		var foe: Actor = foes[at]
		Actor.set_place_of(foe, centre + DMath.rotated(Vector2(44.0, 0.0), TAU * float(at) / float(FOES)))
	# Mending Drops at its most: every foe drops its potion.
	events.run_stats_ruled.emit([StatChange.make(&"heal_drop", 1.0)] as Array[StatChange])
	var potion_at: Vector2 = (foes[0] as Actor).global_position
	await settle(2)
	for foe: Actor in foes:
		combat.call("hit", 0, foe, 999)
		await settle(6)
	await settle(90)
	var potions: int = 0
	for row: GroundItem in items.call("lying"):
		if row.walk_over and row.stack.kind == ItemKinds.POTION:
			potions += 1
	if potions != FOES:
		fail("%d potions lie, not %d" % [potions, FOES])
		return
	var image: Image = await grab()
	save(image, "heal_drop")
	save_crop(image, on_screen(potion_at), "heal_drop_3x", Vector2i(160, 110), 3)
	flow.call("stop_run")
	await create_timer(0.3).timeout

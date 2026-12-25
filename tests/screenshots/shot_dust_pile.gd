extends "res://tests/support/screenshot.gd"
## Screenshots of a pile of Runedust on the floor (meta progression MP5b, docs/milestones/meta-progression.md,
## "Where it comes from"): on the split test map (tests/support/biome_maps.gd) P1 walks into the
## antechamber, whose fight stands four ember imps, and strikes them down where they stand. One of
## them stands in for the Old Broom (its data's id is the boss's, so the run's pool gives it the
## boss's drops, content/meta/drops/old_broom.tres): its pile of 15 lies where it fell, by the coins the
## imps drop, glittering.
##
## Shots: dust_pile (the cleared room, the pile and the coins lying), dust_pile_3x (a 3x crop round
## the pile).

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
	var rewards: Node = root.get_node("Rewards")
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
	# The first stands in for the Old Broom: the boss's drops, looked up by its data's id.
	var stand_in: Actor = foes[0]
	var data: EnemyBase = stand_in.data.duplicate() as EnemyBase
	data.id = &"old_broom"
	stand_in.data = data
	var pile_at: Vector2 = stand_in.global_position
	await settle(2)
	for foe: Actor in foes:
		combat.call("hit", 0, foe, 999)
		await settle(6)
	await settle(90)
	var dust: DustPiles = rewards.get("dust") as DustPiles
	if dust == null or dust.numbers.size() != 1 or dust.amounts[0] != 15:
		fail("no pile of 15 lies (%s)" % (str(dust.amounts) if dust != null else "no piles"))
		return
	var image: Image = await grab()
	save(image, "dust_pile")
	save_crop(image, on_screen(pile_at), "dust_pile_3x", Vector2i(160, 110), 3)
	flow.call("stop_run")
	await create_timer(0.3).timeout

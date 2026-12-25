extends "res://tests/support/screenshot.gd"
## Screenshots of a richer pile of Runedust (meta progression MP13, docs/milestones/meta-progression.md,
## "Pacts"): as shot_dust_pile.gd, but the run plays with all three pacts on (the hub's meta held for
## it, as Progression holds it for a run from the circle): the Old Broom's stand-in drops its pile of
## 15 × 1.75 (Thin Veil +25%, Lean Purse +20%, Brittle Staff +30%, added), 26, where it fell, by the
## fewer coins of Lean Purse.
##
## Shots: pact_pile (the cleared room, the pile and the coins lying), pact_pile_3x (a 3x crop round
## the pile).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const IMP: StringName = &"ember_imp"
const WEST: int = 1
const FOES: int = 4
## The Old Broom's 15 × (1 + 0.25 + 0.20 + 0.30), floored.
const RICHER: int = 26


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
	# The run's meta: every pact unlocked and on.
	var meta := RunMeta.everything()
	meta.add(RunMeta.DEEDS, &"run_won")
	meta.add(RunMeta.DEEDS, &"old_broom_flawless")
	meta.set_rank(&"thin_veil", 1)
	for id: StringName in [&"brittle_staff", &"lean_purse", &"thin_veil"]:
		meta.add(RunMeta.PACTS_ON, id)
	root.get_node("Frames").call("hold_meta", meta)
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
	if dust == null or dust.numbers.size() != 1 or dust.amounts[0] != RICHER:
		fail("no pile of %d lies (%s)" % [RICHER, str(dust.amounts) if dust != null else "no piles"])
		return
	var image: Image = await grab()
	save(image, "pact_pile")
	save_crop(image, on_screen(pile_at), "pact_pile_3x", Vector2i(160, 110), 3)
	flow.call("stop_run")
	root.get_node("Frames").call("hold_meta", null)
	await create_timer(0.3).timeout

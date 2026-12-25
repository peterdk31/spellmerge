extends "res://tests/support/screenshot.gd"
## Screenshots of blueprints dropped by a boss (meta progression MP9, docs/milestones/meta-progression.md,
## "Blueprints"): the run plays by a new save's meta (held on the frames service: nothing built, so
## every blueprint is still to find). On the split test map (tests/support/biome_maps.gd) P1 walks into
## the antechamber, whose fight stands four ember imps, and strikes them down where they stand. One of
## them stands in for the Old Broom (its data's id is the boss's, so the run's pool gives it the boss's
## drops, content/meta/drops/old_broom.tres): its two blueprints lie round where it fell, each a sheet in
## its drawn thing's tier, beside its pile of Runedust. Then P1 walks over one: it rises and says
## "Blueprint kept".
##
## Shots: blueprint_drop (the cleared room, the blueprints and the pile), blueprint_drop_3x (a 3x crop),
## blueprint_kept_3x (one taken, "Blueprint kept").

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
	# A new save's meta: every blueprint still to find.
	root.get_node("Frames").call("hold_meta", RunMeta.new())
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
	var sheets: BlueprintDrops = rewards.get("sheets") as BlueprintDrops
	if sheets == null or sheets.numbers.size() != 2:
		fail("not 2 blueprints lie (%s)" % (str(sheets.ids) if sheets != null else "none"))
		return
	var image: Image = await grab()
	save(image, "blueprint_drop")
	save_crop(image, on_screen(pile_at), "blueprint_drop_3x", Vector2i(160, 110), 3)
	Actor.set_place_of(wizard, sheets.at[0])
	await settle(24)
	image = await grab()
	save_crop(image, on_screen(pile_at), "blueprint_kept_3x", Vector2i(160, 110), 3)
	flow.call("stop_run")
	await create_timer(0.3).timeout

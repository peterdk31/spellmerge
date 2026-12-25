extends "res://tests/support/suite.gd"
## The cards cut from the game (Scatter and Relay; the owner, 2026-12-23) are unknown ids now, and what
## a player kept of them still loads: a save that found them, a loadout with them in its bag and on its
## staff, and a replay whose header carries that loadout. Nothing of it is an error: the card does
## nothing on a staff and every card beside it plays as it did.
const RegistryScript := preload("res://core/registry/registry.gd")
const ErrorLog := preload("res://bench/error_log.gd")
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")

const CUT: Array[StringName] = [&"relay", &"scatter"]
const SAVE_PATH: String = "user://test_cut_cards.cfg"

var _log: ErrorLog


func before_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	_log = ErrorLog.new()
	OS.add_logger(_log)


func after_each() -> void:
	OS.remove_logger(_log)
	check_equal(_log.get_lines(), [] as Array[String], "no error was logged")
	DirAccess.remove_absolute(SAVE_PATH)


## A seat's loadout from before the cut: both cards in the bag and on the staff in hand, among others.
func _old_loadout() -> PlayerLoadout:
	var made := PlayerLoadout.new()
	for id: StringName in CUT:
		check(made.add_stack(&"cards", id, 2), "%s in the bag" % id)
	check(made.add_stack(&"cards", &"bolt", 1), "and a bolt")
	check(made.add_staff(0, &"dev", [&"scatter", &"relay", &"fire", &"bolt", &"bolt"] as Array[StringName]), "a staff with both on it")
	made.set_hands(PackedInt32Array([0]))
	return made


func test_they_are_gone_from_the_content() -> void:
	var registry := RegistryScript.new()
	registry.scan()
	for id: StringName in CUT:
		for folder: StringName in [&"modifiers", &"multicasts"]:
			check(registry.get_resource(folder, id) == null, "no %s in %s" % [id, folder])
	registry.free()


func test_a_save_that_found_them_loads() -> void:
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	for id: StringName in CUT:
		save.add_meta_id(SaveMeta.BLUEPRINTS, id)
		save.add_meta_id(SaveMeta.CODEX_SEEN, id)
		save.raise_meta_rank(id, 1)
	save.add_meta_id(SaveMeta.BLUEPRINTS, &"burst")
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check(meta.has(SaveMeta.BLUEPRINTS, &"burst"), "what is beside them is read")
	# A run is started by it: what the content does not know is left out.
	var registry := RegistryScript.new()
	registry.scan()
	var index: PackedStringArray = RunMeta.index_of(registry)
	var run := RunMeta.new()
	for id: StringName in meta.ids(SaveMeta.BLUEPRINTS):
		run.add(RunMeta.BLUEPRINTS, id)
	for id: StringName in CUT:
		run.set_rank(id, meta.rank_of(id))
	var known: RunMeta = run.known_in(index)
	check_equal(known.ids(RunMeta.BLUEPRINTS), [&"burst"] as Array[StringName], "the run's meta keeps the known blueprint")
	check_equal(Replay.new().write_meta(known, index), "", "and goes into a replay's header")
	registry.free()


func test_a_loadout_and_a_replay_with_them_load_and_play() -> void:
	var replay := Replay.new()
	replay.start = &"hub_requested"
	replay.seats = 1
	replay.party.put(0, _old_loadout())
	var read := Replay.new()
	check_equal(read.decode(replay.to_bytes()), "", "the replay is read")
	var loadout: PlayerLoadout = read.party.of(0)
	check(loadout != null and loadout.equals(_old_loadout()), "with the loadout as it was")
	if loadout == null:
		return
	var world := Fixture.new(root)
	var wizard: Actor = world.wizard(0, Vector2.ZERO, Fixture.NO_CARDS, null, false)
	PlayerController.seat_loadout(wizard, 0, loadout, world.registry)
	world.add(wizard)
	for id: StringName in CUT:
		check_equal(wizard.inventory.count_of(&"cards", id), 2, "%s stays in the bag, as any item with no content" % id)
		ItemLooks.of(ItemKinds.CARD, id, world.registry, world.spells)
		LootTier.of_item(ItemKinds.CARD, id, world.registry, world.spells)
		check(world.spells.component_stats(id).is_empty(), "%s has nothing to say" % id)
	world.run(2)
	var with_them: CompiledStaff = world.spells.compile_staff(loadout.staff_cards(0), wizard.caster.staffs[0])
	var without: CompiledStaff = world.spells.compile_staff([&"", &"", &"fire", &"bolt", &"bolt"] as Array[StringName], wizard.caster.staffs[0])
	check(with_them.wasted.has(0) and with_them.wasted.has(1), "both slots do nothing: %s" % with_them.wasted)
	check_equal(with_them.casts.size(), without.casts.size(), "the same casts")
	for n in mini(with_them.casts.size(), without.casts.size()):
		check_equal(with_them.casts[n].description, without.casts[n].description, "cast %d plays as with empty slots" % n)
	check(world.spells.press_staff(wizard.id, 0, Vector2.ZERO, Vector2.RIGHT, 100.0) > 0.0, "the staff in hand casts")
	check_equal(world.projectiles.get_count(), 1, "its fire bolt leaves")
	world.free_all()

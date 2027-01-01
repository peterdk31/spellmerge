extends "res://tests/support/suite.gd"
## A saved run's start and its wizards (run saves RS2, core/sim/README.md, "Run saves"): `RunStart` and
## `KeptWizard` through a checkpoint's bytes and back, and what is refused.


## `object` through the bytes into `into`; the problem, or "".
func _through(object: Object, into: Object) -> String:
	var made := RunCheckpoint.new()
	made.run = "run"
	check_equal(made.keep(&"it", object), "", "kept")
	var read := RunCheckpoint.new()
	check_equal(read.decode(made.encode()), "", "read")
	return read.give_back(&"it", into)


## Whether `object` is refused, as it is kept or as it is given back.
func _refused(object: Object, into: Object) -> bool:
	var made := RunCheckpoint.new()
	return made.keep(&"it", object) != "" or made.give_back(&"it", into) != "" and made.problem != ""


func test_a_start_comes_back() -> void:
	var sim := Sim.new()
	sim.run_seed = -7
	sim.unlocks = RunUnlocks.of([&"deeper"] as Array[StringName])
	sim.meta = RunMeta.new()
	sim.meta.set_rank(&"full_purse", 2)
	sim.meta.add(RunMeta.DEEDS, &"deed_boss")
	sim.meta.set_runedust(30)
	var back := RunStart.new()
	check_equal(_through(RunStart.of(sim, &"chambers"), back), "", "a start")
	var other := Sim.new()
	back.apply_to(other)
	check_equal(other.run_seed, -7, "its seed")
	check(other.unlocks.equals(sim.unlocks), "its unlocks")
	check(other.meta.equals(sim.meta), "its meta")
	check(back.told_as() == RunStart.of(sim, &"chambers").told_as() and RunKeep.is_id(back.told_as()), "one name for the run")


## A run saved by a build from before the rack (v0.20261231.5) has none of its members: it goes on, with an empty rack.
func test_a_start_saved_before_the_rack_goes_on() -> void:
	var sim := Sim.new()
	sim.run_seed = 41
	sim.meta = RunMeta.new()
	sim.meta.set_rank(&"full_purse", 2)
	var made := RunCheckpoint.new()
	made.run = "run"
	check_equal(made.keep(RunStart.RECORD, RunStart.of(sim, &"chambers")), "", "kept")
	var table: Dictionary = JSON.parse_string(made.encode().get_string_from_utf8())
	var record: Dictionary = table["records"][String(RunStart.RECORD)]
	check(not record.is_empty(), "its record")
	for member: String in ["heartwood", "bosses", "beaten", "rack"]:
		check(record.erase(member), "%s is taken out" % member)
	var read := RunCheckpoint.new()
	check_equal(read.decode(JSON.stringify(table).to_utf8_buffer()), "", "read")
	var start: RunStart = RunStart.in_checkpoint(read)
	check(start != null, "it is a start: %s" % read.problem)
	if start == null:
		return
	var other := Sim.new()
	start.apply_to(other)
	check(other.meta.equals(sim.meta), "the meta as it was, nothing on the rack")


func test_a_start_that_is_none_is_refused() -> void:
	for wrong: Callable in [
		func(start: RunStart) -> void: start.run_id = &"",
		func(start: RunStart) -> void: start.ticks = -1,
		func(start: RunStart) -> void: start.rate = 7,
		func(start: RunStart) -> void: start.host_seats = 16,
		func(start: RunStart) -> void: start.set_kinds.append(&"no_set"),
		func(start: RunStart) -> void: start.ranks.append(1),
	]:
		var start: RunStart = RunStart.of(Sim.new(), &"chambers")
		wrong.call(start)
		check(_refused(start, RunStart.new()), "a wrong start is refused")


func test_a_wizard_comes_back() -> void:
	var held := PlayerLoadout.new()
	check(held.add_stack(&"cards", &"bolt", 3, 2) and held.add_stack(&"cards", &"bolt", 1), "cards")
	check(held.add_staff(4, &"starter", [&"bolt", &""] as Array[StringName]), "a staff")
	check(held.set_staff_levels(4, PackedInt32Array([2, 1])), "its levels")
	check(held.set_hands(PackedInt32Array([PlayerLoadout.NO_STAFF, 4])), "in the second hand")
	check(held.set_quick(1, &"potions", &"healing") and held.set_starter(&"embers"), "a quick slot and a pick")
	held.set_worn([&"ring"] as Array[StringName])
	var recharges: Array = [[&"relics", &"ring", 1.25, 8.0]]
	var kept: KeptWizard = KeptWizard.of(held, {4: 0.1}, recharges)
	kept.health = 33.3
	kept.max_health = 120.0
	var back := KeptWizard.new()
	check_equal(_through(kept, back), "", "a wizard")
	var bytes := PackedByteArray()
	var bytes_back := PackedByteArray()
	held.encode_into(bytes)
	back.loadout().encode_into(bytes_back)
	check_equal(bytes_back, bytes, "all it held")
	check_equal(back.mana(), {4: 0.1}, "its mana, to the bit")
	check_equal(back.recharges(), recharges, "what recharges")
	check_equal([back.health, back.max_health], [33.3, 120.0], "its health")


func test_a_wizard_that_is_none_is_refused() -> void:
	for wrong: Callable in [
		func(wizard: KeptWizard) -> void: wizard.stack_ids.append(&"bolt"),
		func(wizard: KeptWizard) -> void: wizard.staffs.append(null),
		func(wizard: KeptWizard) -> void: wizard.health = -1.0,
		func(wizard: KeptWizard) -> void: wizard.recharge_ids.append(&"ring"),
	]:
		var wizard := KeptWizard.new()
		wrong.call(wizard)
		check(_refused(wizard, KeptWizard.new()), "a wrong wizard is refused")

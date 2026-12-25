extends "res://tests/support/suite.gd"
## The combo match (core/base `ComboRecipe`, `ComboIndex`; meta progression MP12b, docs/milestones/
## meta-progression.md, "The codex"): a combo is made when each of its runs of cards is a contiguous
## run on one of a caster's staffs (empty slots skipped), told for the staff just built; a run with
## another card inside it, or split across two staffs, is not it. The registry reads every combo file
## as one (`Registry.combos`), and Spells tells `combo_cast` as a staff is built with one, changing
## nothing of the run.

const RegistryScript := preload("res://core/registry/registry.gd")
const EventsScript := preload("res://core/events/events.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")
const SpellsScript := preload("res://core/spells/spells.gd")


func _recipe(id: StringName, runs: Array) -> ComboRecipe:
	var casts: Array = []
	for run: Array in runs:
		casts.append({"staff": 0, "cards": run})
	return ComboRecipe.from_data({"id": String(id), "name": String(id).capitalize(), "casts": casts})


func _staff(cards: Array) -> Array[StringName]:
	var made: Array[StringName] = []
	for card: Variant in cards:
		made.append(StringName(str(card)))
	return made


func test_a_contiguous_run_on_a_staff() -> void:
	var combo: ComboRecipe = _recipe(&"burning", [["fire", "bolt"]])
	check(combo.on_staffs([_staff(["fire", "bolt"])], 0), "the run alone")
	check(combo.on_staffs([_staff(["slow", "fire", "bolt", "nova"])], 0), "the run inside more cards")
	check(combo.on_staffs([_staff(["fire", "", "bolt"])], 0), "an empty slot between is skipped")
	check(not combo.on_staffs([_staff(["fire", "slow", "bolt"])], 0), "another card inside the run: not it")
	check(not combo.on_staffs([_staff(["bolt", "fire"])], 0), "in another order: not it")
	check(not combo.on_staffs([_staff(["fire"])], 0), "a part of the run: not it")
	check(not combo.on_staffs([_staff([])], 0), "an empty staff")


func test_repeated_casts_and_cards() -> void:
	var orb: ComboRecipe = _recipe(&"orb", [["slow", "lightning", "zap", "bolt"], ["slow", "lightning", "zap", "bolt"], ["slow", "lightning", "zap", "bolt"]])
	check_equal(orb.runs.size(), 1, "a combo cast again is one run")
	check(orb.on_staffs([_staff(["slow", "lightning", "zap", "bolt"])], 0), "made once on the staff")
	var twice: ComboRecipe = _recipe(&"twice", [["bolt", "fire", "bolt"]])
	check(twice.on_staffs([_staff(["fire", "bolt", "fire", "bolt"])], 0), "a card twice in the run, found where it starts again")
	check(not twice.on_staffs([_staff(["bolt", "fire", "fire", "bolt"])], 0), "the card twice in the wrong place")
	check(_recipe(&"none", [[]]) == null, "a combo with no cards is none")


func test_across_staffs() -> void:
	var burning: ComboRecipe = _recipe(&"burning", [["fire", "bolt"]])
	var split: Array = [_staff(["slow", "fire"]), _staff(["bolt"])]
	check(not burning.on_staffs(split, 0) and not burning.on_staffs(split, 1), "a run split across two staffs is not it")
	var second: Array = [_staff(["slow", "bolt"]), _staff(["fire", "bolt"])]
	check(burning.on_staffs(second, 1), "on the second staff, as it is built")
	check(not burning.on_staffs(second, 0), "not told for a staff that holds none of it")
	var superconduct: ComboRecipe = _recipe(&"superconduct", [["frost", "bolt"], ["lightning", "bolt"]])
	var both: Array = [_staff(["frost", "bolt"]), _staff(["lightning", "bolt"]), _staff([]), _staff([])]
	check(superconduct.on_staffs(both, 0) and superconduct.on_staffs(both, 1), "two runs on two staffs: made, told for either")
	check(not superconduct.on_staffs(both, 2), "not for a third staff with neither")
	check(not superconduct.on_staffs([_staff(["frost", "bolt"]), _staff([])], 0), "one run of two: not yet")
	check(superconduct.on_staffs([_staff(["frost", "bolt", "lightning", "bolt"])], 0), "both runs on one staff")


func test_the_index() -> void:
	var recipes: Array[ComboRecipe] = [_recipe(&"burning", [["fire", "bolt"]]), _recipe(&"superconduct", [["frost", "bolt"], ["lightning", "bolt"]]), _recipe(&"frost_bolt", [["frost", "bolt"]])]
	var index: ComboIndex = ComboIndex.of(recipes)
	check_equal(index.size(), 3, "three combos")
	var staffs: Array = [_staff(["frost", "bolt"]), _staff(["fire", "bolt"]), _staff([]), _staff([])]
	check_equal(index.made_with(staffs, 0), [&"frost_bolt"] as Array[StringName], "the frost bolt alone")
	check_equal(index.made_with(staffs, 1), [&"burning"] as Array[StringName], "the second staff: its own")
	staffs[1] = _staff(["lightning", "bolt", "fire", "bolt"])
	check_equal(index.made_with(staffs, 1), [&"burning", &"superconduct"] as Array[StringName], "each once, by id")
	check(index.made_with(staffs, 7).is_empty(), "no such staff")


func test_the_registry_reads_every_combo_file() -> void:
	var registry := root.get_node("Registry") as RegistryScript
	var ids: Array[String] = []
	for combo: ComboRecipe in registry.combos():
		ids.append(String(combo.id))
		check(not combo.runs.is_empty(), "%s: has cards" % combo.id)
	check_equal(PackedStringArray(ids), ComboFiles.file_ids(), "one combo a file, in file-name order")
	var storm: ComboRecipe = null
	for combo: ComboRecipe in registry.combos():
		if combo.id == &"storm_on_flame":
			storm = combo
	check(storm != null and storm.runs.size() == 2 and storm.title == "Storm on flame", "a combo of two casts: two runs")


func test_spells_tell_a_combo_as_a_staff_is_built() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var spells := own(SpellsScript.new()) as SpellsScript
	spells.registry = root.get_node("Registry")
	spells.bind(null, bus)
	var staff := StaffBase.new()
	staff.slots = 8
	var told: Array = []
	bus.combo_cast.connect(func(caster: int, combo: StringName) -> void: told.append([caster, combo]))
	var actor: int = 5
	check(spells.install_staff(actor, 0, spells.compile_staff(_staff(["frost", "bolt"]), staff)) != 0, "the first staff built")
	check(not told.has([actor, &"superconduct"]), "a combo of two staffs: not with one")
	spells.install_staff(actor, 1, spells.compile_staff(_staff(["lightning", "bolt"]), staff))
	check(told.has([actor, &"superconduct"]), "the second staff makes a combo of the two: %s" % [told])
	told.clear()
	spells.install_staff(actor, 1, spells.compile_staff(_staff(["slow", "fire", "bolt"]), staff))
	check(told.has([actor, &"burning_bolt"]) and not told.has([actor, &"superconduct"]), "built again: its own combos, not the old one's: %s" % [told])
	told.clear()
	spells.install_staff(actor, 2, spells.compile_staff(_staff([]), staff))
	check(told.is_empty(), "an empty staff tells nothing")


func test_every_combo_names_cards_there_are() -> void:
	var registry := root.get_node("Registry") as RegistryScript
	for combo: ComboRecipe in registry.combos():
		for card: StringName in combo.cards():
			check(registry.get_resource(CodexCombos.CARDS_FOLDER, card) is SpellComponent, "%s: its card '%s' is a card" % [combo.id, card])

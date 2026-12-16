extends "res://tests/support/suite.gd"
## The meta content's data and its checks (docs/milestones/meta-progression.md, MP2): the game's
## entries and deeds have no problems (`Registry.validate_meta`), and the validator (`MetaValidator`,
## `MetaEntry.problems`, `DeedRule.problems`, `BlueprintRule.problems`) refuses a cost list of the
## wrong size, a need cycle, an unknown place and a named deed or need that is not there.

const RegistryScript := preload("res://core/registry/registry.gd")
const PLACES: Array[StringName] = [&"runekeeper", &"armory"]


## A registry of the test's own on the game's content (the game's autoload is not this test's to change).
func _registry() -> RegistryScript:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	return registry


func _entry(id: StringName, needs: Array[StringName] = [], place: StringName = &"runekeeper") -> MetaEntry:
	var entry := MetaEntry.new()
	entry.id = id
	entry.description = "A test entry."
	entry.place = place
	entry.ranks = 2
	entry.costs = PackedInt32Array([5, 10])
	entry.needs = needs
	return entry


func _deed(id: StringName) -> DeedRule:
	var deed := DeedRule.new()
	deed.id = id
	deed.description = "Win a run."
	var condition := DeedCondition.new()
	condition.fact = &"won"
	condition.at_least = 1
	deed.conditions = [condition]
	return deed


func _check(meta: Array[Resource], others: Array[StringName] = [], holders: Array[Resource] = []) -> PackedStringArray:
	return MetaValidator.problems(meta, others, PLACES, holders)


## True when one of `lines` contains `part`.
func _says(lines: PackedStringArray, part: String) -> bool:
	for line: String in lines:
		if line.contains(part):
			return true
	return false


func test_the_games_meta_content_has_no_problems() -> void:
	var registry: RegistryScript = _registry()
	check(registry.get_ids(RegistryScript.META_FOLDER).has(&"full_purse"), "the example entry is found under meta")
	check_equal(registry.validate_meta(), PackedStringArray(), "every entry, deed and blueprint rule is valid")


func test_valid_content_has_no_problems() -> void:
	var meta: Array[Resource] = [_entry(&"a"), _entry(&"b", [&"a", &"won_once"]), _deed(&"won_once")]
	check_equal(_check(meta), PackedStringArray(), "an entry needing an entry and a deed is fine")


func test_a_cost_list_of_the_wrong_size_is_refused() -> void:
	var entry: MetaEntry = _entry(&"a")
	entry.ranks = 3
	check(_says(entry.problems(), "2 costs for 3 ranks"), "two costs for three ranks")


func test_no_costs_needs_a_deed() -> void:
	var entry: MetaEntry = _entry(&"a")
	entry.costs = PackedInt32Array()
	check(_says(entry.problems(), "no costs and no deed"), "free with no deed is refused")
	entry.deed = &"won_once"
	check_equal(entry.problems(), PackedStringArray(), "free with a deed is fine")


func test_a_rank_below_one_and_a_cost_below_zero_are_refused() -> void:
	var entry: MetaEntry = _entry(&"a")
	entry.costs = PackedInt32Array([5, -1])
	check(_says(entry.problems(), "a cost of -1"), "a cost below 0")
	entry.ranks = 0
	entry.costs = PackedInt32Array()
	entry.deed = &"won_once"
	check(_says(entry.problems(), "0 ranks"), "no rank")


func test_a_need_cycle_is_refused() -> void:
	var meta: Array[Resource] = [_entry(&"a", [&"c"]), _entry(&"b", [&"a"]), _entry(&"c", [&"b"]), _entry(&"d", [&"a"])]
	var found: PackedStringArray = _check(meta)
	for id: String in ["a", "b", "c"]:
		check(_says(found, "'%s'" % id), "'%s' is on the cycle" % id)
	check(not _says(found, "'d'"), "an entry that needs the cycle is not on it")


func test_an_entry_needing_itself_is_refused_once() -> void:
	var found: PackedStringArray = _check([_entry(&"a", [&"a"])] as Array[Resource])
	check_equal(found.size(), 1, "one line: %s" % [found])
	check(_says(found, "needs itself"), "it needs itself")


func test_an_unknown_place_is_refused() -> void:
	check(_says(_check([_entry(&"a", [], &"bakery")] as Array[Resource]), "'bakery'"), "no one keeps a bakery")


func test_a_folks_place_is_known() -> void:
	var places: Array[StringName] = PLACES.duplicate()
	places.append(&"tome")
	check_equal(MetaValidator.problems([_entry(&"a", [], &"tome")] as Array[Resource], [], places, []), PackedStringArray(), "a place handed in is known")


func test_a_named_deed_or_need_that_is_not_there_is_refused() -> void:
	var entry: MetaEntry = _entry(&"a", [&"ghost"])
	entry.deed = &"never_done"
	var found: PackedStringArray = _check([entry] as Array[Resource])
	check(_says(found, "'never_done'"), "the deed is missing")
	check(_says(found, "'ghost'"), "the need is missing")


func test_a_need_of_another_kind_is_known() -> void:
	check_equal(_check([_entry(&"a", [&"wright"])] as Array[Resource], [&"wright"] as Array[StringName]), PackedStringArray(), "a folk's id may be needed")


func test_an_id_of_two_kinds_is_refused() -> void:
	check(_says(_check([_entry(&"wright")] as Array[Resource], [&"wright"] as Array[StringName]), "one namespace"), "an entry and a folk share an id")


func test_a_deed_without_conditions_or_bounds_is_refused() -> void:
	var deed: DeedRule = _deed(&"won_once")
	deed.conditions[0].at_least = DeedCondition.UNSET
	check(_says(deed.problems(), "neither at_least nor at_most"), "a condition with no bound")
	deed.conditions[0].at_least = 3
	deed.conditions[0].at_most = 2
	check(_says(deed.problems(), "can never hold"), "a condition that can never hold")
	deed.conditions = []
	check(_says(deed.problems(), "no condition"), "a deed with no condition")


func test_a_blueprint_rule_naming_a_missing_deed_is_refused() -> void:
	var card := SpellComponent.new()
	card.id = &"penta"
	card.blueprint = BlueprintRule.new()
	card.blueprint.deed = &"four_players"
	var found: PackedStringArray = _check([], [], [card] as Array[Resource])
	check(_says(found, "'four_players'"), "the card's deed is missing")
	check_equal(_check([_deed(&"four_players")] as Array[Resource], [], [card] as Array[Resource]), PackedStringArray(), "with the deed it is fine")


func test_a_blueprint_cost_below_zero_is_refused() -> void:
	var relic := RelicBase.new()
	relic.id = &"big_bang"
	relic.blueprint = BlueprintRule.new()
	relic.blueprint.cost = -5
	check(_says(_check([], [], [relic] as Array[Resource]), "cost of -5"), "a price below 0")


func test_content_with_no_blueprint_rule_is_in_the_core_set() -> void:
	check(SpellComponent.new().blueprint == null and ItemContent.new().blueprint == null, "unset by default")
	check_equal(_check([], [], [SpellComponent.new(), ItemContent.new()] as Array[Resource]), PackedStringArray(), "and nothing to check")


func test_the_registry_checks_what_is_added_to_meta() -> void:
	var bad: MetaEntry = _entry(&"test_bad_entry", [&"test_missing_need"])
	var registry: RegistryScript = _registry()
	check(registry.add(RegistryScript.META_FOLDER, bad), "added")
	var found: PackedStringArray = registry.validate_meta()
	check(_says(found, "'test_missing_need'"), "the registry's meta validator sees it")


func test_an_entry_and_a_deed_sharing_an_id_are_refused() -> void:
	check(_says(_check([_entry(&"won_once"), _deed(&"won_once")] as Array[Resource]), "used twice"), "one namespace for entries and deeds")


func test_a_file_not_named_after_its_id_is_refused() -> void:
	var entry: MetaEntry = _entry(&"a")
	entry.resource_path = "res://content/meta/b/b.tres"
	check(_says(_check([entry] as Array[Resource]), "name its file"), "a stale id is caught")


func test_an_empty_or_doubled_need_is_refused() -> void:
	check(_says(_entry(&"a", [&"b", &"b"]).problems(), "one twice ('b')"), "a need named twice")
	check(_says(_entry(&"a", [&""]).problems(), "an empty need"), "an empty need")


func test_an_empty_deed_condition_is_refused() -> void:
	var deed: DeedRule = _deed(&"won_once")
	deed.conditions.append(null)
	check(_says(deed.problems(), "an empty condition"), "a null condition")

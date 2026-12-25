extends "res://tests/support/suite.gd"
## Full Purse (content/meta/full_purse/): the Runekeeper's boon of starting gold, three ranks at 10,
## 20 and 30 Runedust (docs/milestones/meta-progression.md, "Balance").
const RegistryScript := preload("res://core/registry/registry.gd")
const ID: StringName = &"full_purse"


func _entry() -> MetaEntry:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	return registry.get_resource(RegistryScript.META_FOLDER, ID) as MetaEntry


func test_it_is_a_valid_entry() -> void:
	var entry: MetaEntry = _entry()
	check(entry != null, "the registry finds it under meta")
	if entry != null:
		check_equal(entry.problems(), PackedStringArray(), "it has no problems")


func test_the_runekeeper_sells_it_in_three_ranks() -> void:
	var entry: MetaEntry = _entry()
	if entry == null:
		check(false, "the registry finds it")
		return
	check_equal(entry.place, &"runekeeper", "the Runekeeper offers it")
	check_equal(entry.ranks, 3, "three ranks")
	check_equal([entry.cost_of(1), entry.cost_of(2), entry.cost_of(3)], [10, 20, 30], "each rank's Runedust")
	check(entry.deed == &"" and entry.needs.is_empty(), "nothing but Runedust unlocks it")


func test_each_rank_adds_fifteen_starting_coins() -> void:
	var entry: MetaEntry = _entry()
	if entry == null:
		check(false, "the registry finds it")
		return
	for rank in [1, 2, 3]:
		var ruling := MetaRuling.new()
		MetaEffects.apply_all(entry.effects, rank, ruling)
		check_equal(RunStats.whole_of(&"start_coins", StatsSection.changes_of(ruling)), 15 * rank, "rank %d: %d more starting coins" % [rank, 15 * rank])

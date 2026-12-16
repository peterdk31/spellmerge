extends "res://tests/support/suite.gd"
## Mending Drops (content/meta/mending_drops/): the Runekeeper's boon of health drops, three ranks at 10, 20 and 30 Runedust
## (docs/milestones/meta-progression.md, "Balance": `heal_drop` a rank).
const RegistryScript := preload("res://core/registry/registry.gd")
const ID: StringName = &"mending_drops"


func _entry() -> MetaEntry:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	return registry.get_resource(RegistryScript.META_FOLDER, ID) as MetaEntry


func test_it_is_a_valid_entry() -> void:
	var entry: MetaEntry = _entry()
	check(entry != null, "the registry finds it under meta")
	if entry != null:
		check_equal(entry.problems(), PackedStringArray(), "it has no problems")
		check(entry.icon != null, "it has its icon")


func test_the_runekeeper_sells_it_in_three_ranks() -> void:
	var entry: MetaEntry = _entry()
	if entry == null:
		check(false, "the registry finds it")
		return
	check_equal(entry.place, &"runekeeper", "the Runekeeper offers it")
	check_equal(entry.ranks, 3, "three ranks")
	check_equal([entry.cost_of(1), entry.cost_of(2), entry.cost_of(3)], [10, 20, 30], "each rank's Runedust")
	check(entry.deed == &"" and entry.needs.is_empty(), "nothing but Runedust unlocks it")


func test_each_rank_changes_its_stat() -> void:
	var entry: MetaEntry = _entry()
	if entry == null:
		check(false, "the registry finds it")
		return
	for rank in [1, 2, 3]:
		var ruling := MetaRuling.new()
		MetaEffects.apply_all(entry.effects, rank, ruling)
		var want: float = 0.03 * rank
		check(is_equal_approx(RunStats.value_of(&"heal_drop", StatsSection.changes_of(ruling)), want), "rank %d: a %d%% healing drop a foe" % [rank, 3 * rank])

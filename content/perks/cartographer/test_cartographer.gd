extends "res://tests/support/suite.gd"
## Cartographer (content/perks/cartographer/): a Pathfinder perk bought for 10 Runedust at the perk satchel; while
## set, the special rooms (every room kind whose `shown_by` is `special_reveal`) on the party's map from a biome's start (`special_reveal` 1, read by Flow) (docs/milestones/meta-progression.md, "Perks: unlocks in groups"; MP14).
const ID: StringName = &"cartographer"


func _perk() -> PerkBase:
	return root.get_node("Registry").call("get_resource", PerkBase.FOLDER, ID) as PerkBase


func test_it_is_a_pathfinder_for_10_runedust() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it under perks")
		return
	check_equal(perk.problems(), PackedStringArray(), "it has no problems")
	check_equal([perk.group, perk.cost, perk.deed, perk.shown_name()], [&"pathfinder", 10, &"", "Cartographer"], "a Pathfinder for 10 Runedust, no deed")


func test_it_raises_special_reveal_by_one() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it")
		return
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(perk.effects, 1, ruling)
	var changes: Array[StatChange] = StatsSection.changes_of(ruling)
	check_equal(RunStats.whole_of(&"special_reveal", changes), 1, "special_reveal from 0 to 1")
	for stat: StringName in RunStats.names():
		if stat != &"special_reveal":
			check_equal(RunStats.value_of(stat, changes), RunStats.base_of(stat), "%s untouched" % stat)

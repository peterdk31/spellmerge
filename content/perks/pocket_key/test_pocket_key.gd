extends "res://tests/support/suite.gd"
## Pocket Key (content/perks/pocket_key/): a Pathfinder perk bought for 10 Runedust at the perk satchel; while
## set, a key put into every player's currency bag as a run starts (`start_keys` +1, read by Rewards) (docs/milestones/meta-progression.md, "Perks: unlocks in groups"; MP14).
const ID: StringName = &"pocket_key"


func _perk() -> PerkBase:
	return root.get_node("Registry").call("get_resource", PerkBase.FOLDER, ID) as PerkBase


func test_it_is_a_pathfinder_for_10_runedust() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it under perks")
		return
	check_equal(perk.problems(), PackedStringArray(), "it has no problems")
	check_equal([perk.group, perk.cost, perk.deed, perk.shown_name()], [&"pathfinder", 10, &"", "Pocket Key"], "a Pathfinder for 10 Runedust, no deed")


func test_it_raises_start_keys_by_one() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it")
		return
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(perk.effects, 1, ruling)
	var changes: Array[StatChange] = StatsSection.changes_of(ruling)
	check_equal(RunStats.whole_of(&"start_keys", changes), 1, "start_keys from 0 to 1")
	for stat: StringName in RunStats.names():
		if stat != &"start_keys":
			check_equal(RunStats.value_of(stat, changes), RunStats.base_of(stat), "%s untouched" % stat)

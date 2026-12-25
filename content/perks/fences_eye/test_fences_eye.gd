extends "res://tests/support/suite.gd"
## Fence's Eye (content/perks/fences_eye/): a Greed perk bought at the perk satchel; while set, cards sell for half again as much
## (`sell_scale` × 1.5; docs/milestones/meta-progression.md, "Perks: unlocks in groups"; MP14b).
const ID: StringName = &"fences_eye"


func _perk() -> PerkBase:
	return root.get_node("Registry").call("get_resource", PerkBase.FOLDER, ID) as PerkBase


func test_it_is_a_greed_perk_for_10_runedust() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it under perks")
		return
	check_equal(perk.problems(), PackedStringArray(), "it has no problems")
	check_equal([perk.group, perk.cost, perk.deed], [&"greed", 10, &""], "a Greed perk from 10 Runedust, no deed")


func test_it_changes_sell_scale_and_nothing_else() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it")
		return
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(perk.effects, 1, ruling)
	var changes: Array[StatChange] = StatsSection.changes_of(ruling)
	check(is_equal_approx(RunStats.value_of(&"sell_scale", changes), 1.5), "sell_scale from 1 to 1.5")
	for stat: StringName in RunStats.names():
		if stat != &"sell_scale":
			check_equal(RunStats.value_of(stat, changes), RunStats.base_of(stat), "%s untouched" % stat)

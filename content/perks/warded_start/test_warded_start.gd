extends "res://tests/support/suite.gd"
## Warded Start (content/perks/warded_start/): a Grit perk bought at the perk satchel; while set, every wizard starts each world with a barrier of two hits
## (`start_barrier` + 2; docs/milestones/meta-progression.md, "Perks: unlocks in groups"; MP14b).
const ID: StringName = &"warded_start"


func _perk() -> PerkBase:
	return root.get_node("Registry").call("get_resource", PerkBase.FOLDER, ID) as PerkBase


func test_it_is_a_grit_perk_for_10_runedust() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it under perks")
		return
	check_equal(perk.problems(), PackedStringArray(), "it has no problems")
	check_equal([perk.group, perk.cost, perk.deed], [&"grit", 10, &""], "a Grit perk from 10 Runedust, no deed")


func test_it_changes_start_barrier_and_nothing_else() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it")
		return
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(perk.effects, 1, ruling)
	var changes: Array[StatChange] = StatsSection.changes_of(ruling)
	check(is_equal_approx(RunStats.value_of(&"start_barrier", changes), 2.0), "start_barrier from 0 to 2")
	for stat: StringName in RunStats.names():
		if stat != &"start_barrier":
			check_equal(RunStats.value_of(stat, changes), RunStats.base_of(stat), "%s untouched" % stat)

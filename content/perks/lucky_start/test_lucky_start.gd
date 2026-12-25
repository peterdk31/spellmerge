extends "res://tests/support/suite.gd"
## Lucky Start (content/perks/lucky_start/): a Pathfinder perk bought at the perk satchel; while set, one more chest each in the run's first treasure room
## (`first_treasure_bonus` + 1; docs/milestones/meta-progression.md, "Perks: unlocks in groups"; MP14b).
const ID: StringName = &"lucky_start"


func _perk() -> PerkBase:
	return root.get_node("Registry").call("get_resource", PerkBase.FOLDER, ID) as PerkBase


func test_it_is_a_pathfinder_perk_for_10_runedust() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it under perks")
		return
	check_equal(perk.problems(), PackedStringArray(), "it has no problems")
	check_equal([perk.group, perk.cost, perk.deed], [&"pathfinder", 10, &""], "a Pathfinder perk from 10 Runedust, no deed")


func test_it_changes_first_treasure_bonus_and_nothing_else() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it")
		return
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(perk.effects, 1, ruling)
	var changes: Array[StatChange] = StatsSection.changes_of(ruling)
	check(is_equal_approx(RunStats.value_of(&"first_treasure_bonus", changes), 1.0), "first_treasure_bonus from 0 to 1")
	for stat: StringName in RunStats.names():
		if stat != &"first_treasure_bonus":
			check_equal(RunStats.value_of(stat, changes), RunStats.base_of(stat), "%s untouched" % stat)

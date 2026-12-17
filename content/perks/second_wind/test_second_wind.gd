extends "res://tests/support/suite.gd"
## Second Wind (content/perks/second_wind/): a Grit perk bought at the perk satchel; while set, a small healing potion lies by the party as each world begins
## (`biome_heals` + 1; docs/milestones/meta-progression.md, "Perks: unlocks in groups"; MP14b).
const ID: StringName = &"second_wind"


func _perk() -> PerkBase:
	return root.get_node("Registry").call("get_resource", PerkBase.FOLDER, ID) as PerkBase


func test_it_is_a_grit_perk_for_10_runedust() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it under perks")
		return
	check_equal(perk.problems(), PackedStringArray(), "it has no problems")
	check_equal([perk.group, perk.cost, perk.deed], [&"grit", 10, &""], "a Grit perk from 10 Runedust, no deed")


func test_it_changes_biome_heals_and_nothing_else() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it")
		return
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(perk.effects, 1, ruling)
	var changes: Array[StatChange] = StatsSection.changes_of(ruling)
	check(is_equal_approx(RunStats.value_of(&"biome_heals", changes), 1.0), "biome_heals from 0 to 1")
	for stat: StringName in RunStats.names():
		if stat != &"biome_heals":
			check_equal(RunStats.value_of(stat, changes), RunStats.base_of(stat), "%s untouched" % stat)

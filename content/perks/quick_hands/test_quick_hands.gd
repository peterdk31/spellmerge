extends "res://tests/support/suite.gd"
## Quick Revive (content/perks/quick_hands/): a Grit perk bought at the perk satchel; while set, a downed teammate is revived 30% faster
## (`revive_scale` × 0.7; docs/milestones/meta-progression.md, "Perks: unlocks in groups"; MP14b).
## Its id and folder keep the old name Quick Hands (renamed Quick Revive by the owner, 2026-12-21: "Rename
## the perk."): a save keeps a perk by its id (set, bought), so a save with it still has it.
const ID: StringName = &"quick_hands"


func _perk() -> PerkBase:
	return root.get_node("Registry").call("get_resource", PerkBase.FOLDER, ID) as PerkBase


func test_it_shows_as_quick_revive_under_its_old_id() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it under its old id")
		return
	check_equal(perk.display_name, "Quick Revive", "the owner's name of 2026-12-21")


func test_it_is_a_grit_perk_for_10_runedust() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it under perks")
		return
	check_equal(perk.problems(), PackedStringArray(), "it has no problems")
	check_equal([perk.group, perk.cost, perk.deed], [&"grit", 10, &""], "a Grit perk from 10 Runedust, no deed")


func test_it_changes_revive_scale_and_nothing_else() -> void:
	var perk: PerkBase = _perk()
	if perk == null:
		check(false, "the registry finds it")
		return
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(perk.effects, 1, ruling)
	var changes: Array[StatChange] = StatsSection.changes_of(ruling)
	check(is_equal_approx(RunStats.value_of(&"revive_scale", changes), 0.7), "revive_scale from 1 to 0.7")
	for stat: StringName in RunStats.names():
		if stat != &"revive_scale":
			check_equal(RunStats.value_of(stat, changes), RunStats.base_of(stat), "%s untouched" % stat)

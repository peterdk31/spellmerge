extends "res://tests/support/suite.gd"
## The deeds' first set (meta progression MP15; docs/milestones/meta-progression.md, "Balance: a first
## sketch", **Deeds**): down the Old Broom (the relic Big Bang), win a run (the pact Lean Purse), win
## with four players (the fabled card Penta), find ten reactions in one run (Possess), win with two or
## more players each on a different starter build (Portal). Each is a file of data
## (content/meta/deeds), named by id from the unlock it gives, and holds on the run's facts alone
## (`RunFacts`, the counts of a run's events), never a check of an id in gameplay: a run's facts that
## meet it are enough, and one short of any condition is not.

const RegistryScript := preload("res://core/registry/registry.gd")

## Each of the first five deeds, and the content that names it: folder, id.
const UNLOCKS: Dictionary = {
	&"old_broom_downed": [&"relics", &"big_bang"],
	&"run_won": [&"pacts", &"lean_purse"],
	&"four_wizards_won": [&"spells", &"penta"],
	&"ten_reactions": [&"spells", &"possess"],
	&"every_build_won": [&"spells", &"portal"],
}

var _registry: RegistryScript


func before_each() -> void:
	_registry = root.get_node("Registry") as RegistryScript


## The run's facts of a run of `seats` seats, begun.
static func _facts(seats: int) -> RunFacts:
	var facts := RunFacts.new()
	facts.begin(seats, 0)
	return facts


func _deed(id: StringName) -> DeedRule:
	return _registry.get_resource(RegistryScript.META_FOLDER, id) as DeedRule


func test_the_first_five_are_data_named_by_their_unlocks() -> void:
	for id: StringName in UNLOCKS:
		var deed: DeedRule = _deed(id)
		check(deed != null, "the deed %s is a file of content/meta/deeds" % id)
		if deed == null:
			continue
		check(deed.problems().is_empty() and RunFacts.problems_of(deed).is_empty(), "%s asks only facts the run counts" % id)
		var where: Array = UNLOCKS[id]
		var unlock: Resource = _registry.get_resource(where[0], where[1])
		check(unlock != null, "%s's unlock %s is content" % [id, where[1]])
		if unlock == null:
			continue
		var named: StringName = &""
		if unlock is PactBase:
			named = (unlock as PactBase).deed
		elif unlock.get(&"blueprint") is BlueprintRule:
			named = (unlock.get(&"blueprint") as BlueprintRule).deed
		check_equal(named, id, "%s names the deed %s" % [where[1], id])


func test_down_the_old_broom() -> void:
	var deed: DeedRule = _deed(&"old_broom_downed")
	var facts := _facts(1)
	facts.boss_down(&"bound_three")
	facts.finish(false)
	check(not facts.meets(deed), "another boss down is not it")
	facts = _facts(1)
	facts.boss_down(&"old_broom")
	facts.finish(false)
	check(facts.meets(deed), "the Old Broom down, the run lost after: done")


func test_win_a_run() -> void:
	var deed: DeedRule = _deed(&"run_won")
	var facts := _facts(1)
	facts.finish(false)
	check(not facts.meets(deed), "a run lost is not it")
	facts = _facts(1)
	facts.finish(true)
	check(facts.meets(deed), "a run won: done")


func test_win_with_four_wizards() -> void:
	var deed: DeedRule = _deed(&"four_wizards_won")
	var facts := _facts(3)
	facts.finish(true)
	check(not facts.meets(deed), "three players winning is not it")
	facts = _facts(4)
	facts.finish(false)
	check(not facts.meets(deed), "four players losing is not it")
	facts = _facts(4)
	facts.finish(true)
	check(facts.meets(deed), "four players winning: done")


func test_ten_reactions_in_one_run() -> void:
	var deed: DeedRule = _deed(&"ten_reactions")
	var facts := _facts(1)
	for at in 9:
		facts.reaction_found(StringName("reaction_%d" % at))
	facts.reaction_found(&"reaction_0")
	facts.finish(false)
	check(not facts.meets(deed), "nine different reactions, one found twice, are not it")
	facts = _facts(1)
	for at in 10:
		facts.reaction_found(StringName("reaction_%d" % at))
	facts.finish(false)
	check(facts.meets(deed), "ten different reactions, the run lost after: done")


func test_every_wizard_their_own_build() -> void:
	var deed: DeedRule = _deed(&"every_build_won")
	var facts := _facts(2)
	facts.builds_began([&"brawler", &"brawler"] as Array[StringName])
	facts.finish(true)
	check(not facts.meets(deed), "two seats on one build is not it")
	facts = _facts(1)
	facts.builds_began([&"brawler"] as Array[StringName])
	facts.finish(true)
	check(not facts.meets(deed), "one player alone is not it")
	facts = _facts(2)
	facts.builds_began([&"brawler", &"mender"] as Array[StringName])
	facts.finish(false)
	check(not facts.meets(deed), "two builds, the run lost, is not it")
	facts = _facts(2)
	facts.builds_began([&"brawler", &"mender"] as Array[StringName])
	facts.finish(true)
	check(facts.meets(deed), "two players on two builds winning: done")

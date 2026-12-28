extends "res://tests/support/suite.gd"
## Lost Flock (content/pacts/lost_flock/; the owner, 2026-12-28: "A pact let's it spawn from biome 1 and allow more to
## spawn"): bought at the pact stone; while on, Shepherds come from the first place on and by several, for +20% Runedust.
const ID: StringName = &"lost_flock"
const SHEPHERD: EnemyBase = preload("res://content/enemies/shepherd/shepherd.tres")


func _pact() -> PactBase:
	return root.get_node("Registry").call("get_resource", PactBase.FOLDER, ID) as PactBase


func test_it_is_bought_and_pays() -> void:
	var pact: PactBase = _pact()
	if pact == null:
		check(false, "the registry finds it under pacts")
		return
	check_equal(pact.problems(), PackedStringArray(), "it has no problems")
	check_equal([pact.cost, pact.deed, pact.dust_bp()], [30, &"", 2000], "30 Runedust, no deed, piles +20%")


func test_shepherds_come_sooner_and_by_several() -> void:
	var pact: PactBase = _pact()
	if pact == null:
		check(false, "the registry finds it")
		return
	var ruling := MetaRuling.new()
	var without: WanderRule = WanderSection.rule_of(ruling, SHEPHERD)
	check_equal([without.from_place, without.most_for(1), without.most_for(4)], [2, 1, 1], "without it: from the third place on, one at a time")
	MetaEffects.apply_all(pact.effects, 1, ruling)
	var with: WanderRule = WanderSection.rule_of(ruling, SHEPHERD)
	check_equal([with.from_place, with.most_for(1), with.most_for(2), with.most_for(3), with.most_for(4)], [0, 2, 2, 3, 3], "with it: from the first, two, or three with three players")
	check(with.share > without.share * 2.0, "and clearly more often")

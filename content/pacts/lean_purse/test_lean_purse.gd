extends "res://tests/support/suite.gd"
## Lean Purse (content/pacts/lean_purse/): unlocked by beating the Favourite (the deed `run_won`); while on, foes' coins
## × 0.7 (`coin_drop_scale`) and every Runedust pile +20% (docs/milestones/meta-progression.md,
## "Pacts"; MP13).
const ID: StringName = &"lean_purse"


func _pact() -> PactBase:
	return root.get_node("Registry").call("get_resource", PactBase.FOLDER, ID) as PactBase


func test_beating_the_favourite_unlocks_it() -> void:
	var pact: PactBase = _pact()
	if pact == null:
		check(false, "the registry finds it under pacts")
		return
	check_equal(pact.problems(), PackedStringArray(), "it has no problems")
	check_equal([pact.cost, pact.deed], [0, &"run_won"], "no price: the deed of the Favourite beaten")
	var meta := RunMeta.new()
	check(not pact.is_unlocked(meta), "locked on a new save")
	meta.add(RunMeta.DEEDS, &"run_won")
	check(pact.is_unlocked(meta), "done, it is unlocked")


func test_coins_drop_at_seven_tenths_and_piles_pay_a_fifth_more() -> void:
	var pact: PactBase = _pact()
	if pact == null:
		check(false, "the registry finds it")
		return
	check_equal(pact.dust_bp(), 2000, "piles +20%")
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(pact.effects, 1, ruling)
	var changes: Array[StatChange] = StatsSection.changes_of(ruling)
	check_equal(changes.size(), 1, "one run stat changed")
	if changes.size() == 1:
		check(changes[0].stat == &"coin_drop_scale" and is_equal_approx(changes[0].changed(1.2), 0.84), "coin_drop_scale × 0.7 (1.2 to 0.84)")

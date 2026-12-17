extends "res://tests/support/suite.gd"
## Brittle Staff (content/pacts/brittle_staff/): unlocked by the deed of the Old Broom downed with no
## wizard taking a hit in its fight (MP13b, the owner's "No damage vs boss"); while on, every wizard's
## most health × 0.75 (a `WizardEffect` below 0) and every Runedust pile +30%
## (docs/milestones/meta-progression.md, "Pacts"; MP13).
const ID: StringName = &"brittle_staff"


func _pact() -> PactBase:
	return root.get_node("Registry").call("get_resource", PactBase.FOLDER, ID) as PactBase


func test_the_old_broom_downed_unhurt_unlocks_it() -> void:
	var pact: PactBase = _pact()
	if pact == null:
		check(false, "the registry finds it under pacts")
		return
	check_equal(pact.problems(), PackedStringArray(), "it has no problems")
	check_equal([pact.cost, pact.deed], [0, &"old_broom_flawless"], "no price: its deed")
	var deed := root.get_node("Registry").call("get_resource", &"meta", pact.deed) as DeedRule
	check(deed != null and deed.conditions.size() == 1, "the deed has one condition")
	if deed != null and deed.conditions.size() == 1:
		var condition: DeedCondition = deed.conditions[0]
		check_equal([condition.fact, condition.id, condition.at_least], [&"bosses_unhurt", &"old_broom", 1], "the Old Broom downed with no wizard hit in its fight")


func test_every_wizard_has_three_quarters_of_its_health_and_piles_pay_more() -> void:
	var pact: PactBase = _pact()
	if pact == null:
		check(false, "the registry finds it")
		return
	check_equal(pact.dust_bp(), 3000, "piles +30%")
	var shares: Dictionary[StringName, int] = WizardSection.shares_at(pact.effects, 1)
	check_equal(shares, {&"most_health": -2500} as Dictionary[StringName, int], "most health -25%")
	check(is_equal_approx(WizardSection.times(shares[&"most_health"]), 0.75), "× 0.75")

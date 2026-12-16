extends "res://tests/support/suite.gd"
## Thin Veil (content/pacts/thin_veil/): bought for 25 Runedust at the pact stone; while on, the run's
## depth scaling's start and end × 1.25 (foes' health and the room budget) and every Runedust pile +25%
## (docs/milestones/meta-progression.md, "Pacts"; MP13).
const ID: StringName = &"thin_veil"


func _pact() -> PactBase:
	return root.get_node("Registry").call("get_resource", PactBase.FOLDER, ID) as PactBase


func test_it_is_bought_for_25_runedust() -> void:
	var pact: PactBase = _pact()
	if pact == null:
		check(false, "the registry finds it under pacts")
		return
	check_equal(pact.problems(), PackedStringArray(), "it has no problems")
	check_equal([pact.cost, pact.deed, pact.row_place()], [25, &"", PactBase.PLACE], "25 Runedust at the pact stone, no deed")


func test_it_scales_the_depth_by_a_quarter_and_pays_a_quarter_more_dust() -> void:
	var pact: PactBase = _pact()
	if pact == null:
		check(false, "the registry finds it")
		return
	check_equal(pact.dust_bp(), 2500, "piles +25%")
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(pact.effects, 1, ruling)
	var targets: Array = []
	for change: RunRuleChange in RulesSection.of(ruling).changes:
		targets.append([change.target, change.how, change.amount])
	check_equal(targets, [[RunRuleChange.Target.SCALE_DEPTH_START, RunRuleChange.How.TIMES, 1.25], [RunRuleChange.Target.SCALE_DEPTH_END, RunRuleChange.How.TIMES, 1.25]], "the depth scaling's start and end × 1.25")

extends "res://tests/support/suite.gd"
## Focus (content/meta/focus/): the tome's staff regen, three ranks at 15, 30 and 45 Runedust,
## each +10% for every seat's wizard (docs/milestones/meta-progression.md, "Balance"; MP10).
const RegistryScript := preload("res://core/registry/registry.gd")
const ID: StringName = &"focus"


func _entry() -> MetaEntry:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	return registry.get_resource(RegistryScript.META_FOLDER, ID) as MetaEntry


func test_it_is_a_valid_entry() -> void:
	var entry: MetaEntry = _entry()
	check(entry != null, "the registry finds it under meta")
	if entry != null:
		check_equal(entry.problems(), PackedStringArray(), "it has no problems")


func test_the_tome_sells_it_in_three_ranks() -> void:
	var entry: MetaEntry = _entry()
	if entry == null:
		check(false, "the registry finds it")
		return
	check_equal(entry.place, &"tome", "the tome offers it")
	check_equal(entry.ranks, 3, "three ranks")
	check_equal([entry.cost_of(1), entry.cost_of(2), entry.cost_of(3)], [15, 30, 45], "each rank's Runedust")
	check(entry.deed == &"" and entry.needs.is_empty(), "nothing but Runedust unlocks it")


func test_each_rank_adds_10_percent() -> void:
	var entry: MetaEntry = _entry()
	if entry == null:
		check(false, "the registry finds it")
		return
	check_equal(entry.description, "+10% mana back a second on every staff a rank, for every wizard.", "the menu says its step")
	for rank in [1, 2, 3]:
		var shares: Dictionary[StringName, int] = WizardSection.shares_at(entry.effects, rank)
		check_equal(shares, {&"staff_regen": 1000 * rank} as Dictionary[StringName, int], "rank %d: +%d%% staff regen" % [rank, 10 * rank])

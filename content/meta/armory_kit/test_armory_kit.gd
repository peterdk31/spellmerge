extends "res://tests/support/suite.gd"
## The Armory Kit (content/meta/armory_kit/): the Armory's ranks, two at 20 and 40 Runedust, each
## putting every starter build's next rank card in its bag (docs/milestones/meta-progression.md,
## "Balance": "Armory: a rank card a build"; MP11).
const RegistryScript := preload("res://core/registry/registry.gd")
const ID: StringName = &"armory_kit"


func _registry() -> RegistryScript:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	return registry


func test_it_is_a_valid_entry() -> void:
	var entry := _registry().get_resource(RegistryScript.META_FOLDER, ID) as MetaEntry
	check(entry != null, "the registry finds it under meta")
	if entry != null:
		check_equal(entry.problems(), PackedStringArray(), "it has no problems")


func test_the_armory_sells_it_in_two_ranks() -> void:
	var entry := _registry().get_resource(RegistryScript.META_FOLDER, ID) as MetaEntry
	if entry == null:
		check(false, "the registry finds it")
		return
	check_equal(entry.place, &"armory", "the Armory offers it")
	check_equal(entry.ranks, 2, "two ranks")
	check_equal([entry.cost_of(1), entry.cost_of(2)], [20, 40], "each rank's Runedust")
	check(entry.deed == &"" and entry.needs.is_empty(), "nothing but Runedust unlocks it")


func test_each_rank_adds_every_builds_next_rank_card() -> void:
	var registry: RegistryScript = _registry()
	var entry := registry.get_resource(RegistryScript.META_FOLDER, ID) as MetaEntry
	if entry == null:
		check(false, "the registry finds it")
		return
	var builds: Array[StarterBuild] = StarterBuild.all_of(registry)
	for rank in [0, 1, 2]:
		var ruling := MetaRuling.new()
		MetaEffects.apply_all(entry.effects, rank, ruling)
		var cards: int = StarterSection.cards_of(ruling)
		check_equal(cards, rank, "rank %d: %d rank cards a build" % [rank, rank])
		for build: StarterBuild in builds:
			check(build.rank_cards.size() >= entry.ranks, "%s has a rank card for every rank" % build.id)
			var loadout: PlayerLoadout = build.loadout(registry, cards)
			var bag: int = 0
			for count: int in loadout.stack_counts(StarterBuild.CARD_BAG):
				bag += count
			check_equal(bag, build.bag.size() + rank, "rank %d: %s's bag holds its next rank card" % [rank, build.id])

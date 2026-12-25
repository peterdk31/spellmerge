extends "res://tests/support/suite.gd"
## Tests for the rarity tiers (docs/milestones/run-loop.md, RL1; core/items/loot_tier.gd): each card's,
## sigil's and relic's tier as the rules say, a card level's step, never above fabled, the cards set by
## hand filling the top tiers, and Items' and Rewards' views carrying it.

## The cards set by hand (docs/milestones/run-loop.md, "Rarity tiers": proposed, tuned in RL1).
const VERY_RARE_CARDS: Array[StringName] = [&"triple", &"burst", &"plus_three", &"overcharge", &"echo", &"mirror"]
const FABLED_CARDS: Array[StringName] = [&"possess", &"penta", &"portal"]


func _registry() -> Node:
	return root.get_node("Registry")


func _spells() -> Node:
	return root.get_node("Spells")


func test_a_card_without_a_rarity_takes_its_complexity() -> void:
	check_equal(LootTier.of_card(LootTier.UNSET, 1), LootTier.COMMON, "complexity 1 is common")
	check_equal(LootTier.of_card(LootTier.UNSET, 0), LootTier.COMMON, "complexity 0 is common")
	check_equal(LootTier.of_card(LootTier.UNSET, 2), LootTier.UNCOMMON, "complexity 2 is uncommon")
	check_equal(LootTier.of_card(LootTier.UNSET, 3), LootTier.RARE, "complexity 3 is rare")
	check_equal(LootTier.of_card(LootTier.UNSET, 4), LootTier.VERY_RARE, "complexity 4 is very rare")
	check_equal(LootTier.of_card(LootTier.UNSET, 9), LootTier.VERY_RARE, "fabled never comes from complexity")
	check_equal(LootTier.of_card(LootTier.FABLED, 1), LootTier.FABLED, "a card's own rarity wins")
	check_equal(LootTier.of_card(LootTier.COMMON, 4), LootTier.COMMON, "even below its complexity")


func test_a_level_steps_a_tier_up_never_past_fabled() -> void:
	check_equal(LootTier.of_card(LootTier.UNSET, 1, 2), LootTier.UNCOMMON, "a merged common shows as uncommon")
	check_equal(LootTier.of_card(LootTier.UNSET, 2, 3), LootTier.VERY_RARE, "two levels up, two tiers")
	check_equal(LootTier.of_card(LootTier.VERY_RARE, 1, 4), LootTier.FABLED, "never above fabled")
	check_equal(LootTier.of_card(LootTier.FABLED, 1, 2), LootTier.FABLED, "fabled stays fabled")
	check_equal(LootTier.of_card(LootTier.RARE, 1, 0), LootTier.RARE, "no level below 1 steps down")
	check_equal(LootTier.of_item(ItemKinds.CARD, &"echo", _registry(), _spells(), 2), LootTier.FABLED, "a level 2 very rare card is fabled")
	# A stack's own level (RL6a): the tier of the stack, as Items' and Rewards' views carry it.
	check_equal(LootTier.of(ItemStack.card(&"bolt", 1, 2), _registry(), _spells()), LootTier.stepped(LootTier.of(ItemStack.card(&"bolt"), _registry(), _spells()), 1), "a level 2 bolt's stack is a tier up")


func test_every_card_is_its_rarity_or_its_complexity() -> void:
	var cards: int = 0
	for resource: Resource in _registry().get_all(&"spells"):
		var card := resource as SpellComponent
		if card == null:
			continue
		cards += 1
		var expected: int = card.rarity if card.rarity != LootTier.UNSET else LootTier.BY_COMPLEXITY[clampi(card.complexity, 0, 4)]
		var tier: int = LootTier.of(ItemStack.card(card.id, 1), _registry(), _spells())
		check_equal(tier, expected, "%s's tier" % card.id)
		check(tier >= LootTier.COMMON and tier <= LootTier.FABLED, "%s's tier is a tier" % card.id)
		check(card.rarity == LootTier.FABLED or tier != LootTier.FABLED, "%s is fabled only by its own rarity" % card.id)
	check(cards > 50, "the cards are found (%d)" % cards)


func test_the_cards_set_by_hand_fill_the_top_tiers() -> void:
	for id: StringName in VERY_RARE_CARDS:
		check_equal(LootTier.of_item(ItemKinds.CARD, id, _registry(), _spells()), LootTier.VERY_RARE, "%s is very rare" % id)
	for id: StringName in FABLED_CARDS:
		check_equal(LootTier.of_item(ItemKinds.CARD, id, _registry(), _spells()), LootTier.FABLED, "%s is fabled" % id)
	var counts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
	for id: StringName in _registry().get_ids(&"spells"):
		counts[LootTier.of_item(ItemKinds.CARD, id, _registry(), _spells())] += 1
	for tier in LootTier.TIERS.size():
		check(counts[tier] > 0, "some card is %s (%s)" % [LootTier.name_of(tier), counts])


func test_a_sigil_and_a_relic_take_their_own_tier() -> void:
	for resource: Resource in _registry().get_all(&"sigils"):
		var sigil := resource as SigilBase
		check_equal(LootTier.of_item(ItemKinds.SIGIL, sigil.id, _registry(), _spells()), sigil.tier, "%s's tier is its own" % sigil.id)
		check(sigil.tier == LootTier.UNCOMMON or sigil.tier == LootTier.RARE, "%s is uncommon or rare" % sigil.id)
	var sigil := SigilBase.new()
	sigil.id = &"loot_tier_test_sigil"
	sigil.tier = 3
	check(not sigil.problems().is_empty(), "a very rare sigil is a problem")
	var relic := RelicBase.new()
	relic.id = &"loot_tier_test_relic"
	check_equal(relic.tier, LootTier.RARE, "a relic is rare by default")
	relic.tier = LootTier.FABLED
	check(relic.problems().is_empty(), "a fabled relic is fine")
	check(_registry().add(&"relics", relic), "the test relic is added")
	check_equal(LootTier.of_item(ItemKinds.RELIC, relic.id, _registry(), _spells()), LootTier.FABLED, "a relic's tier is its own")
	_registry().remove(&"relics", relic.id)
	relic.tier = LootTier.UNCOMMON
	check(not relic.problems().is_empty(), "an uncommon relic is a problem")


func test_coins_keys_potions_and_staffs_are_common() -> void:
	for kind: StringName in [ItemKinds.COIN, ItemKinds.KEY, ItemKinds.POTION, ItemKinds.REROLL, ItemKinds.STAFF]:
		for id: StringName in [&"coin", &"healing", &"unknown"]:
			check_equal(LootTier.of_item(kind, id, _registry(), _spells()), LootTier.COMMON, "%s %s is common" % [kind, id])
	check_equal(LootTier.of(null, _registry(), _spells()), LootTier.COMMON, "nothing is common")
	check_equal(LootTier.of_item(ItemKinds.CARD, &"no_such_card", _registry(), _spells()), LootTier.COMMON, "an unknown card is common")


func test_the_names_and_the_best() -> void:
	check_equal(LootTier.TIERS.size(), 5, "five tiers")
	check_equal(LootTier.name_of(LootTier.FABLED), "Fabled", "the top one is fabled")
	check_equal(LootTier.name_of(99), "Fabled", "a name past the top is the top's")
	check_equal(LootTier.best(PackedInt32Array([1, 3, 0])), LootTier.VERY_RARE, "the best of some")
	check_equal(LootTier.best(PackedInt32Array()), LootTier.COMMON, "the best of none")


func test_items_view_carries_the_tier() -> void:
	var items: Node = root.get_node("Items")
	var row := GroundItem.new()
	row.stack = ItemStack.card(&"portal", 1)
	check_equal(int(items.view_of(row)["tier"]), LootTier.FABLED, "a lying fabled card's view says so")
	row.stack = ItemStack.of(ItemKinds.COIN, &"coin", 1)
	check_equal(int(items.view_of(row)["tier"]), LootTier.COMMON, "a coin's view is common")


func test_an_offer_takes_its_best_choice() -> void:
	var offer := RewardOffer.new()
	check_equal(offer.tier(_registry(), _spells()), LootTier.COMMON, "an empty offer is common")
	offer.add(ItemKinds.COIN, &"coin", 10)
	offer.add(ItemKinds.CARD, &"triple", 1)
	check_equal(offer.tier(_registry(), _spells()), LootTier.VERY_RARE, "its best choice's")
	offer.add(ItemKinds.CARD, &"penta", 1)
	check_equal(offer.tier(_registry(), _spells()), LootTier.FABLED, "a chest holding a fabled thing is fabled")


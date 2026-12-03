extends "res://tests/support/suite.gd"
## Each card's own level rules (docs/milestones/run-loop.md, RL6c; core/base/card_level.gd,
## core/spells/card_levels.gd): every card of the registry is strictly better at level 2 than at 1, and
## at 3 than at 2, in some number, and worse in none (a whole count read whole: chain 2 ×1.25 is still 2
## jumps; a longer echo wait is worse). It finds the cards by itself, so a new card is covered. And the
## rules the cards carry: chain jumps once more a level, echo waits less, the builder's line says so.


func _spells() -> Node:
	return root.get_node("Spells")


func _card(id: StringName) -> SpellComponent:
	return _spells().call(&"_component", id) as SpellComponent


func _staff() -> StaffBase:
	var made := StaffBase.new()
	made.slots = 6
	return made


func _first_spell(cards: Array[StringName], levels: PackedInt32Array) -> CompiledSpell:
	var compiled := _spells().call(&"compile_staff", cards, _staff(), 1.0, -1, levels) as CompiledStaff
	return compiled.casts[0].group.spells[0]


## Why `card` at `level` is not strictly better than at the level below (empty when it is): no number
## better, a number worse, or a rule on a number no level makes better.
static func _not_better(card: SpellComponent, level: int) -> String:
	var rules: Array[CardLevel] = CardLevels.rules_of(card)
	if rules.is_empty():
		return "it has no level rules"
	var better: bool = false
	for rule: CardLevel in rules:
		var way: int = CardLevels.better(card, rule.number)
		if way == 0:
			return "its rule on '%s' improves a number that is no better at any level (CardLevels.NUMBERS, STRENGTHS)" % rule.number
		var below: float = CardLevels.number_at(card, rule.number, level - 1)
		var at: float = CardLevels.number_at(card, rule.number, level)
		var gain: float = (at - below) * way
		if gain < -0.000001:
			return "'%s' is worse (%s at level %d, %s at level %d)" % [rule.number, below, level - 1, at, level]
		better = better or gain > 0.000001
	return "" if better else "no number is better than at level %d" % (level - 1)


func test_every_card_is_strictly_better_at_each_level() -> void:
	var cards: Array = Inventory.dev_cards(root.get_node("Registry")).keys()
	check(cards.size() >= 50, "every card (%d)" % cards.size())
	for id: Variant in cards:
		var card: SpellComponent = _card(StringName(id))
		check(card != null, "%s is a card" % id)
		if card == null:
			continue
		for level in [2, 3]:
			var why: String = _not_better(card, level)
			check(why == "", "%s at level %d is strictly better than at level %d: %s" % [id, level, level - 1, why])
		check(SpellValidator.check_component(card, {}).filter(func(problem: Dictionary) -> bool: return problem["rule"] == "levels").is_empty(), "%s's level rules are sound" % id)


## The check above catches what a flat row does wrong: a count that rounds back down, a wait that grows.
func test_the_check_catches_a_flat_row() -> void:
	var chain := ModifierBase.new()
	chain.behaviour_id = &"chain"
	chain.behaviour_strength = 2.0
	check(_not_better(chain, 2) != "", "chain 2 x1.25 is still 2 jumps: not better (%s)" % _not_better(chain, 2))
	var echo := ModifierBase.new()
	echo.behaviour_id = &"echo"
	echo.behaviour_strength = 0.3
	check(_not_better(echo, 2).contains("worse"), "a longer echo wait is worse (%s)" % _not_better(echo, 2))
	var ghost := ModifierBase.new()
	ghost.behaviour_id = &"ghost"
	ghost.behaviour_strength = 1.0
	check(_not_better(ghost, 3) != "", "a strength ghost does not use is no better")
	var bigger := ModifierBase.new()
	bigger.radius_mult = 1.6
	check(_not_better(bigger, 2) != "", "a modifier of numbers only: its strength 0 x1.25 is no better")
	chain.levels = [CardLevel.make(&"behaviour_strength", StatChange.How.ADD, 1.0, 2.0)] as Array[CardLevel]
	check_equal([_not_better(chain, 2), _not_better(chain, 3)], ["", ""], "its own rule makes it better")


func test_chain_jumps_once_more_a_level() -> void:
	var jumps: Array = []
	for level in [1, 2, 3]:
		jumps.append(_first_spell([&"chain", &"bolt"], PackedInt32Array([level, 1])).chain_jumps)
	check_equal(jumps, [2, 3, 4], "2, 3 and 4 jumps")
	check_equal(String(_spells().call(&"component_level_line", &"chain", 3)), "Level 3: jumps +2", "the builder's line says so")
	check(PackedStringArray(_spells().call(&"component_stats", &"chain", 3)).has("Chains 4"), "and its numbers at its level")


func test_echo_waits_less_a_level() -> void:
	var echo: int = ModifierBase.Behaviour.ECHO
	var waits: Array = []
	for level in [1, 2, 3]:
		waits.append(snappedf(_first_spell([&"echo", &"bolt"], PackedInt32Array([level, 1])).behaviour(echo), 0.001))
	check_equal(waits, [0.3, 0.2, 0.1], "0.3, 0.2 and 0.1 seconds")
	check_equal(String(_spells().call(&"component_level_line", &"echo", 3)), "Level 3: echo wait -0.2s", "the builder's line says so")
	check(PackedStringArray(_spells().call(&"component_stats", &"echo", 3)).has("Echo after 0.1s"), "and its wait at its level (%s)" % [_spells().call(&"component_stats", &"echo", 3)])


func test_a_card_with_no_rules_keeps_its_kinds_row() -> void:
	check_equal(String(_spells().call(&"component_level_line", &"bolt", 2)), "Level 2: damage x1.3", "a carrier: its damage")
	check_equal(String(_spells().call(&"component_level_line", &"on_hit", 3)), "Level 3: payload mana x0.7", "a trigger: its payload's mana")
	check_equal(String(_spells().call(&"component_level_line", &"bolt", 1)), "", "nothing at the first level")
	check(_card(&"bolt").levels.is_empty(), "bolt has no rules of its own")


func test_a_whole_number_stays_whole() -> void:
	var pierce: SpellComponent = CardLevels.leveled(_card(&"pierce"), 3)
	check_equal([typeof(pierce.get(&"extra_pierce")), int(pierce.get(&"extra_pierce"))], [TYPE_INT, 3], "pierce 1 + 2 is 3, a whole number")
	check_equal(_first_spell([&"pierce", &"bolt"], PackedInt32Array([3, 1])).pierce - _first_spell([&"pierce", &"bolt"], PackedInt32Array([1, 1])).pierce, 2, "two more pierces at level 3")


func test_a_rule_on_a_number_the_card_lacks_is_a_problem() -> void:
	var card := ModifierBase.new()
	card.id = &"made_up"
	card.levels = [CardLevel.make(&"no_such_number", StatChange.How.ADD, 1.0, 2.0), CardLevel.make(&"damage_mult", StatChange.How.SET, 1.0, 2.0)] as Array[CardLevel]
	var found: Array = SpellValidator.check_component(card, {}).filter(func(problem: Dictionary) -> bool: return problem["rule"] == "levels")
	check_equal(found.size(), 2, "a number it lacks, and a SET (%s)" % [found])
	var trigger := TriggerBase.new()
	trigger.levels = [CardLevel.make(CardLevels.PAYLOAD_MANA, StatChange.How.TIMES, 0.9, 0.8)] as Array[CardLevel]
	check(CardLevels.has_number(trigger, CardLevels.PAYLOAD_MANA) and not CardLevels.has_number(card, CardLevels.PAYLOAD_MANA), "payload mana is a trigger's only")
	check(is_equal_approx(CardLevels.payload_mana(trigger, 10.0, 3), 8.0), "its own payload rule")

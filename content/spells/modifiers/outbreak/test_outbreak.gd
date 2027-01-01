extends "res://tests/support/suite.gd"
## The Outbreak card (content/spells/modifiers/outbreak): a reaction the spell's hits set off strikes the foes near
## too. What each kind of reaction does to them is tests/gameplay/combat/test_combat_reactions.gd's.

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const CARD: ModifierBase = preload("res://content/spells/modifiers/outbreak/outbreak.tres")


func test_the_card_and_its_levels() -> void:
	check(CARD.range_problems().is_empty(), "inside every range: %s" % [CARD.range_problems()])
	check_equal(CARD.behaviour, ModifierBase.Behaviour.OUTBREAK, "its behaviour")
	for level: Array in [[1, 96.0], [2, 120.0], [3, 144.0]]:
		check(is_equal_approx((CardLevels.leveled(CARD, int(level[0])) as ModifierBase).behaviour_strength, float(level[1])), "level %d: %s pixels" % level)


func test_it_works_only_with_an_infusion() -> void:
	var bolt: Carrier = Carriers.of((preload("res://content/spells/carriers/bolt/bolt.tres") as CarrierCard).carrier)
	check(not bolt.works(ModifierBase.Behaviour.OUTBREAK, false, false), "a bare bolt sets off nothing")
	check(bolt.works(ModifierBase.Behaviour.OUTBREAK, false, true), "one with an infusion does")


func test_one_bolts_reaction_reaches_the_foe_beside() -> void:
	for with_card: bool in [true, false]:
		var arena := ArenaScript.new(root)
		var struck: Node2D = arena.add_imp(Vector2(100.0, 0.0))
		var beside: Node2D = arena.add_imp(Vector2(100.0, 80.0))
		arena.combat.apply_status(0, struck, &"burn", 30.0, 0.01)
		arena.install_cards(0, 0, (["outbreak"] if with_card else []) + ["frost", "bolt"])
		arena.cast(0, 0)
		arena.run(1.5)
		check(arena.lost(struck) > 0, "the struck one is hurt")
		check_equal(arena.lost(beside) > 0, with_card, "the one beside it only with the card")
		arena.free_all()

extends "res://tests/support/suite.gd"
## The Lightning card (content/spells/elements/lightning/): an infusion that charges what it hits. The next hit on a charged actor
## arcs to that actor's own foes near (gameplay/combat/combat.gd, `_discharge`): a charged enemy zaps the wizards, never its own kin.
## Its reactions have their own tests (tests/gameplay/combat/) and its combos show them in play.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const Actors := preload("res://core/actors/actors.gd")


func _card() -> ElementBase:
	return load("res://content/spells/elements/lightning/lightning.tres") as ElementBase


## A body at `at` on the enemies' team (an arena's plain imp has none), so a charge knows its foes.
func _foe(arena: ArenaScript, at: Vector2) -> Node2D:
	var imp: Node2D = arena.add_imp(at)
	var id: int = arena.projectiles.actors.open(Actors.TEAM_ENEMIES, Actors.RAMP_ENEMY)
	arena.projectiles.actors.set_node(id, imp)
	return imp


func test_the_card_is_a_valid_infusion() -> void:
	var card: ElementBase = _card()
	check(card != null, "lightning.tres loads as an ElementBase")
	if card == null:
		return
	check_equal(card.id, &"lightning", "its id is its folder")
	check_equal(card.status_id, &"static", "it charges")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])


func test_its_description_says_whom_a_charged_foe_zaps() -> void:
	# It promised that a charged foe zaps "the others near", but it zaps its own foes: the caster, never the foes beside it.
	var arena := ArenaScript.new(root)
	var wizard: Node2D = arena.add_guard(0, Vector2.ZERO)
	var struck: Node2D = _foe(arena, Vector2(50.0, 0.0))
	var beside: Node2D = _foe(arena, Vector2(50.0, 40.0))
	var health: float = arena.combat.health_of(wizard)
	arena.install_cards(0, 0, [&"lightning", &"bolt"])
	arena.cast(0, 0)
	arena.run(0.6)
	check(arena.was_given(struck, &"static"), "the first bolt charges the foe it hits")
	check_equal(arena.combat.health_of(wizard), health, "and zaps nobody")
	arena.cast(0, 0)
	arena.run(0.6)
	check(arena.combat.health_of(wizard) < health, "the next hit on it zaps the wizard near")
	check_equal(arena.lost(beside), 0, "and never the foe beside it")
	arena.free_all()
	check(_card().description.contains("its foes near, you too"), "its description says so: %s" % _card().description)

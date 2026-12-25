extends "res://tests/support/suite.gd"
## The Lightning card (content/spells/elements/lightning/): an infusion that charges what it hits. The next hit on a charged actor
## arcs to one random body near it, whoever that is (gameplay/combat/combat.gd, `_discharge`; the owner, 2026-12-23): another foe,
## or the caster.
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
	var arena := ArenaScript.new(root)
	var wizard: Node2D = arena.add_guard(0, Vector2.ZERO)
	var struck: Node2D = _foe(arena, Vector2(50.0, 0.0))
	var beside: Node2D = _foe(arena, Vector2(50.0, 40.0))
	var own_hits: int = 0
	var foe_hits: int = 0
	arena.install_cards(0, 0, [&"lightning", &"bolt"])
	for n in 12:
		var health: float = arena.combat.health_of(wizard)
		var lost: int = arena.lost(beside)
		arena.cast(0, 0)
		arena.run(0.6)
		check(arena.combat.health_of(wizard) == health and arena.lost(beside) == lost, "bolt %d charges the foe it hits and zaps nobody" % n)
		arena.cast(0, 0)
		arena.run(0.6)
		var hurt_self: bool = arena.combat.health_of(wizard) < health
		var hurt_foe: bool = arena.lost(beside) > lost
		check(hurt_self != hurt_foe, "the next hit on it zaps one of the two near (%s, %s)" % [hurt_self, hurt_foe])
		own_hits += 1 if hurt_self else 0
		foe_hits += 1 if hurt_foe else 0
	check(arena.was_given(struck, &"static"), "the foe was charged")
	check(own_hits > 0 and foe_hits > 0, "now its caster, now the foe beside (%d, %d)" % [own_hits, foe_hits])
	arena.free_all()
	check(_card().description.contains("zaps someone nearby, even you"), "its description says so: %s" % _card().description)

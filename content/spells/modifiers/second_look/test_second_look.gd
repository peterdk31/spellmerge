extends "res://tests/support/card_rig.gd"
## The Second Look card (content/spells/modifiers/second_look/; the owner, 2026-12-22): the next shot
## stops halfway, turns once to the nearest foe and goes on. How such a shot flies is the engine's
## (tests/core/test_projectiles_bent.gd); here what the card makes of it with the cards beside it, and
## its price. Its combos are played by tests/content/spells/test_combos.gd.

const LOOK: StringName = &"second_look"


func _cast_cards(cards: Array[StringName], player: int = 0, origin: Vector2 = Vector2.ZERO) -> void:
	StaffKit.build(_spells, player, 0, cards)
	_mgr.set_anchor(player, origin)
	check(_spells.cast_staff(player, 0, origin, Vector2.RIGHT, 100.0) != SpellsScript.REFUSED, "%s is cast" % [cards])


func test_the_card() -> void:
	var card := _check_card(LOOK, 2) as ModifierBase
	check_equal(card.behaviour, ModifierBase.Behaviour.SECOND_LOOK, "it looks again")
	check(card.behaviour_strength > SpellLimits.SECOND_LOOK_AIM, "it hangs still before it aims")
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its description fits the builder")


func test_it_costs_mana_for_what_a_nova_makes_of_it() -> void:
	StaffKit.build(_spells, 0, 0, [&"nova", &"bolt"] as Array[StringName])
	var before: float = _spells.next_cast_mana(0, 0)
	StaffKit.build(_spells, 0, 0, [&"nova", LOOK, &"bolt"] as Array[StringName])
	var looking: float = _spells.next_cast_mana(0, 0)
	check(is_equal_approx(looking, before * 1.5), "half as much again: %s to %s" % [before, looking])


func test_a_nova_blooms_and_then_every_bolt_turns_on_the_one_foe() -> void:
	var imp: Node2D = _target(Vector2(65.0, 27.0))
	_cast_cards([&"nova", LOOK, &"bolt"] as Array[StringName])
	_tick(40)
	check_equal(_hits.size(), 0, "the ring blooms past it and hangs still")
	check_equal(_mgr.get_count(), 8, "all eight")
	# 28 steps more of their stop and 50 of a flight of 72: any that missed would be flying still.
	# (Shots that strike in one step are told as one hit, so the hits are not counted.)
	_tick(78)
	check_equal(_mgr.get_count(), 0, "then every one strikes")
	check_equal(_hit_targets().count(imp), _hits.size(), "it alone")


func test_they_let_go_together() -> void:
	_target(Vector2(65.0, 27.0))
	_cast_cards([&"nova", LOOK, &"bolt"] as Array[StringName])
	var moving_before: int = 0
	for n in 80:
		_tick(1)
		var held: int = 0
		var alive: int = 0
		for slot in _mgr._high:
			if _mgr.is_alive(slot):
				alive += 1
				held += 1 if _mgr._hold[slot] > 0.0 else 0
		check(held == 0 or held == alive, "step %d: all hang or none (%d of %d)" % [n, held, alive])
		moving_before += 1 if held > 0 else 0
	check(moving_before > 30 and moving_before < 40, "for about the card's 0.6 seconds: %d steps" % moving_before)


func test_with_curl_it_still_lands() -> void:
	var imp: Node2D = _target(Vector2(130.0, 140.0))
	_cast_cards([LOOK, &"curl", &"bolt"] as Array[StringName])
	_tick(200)
	check(_hit_targets().has(imp), "its curve is led onto the foe")


func test_it_does_nothing_where_nothing_stops_in_the_air() -> void:
	for carrier: StringName in [&"beam", &"lob", &"saw", &"wisps", &"wall", &"katana", &"dash", &"rune", &"pulse"]:
		check(not _spells.card_works(LOOK, carrier), "it is wasted on a %s" % carrier)


func test_four_players_at_once() -> void:
	var imps: Array[Node2D] = []
	for player in 4:
		var origin := Vector2(-600.0, -600.0 + 400.0 * player)
		imps.append(_target(origin + Vector2(130.0, 100.0)))
		_cast_cards([LOOK, &"bolt"] as Array[StringName], player, origin)
	_tick(200)
	for player in 4:
		check(_hit_targets().has(imps[player]), "player %d's bolt turned on its own nearest foe" % player)

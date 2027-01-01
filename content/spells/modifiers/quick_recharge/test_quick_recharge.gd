extends "res://tests/support/suite.gd"
## The Quick Recharge card (content/spells/modifiers/quick_recharge/, docs/milestones/copy-cards.md): its staff
## recharges sooner after the cycle, for a little more mana.
const ComboPlay := preload("res://tests/support/combo_play.gd")
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const CARD: ModifierBase = preload("res://content/spells/modifiers/quick_recharge/quick_recharge.tres")


func test_the_card_is_a_valid_modifier() -> void:
	check_equal([CARD.id, CARD.kind()], [&"quick_recharge", &"modifier"], "a modifier, its id its folder")
	check(CARD.recharge_mult < 1.0 and CARD.mana_mult > 1.0, "a shorter recharge, for mana")
	check(CARD.range_problems().is_empty(), "inside every range: %s" % [CARD.range_problems()])


func test_the_combos_recharge_sooner_only_with_the_card() -> void:
	for id: String in ["quick_recharge_rocket", "quick_recharge_encore"]:
		var with_card: ComboPlay.Played = ComboPlay.play(root, id)
		var without: ComboPlay.Played = ComboPlay.play(root, id, "quick_recharge")
		check(with_card.found and with_card.total() > 0, "%s hits" % id)
		check(with_card.staff.casts[0].recharge < without.staff.casts[0].recharge, "%s recharges sooner" % id)


## Seconds from a press of `cards` on a staff of three seconds' recharge to the next it may make.
func _wait(cards: Array) -> float:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, cards, 3.0)
	arena.cast(0, 0)
	check(arena.run_until_ready(0, 0, 8.0), "%s is ready again" % [cards])
	var waited: float = arena.time
	arena.free_all()
	return waited


func test_the_staff_is_ready_sooner() -> void:
	var plain: float = _wait([&"bolt"])
	check_near(plain - _wait([&"quick_recharge", &"bolt"]), 3.0 * (1.0 - CARD.recharge_mult), 0.1, "one")
	check_near(plain - _wait([&"quick_recharge", &"likewise", &"bolt"]), 3.0 * (1.0 - CARD.recharge_mult * CARD.recharge_mult), 0.1, "two multiply")


## The mana holds it back too: one on a cast the staff cannot pay is skipped with it and shortens nothing, and one
## whose cast left counts though the cycle ends on a cast it cannot pay.
func test_only_a_cast_that_left_shortens_it() -> void:
	var dear: Array = [&"overcharge", &"overcharge", &"overcharge", &"overcharge", &"rocket"]
	check_near(_cooldown([&"quick_recharge"] + dear + [&"bolt"], 1), 3.0, 0.01, "its cast too dear: the whole recharge")
	check_near(_cooldown([&"quick_recharge", &"bolt"] + dear, 2), 3.0 * CARD.recharge_mult, 0.01, "its cast made, the next too dear")
	check_near(_cooldown([&"quick_recharge", &"bolt"] + dear, 3), 3.0, 0.01, "and not into the next cycle")


## The seconds a staff of three seconds' recharge and little mana waits at the end of a cycle of `cards`: `presses`
## presses, each once it is ready; the third the next cycle's end, its one cast that it pays taken out.
func _cooldown(cards: Array, presses: int) -> float:
	const MANA: float = 20.0
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, cards, 3.0)
	check(staff.casts.any(func(cast: CompiledCast) -> bool: return cast.mana > MANA), "one cast is too dear")
	var left: float = 0.0
	for press in presses:
		arena.run_until_ready(0, 0, 8.0)
		arena.spells.press_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, MANA if press < 2 else 0.0)
		left = arena.spells.cooldown_left(0, 0)
	arena.free_all()
	return left - (staff.casts[1].wind_down if presses == 1 else 0.0)


func check_near(actual: float, expected: float, within: float, message: String) -> void:
	check(absf(actual - expected) <= within, "%s (got %s, expected %s)" % [message, actual, expected])

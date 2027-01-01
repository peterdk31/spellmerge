extends "res://tests/support/suite.gd"
## The Wellspring card (content/spells/modifiers/wellspring/, docs/milestones/copy-cards.md): casting the next
## spell gives mana back, hit or miss, and takes longer.
const ComboPlay := preload("res://tests/support/combo_play.gd")
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CARD: ModifierBase = preload("res://content/spells/modifiers/wellspring/wellspring.tres")


func test_the_card_is_a_valid_modifier() -> void:
	check_equal([CARD.id, CARD.kind()], [&"wellspring", &"modifier"], "a modifier, its id its folder")
	check(CARD.mana_back > 0.0 and CARD.wind_up_add > 0.0, "mana back, for time")
	check(CARD.range_problems().is_empty(), "inside every range: %s" % [CARD.range_problems()])


func test_the_combos_give_mana_back_only_with_the_card() -> void:
	for id: String in ["wellspring_lob", "wellspring_chain"]:
		var with_card: ComboPlay.Played = ComboPlay.play(root, id)
		var without: ComboPlay.Played = ComboPlay.play(root, id, "wellspring")
		check(with_card.found and with_card.total() > 0, "%s hits" % id)
		check_equal(with_card.mana_back, with_card.staff.casts[0].mana_back, "%s gives back what the builder says" % id)
		check_equal([with_card.mana_back > 0.0, without.mana_back], [true, 0.0], "%s gives nothing back without Wellspring" % id)


func test_a_miss_gives_it_too_and_later() -> void:
	var arena := ArenaScript.new(root)
	var back: Array[float] = []
	arena.bus.mana_refund_requested.connect(func(_actor: int, _staff: int, amount: float) -> void: back.append(amount))
	var plain: CompiledStaff = arena.install_cards(0, 1, [&"bolt"])
	var slow: CompiledStaff = arena.install_cards(0, 0, [&"wellspring", &"bolt"])
	check_near(slow.casts[0].wind_up - plain.casts[0].wind_up, CARD.wind_up_add, 0.001, "it winds up longer")
	arena.cast(0, 0)
	check(back.is_empty(), "nothing while it winds up")
	arena.run(1.0)
	check_equal(back, [CARD.mana_back] as Array[float], "once, as it is cast, with nobody there to hit")
	arena.free_all()


## A full staff loses none of it: the cast is paid, then the mana comes back. And a cast dearer than the staff's
## mana stays so.
func test_it_comes_after_the_cast_is_paid() -> void:
	for max_mana: float in [100.0, 10.0]:
		var world := AiFixture.new(root, 0)
		var staff := StaffBase.new()
		staff.id = &"test"
		staff.slots = 3
		staff.max_mana = max_mana
		staff.mana_regen = 0.0
		var wizard: Actor = world.wizard(0, Vector2.ZERO, null, staff, [[&"wellspring", &"rocket"], [], [], []])
		world.players.append(wizard)
		var mana: float = float(((wizard.caster.plan_of(0)["casts"] as Array)[0] as Dictionary)["mana"])
		check(mana > 10.0, "a rocket costs more than ten mana")
		var cast: bool = wizard.caster.cast(0)
		for i in roundi(2.0 / AiFixture.STEP):
			wizard.step(AiFixture.STEP)
			world.spells.call("step", AiFixture.STEP)
		if max_mana > mana:
			check(cast, "it casts")
			check_near(wizard.caster.mana_of(0), minf(max_mana - mana + CARD.mana_back, max_mana), 0.01, "paid, then given back")
		else:
			check_equal([cast, wizard.caster.mana_of(0)], [false, max_mana], "too dear: what it would give back pays nothing")
		world.free_all()


func check_near(actual: float, expected: float, within: float, message: String) -> void:
	check(absf(actual - expected) <= within, "%s (got %s, expected %s)" % [message, actual, expected])

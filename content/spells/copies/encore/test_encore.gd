extends "res://tests/support/suite.gd"
## The Encore card (content/spells/copies/encore/, docs/milestones/copy-cards.md): a copy of its staff's last
## spell, with the cards on it. Its copies really fire, hit and cost what the builder says. How a row with it
## is read is tests/core/test_copy_cards.gd's.
const ComboPlay := preload("res://tests/support/combo_play.gd")
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CARD: CopyBase = preload("res://content/spells/copies/encore/encore.tres")

const MANA: float = 400.0


func test_the_card_is_a_valid_copy() -> void:
	check_equal(CARD.id, &"encore", "its id is its folder")
	check_equal([CARD.kind(), CARD.what], [&"copy", CopyBase.What.LAST_SPELL], "a copy of the last spell")
	check(CARD.range_problems().is_empty(), "inside every range: %s" % [CARD.range_problems()])


func test_the_combos_do_more_with_the_card() -> void:
	for id: String in ["encore_hit_chain", "encore_fire_pair"]:
		var with_card: ComboPlay.Played = ComboPlay.play(root, id)
		var without: ComboPlay.Played = ComboPlay.play(root, id, "encore")
		check(with_card.found and with_card.total() > without.total(), "%s: %d lost, %d without Encore" % [id, with_card.total(), without.total()])
	var chain: ComboPlay.Played = ComboPlay.play(root, "encore_hit_chain")
	check(chain.lost.all(func(lost: int) -> bool: return lost > 0), "the chain reaches all three: %s" % [chain.lost])


## In the game's own world, a wizard's staff pays for the copies and they all hit one body: what the
## builder says of the cast is what it costs and what it takes.
func test_a_real_cast_costs_and_hits_as_the_builder_says() -> void:
	for row: Array in [
		[&"triple", &"encore", &"encore", &"bolt"],
		[&"double", &"encore", &"overcharge", &"plus_two", &"bolt"],
		[&"overcharge", &"likewise", &"likewise", &"double", &"encore", &"bolt"],
	]:
		_cast_for_real(row)


func _cast_for_real(row: Array) -> void:
	var world := AiFixture.new(root, 0)
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.slots = row.size()
	staff.cooldown = 30.0
	staff.max_mana = MANA
	staff.mana_regen = 0.0
	var wizard: Actor = world.wizard(0, Vector2.ZERO, null, staff, [row, [], [], []])
	world.players.append(wizard)
	# Near, where a wizard that aimed nowhere yet looks, so a fan's outer shots hit it too.
	var imp: Actor = world.imp(Vector2(0.0, 30.0))
	imp.health.max_health = 100000.0
	imp.health.health = 100000.0
	var taken: Array[float] = [0.0]
	world.bus.damage_dealt.connect(func(_caster: int, _target: Node, amount: int, _at: Vector2) -> void: taken[0] += amount)
	var plan: Dictionary = wizard.caster.plan_of(0)
	var said: Dictionary = (plan["casts"] as Array)[0]
	check(plan["wasted"].is_empty(), "%s: no card is wasted" % [row])
	check(wizard.caster.cast(0), "%s casts" % [row])
	for i in roundi(3.0 / AiFixture.STEP):
		wizard.step(AiFixture.STEP)
		world.combat.step(AiFixture.STEP)
		world.projectiles.step(AiFixture.STEP)
		world.spells.call("step", AiFixture.STEP)
	check_near(MANA - wizard.caster.mana_of(0), float(said["mana"]), 0.01, "%s: it costs what the builder says" % [row])
	check_near(taken[0], float(said["damage"]), float(said["damage"]) * 0.02 + 1.0, "%s: it takes what the builder says" % [row])
	world.free_all()


func check_near(actual: float, expected: float, within: float, message: String) -> void:
	check(absf(actual - expected) <= within, "%s (got %s, expected %s)" % [message, actual, expected])

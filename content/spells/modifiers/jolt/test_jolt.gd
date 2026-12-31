extends "res://tests/support/suite.gd"
## The Jolt card (content/spells/modifiers/jolt/; the owner, 2026-12-07: "a card should give extra
## interrupt power"): the next shot puts four times its damage on the stagger meter of what it hits
## (gameplay/combat/README.md, "Stagger"), its damage unchanged, at a little more mana; on any
## carrier that hits (a bolt, a swing, a pulse). Levels raise the factor.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")

var _world: Fixture


func after_each() -> void:
	if _world != null:
		_world.free_all()
	_world = null


func _card() -> ModifierBase:
	return load("res://content/spells/modifiers/jolt/jolt.tres") as ModifierBase


func _first(cards: Array) -> CompiledSpell:
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, cards)
	var spell: CompiledSpell = null if staff.is_empty() else staff.casts[0].group.spells[0]
	arena.free_all()
	return spell


## A wizard `gap` px left of a body of 1000 health (a soul: a meter of 250 points) casts `cards` at
## it once. [the damage its first hit dealt, the meter just after that hit]; [0, 0] when none landed.
func _first_hit(cards: Array, gap: float) -> Array[float]:
	_world = Fixture.new(root)
	var target := Actor.new()
	target.name = "Target"
	var health := Health.new()
	health.max_health = 1000
	target.add_child(health)
	target.add_child(Hurtbox.new())
	var still := Fixture.Scripted.new()
	target.add_child(still)
	_world.add(target, Vector2(200.0, 200.0))
	var controller := Fixture.Scripted.new()
	controller.team = ActorsScript.TEAM_WIZARDS
	controller.seat = 0
	controller.aim = Vector2.RIGHT
	var wizard: Actor = _world.actor(target.global_position - Vector2(gap, 0.0), [&"health", &"hurtbox", &"caster"], controller, [cards])
	var out: Array[float] = [0.0, 0.0]
	var heard := func(by: int, hit: Node, amount: float, _at: Vector2, _kind: StringName, _slot: int, _card: StringName) -> void:
		if by == wizard.id and hit == target and out[0] == 0.0:
			out[0] = amount
			out[1] = _world.combat.stagger.fill_of(target.id)
	_world.bus.hit_landed.connect(heard)
	controller.presses.append(0)
	var steps: int = 0
	while out[0] == 0.0 and steps < 90:
		_world.run(1)
		steps += 1
	_world.free_all()
	_world = null
	return out


func test_the_card_is_a_valid_modifier() -> void:
	var card: ModifierBase = _card()
	check(card != null, "jolt.tres loads as a ModifierBase")
	if card == null:
		return
	check_equal(card.id, &"jolt", "its id is its folder")
	check_equal(card.stagger_mult, 4.0, "four times the stagger")
	check_equal(card.damage_mult, 1.0, "the damage unchanged")
	check(card.mana_mult > 1.0 and card.mana_mult < 1.3, "a little more mana (%s)" % card.mana_mult)
	check_equal(card.behaviour, ModifierBase.Behaviour.NONE, "numbers only: no behaviour")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check(card.description != "" and card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its builder line fits")


func test_its_hit_carries_the_factor_on_every_hitting_carrier() -> void:
	for carrier: StringName in [&"bolt", &"katana", &"pulse"]:
		var plain: CompiledSpell = _first([carrier])
		var jolted: CompiledSpell = _first([&"jolt", carrier])
		check(plain != null and jolted != null, "%s compiles" % carrier)
		if plain == null or jolted == null:
			continue
		check_equal(plain.hit.stagger, 3.0 if carrier == &"katana" else 1.0, "a plain %s staggers by its damage, a weapon in a wizard's hands by three times it" % carrier)
		check_equal(jolted.hit.stagger, plain.hit.stagger * 4.0, "a jolted %s by four times it" % carrier)
		check_equal(jolted.hit.damage, plain.hit.damage, "a jolted %s hurts as much" % carrier)
		# A swing costs nothing, so nothing more either.
		check(jolted.mana_cost > plain.mana_cost or plain.mana_cost == 0.0, "a jolted %s costs a little more" % carrier)


func test_two_cards_multiply_and_an_echo_or_blast_keeps_it() -> void:
	check_equal(_first([&"jolt", &"jolt", &"bolt"]).hit.stagger, 16.0, "two cards: 4 x 4")
	var echoed: CompiledSpell = _first([&"jolt", &"echo", &"blast", &"bolt"])
	check_equal(echoed.echo_hit.stagger, 4.0, "its echo's weaker damage is jolted as much")
	check_equal(echoed.blast_hit.stagger, 4.0, "its blast's too")
	var zapped: CompiledSpell = _first([&"jolt", &"zap", &"bolt"])
	check_equal(zapped.zap_hit.stagger, 4.0, "its zap's arc too")


## The meter: a jolted shot's hit fills it by four times its damage (and the same shove as a plain
## one's), on a bolt, a swing and a pulse.
func test_a_jolted_hit_fills_the_meter_four_times_its_damage() -> void:
	for row: Array in [[&"bolt", 60.0], [&"katana", 18.0], [&"pulse", 20.0]]:
		var carrier: StringName = row[0]
		var plain: Array[float] = _first_hit([carrier], float(row[1]))
		var jolted: Array[float] = _first_hit([&"jolt", carrier], float(row[1]))
		check(plain[0] > 0.0, "a plain %s hits (%s)" % [carrier, plain[0]])
		check(jolted[0] > 0.0, "a jolted %s hits (%s)" % [carrier, jolted[0]])
		check_equal(jolted[0], plain[0], "a jolted %s deals its plain damage" % carrier)
		# The same shove fills both; the jolt adds three more times what the damage fills (a weapon's three times itself).
		var share: float = 3.0 if carrier == &"katana" else 1.0
		check(is_equal_approx(jolted[1] - plain[1], 3.0 * share * plain[0]), "a jolted %s's meter fills 3 x %s more: %s vs %s" % [carrier, plain[0], jolted[1], plain[1]])


func test_levels_raise_the_factor() -> void:
	var card: ModifierBase = _card()
	var two: ModifierBase = CardLevels.leveled(card, 2) as ModifierBase
	var three: ModifierBase = CardLevels.leveled(card, 3) as ModifierBase
	check(two.stagger_mult > card.stagger_mult, "level 2 staggers more (%s)" % two.stagger_mult)
	check(three.stagger_mult > two.stagger_mult, "level 3 more still (%s)" % three.stagger_mult)
	check_equal(two.mana_mult, card.mana_mult, "no other number moves")

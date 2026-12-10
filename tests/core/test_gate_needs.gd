extends "res://tests/support/suite.gd"
## What meets a gate's need (open-world OW5b, `GateRule.card_meets`, `fixed_need`) on the real cards,
## and the spells that shove a heavy block (`SpellStrikes.shoves`, Spells' `floor_shoved`): the light by
## fire and lightning alone, the push by Blast, Recoil, Pull and Heavy and by the carriers that knock
## hard (a slam, a leap), the holes by the carriers that move their caster or open a way (a dash, a
## teleport, a leap, a portal), an element by its own card.

var registry: Node


func before_each() -> void:
	super.before_each()
	registry = root.get_node("Registry")


func _card(id: StringName) -> SpellComponent:
	var card := registry.get_resource(&"spells", id) as SpellComponent
	check(card != null, "the card %s" % id)
	return card


func test_each_gate_has_its_one_need_but_the_rock() -> void:
	check_equal(GateRule.fixed_need(GateRule.GATE_KEY), GateRule.NEED_KEY, "a key door: a key")
	check_equal(GateRule.fixed_need(GateRule.GATE_WATER), GateRule.NEED_FROST, "water: frost")
	check_equal(GateRule.fixed_need(GateRule.GATE_VINES), GateRule.NEED_FIRE, "vines: fire")
	check_equal(GateRule.fixed_need(GateRule.GATE_DARK), GateRule.NEED_LIGHT, "the dark: a light")
	check_equal(GateRule.fixed_need(GateRule.GATE_BLOCK), GateRule.NEED_PUSH, "the block: a push")
	check_equal(GateRule.fixed_need(GateRule.GATE_HOLE), GateRule.NEED_HOLES, "the hole: a crossing")
	check_equal(GateRule.fixed_need(GateRule.GATE_ROCK), &"", "a rock: its element is rolled")
	for gate: StringName in GateRule.BAND_GATES:
		check(GateRule.GATES.has(gate), "%s is a gate" % gate)


func test_the_cards_that_meet_each_need() -> void:
	for id: StringName in [&"fire", &"lightning"]:
		check(GateRule.card_meets(GateRule.NEED_LIGHT, _card(id)), "%s lights a dark way" % id)
	for id: StringName in [&"frost", &"water", &"bolt"]:
		check(not GateRule.card_meets(GateRule.NEED_LIGHT, _card(id)), "%s lights nothing" % id)
	for id: StringName in [&"blast", &"recoil", &"pull", &"heavy", &"slam", &"leap"]:
		check(GateRule.card_meets(GateRule.NEED_PUSH, _card(id)), "%s pushes a block" % id)
	for id: StringName in [&"bolt", &"beam", &"bigger", &"fire"]:
		check(not GateRule.card_meets(GateRule.NEED_PUSH, _card(id)), "%s pushes nothing" % id)
	for id: StringName in [&"dash", &"teleport", &"leap", &"portal"]:
		check(GateRule.card_meets(GateRule.NEED_HOLES, _card(id)), "%s crosses a hole" % id)
	for id: StringName in [&"bolt", &"slam", &"pulse", &"homing"]:
		check(not GateRule.card_meets(GateRule.NEED_HOLES, _card(id)), "%s crosses no hole" % id)
	check(GateRule.card_meets(&"fire", _card(&"fire")), "an element by its own card")
	check(not GateRule.card_meets(&"fire", _card(&"lightning")), "not by another's")
	check(not GateRule.card_meets(GateRule.NEED_KEY, _card(&"fire")), "a key is no card")
	check(not GateRule.card_meets(GateRule.NEED_PUSH, null), "no card meets nothing")


func test_a_spell_shoves_with_a_push_modifier_or_a_hard_knock() -> void:
	var spell := CompiledSpell.new()
	spell.hit = HitProfile.new()
	spell.hit.knockback = 120.0
	spell.behaviours.resize(ModifierBase.Behaviour.size())
	spell.behaviours.fill(0.0)
	check(not SpellStrikes.shoves(spell), "a bolt's knock shoves nothing")
	spell.hit.knockback = GateRule.PUSH_LEAST
	check(SpellStrikes.shoves(spell), "a slam's knock shoves")
	spell.hit.knockback = 120.0
	for behaviour: int in [ModifierBase.Behaviour.BLAST, ModifierBase.Behaviour.RECOIL, ModifierBase.Behaviour.PULL, ModifierBase.Behaviour.HEAVY]:
		spell.behaviours.fill(0.0)
		spell.behaviours[behaviour] = 1.0
		check(SpellStrikes.shoves(spell), "a spell with %s shoves" % ModifierBase.Behaviour.keys()[behaviour])
	check(not SpellStrikes.shoves(null), "no spell shoves nothing")

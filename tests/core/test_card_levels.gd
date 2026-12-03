extends "res://tests/support/suite.gd"
## Card levels in the compiler (docs/milestones/run-loop.md, RL6a; core/spells/card_levels.gd): a level 2
## bolt does ×1.3 damage and a level 3 one ×1.6, each kind's number is scaled by its row, a level never
## changes what a card does, a level read from anywhere is kept to 1 to 3, and the Caster's cache keeps
## a staff's levels apart.

const TestLevel := preload("res://tests/support/card_level.gd")


func _spells() -> Node:
	return root.get_node("Spells")


func _staff(slots: int = 6) -> StaffBase:
	var made := StaffBase.new()
	made.slots = slots
	return made


func _compiled(cards: Array[StringName], levels: PackedInt32Array) -> CompiledStaff:
	return _spells().call(&"compile_staff", cards, _staff(), 1.0, -1, levels) as CompiledStaff


func _first_spell(cards: Array[StringName], levels: PackedInt32Array) -> CompiledSpell:
	return _compiled(cards, levels).casts[0].group.spells[0]


func after_each() -> void:
	TestLevel.end()


func test_a_level_2_bolt_does_1_3_times_the_damage() -> void:
	var one: float = _first_spell([&"bolt"], PackedInt32Array([1])).damage
	check(one > 0.0, "a bolt does damage (%s)" % one)
	check(is_equal_approx(_first_spell([&"bolt"], PackedInt32Array([2])).damage, one * 1.3), "a level 2 bolt x1.3")
	check(is_equal_approx(_first_spell([&"bolt"], PackedInt32Array([3])).damage, one * 1.6), "a level 3 bolt x1.6")
	check(is_equal_approx(_first_spell([&"bolt"], PackedInt32Array()).damage, one), "no levels: the first")
	var hit: HitProfile = _first_spell([&"bolt"], PackedInt32Array([2])).hit
	check(is_equal_approx(hit.damage, one * 1.3), "and its hit")


func test_each_kind_scales_its_own_number() -> void:
	var heavy: int = ModifierBase.Behaviour.HEAVY
	var strength: float = _first_spell([&"heavy", &"bolt"], PackedInt32Array([1, 1])).behaviour(heavy)
	check(strength > 0.0, "heavy knocks back")
	check(is_equal_approx(_first_spell([&"heavy", &"bolt"], PackedInt32Array([2, 1])).behaviour(heavy), strength * 1.25), "a modifier with no rules of its own: its strength x1.25 at level 2")
	check(is_equal_approx(_first_spell([&"heavy", &"bolt"], PackedInt32Array([3, 1])).behaviour(heavy), strength * 1.5), "x1.5 at level 3")
	check(is_equal_approx(_first_spell([&"heavy", &"bolt"], PackedInt32Array([1, 2])).behaviour(heavy), strength), "the carrier's level leaves it")
	var fire: CompiledSpell = _first_spell([&"fire", &"bolt"], PackedInt32Array([1, 1]))
	var hot: CompiledSpell = _first_spell([&"fire", &"bolt"], PackedInt32Array([2, 1]))
	check(fire.status_strength > 0.0 and fire.status_duration > 0.0, "fire burns")
	check(is_equal_approx(hot.status_strength, fire.status_strength * 1.25) and is_equal_approx(hot.status_duration, fire.status_duration * 1.25), "an element's status strength and length x1.25 at level 2")
	check(is_equal_approx(hot.damage, fire.damage), "and its damage as before")
	var plain: float = _compiled([&"double", &"bolt", &"bolt"], PackedInt32Array([1, 1, 1])).casts[0].mana
	var cheap: float = _compiled([&"double", &"bolt", &"bolt"], PackedInt32Array([3, 1, 1])).casts[0].mana
	var double_mana: float = (load("res://content/spells/multicasts/double/double.tres") as MulticastBase).mana_cost
	check(double_mana > 0.0, "a double costs mana")
	check(is_equal_approx(plain - cheap, double_mana * 0.3), "a multicast's mana x0.7 at level 3")
	var fires: float = _compiled([&"on_hit", &"bolt", &"bolt"], PackedInt32Array([1, 1, 1])).casts[0].mana
	var fires_cheap: float = _compiled([&"on_hit", &"bolt", &"bolt"], PackedInt32Array([2, 1, 1])).casts[0].mana
	var bolt_mana: float = _first_spell([&"bolt"], PackedInt32Array([1])).mana_cost
	check(is_equal_approx(fires - fires_cheap, bolt_mana * 0.15), "a trigger's payload's mana x0.85 at level 2 (%s, %s)" % [fires, fires_cheap])


func test_a_level_never_changes_what_a_card_does() -> void:
	var cards: Array = Inventory.dev_cards(root.get_node("Registry")).keys()
	check(cards.size() >= 50, "every card (%d)" % cards.size())
	for card: Variant in cards:
		var id := StringName(card)
		var row: Array[StringName] = [id, &"bolt", &"bolt"]
		var one: CompiledStaff = _compiled(row, PackedInt32Array([1, 1, 1]))
		for level in [2, 3]:
			var up: CompiledStaff = _compiled(row, PackedInt32Array([level, level, level]))
			check_equal(up.casts.size(), one.casts.size(), "%s at level %d: as many casts" % [id, level])
			check_equal(up.wasted.keys(), one.wasted.keys(), "%s at level %d: the same cards wasted" % [id, level])
			check_equal(up.levels, PackedInt32Array([level, level, level]), "%s at level %d: its levels told" % [id, level])
			for at in mini(up.casts.size(), one.casts.size()):
				check_equal(up.casts[at].slots, one.casts[at].slots, "%s at level %d: cast %d reads the same slots" % [id, level, at])
				var spells_up: Array[CompiledSpell] = up.casts[at].group.spells
				var spells_one: Array[CompiledSpell] = one.casts[at].group.spells
				check_equal(spells_up.size(), spells_one.size(), "%s at level %d: cast %d, as many carriers" % [id, level, at])
				for s in mini(spells_up.size(), spells_one.size()):
					check_equal([spells_up[s].carrier, spells_up[s].modifier_ids, spells_up[s].element_ids, spells_up[s].triggers.size()], [spells_one[s].carrier, spells_one[s].modifier_ids, spells_one[s].element_ids, spells_one[s].triggers.size()], "%s at level %d: the same carrier, cards and triggers" % [id, level])


func test_a_level_is_kept_to_1_to_3() -> void:
	check_equal([CardLevels.clamp_level(0), CardLevels.clamp_level(2), CardLevels.clamp_level(9)], [1, 2, 3], "clamped")
	check_equal(CardLevels.level_at(PackedInt32Array([3]), 4), 1, "a slot past the row: the first")
	check_equal(CardLevels.level_at(PackedInt32Array([7, -1]), 0), 3, "a level past the top: the top")
	var bolt: SpellComponent = _spells().call(&"_component", &"bolt") as SpellComponent
	check(CardLevels.leveled(bolt, 1) == bolt, "the first level is the card itself")
	check(CardLevels.leveled(bolt, 2) != bolt and is_equal_approx((CardLevels.leveled(bolt, 2) as CarrierCard).base_damage, (bolt as CarrierCard).base_damage * 1.3), "a higher level a scaled copy")
	check(is_equal_approx((bolt as CarrierCard).base_damage, (load("res://content/spells/carriers/bolt/bolt.tres") as CarrierCard).base_damage), "the card itself never changed")
	check(is_equal_approx(_first_spell([&"bolt"], PackedInt32Array([9])).damage, _first_spell([&"bolt"], PackedInt32Array([3])).damage), "a level past the top compiles as the top")


func test_a_tests_level_reads_every_card_at_it() -> void:
	var one: float = _first_spell([&"bolt"], PackedInt32Array()).damage
	StaffCompiler.test_level = 3
	check(is_equal_approx(_first_spell([&"bolt"], PackedInt32Array()).damage, one * 1.6), "CARD_LEVEL's level, whatever the slot's")
	StaffCompiler.test_level = 0
	check(is_equal_approx(_first_spell([&"bolt"], PackedInt32Array()).damage, one), "and back")
	check(TestLevel.asked() >= 1 and TestLevel.asked() <= 3, "the level asked is a level")

extends "res://tests/support/suite.gd"
## A staff's built-in cards (`StaffBase.built_in`, docs/milestones/kept-staffs.md, "Unique staffs"): every spell it casts
## has them, free of mana and in no slot, by the rules a relic's grafts go by (test_relic_grafts.gd).


static func _built_in(card: StringName, again: bool = false) -> CardGraft:
	var graft := CardGraft.new()
	graft.card = card
	graft.again = again
	return graft


func _compiled(cards: Array[StringName], built_in: Array[CardGraft], relics: Array[RelicBase] = []) -> CompiledStaff:
	var staff := StaffBase.new()
	staff.slots = 6
	staff.built_in = built_in
	return root.get_node("Spells").call(&"compile_staff", cards, staff, 1.0, -1, PackedInt32Array(), relics) as CompiledStaff


func _first(cards: Array[StringName], built_in: Array[CardGraft]) -> CompiledSpell:
	return _compiled(cards, built_in).casts[0].group.spells[0]


func test_a_built_in_modifier_is_on_every_spell_free_and_in_no_slot() -> void:
	var cards: Array[StringName] = [&"on_hit", &"bolt", &"bolt"]
	var plain: CompiledStaff = _compiled(cards, [])
	var built: CompiledStaff = _compiled(cards, [_built_in(&"bounce")] as Array[CardGraft])
	var bolt: CompiledSpell = built.casts[0].group.spells[0]
	check(bolt.modifier_ids.has(&"bounce"), "on the bolt (%s)" % [bolt.modifier_ids])
	check(bolt.triggers[0].payload.spells[0].modifier_ids.has(&"bounce"), "and on what its trigger fires")
	check_equal(bolt.grafts, [&"bounce"] as Array[StringName], "told on its spell")
	check_equal(bolt.graft_relics, [CardGraft.BUILT_IN] as Array[StringName], "as the staff's own")
	check(is_equal_approx(built.casts[0].mana, plain.casts[0].mana), "free of mana (%s, %s)" % [built.casts[0].mana, plain.casts[0].mana])
	check_equal(built.casts[0].slots, plain.casts[0].slots, "no slot read for it")
	check(built.wasted.is_empty(), "and nothing wasted")


func test_built_in_cards_work_on_one_another() -> void:
	# A broadside needs shots that fan: the staff's own +2 fans a bolt.
	var spell: CompiledSpell = _first([&"bolt"], [_built_in(&"plus_two"), _built_in(&"broadside")] as Array[CardGraft])
	check_equal(spell.grafts, [&"plus_two", &"broadside"] as Array[StringName], "both are on the bolt")
	check_equal(spell.shots, _first([&"plus_two", &"bolt"], []).shots, "its shots as with the card")
	check(_first([&"bolt"], [_built_in(&"broadside")] as Array[CardGraft]).grafts.is_empty(), "one bolt has no side by side")


func test_a_built_in_infusion_burns_as_one_in_a_slot_does() -> void:
	var slotted: CompiledSpell = _first([&"fire", &"bolt"], [])
	var built: CompiledSpell = _first([&"bolt"], [_built_in(&"fire")] as Array[CardGraft])
	check_equal(built.element_ids, slotted.element_ids, "the same infusion")
	check(is_equal_approx(built.damage, slotted.damage), "the same damage")
	check_equal(built.grafts, [&"fire"] as Array[StringName], "told on its spell")
	var both: CompiledSpell = _first([&"water", &"bolt"], [_built_in(&"fire")] as Array[CardGraft])
	check_equal(both.element_ids.size(), 2, "beside one of its cards (%s)" % [both.element_ids])
	check(_first([&"portal"], [_built_in(&"fire")] as Array[CardGraft]).element_ids == _first([&"fire", &"portal"], []).element_ids, "and wasted where the card is")


func test_built_in_cards_come_before_the_relics_and_both_stay() -> void:
	var relic := RelicBase.new()
	relic.id = &"bell"
	relic.grafts = [_built_in(&"echo")] as Array[CardGraft]
	var spell: CompiledSpell = _compiled([&"bolt"], [_built_in(&"bounce"), _built_in(&"homing")] as Array[CardGraft], [relic] as Array[RelicBase]).casts[0].group.spells[0]
	check_equal(spell.grafts, [&"bounce", &"homing", &"echo"] as Array[StringName], "in their order, then the relic's")
	check_equal(spell.graft_relics, [CardGraft.BUILT_IN, CardGraft.BUILT_IN, &"bell"] as Array[StringName], "each told whose it is")


func test_a_spell_cast_again_is_the_very_same_spell() -> void:
	var spell: CompiledSpell = _first([&"fire", &"bounce", &"bolt"], [_built_in(&"on_kill", true)] as Array[CardGraft])
	check_equal(spell.triggers.size(), 1, "one trigger")
	if spell.triggers.size() != 1:
		return
	var fires: CompiledSpell.Trigger = spell.triggers[0]
	check_equal(fires.event, TriggerBase.Event.KILL, "on a kill")
	var group: CompiledGroup = fires.group_of(spell)
	check_equal(group.spells, [spell] as Array[CompiledSpell], "its spell again, cards and all")
	check(is_equal_approx(group.wind_up, spell.wind_up), "wound up as its cards say")
	check_equal(spell.chain_length(), 1, "and the walks of its payloads end")
	check(_first([&"portal"], [_built_in(&"on_kill", true)] as Array[CardGraft]).triggers.is_empty(), "no kill, no trigger: a portal")


func test_the_view_names_them_and_gives_an_again_trigger_no_row() -> void:
	var staff := StaffBase.new()
	staff.slots = 3
	staff.built_in = [_built_in(&"on_kill", true)] as Array[CardGraft]
	var view: Dictionary = root.get_node("Spells").call(&"staff_view", [&"bolt"] as Array[StringName], staff)
	var rows: Array = (view["casts"] as Array)[0]["tree"]
	check_equal(rows.size(), 1, "the bolt's row alone")
	check_equal((rows[0] as Dictionary)["grafts"], [{"card": &"on_kill", "relic": CardGraft.BUILT_IN}] as Array[Dictionary], "with the built-in card on it")


func test_a_staff_s_built_in_cards_are_checked() -> void:
	var kinds: Dictionary = {&"fire": &"element", &"on_kill": &"trigger", &"on_hit": &"trigger", &"bolt": &"carrier"}
	check(_built_in(&"fire").problems("x", kinds).is_empty(), "an infusion")
	check(_built_in(&"on_kill", true).problems("x", kinds).is_empty(), "on kill, its spell again")
	check(not _built_in(&"on_hit", true).problems("x", kinds).is_empty(), "on hit, its spell again: without end")
	check(not _built_in(&"on_kill").problems("x", kinds).is_empty(), "a trigger that fires nothing")
	var staff := StaffBase.new()
	staff.id = &"x"
	staff.display_name = "X"
	staff.built_in = [_built_in(&"bolt")] as Array[CardGraft]
	var found: Array[Dictionary] = SpellValidator.check_staff(staff, kinds)
	check_equal(found.size(), 1, "the staff's check says so (%s)" % [found])


func test_they_are_on_what_a_relic_makes_of_a_spell_too() -> void:
	var seed := root.get_node("Registry").call("get_resource", &"relics", &"splitting_seed") as RelicBase
	var built: CompiledStaff = _compiled([&"bolt"], [_built_in(&"bounce"), _built_in(&"fire"), _built_in(&"on_kill", true)] as Array[CardGraft], [seed] as Array[RelicBase])
	var bolt: CompiledSpell = built.casts[0].group.spells[0]
	var split: CompiledSpell = null
	for trigger: CompiledSpell.Trigger in bolt.triggers:
		if trigger.payload != null:
			split = trigger.payload.spells[0]
	check(split != null, "the seed splits the bolt")
	if split == null:
		return
	check(split.modifier_ids.has(&"bounce") and split.element_ids.has(&"fire"), "its card and its infusion (%s, %s)" % [split.modifier_ids, split.element_ids])
	check(split.triggers.any(func(trigger: CompiledSpell.Trigger) -> bool: return trigger.again), "and its On Kill")


## The Good Leg (`StaffBase.empty_slot_damage`): each slot with no card adds its share, over the staff's own factor.
func test_each_empty_slot_makes_its_spells_stronger() -> void:
	var staff := StaffBase.new()
	staff.slots = 5
	staff.damage_mult = 2.0
	var compile := func(cards: Array[StringName], slots: int) -> float:
		return (root.get_node("Spells").call(&"compile_staff", cards, staff, 1.0, slots) as CompiledStaff).casts[0].group.spells[0].damage
	var plain: float = compile.call([&"bolt"] as Array[StringName], -1)
	var homing: float = compile.call([&"homing", &"bolt"] as Array[StringName], -1)
	staff.empty_slot_damage = 0.25
	check(is_equal_approx(compile.call([&"bolt"] as Array[StringName], -1), plain * 2.0), "four empty: twice as hard")
	check(is_equal_approx(compile.call([&"", &"bolt", &"", &"", &""] as Array[StringName], -1), plain * 2.0), "wherever the card is")
	check(is_equal_approx(compile.call([&"homing", &"bolt"] as Array[StringName], -1), homing * 1.75), "a card more, a share less")
	check(is_equal_approx(compile.call([&"bolt", &"bolt", &"bolt", &"bolt", &"bolt"] as Array[StringName], -1), plain), "full: as the cards say")
	check(is_equal_approx(compile.call([&"bolt"] as Array[StringName], 7), plain * 2.5), "a rolled staff's own slots count")


## A built-in card that another one makes idle (a Shield beside a Deflect) is no gift.
func test_no_staff_has_a_card_built_in_that_a_bolt_has_no_use_for() -> void:
	for staff: StaffBase in root.get_node("Registry").call("get_all", &"wizard").filter(func(content: Resource) -> bool: return content is StaffBase and not (content as StaffBase).built_in.is_empty()):
		var spell: CompiledSpell = _first([&"bolt"], staff.built_in)
		check_equal(spell.grafts, staff.built_in.map(func(graft: CardGraft) -> StringName: return graft.card), "%s: each is on its bolt" % staff.id)

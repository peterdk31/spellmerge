extends "res://tests/support/suite.gd"
## What a staff's sigils make of its spells (`StaffShaping`, `SigilBase.shapes`, docs/milestones/kept-staffs.md, "One rule:
## a staff's power is a sigil"): the Last Word's On Kill and Travel Light's empty slots, as the compiler reads them.

const LAST_WORD: SigilBase = preload("res://content/sigils/last_word/last_word.tres")
const TRAVEL_LIGHT: SigilBase = preload("res://content/sigils/travel_light/travel_light.tres")
const HURT: SigilBase = preload("res://content/sigils/cast_when_hurt/cast_when_hurt.tres")


func _staff(slots: int = 6) -> StaffBase:
	var staff := StaffBase.new()
	staff.slots = slots
	return staff


func _compiled(cards: Array[StringName], sigils: Array[SigilBase], staff: StaffBase = _staff(), slots: int = -1, empty: int = -1, relics: Array[RelicBase] = []) -> CompiledStaff:
	return root.get_node("Spells").call(&"compile_staff", cards, staff, 1.0, slots, PackedInt32Array(), relics, false, StaffShaping.of(sigils, empty)) as CompiledStaff


func _first(cards: Array[StringName], sigils: Array[SigilBase]) -> CompiledSpell:
	return _compiled(cards, sigils).casts[0].group.spells[0]


func test_only_a_sigil_that_shapes_makes_one() -> void:
	check(StaffShaping.of([] as Array[SigilBase]) == null, "no sigil")
	check(StaffShaping.of([HURT, null] as Array[SigilBase]) == null, "one that casts by itself")
	var both: StaffShaping = StaffShaping.of([HURT, LAST_WORD, TRAVEL_LIGHT] as Array[SigilBase], 3)
	check_equal(both.sigils, [LAST_WORD, TRAVEL_LIGHT] as Array[SigilBase], "those that do, in order")
	check(both.key != StaffShaping.of([LAST_WORD] as Array[SigilBase], 3).key and both.key != StaffShaping.of(both.sigils, 2).key, "told apart by sigil and by empty slots")
	check_equal(both.on_other_cards().empty_slots, -1, "on other cards they are counted anew")


func test_a_spell_cast_again_is_the_very_same_spell() -> void:
	var spell: CompiledSpell = _first([&"fire", &"bounce", &"bolt"], [LAST_WORD])
	check_equal(spell.triggers.size(), 1, "one trigger")
	if spell.triggers.size() != 1:
		return
	var fires: CompiledSpell.Trigger = spell.triggers[0]
	check_equal(fires.event, TriggerBase.Event.KILL, "on a kill")
	check_equal(spell.graft_relics, [&"last_word"] as Array[StringName], "told as the sigil's")
	var group: CompiledGroup = fires.group_of(spell)
	check_equal(group.spells, [spell] as Array[CompiledSpell], "its spell again, cards and all")
	check(is_equal_approx(group.wind_up, spell.wind_up), "wound up as its cards say")
	check_equal(spell.chain_length(), 1, "and the walks of its payloads end")
	check(is_equal_approx(_compiled([&"bolt"], [LAST_WORD]).casts[0].mana, _compiled([&"bolt"], []).casts[0].mana), "free of mana")
	check(_first([&"portal"], [LAST_WORD]).triggers.is_empty(), "no kill, no trigger: a portal")


func test_it_is_on_what_a_relic_makes_of_a_spell_too() -> void:
	var seed := root.get_node("Registry").call("get_resource", &"relics", &"splitting_seed") as RelicBase
	var bolt: CompiledSpell = _compiled([&"bolt"], [LAST_WORD], _staff(), -1, -1, [seed] as Array[RelicBase]).casts[0].group.spells[0]
	var split: CompiledSpell = null
	for trigger: CompiledSpell.Trigger in bolt.triggers:
		if trigger.payload != null:
			split = trigger.payload.spells[0]
	check(split != null and split.triggers.any(func(trigger: CompiledSpell.Trigger) -> bool: return trigger.again), "a split shot's kill casts it again")


## Each slot with no card adds its share, over the staff's own factor.
func test_each_empty_slot_makes_its_spells_stronger() -> void:
	var staff: StaffBase = _staff(5)
	staff.damage_mult = 2.0
	var hit := func(cards: Array[StringName], sigils: Array[SigilBase], slots: int = -1, empty: int = -1) -> float:
		return _compiled(cards, sigils, staff, slots, empty).casts[0].group.spells[0].damage
	var on: Array[SigilBase] = [TRAVEL_LIGHT]
	var none: Array[SigilBase] = []
	var bolt: Array[StringName] = [&"bolt"]
	var homing: Array[StringName] = [&"homing", &"bolt"]
	var plain: float = hit.call(bolt, none)
	check(is_equal_approx(hit.call(bolt, on), plain * 2.0), "four empty: twice as hard")
	check(is_equal_approx(hit.call([&"", &"bolt", &"", &"", &""] as Array[StringName], on), plain * 2.0), "wherever the card is")
	check(is_equal_approx(hit.call(homing, on), float(hit.call(homing, none)) * 1.75), "a card more, a share less")
	check(is_equal_approx(hit.call([&"bolt", &"bolt", &"bolt", &"bolt", &"bolt"] as Array[StringName], on), plain), "full: as the cards say")
	check(is_equal_approx(hit.call(bolt, on, 7), plain * 2.5), "a rolled staff's own slots count")
	check(is_equal_approx(hit.call(bolt, on, 1, 2), plain * 1.5), "the staff's own empty slots, where the cards are not its own")
	staff.damage_mult = 1.0
	staff.slots = 25
	check(is_equal_approx(hit.call(bolt, on), plain / 2.0 * 7.0), "25 slots and one card: seven times, no limit")


func test_the_view_has_the_sigil_s_card_its_icon_and_the_shaping_back() -> void:
	var shaping: StaffShaping = StaffShaping.of([LAST_WORD] as Array[SigilBase])
	var view: Dictionary = root.get_node("Spells").call(&"staff_view", [&"bolt"] as Array[StringName], _staff(3), PackedInt32Array(), [] as Array[RelicBase], -1, shaping)
	var rows: Array = (view["casts"] as Array)[0]["tree"]
	check_equal(rows.size(), 1, "the bolt's row alone: a spell cast again has none")
	check_equal((rows[0] as Dictionary)["grafts"], [{"card": &"on_kill", "relic": &"last_word"}] as Array[Dictionary], "with the sigil's card on it")
	check((view["relic_icons"] as Dictionary)[&"last_word"] == LAST_WORD.icon_small, "and the sigil's icon for it")
	check(view["shaping"] == shaping, "handed back for a preview")


func test_a_sigil_s_shaping_is_checked() -> void:
	var kinds: Dictionary = {&"on_kill": &"trigger", &"on_hit": &"trigger", &"bolt": &"carrier"}
	check(LAST_WORD.graft_problems(kinds).is_empty(), "on kill, its spell again")
	var bad := LAST_WORD.duplicate() as SigilBase
	var graft := CardGraft.new()
	graft.card = &"on_hit"
	graft.again = true
	bad.grafts = [graft] as Array[CardGraft]
	check_equal(bad.graft_problems(kinds).size(), 1, "on hit, its spell again: without end")
	bad.grafts = [] as Array[CardGraft]
	check_equal(bad.problems().size(), 1, "one that shapes nothing")
	var casts := HURT.duplicate() as SigilBase
	casts.empty_slot_damage = 0.25
	check_equal(casts.problems().size(), 1, "one that casts by itself shapes nothing")

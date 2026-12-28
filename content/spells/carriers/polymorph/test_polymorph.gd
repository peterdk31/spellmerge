extends "res://tests/support/suite.gd"
## The Polymorph card (content/spells/carriers/polymorph/): a straight shot that turns whoever it hits into a
## slow sheep. What being one is, is tested in `tests/gameplay/actor/test_polymorph.gd`, its looks in
## `tests/gameplay/feel/test_sheep_looks.gd`; here the card's data.
const ComboFiles := preload("res://tests/support/combo_files.gd")

const COMBOS: Array[String] = ["polymorph_flock", "polymorph_sheepdog", "polymorph_cold_wool"]


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/polymorph/polymorph.tres") as CarrierCard


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "polymorph.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"polymorph", "its id is its folder")
	check_equal(card.kind(), &"carrier", "a carrier card")
	check(card.speed > 0.0 and card.lifetime > 0.0, "it flies")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check(card.description.contains("3 seconds"), "it says how long")


## Three, four and five seconds by its level (the owner, 2026-12-27), whoever is hit.
func test_its_level_is_how_long() -> void:
	var card: CarrierCard = _card()
	check(card.turns_into != null, "it turns into something")
	for level in 3:
		check_equal(CardLevels.number_at(card, &"turned_seconds", level + 1), 3.0 + level, "level %d" % (level + 1))
	check(card.turns_into.warns < 3.0, "it warns before its end")


## Only its cost and its wait keep it fair (the owner, 2026-12-27: no cooldown on the body): at no level can a
## wizard's own staff (10 mana a second), with any one card before it, keep one foe a sheep without end. A rolled staff
## with much more mana a second and Faster Casting before it can: that is the build's prize.
func test_no_plain_staff_holds_a_foe_a_sheep_without_end() -> void:
	var spells: Node = root.get_node("Spells")
	var staff: StaffBase = (load("res://content/wizard/staffs/curl/curl.tres") as StaffBase).duplicate()
	staff.slots = 2
	var tried: int = 0
	for id: StringName in Inventory.dev_cards(root.get_node("Registry")).keys():
		for level in [1, 2, 3]:
			var row: Array[StringName] = [id, &"polymorph"]
			var compiled := spells.call(&"compile_staff", row, staff, 1.0, -1, PackedInt32Array([level, level])) as CompiledStaff
			if not compiled.wasted.is_empty() or compiled.casts.size() != 1:
				continue
			var cast: CompiledCast = compiled.casts[0]
			var spell: CompiledSpell = cast.group.spells[0]
			if spell.hit == null or spell.hit.turns_into == null:
				continue
			tried += 1
			var wait: float = maxf(cast.mana / staff.mana_regen, cast.wind_down + staff.cooldown + spell.wind_up)
			check(spell.hit.turned_seconds < wait, "%s at level %d: %.1f s a sheep, a cast each %.1f s" % [id, level, spell.hit.turned_seconds, wait])
	check(tried > 60, "many builds tried: %d" % tried)


## An AI throws it from as far as it flies.
func test_an_ai_reads_how_far_it_flies() -> void:
	var spells: Node = root.get_node("Spells")
	var staff: StaffBase = load("res://content/wizard/staffs/curl/curl.tres") as StaffBase
	var compiled := spells.call(&"compile_staff", [&"polymorph"] as Array[StringName], staff) as CompiledStaff
	var sense: CastSense = CastSense.of(compiled.casts[0])
	check(is_equal_approx(sense.reach, _card().speed * _card().lifetime), "as far as it flies (%.0f)" % sense.reach)
	check(sense.turns, "and that it turns who it hits")


func test_the_combos_exist() -> void:
	var ids: Array = ComboFiles.read_all().map(func(combo: Dictionary) -> String: return combo["id"])
	for id: String in COMBOS:
		check(ids.has(id), "the combo %s exists" % id)

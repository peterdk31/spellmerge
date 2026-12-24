extends "res://tests/support/card_rig.gd"
## Tests for what is wrong with a build (core/spells/build_check.gd): each of its reasons on a build that
## has it, and none on builds that work.

const NONE: Array[StringName] = []


func _numbers(mana: float = 200.0, regen: float = 30.0, damage: float = 1.0) -> StaffNumbers:
	var numbers := StaffNumbers.new()
	numbers.slots = 8
	numbers.max_mana = mana
	numbers.mana_regen = regen
	numbers.damage_mult = damage
	return numbers


func _problems(cards: Array[StringName], numbers: StaffNumbers = _numbers()) -> Array[StringName]:
	var stack: ItemStack = ItemStack.of_rolled(_registry.call("get_resource", &"wizard", &"curl") as StaffBase, numbers, [])
	return BuildCheck.problems(StaffCompiler.new(func(id: StringName) -> SpellComponent: return _registry.call("get_resource", &"spells", id)).compile(cards, stack.as_staff()), numbers)


func test_a_build_that_works_has_no_problem() -> void:
	for cards: Array[StringName] in [[&"bolt"], [&"nova", &"fire", &"bolt"], [&"on_hit", &"bolt", &"pulse"], [&"fire", &"katana"], [&"totem", &"bolt"]] as Array[Array]:
		check_equal(_problems(cards), NONE, "%s" % [cards])


func test_a_build_with_nothing_to_cast_is_empty() -> void:
	check(_problems([]).has(BuildCheck.EMPTY), "no card")
	check(_problems([&"totem"]).has(BuildCheck.EMPTY) or _problems([&"totem"]).has(BuildCheck.WASTED), "a card that changes nothing")


func test_a_card_that_does_nothing_is_wasted() -> void:
	check(_problems([&"curl", &"katana"]).has(BuildCheck.WASTED), "a bend on a blade that does not fly")
	check(_problems([&"on_hit", &"bolt"]).has(BuildCheck.WASTED), "a trigger with nothing to cast")


func test_a_staff_that_cannot_pay_or_waits_too_long() -> void:
	check(_problems([&"rocket"], _numbers(5.0)).has(BuildCheck.PRICE), "a rocket on five mana")
	check(_problems([&"rocket"], _numbers(50.0, 1.0)).has(BuildCheck.SLOW), "a mana a second")


func test_a_cast_that_hurts_nobody_is_harmless() -> void:
	check(_problems([&"field"]).has(BuildCheck.HARMLESS), "a field")
	check(_problems([&"bolt", &"field"]).has(BuildCheck.HARMLESS), "one in a cycle: an AI would never press past it")


func test_a_cast_on_its_own_caster_is_none_for_an_enemy() -> void:
	check(_problems([&"thunderbolt"]).has(BuildCheck.SELF), "the sky strikes where it stands")
	check(not _problems([&"on_hit", &"bolt", &"thunderbolt"]).has(BuildCheck.SELF), "where a shot hits it does not")


func test_a_build_that_heals_the_foe_helps_it() -> void:
	check(_problems([&"barrier", &"bolt"]).has(BuildCheck.HELPS), "a barrier on whom it hits")


func test_a_cast_that_takes_too_much_is_harsh() -> void:
	check_equal(_problems([&"rocket"]), NONE, "a rocket")
	check(_problems([&"rocket"], _numbers(200.0, 30.0, 4.0)).has(BuildCheck.HARSH), "one that does four times as much")

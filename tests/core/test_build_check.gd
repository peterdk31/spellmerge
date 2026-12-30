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
	for build: String in ["bolt", "nova fire bolt", "on_hit bolt pulse", "fire katana", "totem bolt", "blast bolt"]:
		var cards: Array[StringName] = []
		for id: String in build.split(" "):
			cards.append(StringName(id))
		check_equal(_problems(cards), NONE, build)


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
	check_equal(_problems([&"bell"]), [BuildCheck.HARMLESS] as Array[StringName], "a bell hurts nobody by landing: cover alone, as a wall or a field")
	check(not _problems([&"on_hit", &"bolt", &"thunderbolt"]).has(BuildCheck.SELF), "where a shot hits it does not")


## An AI keeps clear of its own blast, so it never pressed a flail that blasts wider than it reaches.
func test_a_blast_wider_than_its_weapon_reaches_is_none_for_an_enemy() -> void:
	check(_problems([&"blast", &"flail"]).has(BuildCheck.SELF), "a blast on a flail")
	check_equal(BuildCheck.BLAST_CLEAR, AIBrain.BLAST_MARGIN, "as clear as the brain wants it")


func test_a_build_that_heals_the_foe_helps_it() -> void:
	check(_problems([&"barrier", &"bolt"]).has(BuildCheck.HELPS), "a barrier on whom it hits")


func test_a_cast_that_takes_too_much_is_harsh() -> void:
	check_equal(_problems([&"rocket"]), NONE, "a rocket")
	check(_problems([&"rocket"], _numbers(200.0, 30.0, 4.0)).has(BuildCheck.HARSH), "one that does four times as much")


## Many small hits of one cast are weighed together, and what each of them sets off with them.
func test_a_cast_whose_hits_add_up_to_too_much_is_harsh() -> void:
	var strong: StaffNumbers = _numbers(200.0, 30.0, 2.0)
	check_equal(_problems([&"bolt"], strong), NONE, "a strong bolt")
	check_equal(_problems([&"on_hit", &"bolt", &"bolt"], strong), NONE, "and one it sets off")
	check(_problems([&"plus_three", &"on_hit", &"bolt", &"bolt"], strong).has(BuildCheck.HARSH), "four of them, each setting one off")


## A weapon that hits harder in a player's hands alone (`CarrierCard.foes_damage`) is judged by what a foe does with
## it: a Hammer's 5, not a player's 6, or elites would lose the strong ones.
func test_a_weapon_is_weighed_by_what_a_foe_does_with_it() -> void:
	check(not _problems([&"hammer"], _numbers(200.0, 30.0, 3.0)).has(BuildCheck.HARSH), "15 of a wizard's health")
	check(_problems([&"hammer"], _numbers(200.0, 30.0, 3.5)).has(BuildCheck.HARSH), "17.5 is too much")

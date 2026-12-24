extends "res://tests/support/suite.gd"
## Tests for how a staff's cards are put together (core/items/staff_builder.gd, staff_recipe.gd): a recipe
## filled in its own order with its open slots only by cards that work, a wild build of which every card
## works, nothing where nothing works, and the same dice the same build.

const KEY: int = 3

var _registry: Node
var _builder: StaffBuilder


func before_each() -> void:
	_registry = root.get_node("Registry")
	_builder = StaffBuilder.new((_registry.call(&"run_content") as RunContent).cards, [] as Array[StaffRecipe])


func _stack(slots: int = 6, mana: float = 200.0, regen: float = 30.0) -> ItemStack:
	var numbers := StaffNumbers.new()
	numbers.slots = slots
	numbers.max_mana = mana
	numbers.mana_regen = regen
	return ItemStack.of_rolled(_registry.call("get_resource", &"wizard", &"curl") as StaffBase, numbers, [] as Array[StringName])


func _dice(seed_value: int, first: int = 0) -> StaffBuilder.Dice:
	return StaffBuilder.Dice.new(Sim.seeded(seed_value), &"test_build", KEY, first)


static func _recipe(slots: Array[String], least_reach: float = 0.0) -> StaffRecipe:
	var recipe := StaffRecipe.new()
	recipe.id = &"test"
	recipe.idea = "A test's."
	recipe.slots = PackedStringArray(slots)
	recipe.least_reach = least_reach
	return recipe


func test_a_recipe_is_filled_in_its_own_order() -> void:
	var recipe: StaffRecipe = _recipe(["nova", "any_element", "bolt rocket"])
	for at in 30:
		var build: Array[StringName] = _builder.fill(recipe, _stack(), 6, _dice(at + 1))
		check_equal(build.size(), 3, "its three cards")
		check_equal(build[0], &"nova", "the first by name")
		check_equal(_builder.cards.kind_of(build[1]), &"element", "an element in the open slot (%s)" % build[1])
		check([&"bolt", &"rocket"].has(build[2]), "one of the last slot's choices")
		check(_builder.works(build, _stack()), "and it works")


func test_an_open_slot_stays_empty_where_there_is_no_room() -> void:
	check_equal(_builder.fill(_recipe(["any_element", "any_modifier", "bolt"]), _stack(), 1, _dice(1)), [&"bolt"] as Array[StringName], "its own card alone")


func test_a_recipe_that_cannot_be_made_gives_nothing() -> void:
	check(_builder.fill(_recipe(["nova", "bolt"]), _stack(), 1, _dice(1)).is_empty(), "too many cards for the room")
	check(_builder.fill(_recipe(["no_such_card"]), _stack(), 4, _dice(1)).is_empty(), "a card the run does not have")
	check(_builder.fill(_recipe(["rocket"]), _stack(6, 5.0), 4, _dice(1)).is_empty(), "a price the staff cannot pay")
	check(_builder.fill(_recipe(["katana"], 200.0), _stack(), 4, _dice(1)).is_empty(), "a blade for a foe two hundred pixels off")


func test_every_card_of_a_wild_build_works() -> void:
	var sizes: Dictionary[int, int] = {}
	for at in 200:
		var stack: ItemStack = _stack(5)
		var build: Array[StringName] = _builder.wild(stack, 5, _dice(at + 1))
		check(not build.is_empty() and build.size() <= 5, "one to five cards (%s)" % [build])
		check(_builder.works(build, stack), "%s works" % [build])
		sizes[build.size()] = sizes.get(build.size(), 0) + 1
	check(sizes.get(5, 0) > 100, "most fill the room (%s)" % sizes)


func test_the_same_dice_give_the_same_build_and_others_another() -> void:
	var recipe: StaffRecipe = _recipe(["any_element", "any_modifier", "bolt"])
	var fills: Dictionary[Array, bool] = {}
	var wilds: Dictionary[Array, bool] = {}
	for at in 20:
		var filled: Array[StringName] = _builder.fill(recipe, _stack(), 6, _dice(7, at * 100))
		check_equal(_builder.fill(recipe, _stack(), 6, _dice(7, at * 100)), filled, "the same fill again")
		fills[filled] = true
		var wild: Array[StringName] = _builder.wild(_stack(), 6, _dice(7, at * 100))
		check_equal(_builder.wild(_stack(), 6, _dice(7, at * 100)), wild, "the same wild build again")
		wilds[wild] = true
	check(fills.size() > 10 and wilds.size() > 10, "and many of them (%d, %d)" % [fills.size(), wilds.size()])


func test_a_recipe_with_a_problem_says_so() -> void:
	var known: Array[StringName] = [&"bolt", &"nova"]
	check(_recipe(["nova", "any_element", "bolt"]).problems(known).is_empty(), "a sound one: %s" % [_recipe(["nova", "bolt"]).problems(known)])
	check(not _recipe(["novva", "bolt"]).problems(known).is_empty(), "a card that is none")
	check(not _recipe(["any_element"]).problems(known).is_empty(), "nothing but open slots")
	check(not _recipe(["", "bolt"]).problems(known).is_empty(), "an empty slot")
	var nobody: StaffRecipe = _recipe(["bolt"])
	nobody.suits = [] as Array[StringName]
	check(not nobody.problems(known).is_empty(), "one that suits nobody")
	var odd: StaffRecipe = _recipe(["bolt"])
	odd.role = &"sideways"
	check(not odd.problems(known).is_empty(), "a role there is none of")


## A builder let go of is freed: its compiler's lookup does not hold it.
func test_a_builder_let_go_of_is_freed() -> void:
	var held: WeakRef = weakref(StaffBuilder.new(_builder.cards, [] as Array[StaffRecipe]))
	check(held.get_ref() == null, "nothing holds it once its owner does not")

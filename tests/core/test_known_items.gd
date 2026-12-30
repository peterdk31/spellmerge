extends "res://tests/support/suite.gd"
## The items of a saved run as this build has them (`KnownItems`).

const RegistryScript := preload("res://core/registry/registry.gd")


func _registry() -> RegistryScript:
	return root.get_node("Registry") as RegistryScript


func test_an_id_is_known_renamed_or_gone() -> void:
	check_equal(KnownItems.id_of(ItemKinds.CARD, &"bolt", _registry()), &"bolt", "one there is")
	check_equal(KnownItems.id_of(ItemKinds.CARD, &"slam", _registry()), &"hammer", "one renamed")
	check_equal(KnownItems.id_of(ItemKinds.CARD, &"no_such_card", _registry()), &"", "one gone")
	check_equal(KnownItems.id_of(ItemKinds.CARD, &"", _registry()), &"", "none")
	check_equal(KnownItems.slots_of(ItemKinds.CARD, [&"no_such_card", &"bolt"], _registry()), [&"", &"bolt"] as Array[StringName], "slots keep their places")


func test_a_stack_is_settled() -> void:
	var card: ItemStack = ItemStack.card(&"slam", 2, 3)
	check(KnownItems.settle(card, _registry()), "a card renamed is still one")
	check_equal([card.id, card.count, card.level], [&"hammer", 2, 3], "under its new name, as many and of its level")
	check(not KnownItems.settle(ItemStack.card(&"no_such_card", 1, 1), _registry()), "a card gone is none")
	check(not KnownItems.settle(null, _registry()), "nor is no stack")

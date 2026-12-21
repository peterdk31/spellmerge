extends "res://tests/support/suite.gd"
## "Equip + move cards" (the owner's answers of 2026-12-21; core/items/card_move.gd): the old staff's
## cards go onto the new one in order, closing up to the left, each keeping its level, as many as fit;
## the rest and the new staff's own cards go to the bag.


func test_the_old_cards_close_up_in_order_and_the_rest_go_to_the_bag() -> void:
	var moved: Dictionary = CardMove.plan([&"fire", &"", &"bolt", &"bolt", &"plus_two"] as Array[StringName], PackedInt32Array([2, 1, 3, 1, 1]), [&"frost", &""] as Array[StringName], PackedInt32Array([2, 1]), 3)
	check_equal(moved["onto"], [&"fire", &"bolt", &"bolt"] as Array[StringName], "in order, the empty slot skipped, as many as fit")
	check_equal(moved["onto_levels"], PackedInt32Array([2, 3, 1]), "each at its level")
	check_equal(moved["to_bag"], [&"plus_two", &"frost"] as Array[StringName], "the old left over, then the new staff's own")
	check_equal(moved["to_bag_levels"], PackedInt32Array([1, 2]), "at their levels")


func test_room_for_all_or_none() -> void:
	var roomy: Dictionary = CardMove.plan([&"fire"] as Array[StringName], PackedInt32Array(), [] as Array[StringName], PackedInt32Array(), 6)
	check_equal(roomy["onto"], [&"fire"] as Array[StringName], "all fit")
	check_equal(roomy["onto_levels"], PackedInt32Array([1]), "no levels given: the first")
	check((roomy["to_bag"] as Array).is_empty(), "nothing to the bag")
	var none: Dictionary = CardMove.plan([&"fire", &"bolt"] as Array[StringName], PackedInt32Array(), [] as Array[StringName], PackedInt32Array(), 0)
	check_equal(none["to_bag"], [&"fire", &"bolt"] as Array[StringName], "no slots: all to the bag")

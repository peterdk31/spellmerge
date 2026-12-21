class_name CardMove
extends RefCounted
## "Equip + move cards" (the owner, 2026-12-21: "it should be easy to transfer cards from one staff
## to a new one"): the one rule for where the cards go when a staff is equipped on a hand that holds
## another, taking that staff's cards along. The old staff's cards go onto the new one in their order,
## as many as its slots hold, closing up to the left (an empty slot of the old staff is skipped), each
## keeping its level; the old staff's cards that do not fit and the cards the new staff held go to the
## bag (the owner's answers of 2026-12-21). A swap of two staffs between slots trades their cards the
## same way (`trade`), so each slot keeps its own cards (the owner, 2026-12-21). Pure and static:
## `Inventory.equip_moving_cards` moves by it (the `staff_equip_moving_requested` command), and the
## HUD's popover shows it before the pick.
##
##     var moved: Dictionary = CardMove.plan([&"fire", &"", &"bolt"], levels, [&"frost"], new_levels, 1)
##     moved["onto"]        # [&"fire"]: the new staff's cards by slot
##     moved["onto_levels"] # their levels
##     moved["to_bag"]      # [&"bolt", &"frost"]: the old staff's left over, then the new staff's own
##     moved["to_bag_levels"]


## Where the cards go: the old staff's `old_cards` (by slot; `&""` an empty slot) at `old_levels`
## (by slot; a slot past it at the first level) onto a staff of `slots` slots that holds `new_cards`
## at `new_levels`. {"onto": Array[StringName], "onto_levels": PackedInt32Array, "to_bag":
## Array[StringName], "to_bag_levels": PackedInt32Array}.
static func plan(old_cards: Array[StringName], old_levels: PackedInt32Array, new_cards: Array[StringName], new_levels: PackedInt32Array, slots: int) -> Dictionary:
	var onto: Array[StringName] = []
	var onto_levels := PackedInt32Array()
	var to_bag: Array[StringName] = []
	var to_bag_levels := PackedInt32Array()
	for slot in old_cards.size():
		var id: StringName = old_cards[slot]
		if id == &"":
			continue
		var level: int = CardLevels.level_at(old_levels, slot)
		if onto.size() < maxi(slots, 0):
			onto.append(id)
			onto_levels.append(level)
		else:
			to_bag.append(id)
			to_bag_levels.append(level)
	for slot in new_cards.size():
		if new_cards[slot] != &"":
			to_bag.append(new_cards[slot])
			to_bag_levels.append(CardLevels.level_at(new_levels, slot))
	return {"onto": onto, "onto_levels": onto_levels, "to_bag": to_bag, "to_bag_levels": to_bag_levels}


## Two staffs changing slots, each taking the other's cards (a slot keeps its cards): the second
## staff's `second_cards` (at `second_levels`) onto the first staff (`first_slots` slots), and the first
## staff's onto the second (`second_slots`), each by `plan`; what does not fit goes to the bag.
## {"onto_first", "onto_first_levels", "onto_second", "onto_second_levels", "to_bag", "to_bag_levels"}.
static func trade(first_cards: Array[StringName], first_levels: PackedInt32Array, first_slots: int, second_cards: Array[StringName], second_levels: PackedInt32Array, second_slots: int) -> Dictionary:
	var none: Array[StringName] = []
	var onto_first: Dictionary = plan(second_cards, second_levels, none, PackedInt32Array(), first_slots)
	var onto_second: Dictionary = plan(first_cards, first_levels, none, PackedInt32Array(), second_slots)
	var to_bag: Array[StringName] = []
	to_bag.append_array(onto_first["to_bag"])
	to_bag.append_array(onto_second["to_bag"])
	var to_bag_levels := PackedInt32Array(onto_first["to_bag_levels"])
	to_bag_levels.append_array(onto_second["to_bag_levels"])
	return {
		"onto_first": onto_first["onto"], "onto_first_levels": onto_first["onto_levels"],
		"onto_second": onto_second["onto"], "onto_second_levels": onto_second["onto_levels"],
		"to_bag": to_bag, "to_bag_levels": to_bag_levels,
	}

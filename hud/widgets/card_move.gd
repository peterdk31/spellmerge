extends RefCounted
## What "Equip + move cards" would do (the owner, 2026-12-21: "it should be easy to transfer cards
## from one staff to a new one"): the old staff's cards go onto the new one in the same order, as many
## as its slots hold, and the rest go to the bag. Pure and static, a preview only: the popover shows
## it before the pick; the move itself is the simulation's (not wired yet).
##
## An empty slot of the old staff is skipped, so the cards close up to the left on the new one.
## Cards the new staff already holds are not counted here: where they go is an open question for the
## owner (the mockup's new staff holds none).
##
##     var moved: Dictionary = CardMove.plan([&"fire", &"bolt", &"bolt"], 2)
##     moved["onto"]     # [&"fire", &"bolt"]
##     moved["to_bag"]   # [&"bolt"]


## The old staff's `cards` (in their slots' order; `&""` an empty slot, skipped) moved onto a staff of
## `slots` slots: {"onto": the cards it holds, in order, "to_bag": the rest, in order}.
static func plan(cards: Array, slots: int) -> Dictionary:
	var onto: Array[StringName] = []
	var to_bag: Array[StringName] = []
	for card: Variant in cards:
		var id: StringName = StringName(card) if card is StringName or card is String else &""
		if id == &"":
			continue
		if onto.size() < maxi(slots, 0):
			onto.append(id)
		else:
			to_bag.append(id)
	return {"onto": onto, "to_bag": to_bag}

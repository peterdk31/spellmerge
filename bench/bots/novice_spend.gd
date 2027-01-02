extends "res://bench/bots/bot_spend.gd"
## How a beginner spends between runs (bench/bots/novice.gd; the bench sends each act as the place menu does): the islets a
## rescue made ready first, then whatever costs least of all the places in `order`, as somebody who buys what they can
## afford, where the place stands already (`stands`: the game trusts that nobody asks where they cannot walk). Heartwood goes on the staff that looks best on the rack (`next_growth`), again the cheapest thing first, the
## Staffsmith's among them.

const HubScript := preload("res://bench/bots/novice_hub.gd")


func pick(meta: RunMeta, registry: Object) -> Dictionary:
	if meta == null or registry == null:
		return {}
	var best: Dictionary = islet_ready(meta, registry)
	if not best.is_empty():
		return best
	for place: StringName in order:
		if not stands(place, meta, registry):
			continue
		var found: Dictionary = cheapest_at(place, meta, registry)
		if not found.is_empty() and (best.is_empty() or int(found["price"]) < int(best["price"])):
			best = found
	return best


## Whether `place` can be walked to: it is on no islet, or on a raised one.
static func stands(place: StringName, meta: RunMeta, registry: Object) -> bool:
	for resource: Resource in registry.call(&"get_all", &"islets"):
		var islet := resource as IsletBase
		if islet != null and islet.place == place:
			return meta.has(RunMeta.ISLETS, islet.id)
	return true


## The next thing to spend Heartwood on: {"place", "row", "arg", "price"} (empty: nothing it can pay for).
static func next_growth(meta: RunMeta, registry: Object) -> Dictionary:
	if meta == null:
		return {}
	var peg: int = HubScript.best_of(meta.rack)
	var best: Dictionary = {}
	for place: StringName in [PropBase.PLACE_STAFF_RACK, Staffsmith.PLACE]:
		for row: PlaceRow in PlaceRow.rows_at(registry, place):
			var price: int = -1
			if row is GrowRow and (row as GrowRow).why_not(meta, peg) == "":
				var ladder: StaffLadder = (row as GrowRow).ladder
				price = ladder.prices[ladder.next_after(meta.rack[peg].numbers.value_of(ladder.field))]
			elif row is OpenPlaceRow and (row as OpenPlaceRow).why_not(meta, peg) == "":
				price = (row as OpenPlaceRow).price(meta.rack[peg], 0)
			if price > 0 and (best.is_empty() or price < int(best["price"])):
				best = {"place": place, "row": row.row_id(), "arg": peg, "price": price}
	return best

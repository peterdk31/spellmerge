extends Resource
## How a party of bots spends the save's Runedust at the hub between runs (meta progression MP15,
## docs/milestones/meta-progression.md, "Balance: a first sketch"): the playtest's long bench
## (tests/bots/playtest.gd, `--runs`) asks it, each time the hub stands, for the next act, sends it as
## a seat's place command (`place_act_requested`, as the hub's place menu sends it: any seat may buy,
## answer 10) and asks again once the hub's meta changed, until it says none. The strategy is this
## resource's data (`bot_spend.tres`), the choice a pure function of the hub's meta and the registry:
##
## - **Islets first** (`raise_islets`): an islet a rescue made ready is raised (free, answer 14), so its
##   folk's place opens.
## - **Then by place** (`order`): the first place in `order` with a row to buy now gets the purchase,
##   its cheapest row (ties: the menu's order). A row to buy is one its menu shows, enabled, with a price
##   above 0 that leaves `keep` Runedust: a boon's or a tome stat's next rank, an Armory rank, a found
##   blueprint, a locked perk. A place not in `order` is never bought at (the pact stone by default: a
##   pact bought is on at once and makes every run harder, answer 51), and an unlocked perk or pact is
##   never toggled (its price is none).
##
## It reads rows only through the one row interface (`PlaceRow`, `RowView`), so a new kind of row, or a
## new place, is bought by naming its place in `order`. Nothing of it is game rule: a person spends as
## they like; this is one simple, written way, so the bench's pace can be told against the plan's.

## The places bought at, first first (a place's id, as its rows name it).
@export var order: Array[StringName] = [&"blueprint_table", &"tome", &"armory", &"runekeeper", &"perk_satchel"]
## Whether an islet a rescue made ready is raised before anything is bought.
@export var raise_islets: bool = true
## Runedust never spent (kept back for later).
@export var keep: int = 0


## The next act with the hub's meta `meta` and `registry` (anything that answers `get_folders()` and
## `get_all(folder)`): `{"place", "row", "price"}` (a price of 0 for an islet raised), or empty for none.
func pick(meta: RunMeta, registry: Object) -> Dictionary:
	if meta == null or registry == null:
		return {}
	var islet: Dictionary = islet_ready(meta, registry)
	if not islet.is_empty():
		return islet
	for place: StringName in order:
		var best: Dictionary = cheapest_at(place, meta, registry)
		if not best.is_empty():
			return best
	return {}


## Raising an islet a rescue made ready (empty: none is, or this strategy raises none).
func islet_ready(meta: RunMeta, registry: Object) -> Dictionary:
	for place: StringName in places_of(registry) if raise_islets else ([] as Array[StringName]):
		for row: PlaceRow in PlaceRow.rows_at(registry, place):
			if row is IsletBase and row.view(meta).enabled:
				return {"place": place, "row": row.row_id(), "price": 0}
	return {}


## The cheapest thing to buy at `place` now (empty: nothing).
func cheapest_at(place: StringName, meta: RunMeta, registry: Object) -> Dictionary:
	var best: Dictionary = {}
	for row: PlaceRow in PlaceRow.rows_at(registry, place):
		var price: int = buy_price(row, meta)
		if price > 0 and price <= meta.runedust - keep and (best.is_empty() or price < int(best["price"])):
			best = {"place": place, "row": row.row_id(), "price": price}
	return best


## What buying `row` costs with `meta` now, or 0 when it is nothing to buy now (not shown, refused for
## any reason, its price too among them, built to its top, an unlocked perk's or pact's toggle).
static func buy_price(row: PlaceRow, meta: RunMeta) -> int:
	if row == null or meta == null or not row.shown(meta):
		return 0
	var view: RowView = row.view(meta)
	return view.price if view.enabled and not view.done and view.price > 0 else 0


## Every place some row of `registry` is offered at (a row resource's, or a source of rows'), in
## `String` order: the same on every machine.
static func places_of(registry: Object) -> Array[StringName]:
	var found: Array[StringName] = []
	if registry == null:
		return found
	for folder: StringName in registry.call(&"get_folders"):
		for resource: Resource in registry.call(&"get_all", folder):
			var place: StringName = &""
			if resource is PlaceRow:
				place = (resource as PlaceRow).row_place()
			elif resource is PlaceRows:
				place = (resource as PlaceRows).place
			if place != &"" and not found.has(place):
				found.append(place)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found

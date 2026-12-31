class_name Altars
extends RefCounted
## The shops' altars (docs/milestones/run-loop.md, RL4, "Altars: buying toward a build"; the owner,
## 2026-12-02: coins are the main reward, "altars and shops sell by type so players buy toward a
## build", any card sold "for a few coins", and a reward reroll "can also refresh an altar's items").
## A part of the Rewards area (gameplay/rewards/rewards.gd), which calls it from its handlers and says
## what changed; state like the area's, walked and snapshotted member by member (core/sim/README.md);
## `new()` with no arguments makes a blank one.
##
## - **A shop's altars** (`stock`): as a shop opens, its spots are dealt in order to its table's altars
##   (`RewardTable.altars`, `ShelfAltar`: a carrier altar, a modifier and trigger altar, an element
##   altar, a sigil altar, a general altar of potions and the reward reroll), each altar's items rolled
##   from its own lines (purpose SHOP_PURPOSE, keyed by the room, counted by the shop's `shop_rolls`), a card by the
##   build lean (`LootLean`'s weights, handed in). An element altar's element is rolled first
##   (ELEMENT_PURPOSE, keyed by the room, counted by the shop's `shop_element_rolls`), leaning toward the party's
##   elements; its first spot is that element's card, the rest other elements, as it opens and after
##   every reroll (the owner, 2026-12-03: it keeps its identity). A table with no altars
##   is one altar of any line on every spot, as the shelf was before.
## - **Prices** (`price_of`): a card's by its complexity and level (`card_price`; RL6a: a level up costs
##   what merging it would, two copies of the level below and the merge's price, `LEVEL_PRICES`), a
##   rolled staff's by its worth (`StaffLines.price_of`, RL5b), anything else its line's `price`; times
##   the buyer's `price_scale`, 1 at least. A later step adds relics'.
## - **Rolled staffs** (RL5b): a line naming a roll tier (`StaffLines`) gives a staff rolled as the altar
##   is stocked or restocked (`StaffLines.SHOP_PURPOSE`, keyed by the room, counted by the shop's `shop_staff_rolls`),
##   kept beside the item (`item_stacks`). An altar's `first_kind` (the staff and sigil altar's sigil)
##   rolls its first spot among that kind's lines first, so every shop has a sigil.
## - **Selling** (`sell_price`): a fifth of what the card, at its level, would cost the seller at an
##   altar, 1 at least (the owner's second answer D), so a sale never pays for a reroll by itself; times
##   the seller's run stat `sell_scale` (the perk Fence's Eye, meta progression MP14).
## - **A reward reroll refreshes an altar** (`reroll_altar`): its spots stocked anew, apart from what it
##   held while its lines have other items (SHOP_PURPOSE, the same key, counted on; the rest under
##   FILL_PURPOSE; an element altar's element card first again), the first seat in a tick (`mark_rerolled`, `rerolled_now`, cleared each step).
## - **The reroll sign** (`reroll_shelf`, the owner's ask of 2026-11-19): for coins, every altar of its
##   shop stocked anew the same way, under the sign's purposes (keyed by the room, counted by its uses).
##
## - **Each shop counts its own rolls** (2026-12-11):
##   keyed by its room and counted by its own counters (by its sign's index), so stocking or rerolling
##   one shop never shifts another's stock, whatever order a party visits them in.
##
## It reads no node and says nothing: the run's chance, the tables, the cards and the lean are handed
## in, and the area tells the views. Its lists are read by the area; only this script changes them.

const RegistryScript := preload("res://core/registry/registry.gd")
## The card kind whose cards are elements (an element altar's, `SpellComponent.kind`).
const ELEMENT_KIND: StringName = &"element"

## The run's chance's purposes: an altar's line, a card of a line of any card, a card's tier (one tier:
## a shop prices by complexity, not by tier), an element altar's element, and an altar reroll's lines
## once its own have nothing new.
const SHOP_PURPOSE: StringName = &"shop"
const SHOP_CARD_PURPOSE: StringName = &"shop_card"
const SHOP_TIER_PURPOSE: StringName = &"shop_tier"
const ELEMENT_PURPOSE: StringName = &"shop_element"
const FILL_PURPOSE: StringName = &"shop_fill"
const FILL_CARD_PURPOSE: StringName = &"shop_fill_card"
## The reroll sign's purposes (keyed by its room, counted by its uses; the FILL ones once an altar's
## lines have too few items it did not hold), its price by its uses before (in coins, before a buyer's
## `price_scale`: 3, 5, 8, then each the sum of the two before: `sign_price`).
const SIGN_PURPOSE: StringName = &"shop_sign"
const SIGN_CARD_PURPOSE: StringName = &"shop_sign_card"
const SIGN_FILL_PURPOSE: StringName = &"shop_sign_fill"
const SIGN_FILL_CARD_PURPOSE: StringName = &"shop_sign_fill_card"
const SIGN_PRICES: PackedInt32Array = [3, 5, 8]
## The most altars a shop has: a sign's roll numbers are its uses times this plus the altar's place.
const MOST_A_SHOP: int = 16
## A card's price by its complexity (`SpellComponent.complexity`: 0 and 1 the first, the last for more),
## in coins before a buyer's `price_scale`.
const CARD_PRICES: PackedInt32Array = [8, 8, 12, 18, 26]
## What making a card's level costs above two copies of the level below, by level (index: the level
## less one): the Spellmerger's merge prices (the owner's answer 8: 15 for level 2, 40 for level 3), so
## a card of a higher level costs at an altar what merging it would (`card_price`).
const LEVEL_PRICES: PackedInt32Array = [0, 15, 40]
## A sale gives a fifth of the price.
const SELL_SHARE: int = 5
## Why a sale or an altar's reroll was refused (`card_sell_refused`, `altar_reroll_refused`): out of an
## altar's reach (or down, or no body), no such card held (or a level it has none of), no room for the
## card a staff gives back, no reward reroll held, another seat rerolled that altar this tick, nothing
## new to roll.
const REFUSED_REACH: StringName = &"reach"
const REFUSED_NO_CARD: StringName = &"no_card"
const REFUSED_NO_ROOM: StringName = &"no_room"
const REFUSED_NO_REROLL: StringName = &"no_reroll"
const REFUSED_TAKEN: StringName = &"taken"
const REFUSED_NOTHING: StringName = &"nothing"
## An altar of no row (`altar_rows`): a table with no altars, one altar of any line.
const NO_ROW: int = -1

## A saved run keeps (`RunKeep`): all but this tick's rerolls.
const SAVED: Array[StringName] = [&"item_numbers", &"item_rooms", &"item_at", &"item_kinds", &"item_ids", &"item_counts", &"item_prices", &"item_altars", &"item_stacks", &"altar_numbers", &"altar_rooms", &"altar_tables", &"altar_rows", &"altar_elements", &"spot_at", &"spot_altars", &"sign_numbers", &"sign_rooms", &"sign_at", &"sign_tables", &"sign_uses", &"next_number", &"shop_rolls", &"shop_element_rolls", &"shop_staff_rolls"]
const ANEW: Array[StringName] = [&"_rerolled"]

## The items on the altars: each one's number, room, place, what it is (an item: kind, id, count; a
## rolled staff or a card of a higher level also its stack, `item_stacks`),
## price (before a buyer's `price_scale`) and altar (its number), by the same index, in the order
## stocked.
var item_numbers: PackedInt32Array = PackedInt32Array()
var item_rooms: PackedInt32Array = PackedInt32Array()
var item_at: PackedVector2Array = PackedVector2Array()
var item_kinds: Array[StringName] = []
var item_ids: Array[StringName] = []
var item_counts: PackedInt32Array = PackedInt32Array()
var item_prices: PackedInt32Array = PackedInt32Array()
var item_altars: PackedInt32Array = PackedInt32Array()
## By the same index: a rolled staff's stack (RL5b: a line naming a roll tier, `StaffLines`) or a card's
## of a higher level (RL6a, `RewardEntry.level`), null for any other item.
var item_stacks: Array[ItemStack] = []
## The altars: each one's number, room, shelf table, row in it (`RewardTable.altars`; NO_ROW: none)
## and element (an element altar's, else empty), by the same index, in the order stocked.
var altar_numbers: PackedInt32Array = PackedInt32Array()
var altar_rooms: PackedInt32Array = PackedInt32Array()
var altar_tables: Array[StringName] = []
var altar_rows: PackedInt32Array = PackedInt32Array()
var altar_elements: Array[StringName] = []
## The altars' spots: each one's place and altar (its number), in order.
var spot_at: PackedVector2Array = PackedVector2Array()
var spot_altars: PackedInt32Array = PackedInt32Array()
## The shops' reroll signs (one a shop): each one's number, room, place, shelf table and uses, by the
## same index.
var sign_numbers: PackedInt32Array = PackedInt32Array()
var sign_rooms: PackedInt32Array = PackedInt32Array()
var sign_at: PackedVector2Array = PackedVector2Array()
var sign_tables: Array[StringName] = []
var sign_uses: PackedInt32Array = PackedInt32Array()
## The number the next item, altar or sign gets (one count for all three).
var next_number: int = 0
## Each shop's rolls, by its sign's index: the altar rolls made (SHOP_PURPOSE's roll number), the
## elements rolled (ELEMENT_PURPOSE's) and the staffs rolled (`StaffLines.SHOP_PURPOSE`'s), each keyed
## by the shop's room.
var shop_rolls: PackedInt32Array = PackedInt32Array()
var shop_element_rolls: PackedInt32Array = PackedInt32Array()
var shop_staff_rolls: PackedInt32Array = PackedInt32Array()
## The altars (numbers) rerolled this tick: a second seat's reroll of one in the same tick is refused.
var _rerolled: PackedInt32Array = PackedInt32Array()


## What is wrong with the lists a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	for altar: int in item_altars + spot_altars:
		if not altar_numbers.has(altar):
			return "an item or a spot of an altar that is none"
	return RunKeep.uneven(self, [
		[&"item_numbers", &"item_rooms", &"item_at", &"item_kinds", &"item_ids", &"item_counts", &"item_prices", &"item_altars", &"item_stacks"],
		[&"altar_numbers", &"altar_rooms", &"altar_tables", &"altar_rows", &"altar_elements"],
		[&"spot_at", &"spot_altars"],
		[&"sign_numbers", &"sign_rooms", &"sign_at", &"sign_tables", &"sign_uses", &"shop_rolls", &"shop_element_rolls", &"shop_staff_rolls"],
	])


## A stack for a saved run to read into (`RunKeep`).
func saved_blank(_member: StringName) -> Object:
	return ItemStack.new()


## Everything gone (the world went, a run's start); the area says each gone before.
func clear() -> void:
	item_numbers.clear()
	item_rooms.clear()
	item_at.clear()
	item_kinds.clear()
	item_ids.clear()
	item_counts.clear()
	item_prices.clear()
	item_altars.clear()
	item_stacks.clear()
	altar_numbers.clear()
	altar_rooms.clear()
	altar_tables.clear()
	altar_rows.clear()
	altar_elements.clear()
	spot_at.clear()
	spot_altars.clear()
	sign_numbers.clear()
	sign_rooms.clear()
	sign_at.clear()
	sign_tables.clear()
	sign_uses.clear()
	shop_rolls.clear()
	shop_element_rolls.clear()
	shop_staff_rolls.clear()
	_rerolled.clear()


## True when room `room`'s shop was stocked.
func has_shop(room: int) -> bool:
	return sign_rooms.has(room) or altar_rooms.has(room)


## The index of room `room`'s shop (its sign's, and its counters'), -1 for none.
func shop_of(room: int) -> int:
	return sign_rooms.find(room)


## Room `room`'s shop stocked from `table` (its id `table_id`): its spots `spots` dealt to its altars
## in order, each altar's items rolled with `sim` among `cards`, a card by `lean` (`LootLean.weigh`'s
## weights by the cards' index; empty: even), and its reroll sign at `board`. A line naming a roll tier
## gives a staff rolled by `registry`'s rules of it (`StaffLines`, RL5b),
## its numbers as the run's `place`th place gives them.
func stock(room: int, table_id: StringName, table: RewardTable, spots: PackedVector2Array, board: Vector2, sim: Sim, cards: RewardCards, lean: PackedFloat64Array, registry: RegistryScript = null, relic_lean: Dictionary[StringName, float] = {}, place: int = StaffGrowth.FIRST) -> void:
	# Its sign's row first (its number given last, after its altars', as always), so its counters are
	# there to count on.
	var shop: int = sign_rooms.size()
	sign_numbers.append(NO_ROW)
	sign_rooms.append(room)
	sign_at.append(board)
	sign_tables.append(table_id)
	sign_uses.append(0)
	shop_rolls.append(0)
	shop_element_rolls.append(0)
	shop_staff_rolls.append(0)
	var given: int = 0
	var rows: int = table.altars.size()
	for row in maxi(rows, 1):
		var shelf: ShelfAltar = altar_def(table, row if rows > 0 else NO_ROW)
		var count: int = mini(shelf.spots if rows > 0 else spots.size(), spots.size() - given)
		if count <= 0:
			break
		var number: int = next_number
		next_number += 1
		altar_numbers.append(number)
		altar_rooms.append(room)
		altar_tables.append(table_id)
		altar_rows.append(row if rows > 0 else NO_ROW)
		altar_elements.append(_roll_element(shop, shelf, sim, cards, lean))
		for at in count:
			spot_at.append(spots[given + at])
			spot_altars.append(number)
		given += count
		var at: int = altar_numbers.size() - 1
		var held := RewardOffer.new()
		var lines: Array[RewardEntry] = []
		_fill(at, table, held, count, sim, cards, lean, shop_rolls[shop], SHOP_PURPOSE, SHOP_CARD_PURPOSE, lines, true, relic_lean)
		shop_rolls[shop] += 1
		shop_staff_rolls[shop] = StaffLines.roll_into(held, 0, registry, sim, StaffLines.SHOP_PURPOSE, room, shop_staff_rolls[shop], place)
		_put(at, held, lines, cards, table.price_share)
	sign_numbers[shop] = next_number
	next_number += 1


## Altar `at` (its index) stocked anew from `table` (a reward reroll, the owner's answer N): every spot,
## with items it did not hold while its lines have them (SHOP_PURPOSE, counted on), the rest from all
## its lines (FILL_PURPOSE). False, and nothing changes, when the roll finds nothing.
func reroll_altar(at: int, table: RewardTable, sim: Sim, cards: RewardCards, lean: PackedFloat64Array, registry: RegistryScript = null, relic_lean: Dictionary[StringName, float] = {}, place: int = StaffGrowth.FIRST) -> bool:
	var shop: int = shop_of(altar_rooms[at])
	if shop < 0:
		return false
	var done: bool = _restock(at, table, sim, cards, lean, shop_rolls[shop], SHOP_PURPOSE, SHOP_CARD_PURPOSE, FILL_PURPOSE, FILL_CARD_PURPOSE, registry, relic_lean, place)
	if done:
		# A refused reroll changes nothing, the count of rolls neither.
		shop_rolls[shop] += 1
	return done


## Reroll sign `board`'s (its index) shop stocked anew from `table`: every altar of it, as
## `reroll_altar`, under the sign's purposes; its uses rise. False, and nothing changes, when no altar's
## roll finds anything.
func reroll_shelf(board: int, table: RewardTable, sim: Sim, cards: RewardCards, lean: PackedFloat64Array, registry: RegistryScript = null, relic_lean: Dictionary[StringName, float] = {}, place: int = StaffGrowth.FIRST) -> bool:
	var done: bool = false
	var which: int = 0
	for at in altar_numbers.size():
		if altar_rooms[at] != sign_rooms[board]:
			continue
		var roll: int = sign_uses[board] * MOST_A_SHOP + which
		which += 1
		if _restock(at, table, sim, cards, lean, roll, SIGN_PURPOSE, SIGN_CARD_PURPOSE, SIGN_FILL_PURPOSE, SIGN_FILL_CARD_PURPOSE, registry, relic_lean, place):
			done = true
	if done:
		sign_uses[board] += 1
	return done


## A saved run's shelves as this build has them (`KnownItems`): a thing that is gone is sold no more.
func settle(registry: RegistryScript) -> void:
	for at in range(item_ids.size() - 1, -1, -1):
		if not ItemKinds.has(item_kinds[at]) or item_ids[at] == &"":
			continue
		if item_stacks[at] != null:
			# A rolled staff's id here is its roll tier.
			if not KnownItems.settle(item_stacks[at], registry):
				item_ids[at] = &""
		else:
			item_ids[at] = KnownItems.id_of(item_kinds[at], item_ids[at], registry)
		if item_ids[at] == &"":
			remove_item(at)


## Item `at` (its index) gone from the lists (bought, or rerolled away).
func remove_item(at: int) -> void:
	item_numbers.remove_at(at)
	item_rooms.remove_at(at)
	item_at.remove_at(at)
	item_kinds.remove_at(at)
	item_ids.remove_at(at)
	item_counts.remove_at(at)
	item_prices.remove_at(at)
	item_altars.remove_at(at)
	item_stacks.remove_at(at)


## The number of the thing nearest `place` within `reach` (pixels): an item, an altar spot standing
## empty (the altar's number: a seat may still sell and reroll there) or a reroll sign; the first of two
## as near, an item before a spot and a spot before a sign. -1 for none.
func nearest(place: Vector2, reach: float) -> int:
	var near: int = -1
	var best: float = reach * reach
	for at in item_numbers.size():
		var gap: float = place.distance_squared_to(item_at[at])
		if gap <= best and (near < 0 or gap < best):
			best = gap
			near = item_numbers[at]
	for at in spot_at.size():
		if _holds(at):
			continue
		var gap: float = place.distance_squared_to(spot_at[at])
		if gap <= best and (near < 0 or gap < best):
			best = gap
			near = spot_altars[at]
	for at in sign_numbers.size():
		var gap: float = place.distance_squared_to(sign_at[at])
		if gap <= best and (near < 0 or gap < best):
			best = gap
			near = sign_numbers[at]
	return near


## The altar (its index) whose number is `number`, or whose item is: -1 for a sign or nothing.
func altar_of(number: int) -> int:
	var at: int = altar_numbers.find(number)
	if at >= 0:
		return at
	var item: int = item_numbers.find(number)
	return altar_numbers.find(item_altars[item]) if item >= 0 else -1


## True when `place` is within `reach` of a spot of altar `at` (its index).
func reaches(at: int, place: Vector2, reach: float) -> bool:
	for spot in spot_at.size():
		if spot_altars[spot] == altar_numbers[at] and place.distance_squared_to(spot_at[spot]) <= reach * reach:
			return true
	return false


## The altar (its index) with a spot within `reach` of `place`, the nearest; -1 for none.
func altar_near(place: Vector2, reach: float) -> int:
	var found: int = -1
	var best: float = reach * reach
	for spot in spot_at.size():
		var gap: float = place.distance_squared_to(spot_at[spot])
		if gap <= best and (found < 0 or gap < best):
			best = gap
			found = altar_numbers.find(spot_altars[spot])
	return found


## The altar `at`'s (its index) words ("Carrier altar"; empty for a table with no altars).
func title_of(at: int, table: RewardTable) -> String:
	return altar_def(table, altar_rows[at]).title


## Altar `number` was rerolled this tick (the first seat's).
func mark_rerolled(number: int) -> void:
	if not _rerolled.has(number):
		_rerolled.append(number)


## True when altar `number` was rerolled this tick.
func rerolled_now(number: int) -> bool:
	return _rerolled.has(number)


## The tick ended: the next one's rerolls are free again.
func end_tick() -> void:
	if not _rerolled.is_empty():
		_rerolled.clear()


## Item `at`'s (its index) price for a buyer whose `price_scale` is `scale`: 1 at least.
func price_of(at: int, scale: float) -> int:
	return scaled(item_prices[at], scale)


## Reroll sign `at`'s (its index) price for a buyer whose `price_scale` is `scale`: 1 at least.
func sign_price_of(at: int, scale: float) -> int:
	return scaled(sign_price(sign_uses[at]), scale)


## The altar `row` of `table` (NO_ROW, or a row it lacks: one altar of any line).
static func altar_def(table: RewardTable, row: int) -> ShelfAltar:
	if table != null and row >= 0 and row < table.altars.size() and table.altars[row] != null:
		return table.altars[row]
	return ShelfAltar.new()


## `price` times `scale`, rounded, 1 at least.
static func scaled(price: int, scale: float) -> int:
	return maxi(roundi(float(price) * scale), 1)


## A card's price at an altar by its complexity and level (run loop RL6a), before a buyer's
## `price_scale`: at the first level CARD_PRICES', each level above it two of the level below and that
## level's LEVEL_PRICES (8, 31, 102 for a card of complexity 1).
static func card_price(complexity: int, level: int = CardLevels.FIRST) -> int:
	var at: int = CardLevels.clamp_level(level)
	if at > CardLevels.FIRST:
		return 2 * card_price(complexity, at - 1) + LEVEL_PRICES[at - CardLevels.FIRST]
	return _first_level_price(complexity)


## A card's price at the first level by its complexity (CARD_PRICES).
static func _first_level_price(complexity: int) -> int:
	return CARD_PRICES[clampi(complexity, 0, CARD_PRICES.size() - 1)]


## What a card of complexity `complexity` at `level` sells for to a seller whose `price_scale` is
## `scale`: a fifth of its price to them, 1 at least; then times the seller's `sell_scale` (`sell`; the
## perk Fence's Eye, meta progression MP14), 1 at least.
static func sell_price(complexity: int, scale: float, level: int = CardLevels.FIRST, sell: float = 1.0) -> int:
	@warning_ignore("integer_division")
	var price: int = maxi(scaled(card_price(complexity, level), scale) / SELL_SHARE, 1)
	return price if sell == 1.0 else scaled(price, sell)


## A reroll sign's price after `uses` rerolls of its shelf, before a buyer's `price_scale`: 3, 5, 8,
## then each the sum of the two before.
static func sign_price(uses: int) -> int:
	if uses < SIGN_PRICES.size():
		return SIGN_PRICES[maxi(uses, 0)]
	var before: int = SIGN_PRICES[SIGN_PRICES.size() - 2]
	var last: int = SIGN_PRICES[SIGN_PRICES.size() - 1]
	for _i in uses - SIGN_PRICES.size() + 1:
		var next: int = before + last
		before = last
		last = next
	return last


# --- Inside -----------------------------------------------------------------------------

## Altar `at` stocked anew: what it holds goes and every spot of it is rolled under `purpose` (roll
## `roll`), apart from what it held; once its lines have too few new, the rest under `fill_purpose`,
## apart from the new ones. False, and nothing changes, when nothing is rolled. A staff line's staff is
## rolled anew (`StaffLines.SHOP_PURPOSE`, counted on).
func _restock(at: int, table: RewardTable, sim: Sim, cards: RewardCards, lean: PackedFloat64Array, roll: int, purpose: StringName, card_purpose: StringName, fill_purpose: StringName, fill_card_purpose: StringName, registry: RegistryScript = null, relic_lean: Dictionary[StringName, float] = {}, place: int = StaffGrowth.FIRST) -> bool:
	var shop: int = shop_of(altar_rooms[at])
	if table == null or sim == null or shop < 0:
		return false
	var number: int = altar_numbers[at]
	var count: int = 0
	for spot in spot_altars.size():
		if spot_altars[spot] == number:
			count += 1
	var held := RewardOffer.new()
	for item in item_numbers.size():
		if item_altars[item] == number:
			held.add(item_kinds[item], item_ids[item], item_counts[item])
	var lines: Array[RewardEntry] = []
	var fresh := RewardOffer.new()
	# An element altar keeps its identity (the owner, 2026-12-03): its element's card first again,
	# whether or not it held it; the rest new.
	if _element_first(at, table, cards, fresh, lines) and not held.offers(fresh.kinds[0], fresh.ids[0], fresh.counts[0]):
		held.add(fresh.kinds[0], fresh.ids[0], fresh.counts[0])
	var before: int = held.size()
	_fill(at, table, held, count - fresh.size(), sim, cards, lean, roll, purpose, card_purpose, lines, false, relic_lean)
	for item in range(before, held.size()):
		fresh.add(held.kinds[item], held.ids[item], held.counts[item])
	if fresh.size() < count:
		_fill(at, table, fresh, count - fresh.size(), sim, cards, lean, roll, fill_purpose, fill_card_purpose, lines, false, relic_lean)
	if fresh.size() == 0:
		return false
	shop_staff_rolls[shop] = StaffLines.roll_into(fresh, 0, registry, sim, StaffLines.SHOP_PURPOSE, altar_rooms[at], shop_staff_rolls[shop], place)
	var item: int = 0
	while item < item_numbers.size():
		if item_altars[item] == number:
			remove_item(item)
		else:
			item += 1
	_put(at, fresh, lines, cards, table.price_share)
	return true


## Up to `count` more items for altar `at` added to `offer` from its lines of `table` (each line in
## `lines`), roll `roll` keyed by its room under `purpose` / `card_purpose`; `first`: an element altar's
## element card first, as it opens.
func _fill(at: int, table: RewardTable, offer: RewardOffer, count: int, sim: Sim, cards: RewardCards, lean: PackedFloat64Array, roll: int, purpose: StringName, card_purpose: StringName, lines: Array[RewardEntry], first: bool, relic_lean: Dictionary[StringName, float] = {}) -> void:
	var shelf: ShelfAltar = altar_def(table, altar_rows[at])
	var sold: RewardTable = _lines_sold(shelf, table)
	var among: PackedInt32Array = _cards_sold(shelf, cards)
	var own: RewardCards = _cards_of(cards, among)
	if first and count > 0 and _element_first(at, table, cards, offer, lines):
		count -= 1
	if count <= 0 or sold.entries.is_empty():
		return
	var odds := ChestOdds.new()
	odds.tier_purpose = SHOP_TIER_PURPOSE
	odds.tier_weights = PackedFloat64Array([1.0])
	odds.tiers.resize(own.size())
	odds.tiers.fill(LootTier.COMMON)
	odds.relic_lean = relic_lean
	if lean.size() == cards.size():
		for index: int in among:
			odds.lean.append(lean[index])
	RewardRoll.fill(offer, sold, count, sim, altar_rooms[at], roll, own, purpose, card_purpose, lines, odds, shelf.first_kind)


## The items of `stock` (each its line of `lines`, by the same index) put on altar `at`'s spots that
## hold nothing, in order, each priced: a card by its complexity among `cards`, a rolled staff by its
## worth (`StaffLines.price_of`), anything else its line's; times its table's `share` of the usual price.
func _put(at: int, stock: RewardOffer, lines: Array[RewardEntry], cards: RewardCards, share: float) -> void:
	var number: int = altar_numbers[at]
	var given: int = 0
	for spot in spot_at.size():
		if given >= stock.size():
			break
		if spot_altars[spot] != number or _holds(spot):
			continue
		var kind: StringName = stock.kinds[given]
		var id: StringName = stock.ids[given]
		item_numbers.append(next_number)
		next_number += 1
		item_rooms.append(altar_rooms[at])
		item_at.append(spot_at[spot])
		item_kinds.append(kind)
		item_ids.append(id)
		item_counts.append(stock.counts[given])
		var card: int = cards.ids.find(id) if kind == ItemKinds.CARD else -1
		var stack: ItemStack = stock.stack_of(given)
		# `RewardRoll` gives one line an item, in order (each item's line by the same index).
		assert(given < lines.size(), "Altars: an item with no line")
		if stack != null and kind == ItemKinds.STAFF:
			item_prices.append(scaled(StaffLines.price_of(stack, cards), share))
		else:
			var level: int = stack.level if stack != null else CardLevels.FIRST
			item_prices.append(scaled(card_price(cards.complexities[card], level) if card >= 0 else (lines[given].price if given < lines.size() else 1), share))
		item_altars.append(number)
		item_stacks.append(stack)
		given += 1


## True when spot `spot` holds an item (one of its altar's, at its place).
func _holds(spot: int) -> bool:
	for item in item_numbers.size():
		if item_altars[item] == spot_altars[spot] and item_at[item] == spot_at[spot]:
			return true
	return false


## An element altar's element (an element card's id; empty for any other altar, or with no element
## card): one of `cards`' element cards by `lean` (the party's elements weigh more), with one roll of
## shop `shop` (its index), keyed by its room.
func _roll_element(shop: int, shelf: ShelfAltar, sim: Sim, cards: RewardCards, lean: PackedFloat64Array) -> StringName:
	if not shelf.random_element or sim == null:
		return &""
	var among := PackedInt32Array()
	for at in cards.size():
		if cards.kinds[at] == ELEMENT_KIND:
			among.append(at)
	if among.is_empty():
		return &""
	var roll: float = sim.chance(ELEMENT_PURPOSE, sign_rooms[shop], shop_element_rolls[shop])
	shop_element_rolls[shop] += 1
	var weights: PackedFloat64Array = lean if lean.size() == cards.size() else PackedFloat64Array()
	if weights.is_empty():
		weights.resize(cards.size())
		weights.fill(1.0)
	return cards.ids[LootLean.pick(weights, among, roll)]


## Altar `at`'s element card (an element altar's) added to `offer`, its line to `lines`: false, nothing
## added, for an altar of no element, one whose lines give it not, or an offer holding it already.
func _element_first(at: int, table: RewardTable, cards: RewardCards, offer: RewardOffer, lines: Array[RewardEntry]) -> bool:
	var element: StringName = altar_elements[at]
	if element == &"":
		return false
	var shelf: ShelfAltar = altar_def(table, altar_rows[at])
	var line: RewardEntry = _line_giving(_lines_sold(shelf, table), _cards_of(cards, _cards_sold(shelf, cards)), element)
	if line == null or offer.offers(ItemKinds.CARD, element, line.count):
		return false
	offer.add(ItemKinds.CARD, element, line.count)
	lines.append(line)
	return true


## The lines of `table` altar `shelf` sells, as a table of their own.
static func _lines_sold(shelf: ShelfAltar, table: RewardTable) -> RewardTable:
	var sold := RewardTable.new()
	sold.id = table.id
	for entry: RewardEntry in table.entries:
		if shelf.sells_line(entry):
			sold.entries.append(entry)
	return sold


## The indices of `cards` altar `shelf` sells (an element altar: elements only).
static func _cards_sold(shelf: ShelfAltar, cards: RewardCards) -> PackedInt32Array:
	var among := PackedInt32Array()
	for at in cards.size():
		var kind: StringName = cards.kinds[at]
		if shelf.sells_card(kind) and (not shelf.random_element or kind == ELEMENT_KIND):
			among.append(at)
	return among


## The cards of `cards` at `among` (their indices), in that order.
static func _cards_of(cards: RewardCards, among: PackedInt32Array) -> RewardCards:
	var own := RewardCards.new()
	for at: int in among:
		own.ids.append(cards.ids[at])
		own.kinds.append(cards.kinds[at])
		own.complexities.append(cards.complexities[at])
		own.cards.append(cards.cards[at] if at < cards.cards.size() else null)
	return own


## The first line of `table` that gives card `id` among `cards`, or null.
static func _line_giving(table: RewardTable, cards: RewardCards, id: StringName) -> RewardEntry:
	var at: int = cards.ids.find(id)
	if at < 0:
		return null
	for entry: RewardEntry in table.entries:
		if cards.line_gives(entry, at):
			return entry
	return null

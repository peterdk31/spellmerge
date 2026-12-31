class_name Merger
extends RefCounted
## The Spellmergers (docs/milestones/run-loop.md, RL6b, "Card levels and the Spellmerger"; decision
## 4, the owner's answer 8): a Spellmerger's stone stands at its room's middle, and a wizard there
## merges two copies of a card at one level into one copy a level up, for coins. A part of the Rewards
## area (gameplay/rewards/rewards.gd), which calls it from its handlers and says what changed; state
## like the area's, walked and snapshotted member by member (core/sim/README.md); `new()` with no
## arguments makes a blank one.
##
## - **The stones** (`set_stone`): one a Spellmerger's room, set as the room opens
##   (`special_room_opened`), where Flow put it; `stone_near` finds the one in reach of a place.
## - **The price** (`merge_price`): what merging two copies of a level costs, before a buyer's
##   `price_scale` (`Altars.LEVEL_PRICES`: 15 to level 2, 40 to level 3), so an altar's card of a level
##   costs what merging it would (RL6a).
## - **The pairs** (`pairs_of`): every (card, level) a body holds two copies of below the top, in the
##   order its copies are placed (`places_of`: its staffs' slots, the hands' by button then the staff
##   bag's, then the card bag).
## - **The merge** (`merge`): pure of chance, the same every time. Everything is checked before
##   anything changes: two copies of the card at the level (never another body's), the level below the
##   top, the coins, and, with both copies on staffs, room in the card bag for the one given back on the
##   way. Then the coins go, the lower-placed copy goes and the higher-placed copy becomes the card a
##   level up where it was: a staff's slot keeps its place, a bag copy stays in the bag.
##
## It reads no node and says nothing: the inventory and the price are handed in.

## Why a merge was refused (`card_merge_refused`): out of reach of a stone, two copies at that level
## not held (or the level is the top), too few coins, or no room in the card bag for a copy given back
## on the way (both copies on staffs).
const REFUSED_REACH: StringName = &"reach"
const REFUSED_NO_CARD: StringName = &"no_card"
const REFUSED_NO_COINS: StringName = &"no_coins"
const REFUSED_NO_ROOM: StringName = &"no_room"
## `merge`'s answer when it merged.
const MERGED: StringName = &""
## `places_of`'s staff number for a copy in the card bag.
const IN_BAG: int = -1

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"stone_rooms", &"stone_at"]

## The stones: each one's room and place (world pixels), by the same index, in the order set.
var stone_rooms: PackedInt32Array = PackedInt32Array()
var stone_at: PackedVector2Array = PackedVector2Array()


## What is wrong with the lists a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return RunKeep.uneven(self, [[&"stone_rooms", &"stone_at"]])


## Every stone gone (the world went, a run's start); the area says it before.
func clear() -> void:
	stone_rooms.clear()
	stone_at.clear()


## True when room `room` has its stone.
func has_stone(room: int) -> bool:
	return stone_rooms.has(room)


## Room `room`'s stone stands at `at`; once a room.
func set_stone(room: int, at: Vector2) -> void:
	if has_stone(room):
		return
	stone_rooms.append(room)
	stone_at.append(at)


## The stone (its index) nearest `place` within `reach` pixels; -1 for none.
func stone_near(place: Vector2, reach: float) -> int:
	var found: int = -1
	var best: float = reach * reach
	for at in stone_at.size():
		var gap: float = place.distance_squared_to(stone_at[at])
		if gap <= best and (found < 0 or gap < best):
			best = gap
			found = at
	return found


## What merging two copies at `level` into one at `level + 1` costs, before a buyer's `price_scale`;
## -1 for a level with none above it.
static func merge_price(level: int) -> int:
	if level < CardLevels.FIRST or level >= CardLevels.TOP:
		return -1
	return Altars.LEVEL_PRICES[level + 1 - CardLevels.FIRST]


## `merge_price(level)` for a buyer whose `price_scale` is `scale` (1 at least; -1 for the top).
static func price_for(level: int, scale: float) -> int:
	var price: int = merge_price(level)
	return Altars.scaled(price, scale) if price >= 0 else -1


## Where `inventory` holds copies of card `card` at `level`, the first `most`: (staff number, slot) for
## a staff's slot, its staffs first (`Inventory.numbers`' order, slots in order), then (IN_BAG, n) for
## the card bag's copies.
static func places_of(inventory: Inventory, card: StringName, level: int, most: int = 2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for number: int in inventory.numbers():
		var cards: Array[StringName] = inventory.cards_of(number)
		var levels: PackedInt32Array = inventory.levels_of(number)
		for slot in cards.size():
			if out.size() < most and cards[slot] == card and CardLevels.level_at(levels, slot) == level:
				out.append(Vector2i(number, slot))
	var in_bag: int = inventory.count_of(ItemKinds.bag_of(ItemKinds.CARD), card, level)
	for copy in mini(in_bag, most - out.size()):
		out.append(Vector2i(IN_BAG, copy))
	return out


## Every (card, level) `inventory` holds two copies of or more below the top, as a flat row (id, level,
## ...) in the order their first copies are placed (`places_of`'s: the staffs' slots, then the bag).
static func pairs_of(inventory: Inventory) -> Array:
	var ids: Array[StringName] = []
	var levels := PackedInt32Array()
	var counts := PackedInt32Array()
	for number: int in inventory.numbers():
		var cards: Array[StringName] = inventory.cards_of(number)
		var slots: PackedInt32Array = inventory.levels_of(number)
		for slot in cards.size():
			if cards[slot] != &"":
				_count(ids, levels, counts, cards[slot], CardLevels.level_at(slots, slot), 1)
	for stack: ItemStack in inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		_count(ids, levels, counts, stack.id, stack.level, stack.count)
	var out: Array = []
	for at in ids.size():
		if counts[at] >= 2 and levels[at] < CardLevels.TOP:
			out.append_array([ids[at], levels[at]])
	return out


static func _count(ids: Array[StringName], levels: PackedInt32Array, counts: PackedInt32Array, id: StringName, level: int, by: int) -> void:
	for at in ids.size():
		if ids[at] == id and levels[at] == level:
			counts[at] += by
			return
	ids.append(id)
	levels.append(level)
	counts.append(by)


## Merge two copies of card `card` at `level` that `inventory` holds into one at `level + 1`, for
## `price` coins from its own coin stack (the class doc). MERGED, or the refusal (`REFUSED_*`) with
## nothing changed: a staff that refuses its change (`Inventory.set_card`) undoes what was done before
## it, and the coins are taken last.
static func merge(inventory: Inventory, card: StringName, level: int, price: int) -> StringName:
	if inventory == null or card == &"" or level < CardLevels.FIRST or level >= CardLevels.TOP or price < 0:
		return REFUSED_NO_CARD
	var places: Array[Vector2i] = places_of(inventory, card, level)
	if places.size() < 2:
		return REFUSED_NO_CARD
	var coin_bag: StringName = ItemKinds.bag_of(ItemKinds.COIN)
	if inventory.count_of(coin_bag, CoinBase.ID) < price:
		return REFUSED_NO_COINS
	var bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var upper: Vector2i = places[0]
	var lower: Vector2i = places[1]
	# A copy taken off a staff comes back through the bag (`Inventory.set_card`), so with both on staffs
	# the bag must have room for one on the way.
	if lower.x != IN_BAG and not inventory.has_room(ItemStack.card(card, 1, level)):
		return REFUSED_NO_ROOM
	if lower.x != IN_BAG and inventory.set_card(lower.x, lower.y, &"") != Inventory.Refusal.NONE:
		return REFUSED_NO_CARD
	# The lower copy (in the bag now) goes, and the merged card comes into the bag.
	inventory.take(bag, card, 1, level)
	inventory.add(ItemStack.card(card, 1, level + 1))
	if upper.x != IN_BAG:
		# The higher copy's slot takes the merged card (from the bag) and gives its own copy back to
		# the bag; refused, everything goes back as it was.
		if inventory.set_card(upper.x, upper.y, card, level + 1) != Inventory.Refusal.NONE:
			inventory.take(bag, card, 1, level + 1)
			inventory.add(ItemStack.card(card, 1, level))
			if lower.x != IN_BAG:
				inventory.set_card(lower.x, lower.y, card, level)
			return REFUSED_NO_CARD
	inventory.take(bag, card, 1, level)
	if price > 0:
		inventory.take(coin_bag, CoinBase.ID, price)
	return MERGED

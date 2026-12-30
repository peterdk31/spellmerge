extends RefCounted
## How a player of the build-steering bench chooses (tests/bots/build_odds.gd). Every choice is by what the player's
## build is worth more with (`Targets.worth`) and by what a player can see: a door's sign, a chest's cards, a shop's
## items and prices, the player's own bag. Never the seed, a roll to come, or a room past the next doors.
##
## **What a door is worth** (`Outlook`) is reckoned as somebody who knows what each kind of chest may hold would: every
## line of its table by its weight, and every card a line may give as likely as any other. The true odds lean with the
## build and with the rarity; a player is not told them. Pure functions; it rolls nothing.

const Targets := preload("res://tests/bots/build_targets.gd")

## What is taken from a chest with nothing for the build, best first.
const REST_ORDER: Array[StringName] = [ItemKinds.REROLL, ItemKinds.COIN, ItemKinds.STAFF, ItemKinds.RELIC, ItemKinds.SIGIL, ItemKinds.POTION, ItemKinds.CARD]
## With this many rewards rerolls in the bag, coins come before more of them.
const REROLLS_ENOUGH: int = 3
## A chest with nothing for the build is rerolled while another roll of it holds something this often.
const REROLL_FROM: float = 0.25
## Coins kept back in a shop: for a merge while a pair waits for one, and beside a reroll of the shop.
const MERGE_COINS: int = 15
const SHOP_COINS: int = 18
const SHOP_REROLLS: int = 5
## What a door with no chest for a build is worth: enough to go before a useless one.
const COIN_DOOR: float = 1.5
const STAFF_DOOR: float = 0.5
const MERGE_WORTH: float = 7.0
## What a shop's card costs, about.
const CARD_COST: int = 12
## A door is clearly better than the next best when it is worth this many times as much, and at least CLEAR_LEAST.
const CLEAR: float = 1.5
const CLEAR_LEAST: float = 2.0


## What a chest promises a build: the worth of its best choice on the average, and how often it holds something.
class Outlook:
	extends RefCounted
	var best: float = 0.0
	var useful: float = 0.0


## The worth of every card of `cards` to `target` beside `held`, by its index.
static func worths(target: Targets.Target, held: Targets.Held, cards: RewardCards) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for id: StringName in cards.ids:
		out.append(Targets.worth(target, held, id))
	return out


## The card a player would name if it could wish for one: the first of those worth most (empty: none is).
static func wished(target: Targets.Target, held: Targets.Held, cards: RewardCards) -> StringName:
	var worth: PackedFloat64Array = worths(target, held, cards)
	var best: int = 0
	for at in worth.size():
		best = at if worth[at] > worth[best] else best
	return cards.ids[best] if worth[best] > 0.0 else &""


## What `picks` choices of `table` promise, `worth` each card's. `shown`: the worth of a card known to be among them
## (below 0: none).
static func outlook(table: RewardTable, picks: int, cards: RewardCards, worth: PackedFloat64Array, shown: float = -1.0) -> Outlook:
	var out := Outlook.new()
	if table == null or picks <= 0:
		return out
	var openers: bool = table.has_openers()
	var any: Dictionary[float, float] = _spread(table, cards, worth, false)
	var first: Dictionary[float, float] = _spread(table, cards, worth, true) if openers else any
	var free: int = picks - 1 - (1 if shown >= 0.0 else 0)
	var values: Array = any.keys() + first.keys() + [maxf(shown, 0.0), 0.0]
	values.sort()
	var below: float = 0.0
	for value: float in values:
		if value < shown:
			continue
		# How often nothing in the chest is worth more than `value`.
		var upto: float = _upto(first, value) * pow(_upto(any, value), float(maxi(free, 0)))
		out.best += value * maxf(upto - below, 0.0)
		if value == 0.0:
			out.useful = 1.0 - upto
		below = maxf(upto, below)
	if shown > 0.0:
		out.useful = 1.0
	return out


## How many cards a shop of `shelf` shows: its altars' that sell cards by their kind.
static func shop_cards(shelf: RewardTable) -> int:
	var count: int = 0
	for altar: ShelfAltar in shelf.altars:
		count += altar.spots if not altar.card_kinds.is_empty() else 0
	return count


## What going through a door to a room of `kind` is worth. `table`: its chest's, or a shop's shelf; `picks`: the choices
## it gives, or a shop's cards.
static func door_worth(kind: RoomKind, table: RewardTable, picks: int, cards: RewardCards, worth: PackedFloat64Array, coins: int, pairs_wanted: int, elites: int, shown: float = -1.0) -> float:
	var value: float = 0.0
	match kind.fill:
		RoomKind.FILL_SHOP:
			if coins >= CARD_COST:
				var any := RewardTable.new()
				any.entries = [RewardEntry.make(ItemKinds.CARD)] as Array[RewardEntry]
				value = outlook(any, picks, cards, worth).best
		RoomKind.FILL_MERGER:
			@warning_ignore("integer_division")
			value = MERGE_WORTH * float(mini(pairs_wanted, coins / MERGE_COINS))
		_:
			value = outlook(table, picks, cards, worth, shown).best
			if kind.fill == RoomKind.FILL_ELITES:
				value += float(elites) * _mean(worth)
			if table != null and table.has_openers() and table.entries[0].kind == ItemKinds.COIN:
				value = maxf(value, COIN_DOOR)
			elif table != null and value <= 0.0:
				value = STAFF_DOOR
	return value


## The best of `doors` (each its worth); one of the equal ones by `roll` (0 to 1).
static func best_door(doors: PackedFloat64Array, roll: float) -> int:
	var most: float = 0.0
	for worth: float in doors:
		most = maxf(most, worth)
	var among := PackedInt32Array()
	for at in doors.size():
		if doors[at] >= most - 0.0001:
			among.append(at)
	return among[mini(floori(roll * float(among.size())), among.size() - 1)]


## Whether one of `doors` clearly serves the build better than every other.
static func is_clear(doors: PackedFloat64Array) -> bool:
	var sorted: PackedFloat64Array = doors.duplicate()
	sorted.sort()
	return sorted.size() > 1 and sorted[-1] >= CLEAR_LEAST and sorted[-1] >= CLEAR * sorted[-2]


## What the choice or shelf item `view` (Rewards' plain view) is worth: its cards'.
static func view_worth(target: Targets.Target, held: Targets.Held, view: Dictionary) -> float:
	match StringName(view["kind"]):
		ItemKinds.CARD:
			return Targets.worth(target, held, view["id"], int(view["level"]), int(view["count"]))
		ItemKinds.STAFF:
			var total: float = 0.0
			for card: StringName in view["cards"]:
				total += Targets.worth(target, held, card) if card != &"" else 0.0
			return total
	return 0.0


## The choice of `choices` to take, and what it is worth to the build: Vector2(choice, worth).
static func best_choice(target: Targets.Target, held: Targets.Held, choices: Array, rerolls: int) -> Vector2:
	var best := Vector2(-1.0, 0.0)
	for at in choices.size():
		var value: float = view_worth(target, held, choices[at])
		if value > best.y:
			best = Vector2(float(at), value)
	if best.x >= 0.0:
		return best
	var order: Array[StringName] = REST_ORDER.duplicate()
	if rerolls >= REROLLS_ENOUGH:
		order.erase(ItemKinds.REROLL)
		order.append(ItemKinds.REROLL)
	for kind: StringName in order:
		for at in choices.size():
			if StringName(choices[at]["kind"]) == kind:
				return Vector2(float(at), 0.0)
	return Vector2(0.0, 0.0)


## The item of `shelf` to buy next with `coins` (an empty view: none). `spare`: coins kept back for a merge, but for a
## card of the core.
static func best_buy(target: Targets.Target, held: Targets.Held, shelf: Array[Dictionary], coins: int, spare: int) -> Dictionary:
	var best: Dictionary = {}
	var most: float = 0.0
	for item: Dictionary in shelf:
		var value: float = view_worth(target, held, item["choice"])
		var price: int = int(item["price"])
		if value > most and price <= (coins if value >= Targets.CORE else coins - spare):
			most = value
			best = item
	return best


## The spread of what one choice of `table` is worth: each worth and how often. `opening`: its openers only.
static func _spread(table: RewardTable, cards: RewardCards, worth: PackedFloat64Array, opening: bool) -> Dictionary[float, float]:
	var out: Dictionary[float, float] = {}
	var total: float = 0.0
	for line: RewardEntry in table.entries:
		if line == null or line.weight <= 0.0 or (opening and not line.opens):
			continue
		total += line.weight
		var fitting := PackedInt32Array()
		if line.kind == ItemKinds.CARD:
			for at in cards.size():
				if cards.line_gives(line, at):
					fitting.append(at)
		if fitting.is_empty():
			out[0.0] = float(out.get(0.0, 0.0)) + line.weight
		for at: int in fitting:
			var value: float = worth[at]
			out[value] = float(out.get(value, 0.0)) + line.weight / float(fitting.size())
	for value: float in out:
		out[value] /= total
	return out


static func _upto(spread: Dictionary[float, float], most: float) -> float:
	var sum: float = 0.0
	for value: float in spread:
		sum += spread[value] if value <= most else 0.0
	return minf(sum, 1.0)


static func _mean(worth: PackedFloat64Array) -> float:
	var sum: float = 0.0
	for value: float in worth:
		sum += value
	return sum / float(maxi(worth.size(), 1))

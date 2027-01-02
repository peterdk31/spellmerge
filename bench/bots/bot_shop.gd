extends RefCounted
## A bot's shopping out of a fight (run loop RL9b, docs/milestones/run-loop.md, "Bots keep up"; the
## owner's answer O: bots take, buy and merge, so a bot's build grows as a player's does). Bot code,
## never the game's: it reads what a person reads off the screen (the drops lying in its room,
## `Items.lying`, and the one in reach, `Items.near_of`; a shop's items and altars, `Rewards.shelf`
## and `Rewards.altars_view`, and what is in reach of it, `shelf_near_changed`; a Spellmerger's stone,
## `merger_shown`, and what it may merge there, `merger_near_changed`; its coins, `Rewards.coins_of`;
## its own bags and staffs), and the bot (bench/bots/bot.gd) plays it through its seat's commands, the
## same a player's HUD sends (`item_take_requested`, `shelf_buy_requested`, `card_merge_requested`,
## `card_sell_requested`: the frames service puts each in its seat's frame), so a bot can do nothing a
## player could not, and online and in a recording it is input frames like any seat.
##
## Every decision is a pure function of what it sees (the static `pick_*` below), so the same run gives
## the same bot. In this order, one errand at a time:
## - **Heal** (`wants_pool`; a fountain room's pool, the rest room's campfire): hurt below HEAL_BELOW in
##   a room whose pool has healing left (`fountain_changed`, as the pool's look is shown), it stands in
##   the pool until it is whole or the pool is dry. It makes no detour for one: both rooms lie on a
##   biome's way (its entrance and the room before its boss).
## - **Gather** (`pick_pickup`; meta progression MP15): a pile of Runedust or a blueprint lying in its
##   room (`dust_pile_changed`, `blueprint_changed`, as the piles' and sheets' looks are shown), the
##   nearest first: it walks over it, as a player does, and the first wizard whose feet reach it takes
##   it for the party (no race: it is the party's, whoever walks over it).
## - **Take** (`pick_drop`): a card lying in its room whose fit for its own build (`fits_of`:
##   `LootLean`'s fit over its own cards) is above TAKE_FIT, or any card while its bag has room to
##   spare (its last free place kept for a card that fits). It never races a wizard: while another stands nearer the drop the bot leaves it, and takes
##   it only if it still lies there BOT_TAKE_WAIT seconds of its waiting later.
## - **Buy** (`pick_buy`): in a shop, the altar item of best fit per coin it can pay for keeping
##   BOT_RESERVE coins (a merge's price), one buy a visit at each altar. A card's fit is its build's; a
##   relic's RELIC_FIT (a ward or a stat: always some use); anything else (a staff, a sigil, a potion,
##   a reroll to buy) none: a bot never uses the d-pad (tests/bots/README.md).
## - **Reroll** (`pick_reroll`; the owner's answer on #1143): in a shop, an altar where nothing it could
##   buy fits its build (no ware of fit above 0 it can pay for keeping its reserve), with a reward reroll
##   to spend (`altar_reroll_requested`: an altar's reroll costs one, no coins, so its reserve is kept),
##   at most once an altar a visit; stocked anew, the altar is weighed for a buy again.
## - **Merge** (`pick_merge`): at a Spellmerger, every pair it holds that it can pay for, a card on its
##   staffs first.
## - **Sell** (`pick_sale`): at an altar, a card of fit 0 for its build (its fit counted without that
##   copy) from its bag while the bag is full.
## Ties go to the lowest number or id, and it rolls no dice. Its walk is the bot's (`bot.gd`, the
## route over the room's walls). Its memory (the drops waited on, the altars bought at this visit, the
## shops visited, what it gave up on) is its own, not the simulation's, as its route is.
##
## **Visiting** (`wants_visit`): out of a fight, with none under way, the bot's travel counts a shop it
## has not visited and a Spellmerger where it holds a pair it can pay for as a room to go to, as it
## counts a fight still to come; the room is done once it stood there SETTLE ticks with nothing left
## to do. A Spellmerger is wanted again only once what it could merge changed.

enum Kind { NONE, TAKE, BUY, MERGE, SELL, REROLL, GATHER, HEAL }

const AltarsScript := preload("res://gameplay/rewards/altars.gd")

## How long a bot leaves a drop a nearer wizard may take (seconds of its waiting).
const BOT_TAKE_WAIT: float = 5.0
## The fit above which a card is worth its bag's last free place (any card while it has more room).
const TAKE_FIT: float = 0.25
## The coins it keeps from a buy for a merge (the price of a merge to level 2).
const BOT_RESERVE: int = 15
## The coins a shop is worth a visit with: its reserve and the cheapest card (`Altars.card_price`).
const SHOP_COINS: int = BOT_RESERVE + 8
## What a relic is worth to a build (a ward or a stat: some use, never a card's whole fit).
const RELIC_FIT: float = 0.5
## Ticks after a command before its next decision (the answer comes at the next tick's start), and
## ticks it stands at an errand's spot with nothing in reach before it gives that one up.
const RETRY: int = 30
## Ticks in a special room before its errands are done (its shelf or stone is laid as it is entered).
const SETTLE: int = 30
## Seconds it walks to one errand before it gives that one up (a spot it cannot reach).
const GIVE_UP: float = 12.0
## Presses of one command before it gives that thing up (each refused, or nothing came of it).
const TRIES: int = 2
## How near a drop, an altar's item or spot, or a stone it walks before it acts (pixels: inside the
## pickup rule's reach, 24 px, and the altars' and the stone's, with a margin for the step it overshoots).
const REACH: float = 10.0
## How much wider than REACH its route's goal round an altar's spot is, the last steps walked
## straight: the route's cells, a body's width clear of a wall, may leave none within REACH of an
## item set against one (an altar's ware beside the room's pillar).
const APPROACH: float = RoomGrid.WALL_CELL * 2.0
## How far from a Spellmerger's stone's middle it walks to (pixels; with REACH, inside its reach, 20 px).
const STONE_SIDE: float = 6.0

## The share of its health below which it stops at a pool.
const HEAL_BELOW: float = 0.95
## How far inside a pool's edge it stands to draw on it (pixels: past its last step's overshoot).
const POOL_INSIDE: float = 6.0

const CARD_BAG: StringName = &"cards"
## The bag a wizard's coins and reward rerolls are in.
const COIN_BAG: StringName = &"currency"
## What an altar's reroll costs in coins (none: it spends a reward reroll, gameplay/rewards).
const ALTAR_REROLL_COINS: int = 0

## The errand under way: what, the thing's number (a drop's, an altar item's; -1 for none) and where
## it walks (Vector2.INF: nowhere, it acts where it stands).
var errand: Kind = Kind.NONE
var target: int = -1
var point: Vector2 = Vector2.INF
## A merge's or a sale's card and level.
var card: StringName = &""
var level: int = CardLevels.FIRST

## What it did (the playtest's report and the tests): commands sent, by kind.
var takes: int = 0
var buys: int = 0
var merges: int = 0
var sales: int = 0
var altar_rerolls: int = 0
var gathers: int = 0
## The times it stood in a pool to heal.
var heals: int = 0

var _seat: int = 0
var _events: EventBus = null
## Seconds it waited on each drop (by number) while a nearer wizard stood by it.
var _waited: Dictionary = {}
## How many times each thing was pressed for (a key of `_key_of`), and what it gave up on.
var _tries: Dictionary = {}
var _given_up: Dictionary = {}
## The altars it bought at, and rerolled, during this visit to its room.
var _bought_altars: PackedInt32Array = PackedInt32Array()
var _rerolled_altars: PackedInt32Array = PackedInt32Array()
## Altar spots it could not reach this visit (a sale or a reroll walks to the next nearest instead).
var _bad_spots: PackedVector2Array = PackedVector2Array()
## The room it stands in, and the ticks it has stood there.
var _room: int = -1
var _in_room: int = 0
## The shops it visited (rooms), and for each Spellmerger visited what it could merge then.
var _done_shops: PackedInt32Array = PackedInt32Array()
var _done_mergers: Dictionary = {}
## The Spellmergers' stones by room (`merger_shown`), and what is in reach of it now.
var _stones: Dictionary = {}
var _merger_near: bool = false
var _pairs: Array[Dictionary] = []
var _shelf_near: int = -1
var _shelf_view: Dictionary = {}
## Ticks since its last command, and seconds walked to the errand under way.
var _since: int = RETRY
var _walked: float = 0.0
## Ticks it stood at the errand's spot.
var _there: int = 0
## True while a drop it wants lies by a nearer wizard and its wait is not over (`_decide`).
var _waiting_on_drop: bool = false
## The islands with no bridge yet (`isle_shown`): their boxes by island. Nothing on one is an errand.
var _unbridged: Dictionary[int, Rect2] = {}
## The walk-over pickups lying, as they are shown: by `pickup_key` (a pile's or a sheet's number),
## where each lies.
var _pickups: Dictionary[int, Vector2] = {}
## The pools as they are shown, by room: where each lies, and the healing left in it.
var _pool_areas: Dictionary[int, Rect2] = {}
var _pool_left: Dictionary[int, float] = {}
## Its room's rectangle this step (where it gathers).
var _area: Rect2 = Rect2()
## The registry's room kinds' fills, read once a map (`fill_of`).
var _fills: Dictionary = {}
var _cards: RewardCards = null


## Hear what seat `seat` is shown on `events` (the `Events` autoload; a test's bus).
func use_events(seat: int, events: EventBus) -> void:
	_seat = seat
	_events = events
	if events == null:
		return
	if not events.is_connected(&"merger_shown", _on_merger_shown):
		events.connect(&"merger_shown", _on_merger_shown)
		# Told at the tick's close, as a view hears it: it only keeps boxes for the next think.
		ViewLater.hear(events.isle_shown, _on_isle_shown)
		events.connect(&"merger_near_changed", _on_merger_near_changed)
		events.connect(&"shelf_near_changed", _on_shelf_near_changed)
		events.connect(&"card_merged", _on_card_merged)
		events.connect(&"card_sold", _on_card_sold)
		events.connect(&"altar_reroll_refused", _on_altar_reroll_refused)
		events.connect(&"dust_pile_changed", _on_dust_pile_changed)
		events.connect(&"blueprint_changed", _on_blueprint_changed)
		events.connect(&"fountain_changed", _on_fountain_changed)


## Forget everything (a new wizard: a new run numbers its items and rooms afresh) but the pools: a chamber run has a new
## wizard behind every door, and its room's pool is told before that wizard's first step. A new world forgets them itself
## (`_on_fountain_changed`).
func reset() -> void:
	_drop_errand()
	_pickups.clear()
	_waiting_on_drop = false
	_waited.clear()
	_tries.clear()
	_given_up.clear()
	_bought_altars.clear()
	_rerolled_altars.clear()
	_bad_spots.clear()
	_room = -1
	_in_room = 0
	_done_shops.clear()
	_done_mergers.clear()
	_fills.clear()
	_since = RETRY


func _on_isle_shown(isle: int, _room: int, _kind: StringName, stage: int, area: Rect2, _middle: Vector2, _plate: Vector2, _bridge: Rect2) -> void:
	if isle < 0:
		_unbridged.clear()
	elif stage == Isles.Stage.BRIDGED:
		_unbridged.erase(isle)
	else:
		_unbridged[isle] = area


## Whether `at` is on an island with no bridge yet.
func _is_across(at: Vector2) -> bool:
	for isle: int in _unbridged:
		if _unbridged[isle].has_point(at):
			return true
	return false


func _on_merger_shown(room: int, at: Vector2, shown: bool) -> void:
	if not shown:
		_stones.clear()
	else:
		_stones[room] = at


func _on_merger_near_changed(seat: int, near: bool, _at: Vector2, pairs: Array[Dictionary]) -> void:
	if seat == _seat:
		_merger_near = near
		_pairs = pairs.duplicate()


## A merge or a sale that worked is no failed try: that card and level may be merged or sold again.
func _on_card_merged(seat: int, merged: StringName, at_level: int, _coins: int, _at: Vector2) -> void:
	if seat == _seat:
		_forget_tries(_key_of(Kind.MERGE, -1, merged, at_level - 1))


func _on_card_sold(seat: int, sold: StringName, _coins: int) -> void:
	if seat == _seat:
		for at_level in range(CardLevels.FIRST, CardLevels.TOP + 1):
			_forget_tries(_key_of(Kind.SELL, -1, sold, at_level))


## A refused reroll leaves the altar's one reroll a visit unspent (its tries still give it up).
func _on_altar_reroll_refused(seat: int, _reason: StringName) -> void:
	if seat == _seat and not _rerolled_altars.is_empty():
		_rerolled_altars.remove_at(_rerolled_altars.size() - 1)


func _on_dust_pile_changed(pile: int, at: Vector2, _amount: int, lying: bool) -> void:
	_show_pickup(pickup_key(false, pile), at, lying)


func _on_blueprint_changed(sheet: int, at: Vector2, _item_id: StringName, _tier: int, lying: bool) -> void:
	_show_pickup(pickup_key(true, sheet), at, lying)


func _on_fountain_changed(room: int, area: Rect2, left: float, _most: float) -> void:
	if room < 0:
		_pool_areas.clear()
		_pool_left.clear()
	else:
		_pool_areas[room] = area
		_pool_left[room] = left


## True when a wizard at `share` of its health (0 to 1) stops at a pool with `left` healing in it. Pure.
static func wants_pool(share: float, left: float) -> bool:
	return left > 0.0 and share < HEAL_BELOW


func _show_pickup(key: int, at: Vector2, lying: bool) -> void:
	if lying:
		_pickups[key] = at
	else:
		_pickups.erase(key)


## One key for a walk-over pickup: a pile of Runedust's number, or a blueprint's (`sheet`).
static func pickup_key(sheet: bool, number: int) -> int:
	return number * 2 + (1 if sheet else 0)


## The key of the walk-over pickup of `lying` (by key, where each lies) to walk over from `feet`: the
## nearest inside `area` not given up (ties: the lowest key); -1 for none.
static func pick_pickup(lying: Dictionary[int, Vector2], area: Rect2, feet: Vector2, given_up: Dictionary) -> int:
	var best: int = -1
	var best_far: float = INF
	for key: int in lying:
		var at: Vector2 = lying[key]
		if not area.has_point(at) or given_up.has(_key_of(Kind.GATHER, key, &"", CardLevels.FIRST)):
			continue
		var far: float = feet.distance_squared_to(at)
		if far < best_far or (far == best_far and key < best):
			best = key
			best_far = far
	return best


func _forget_tries(key: String) -> void:
	_tries.erase(key)
	_given_up.erase(key)


func _on_shelf_near_changed(seat: int, item: int, _at: Vector2, view: Dictionary) -> void:
	if seat == _seat:
		_shelf_near = item
		_shelf_view = view.duplicate()


## One step for `wizard` out of a fight in room `room` (`area` its rectangle) by `delta` seconds:
## the point to walk to (Vector2.INF: none: nothing to do here, or it acts where it stands), with
## any command sent. `others` holds the feet of the other standing wizards; `items` and `rewards` are
## the Items and Rewards autoloads (null: nothing of theirs); `registry` the content registry.
func step(wizard: Actor, room: int, area: Rect2, others: PackedVector2Array, items: Node, rewards: Node, registry: Node, delta: float) -> Vector2:
	_area = area
	if room != _room:
		_room = room
		_in_room = 0
		_bought_altars.clear()
		_rerolled_altars.clear()
		_bad_spots.clear()
		_drop_errand()
	_in_room += 1
	_since += 1
	if wizard == null or wizard.inventory == null:
		return Vector2.INF
	if _since < RETRY:
		# A command just sent: it stands where it sent it till the answer comes.
		return wizard.global_position
	if registry != null:
		# The run's cards (meta progression MP4, `ContentPool`): what its meta unlocked, as the shops sell.
		_cards = Sim.found(wizard).pool_of(registry).cards()
	var feet: Vector2 = wizard.global_position
	var drops: Array[Dictionary] = _drops_in(items, area)
	_count_waits(drops, feet, others, delta)
	if errand == Kind.TAKE and not _still_wanted(drops, feet, others):
		_drop_errand()
	if errand == Kind.GATHER and not _pickups.has(target):
		# Taken (by its feet or another's), or gone with its world.
		gathers += 1
		_drop_errand()
	if errand == Kind.HEAL and (float(_pool_left.get(target, 0.0)) <= 0.0 or wizard.health.health >= wizard.health.max_health):
		# Whole, or the pool ran dry.
		_drop_errand()
	if errand != Kind.NONE:
		_walked += delta
		if _walked > GIVE_UP:
			_unreached()
	if errand == Kind.NONE and _since >= RETRY:
		_decide(wizard, room, drops, feet, others, rewards)
	if errand == Kind.NONE:
		# A drop it wants that a nearer wizard stands by: it waits where it stands (BOT_TAKE_WAIT).
		return feet if _waiting_on_drop else Vector2.INF
	return _act(wizard, items, rewards)


## True while the drop it walks to still lies there and no nearer wizard stands by it (unless waited on).
func _still_wanted(drops: Array[Dictionary], feet: Vector2, others: PackedVector2Array) -> bool:
	for drop: Dictionary in drops:
		if int(drop["number"]) == target:
			return not nearer_wizard(drop["at"], feet, others) or float(_waited.get(target, 0.0)) >= BOT_TAKE_WAIT
	return false


## True when seat's bot has nothing more to do in special room `room` of fill `fill` (it stood there
## SETTLE ticks with no errand): it marks the room visited (a shop only while it holds SHOP_COINS of
## `coins`: one walked through poor is still to visit; a Spellmerger with what it could merge then,
## `merge_now`) and its travel moves on.
func finish_visit(room: int, fill: StringName, merge_now: String, coins: int) -> bool:
	if room != _room or _in_room < SETTLE or errand != Kind.NONE or _since < RETRY:
		return false
	if fill == RoomKind.FILL_SHOP and coins >= SHOP_COINS and not _done_shops.has(room):
		_done_shops.append(room)
	elif fill == RoomKind.FILL_MERGER:
		_done_mergers[room] = merge_now
	return true


## True when the bot wants to go to special room `room` of fill `fill` (`fill_of`): a shop it has not
## visited while it holds SHOP_COINS of `coins`; a Spellmerger while it could merge something
## (`merge_now`, `merge_key`), unless it visited that stone with the same to merge.
func wants_visit(room: int, fill: StringName, merge_now: String, coins: int) -> bool:
	if fill == RoomKind.FILL_SHOP:
		return coins >= SHOP_COINS and not _done_shops.has(room)
	if fill == RoomKind.FILL_MERGER:
		return merge_now != "" and str(_done_mergers.get(room, "")) != merge_now
	return false


## The fill of room `room` of `map` (`RoomKind.fill`, read from `registry`), empty for none.
func fill_of(map: BiomeMap, room: int, registry: Node) -> StringName:
	if map == null or room < 0 or room >= map.rooms() or registry == null:
		return &""
	var id: StringName = map.room_kinds[room]
	if id == &"":
		return &""
	if not _fills.has(id):
		var kind := registry.call(&"get_resource", &"room_kinds", id) as RoomKind
		_fills[id] = kind.fill if kind != null else &""
	return _fills[id]


## What `wizard` could merge now with `coins`, as a text ("" for nothing): each card and level it holds
## two copies of below the top whose merge it can pay for (`Altars.LEVEL_PRICES`).
static func merge_key(wizard: Actor, coins: int) -> String:
	if wizard == null or wizard.inventory == null:
		return ""
	var counts: Dictionary = copies_of(wizard.inventory)
	var keys: Array = counts.keys()
	keys.sort()
	var parts: PackedStringArray = PackedStringArray()
	for key: String in keys:
		var from: int = int(key.get_slice("@", 1))
		if int(counts[key]) >= 2 and from < CardLevels.TOP and coins >= AltarsScript.LEVEL_PRICES[from]:
			parts.append(key)
	return ",".join(parts)


## How far `wizard`'s build grew (the playtest's report, the tests): `levels`, the levels its cards
## hold above the first (bag and the staffs on its hands), and `relics`, the relics it holds.
static func growth_of(wizard: Actor) -> Dictionary:
	var out: Dictionary = {"levels": 0, "relics": 0}
	if wizard == null or wizard.inventory == null:
		return out
	var copies: Dictionary = copies_of(wizard.inventory)
	for key: String in copies:
		out["levels"] = int(out["levels"]) + (int(key.get_slice("@", 1)) - CardLevels.FIRST) * int(copies[key])
	out["relics"] = wizard.inventory.copies(ItemKinds.bag_of(ItemKinds.RELIC))
	return out


## Each card and level `inventory` holds (its card bag and the staffs on its hands) as "id@level", with
## its copies.
static func copies_of(inventory: Inventory) -> Dictionary:
	var out: Dictionary = {}
	for stack: ItemStack in inventory.stacks_in(CARD_BAG):
		var key: String = "%s@%d" % [stack.id, stack.level]
		out[key] = int(out.get(key, 0)) + stack.count
	for number: int in inventory.hands():
		if number == Inventory.NO_STAFF:
			continue
		var levels: PackedInt32Array = inventory.levels_of(number)
		var cards: Array[StringName] = inventory.cards_of(number)
		for slot in cards.size():
			if cards[slot] != &"":
				var key: String = "%s@%d" % [cards[slot], CardLevels.level_at(levels, slot)]
				out[key] = int(out.get(key, 0)) + 1
	return out


## The cards `inventory` holds, one entry a copy (its card bag and the staffs on its hands): what its
## fits are measured against.
static func held_of(inventory: Inventory) -> Array[StringName]:
	var out: Array[StringName] = []
	for stack: ItemStack in inventory.stacks_in(CARD_BAG):
		for _copy in stack.count:
			out.append(stack.id)
	out.append_array(staff_cards_of(inventory))
	return out


## The cards on the staffs of `inventory`'s hands, one entry a slot.
static func staff_cards_of(inventory: Inventory) -> Array[StringName]:
	var out: Array[StringName] = []
	for number: int in inventory.hands():
		if number == Inventory.NO_STAFF:
			continue
		for id: StringName in inventory.cards_of(number):
			if id != &"":
				out.append(id)
	return out


## Each card of `cards` by id, its fit (0 to 1) for a build holding `held` (`LootLean`: its element,
## a carrier's wanted modifiers, a copy held; no depth floor).
static func fits_of(cards: RewardCards, held: Array[StringName]) -> Dictionary:
	var out: Dictionary = {}
	if cards == null:
		return out
	var weights: PackedFloat64Array = LootLean.weigh(cards, held, 0, 1.0)
	for at in cards.size():
		out[cards.ids[at]] = clampf(weights[at] - 1.0, 0.0, 1.0)
	return out


## What item `kind` `id` is worth to a build of card fits `fits` (`fits_of`).
static func item_fit(kind: StringName, id: StringName, fits: Dictionary) -> float:
	if kind == ItemKinds.CARD:
		return float(fits.get(id, 0.0))
	if kind == ItemKinds.RELIC:
		return RELIC_FIT
	return 0.0


## The index among `drops` (each `number`, `at`, `id`, `room`: whether its bag has room for it, `spare`:
## room for it and one more) of the drop to take for feet at `feet`, or -1: one it has room for whose
## fit (`fits`) is above TAKE_FIT, or any with room to spare; never one another wizard (`others`' feet) stands nearer, unless it waited on
## it BOT_TAKE_WAIT (`waited`, by number); the best fit, then the lowest number. Pure.
static func pick_drop(drops: Array[Dictionary], feet: Vector2, others: PackedVector2Array, waited: Dictionary, fits: Dictionary) -> int:
	var best: int = -1
	var best_fit: float = -1.0
	for at in drops.size():
		var drop: Dictionary = drops[at]
		if not bool(drop["room"]):
			continue
		var fit: float = float(fits.get(drop["id"], 0.0))
		if fit <= TAKE_FIT and not bool(drop.get("spare", true)):
			continue
		var number: int = int(drop["number"])
		if nearer_wizard(drop["at"], feet, others) and float(waited.get(number, 0.0)) < BOT_TAKE_WAIT:
			continue
		if fit > best_fit or (fit == best_fit and number < int(drops[best]["number"])):
			best = at
			best_fit = fit
	return best


## True when one of `others` (wizards' feet) stands nearer `at` than `feet`.
static func nearer_wizard(at: Vector2, feet: Vector2, others: PackedVector2Array) -> bool:
	var mine: float = feet.distance_squared_to(at)
	for other: Vector2 in others:
		if other.distance_squared_to(at) < mine:
			return true
	return false


## The index among `items` (each `number`, `altar`, `price`, `kind`, `id`) of the altar item to buy
## with `coins` keeping `reserve`, or -1: the best fit (`item_fit` over `fits`) per coin above none, at
## an altar not in `bought` (one buy a visit at each), never one in `given_up` (by number), nor a card
## without `card_room` (its card bag full); the lowest number on a tie. Pure.
static func pick_buy(items: Array[Dictionary], coins: int, reserve: int, fits: Dictionary, bought: PackedInt32Array, given_up: Dictionary, card_room: bool = true) -> int:
	var best: int = -1
	var best_value: float = 0.0
	for at in items.size():
		var item: Dictionary = items[at]
		var price: int = int(item["price"])
		var number: int = int(item["number"])
		if price <= 0 or price > coins - reserve or bought.has(int(item["altar"])) or given_up.has(_key_of(Kind.BUY, number, &"", CardLevels.FIRST)):
			continue
		if not card_room and item["kind"] == ItemKinds.CARD:
			continue
		var value: float = item_fit(item["kind"], item["id"], fits) / float(price)
		if value <= 0.0:
			continue
		if value > best_value or (value == best_value and number < int(items[best]["number"])):
			best = at
			best_value = value
	return best


## The altar (its number) among `altars` (the shop's, in order) to reroll, or -1: the first, not in
## `rerolled` (once an altar a visit) nor `bought` (something there fitted), that holds wares (`items`,
## each `number`, `altar`, `price`, `kind`, `id`) none of which it would buy (fit above 0 within `coins`
## keeping `reserve`, `item_fit` over `fits`; a card only with `card_room`; none in `given_up`), while it has `rerolls` to spend and
## the reroll's `cost` in coins leaves its reserve. Pure.
static func pick_reroll(items: Array[Dictionary], altars: PackedInt32Array, coins: int, reserve: int, fits: Dictionary, rerolls: int, cost: int, rerolled: PackedInt32Array, bought: PackedInt32Array, given_up: Dictionary, card_room: bool = true) -> int:
	if rerolls <= 0 or coins - cost < reserve:
		return -1
	for altar: int in altars:
		if rerolled.has(altar) or bought.has(altar):
			continue
		var wares: int = 0
		var fitting: bool = false
		for item: Dictionary in items:
			if int(item["altar"]) != altar:
				continue
			wares += 1
			var price: int = int(item["price"])
			if not card_room and item["kind"] == ItemKinds.CARD:
				continue
			if given_up.has(_key_of(Kind.BUY, int(item["number"]), &"", CardLevels.FIRST)):
				continue
			if price > 0 and price <= coins - reserve and item_fit(item["kind"], item["id"], fits) > 0.0:
				fitting = true
				break
		if wares > 0 and not fitting:
			return altar
	return -1


## The index among `pairs` (each `id`, `from`: the level merged, `price`) of the pair to merge with
## `coins`, or -1: one it can pay for, not in `given_up`; a card on its staffs (`on_staffs`) first, then
## the lowest id, then the lowest level. Pure.
static func pick_merge(pairs: Array[Dictionary], coins: int, on_staffs: Array[StringName], given_up: Dictionary) -> int:
	var best: int = -1
	for at in pairs.size():
		var pair: Dictionary = pairs[at]
		if int(pair["price"]) > coins or given_up.has(_key_of(Kind.MERGE, -1, pair["id"], int(pair["from"]))):
			continue
		if best < 0 or _merge_before(pair, pairs[best], on_staffs):
			best = at
	return best


static func _merge_before(a: Dictionary, b: Dictionary, on_staffs: Array[StringName]) -> bool:
	var a_staff: bool = on_staffs.has(a["id"])
	var b_staff: bool = on_staffs.has(b["id"])
	if a_staff != b_staff:
		return a_staff
	if StringName(a["id"]) != StringName(b["id"]):
		return String(a["id"]) < String(b["id"])
	return int(a["from"]) < int(b["from"])


## The index among `bag` (its card bag's stacks) of the card to sell, or -1: only while `full`, a card
## of fit 0 for a build holding `held` without that copy (`fits_of` over `cards`), not in `given_up`;
## the lowest id, then the lowest level. Pure.
static func pick_sale(bag: Array[ItemStack], full: bool, cards: RewardCards, held: Array[StringName], given_up: Dictionary) -> int:
	if not full:
		return -1
	var best: int = -1
	for at in bag.size():
		var stack: ItemStack = bag[at]
		if given_up.has(_key_of(Kind.SELL, -1, stack.id, stack.level)):
			continue
		if best >= 0 and (String(stack.id) > String(bag[best].id) or (stack.id == bag[best].id and stack.level >= bag[best].level)):
			continue
		var without: Array[StringName] = held.duplicate()
		without.erase(stack.id)
		if float(fits_of(cards, without).get(stack.id, 0.0)) <= 0.0:
			best = at
	return best


## A thing's name for its tries and giving up.
static func _key_of(kind: Kind, number: int, id: StringName, at_level: int) -> String:
	return "%d:%d:%s:%d" % [kind, number, id, at_level]


## The cards lying in `area` (`Items.lying`), each `number`, `at`, `id`, and `room` set by `_decide`.
func _drops_in(items: Node, area: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if items == null:
		return out
	for row: GroundItem in items.call(&"lying"):
		if row.stack != null and row.stack.kind == ItemKinds.CARD and area.has_point(row.at):
			out.append({"number": row.number, "at": row.at, "id": row.stack.id, "level": row.stack.level, "room": true})
	return out


## Wait on each drop of `drops` a nearer wizard stands by (`delta` seconds more), forgetting those gone.
func _count_waits(drops: Array[Dictionary], feet: Vector2, others: PackedVector2Array, delta: float) -> void:
	var lying: Dictionary = {}
	for drop: Dictionary in drops:
		var number: int = int(drop["number"])
		lying[number] = true
		if nearer_wizard(drop["at"], feet, others):
			_waited[number] = float(_waited.get(number, 0.0)) + delta
	for number: int in _waited.keys():
		if not lying.has(number):
			_waited.erase(number)


## Choose the next errand, in the class doc's order.
func _decide(wizard: Actor, room: int, drops: Array[Dictionary], feet: Vector2, others: PackedVector2Array, rewards: Node) -> void:
	if wizard.health != null and wants_pool(wizard.health.health / wizard.health.max_health, float(_pool_left.get(room, 0.0))) and not _given_up.has(_key_of(Kind.HEAL, room, &"", CardLevels.FIRST)):
		_waiting_on_drop = false
		_start(Kind.HEAL, room, _pool_areas[room].get_center())
		return
	var pickup: int = pick_pickup(_pickups, _area, feet, _given_up)
	if pickup >= 0:
		_waiting_on_drop = false
		_start(Kind.GATHER, pickup, _pickups[pickup])
		return
	var inventory: Inventory = wizard.inventory
	var held: Array[StringName] = held_of(inventory)
	var fits: Dictionary = fits_of(_cards, held)
	for drop: Dictionary in drops:
		var number: int = int(drop["number"])
		drop["room"] = inventory.has_room(ItemStack.card(drop["id"], 1, int(drop["level"]))) and not _given_up.has(_key_of(Kind.TAKE, number, &"", CardLevels.FIRST))
		drop["spare"] = inventory.has_room(ItemStack.card(drop["id"], 2, int(drop["level"])))
	var at: int = pick_drop(drops, feet, others, _waited, fits)
	# Wanted but left to a nearer wizard for now: it waits on it rather than travel on.
	_waiting_on_drop = at < 0 and pick_drop(drops, feet, PackedVector2Array(), {}, fits) >= 0
	if at >= 0:
		_start(Kind.TAKE, int(drops[at]["number"]), drops[at]["at"])
		return
	if rewards == null:
		return
	var coins: int = int(rewards.call(&"coins_of", _seat))
	var items: Array[Dictionary] = []
	for item: Dictionary in rewards.call(&"shelf"):
		if int(item["room"]) == room and not _is_across(item["at"]):
			var choice: Dictionary = item["choice"]
			items.append({"number": item["number"], "altar": item["altar"], "price": item["price"], "kind": choice.get("kind", &""), "id": choice.get("id", &""), "at": item["at"]})
	var capacity: int = inventory.capacity_of(CARD_BAG)
	var full: bool = capacity != Inventory.UNLIMITED and inventory.copies(CARD_BAG) >= capacity
	at = ware_wanted(wizard, items, coins, fits, not full)
	if at >= 0:
		_start(Kind.BUY, int(items[at]["number"]), items[at]["at"])
		return
	var altars := PackedInt32Array()
	for altar: Dictionary in rewards.call(&"altars_view"):
		if int(altar["room"]) == room and not _given_up.has(_key_of(Kind.REROLL, int(altar["number"]), &"", CardLevels.FIRST)):
			altars.append(int(altar["number"]))
	var rerolls: int = inventory.count_of(COIN_BAG, RerollBase.REWARD)
	# A card it would sell (a full bag) makes room: no reroll for want of room it is about to have.
	var selling: bool = pick_sale(inventory.stacks_in(CARD_BAG), full, _cards, held, _given_up) >= 0
	var reroll: int = pick_reroll(items, altars, coins, BOT_RESERVE, fits, rerolls, ALTAR_REROLL_COINS, _rerolled_altars, _bought_altars, _given_up, not full or selling)
	if reroll >= 0:
		var spot: Vector2 = _altar_spot(rewards, room, feet, reroll, _bad_spots, _unbridged.values())
		if spot != Vector2.INF:
			_start(Kind.REROLL, reroll, spot)
			return
	if _stones.has(room):
		if not _merger_near:
			var merge_now: String = merge_key(wizard, coins)
			if merge_now != "" and merge_now != str(_done_mergers.get(room, "")) and not _given_up.has(_key_of(Kind.MERGE, room, &"", CardLevels.FIRST)):
				_start(Kind.MERGE, room, stone_side(_stones[room], feet))
			return
		at = pick_merge(_pairs, coins, staff_cards_of(inventory), _given_up)
		if at >= 0:
			_start(Kind.MERGE, -1, Vector2.INF)
			card = _pairs[at]["id"]
			level = int(_pairs[at]["from"])
			return
	var bag: Array[ItemStack] = inventory.stacks_in(CARD_BAG)
	at = pick_sale(bag, full, _cards, held, _given_up)
	if at >= 0:
		var spot: Vector2 = _altar_spot(rewards, room, feet, -1, _bad_spots, _unbridged.values())
		if spot != Vector2.INF:
			_start(Kind.SELL, -1, spot)
			card = bag[at].id
			level = bag[at].level


## The index among `items` of what `wizard` buys with `coins`, or -1 (`pick_buy`, keeping its reserve). Another way of
## shopping overrides it (bench/bots/novice_shop.gd).
func ware_wanted(_wizard: Actor, items: Array[Dictionary], coins: int, fits: Dictionary, card_room: bool) -> int:
	return pick_buy(items, coins, BOT_RESERVE, fits, _bought_altars, _given_up, card_room)


## Where to stand by a Spellmerger's stone at `stone` coming from `feet`: STONE_SIDE from its middle on
## its near side, well inside its reach (a walk to its middle pushes against its ground).
static func stone_side(stone: Vector2, feet: Vector2) -> Vector2:
	var away: Vector2 = feet - stone
	return stone + (away.normalized() if away.length() > 0.5 else Vector2.DOWN) * STONE_SIDE


## The nearest spot to `feet` of an altar of room `room` (`Rewards.altars_view`; of altar `only`, -1:
## any), INF for none.
static func _altar_spot(rewards: Node, room: int, feet: Vector2, only: int = -1, bad: PackedVector2Array = PackedVector2Array(), unbridged: Array = []) -> Vector2:
	var found: Vector2 = Vector2.INF
	for altar: Dictionary in rewards.call(&"altars_view"):
		if int(altar["room"]) != room or (only >= 0 and int(altar["number"]) != only):
			continue
		for spot: Vector2 in altar["spots"]:
			if bad.has(spot) or unbridged.any(func(isle: Rect2) -> bool: return isle.has_point(spot)):
				continue
			if found == Vector2.INF or feet.distance_squared_to(spot) < feet.distance_squared_to(found):
				found = spot
	return found


## How near the errand's point its route's goal is: REACH, and APPROACH more by an altar (whose
## ware may stand against a pillar). A drop's or a stone's spot keeps REACH: its stone's reach is
## tighter, and its spot need not be clear ground to walk straight at.
func route_reach() -> float:
	return REACH + APPROACH if errand == Kind.BUY or errand == Kind.SELL or errand == Kind.REROLL else REACH


func _start(kind: Kind, number: int, at: Vector2) -> void:
	errand = kind
	target = number
	point = at
	card = &""
	level = CardLevels.FIRST
	_walked = 0.0
	_there = 0


func _drop_errand() -> void:
	errand = Kind.NONE
	target = -1
	point = Vector2.INF
	card = &""
	level = CardLevels.FIRST
	_walked = 0.0
	_there = 0


## Walk to the errand's point, or send its command once in reach of what it is for.
func _act(wizard: Actor, items: Node, rewards: Node) -> Vector2:
	match errand:
		Kind.HEAL:
			if _pool_areas[target].grow(-POOL_INSIDE).has_point(wizard.global_position):
				# In it: it stands there while it draws (`step` ends the errand).
				_walked = 0.0
				if _there == 0:
					_there = 1
					heals += 1
				return wizard.global_position
		Kind.TAKE:
			if items != null and int(items.call(&"near_of", _seat)) == target:
				_send(&"item_take_requested", [_seat, target])
				takes += 1
				return wizard.global_position
		Kind.BUY:
			if _shelf_near == target:
				_bought_altars.append(int(_shelf_view.get("altar", -1)))
				_send(&"shelf_buy_requested", [_seat, target])
				buys += 1
				return wizard.global_position
		Kind.MERGE:
			if _merger_near and card != &"":
				_send(&"card_merge_requested", [_seat, card, level])
				merges += 1
				return wizard.global_position
			if _merger_near:
				# At the stone: what it may merge is in sight now, chosen at the next decision.
				_drop_errand()
				return Vector2.INF
		Kind.REROLL:
			if int(_shelf_view.get("altar", -1)) == target:
				_rerolled_altars.append(target)
				_send(&"altar_reroll_requested", [_seat, target])
				altar_rerolls += 1
				return wizard.global_position
		Kind.SELL:
			if _shelf_view.has("altar"):
				_send(&"card_sell_requested", [_seat, card, level])
				sales += 1
				return wizard.global_position
	if point != Vector2.INF and wizard.global_position.distance_to(point) > REACH:
		return point
	_there += 1
	if _there >= RETRY:
		# There a while, and nothing in reach came of it.
		_unreached()
		return Vector2.INF
	return point


## Send command `name` with `args` on the bus (the frames service puts it in the seat's frame, as the
## HUD's), then wait RETRY ticks; a thing pressed TRIES times with nothing coming of it is given up (a
## merge or a sale that worked forgets its tries: `_on_card_merged`, `_on_card_sold`).
func _send(name: StringName, args: Array) -> void:
	var key: String = _key_of(errand, target, card, level)
	_tries[key] = int(_tries.get(key, 0)) + 1
	if int(_tries[key]) >= TRIES:
		_give_up(key)
	if _events != null:
		_events.callv(&"emit_signal", [name] + args)
	_since = 0
	_drop_errand()


## The errand's spot came to nothing (not reached, or nothing in reach there): a sale's or a reroll's
## altar spot is marked unreachable for this visit (the next decision walks to another), anything else
## is given up.
func _unreached() -> void:
	if (errand == Kind.SELL or errand == Kind.REROLL) and point != Vector2.INF and not _bad_spots.has(point):
		_bad_spots.append(point)
	else:
		_give_up(_key_of(errand, target, card, level))
	_drop_errand()


func _give_up(key: String) -> void:
	_given_up[key] = true

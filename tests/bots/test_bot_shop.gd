extends "res://tests/support/suite.gd"
## Tests for a bot's shopping (bench/bots/bot_shop.gd; run loop RL9b, docs/milestones/run-loop.md,
## "Bots keep up"): each decision a pure function of what its seat sees. A bot takes a drop that fits
## its build, and never races a nearer wizard (it takes the drop only once it waited BOT_TAKE_WAIT);
## it buys the best fit per coin, keeping its reserve, one buy an altar a visit; it merges a pair it
## can pay for, its staffs' cards first; it sells a card of fit 0 only when its bag is full; ties go
## to the lowest number or id. The whole errand, played in a game, is tests/bots/test_bot_shop_run.gd.

const ShopScript := preload("res://bench/bots/bot_shop.gd")

const FEET: Vector2 = Vector2(100.0, 100.0)


## A drop's row as the bot sees it.
static func _drop(number: int, id: StringName, at: Vector2, room: bool = true, spare: bool = true) -> Dictionary:
	return {"number": number, "id": id, "at": at, "level": CardLevels.FIRST, "room": room, "spare": spare}


## An altar item's row as the bot sees it.
static func _item(number: int, altar: int, price: int, id: StringName, kind: StringName = ItemKinds.CARD) -> Dictionary:
	return {"number": number, "altar": altar, "price": price, "kind": kind, "id": id, "at": Vector2.ZERO}


## A small set of cards: a carrier, two elements, a modifier.
static func _cards() -> RewardCards:
	var cards := RewardCards.new()
	cards.ids.assign([&"bolt", &"fire", &"frost", &"homing"])
	cards.kinds.assign([&"carrier", &"element", &"element", &"modifier"])
	cards.complexities = PackedInt32Array([1, 1, 1, 1])
	return cards


func test_a_bot_takes_a_fitting_drop() -> void:
	var fits: Dictionary = {&"fire": 0.0, &"homing": 0.8}
	var drops: Array[Dictionary] = [_drop(4, &"fire", FEET + Vector2(10, 0)), _drop(7, &"homing", FEET + Vector2(40, 0))]
	check_equal(ShopScript.pick_drop(drops, FEET, PackedVector2Array(), {}, fits), 1, "the one that fits its build, though farther")
	drops = [_drop(9, &"fire", FEET), _drop(5, &"fire", FEET + Vector2(30, 0))]
	check_equal(ShopScript.pick_drop(drops, FEET, PackedVector2Array(), {}, fits), 1, "as good: the lowest number")
	drops = [_drop(4, &"homing", FEET, false)]
	check_equal(ShopScript.pick_drop(drops, FEET, PackedVector2Array(), {}, fits), -1, "none it has no room for")


func test_its_bags_last_place_is_kept_for_a_card_that_fits() -> void:
	var fits: Dictionary = {&"fire": 0.0, &"homing": 0.8}
	var drops: Array[Dictionary] = [_drop(4, &"fire", FEET, true, false)]
	check_equal(ShopScript.pick_drop(drops, FEET, PackedVector2Array(), {}, fits), -1, "a card of no fit is left for its last free place")
	drops = [_drop(4, &"homing", FEET, true, false)]
	check_equal(ShopScript.pick_drop(drops, FEET, PackedVector2Array(), {}, fits), 0, "a fitting card takes it")


func test_a_bot_never_races_a_nearer_wizard() -> void:
	var fits: Dictionary = {&"homing": 0.8}
	var at: Vector2 = FEET + Vector2(60, 0)
	var drops: Array[Dictionary] = [_drop(3, &"homing", at)]
	var nearer := PackedVector2Array([at + Vector2(5, 0)])
	check_equal(ShopScript.pick_drop(drops, FEET, nearer, {}, fits), -1, "a wizard nearer the drop: the bot leaves it")
	check_equal(ShopScript.pick_drop(drops, FEET, nearer, {3: ShopScript.BOT_TAKE_WAIT - 0.1}, fits), -1, "still, before the wait is over")
	check_equal(ShopScript.pick_drop(drops, FEET, nearer, {3: ShopScript.BOT_TAKE_WAIT}, fits), 0, "still lying there after the wait: taken")
	var farther := PackedVector2Array([at + Vector2(200, 0)])
	check_equal(ShopScript.pick_drop(drops, FEET, farther, {}, fits), 0, "a wizard farther off: taken at once")


func test_a_bot_buys_the_best_fit_per_coin() -> void:
	var fits: Dictionary = {&"fire": 1.0, &"homing": 0.5, &"frost": 0.0}
	var items: Array[Dictionary] = [_item(10, 1, 26, &"fire"), _item(11, 2, 8, &"homing"), _item(12, 3, 8, &"frost")]
	# fire: 1.0 / 26, homing: 0.5 / 8 (the better buy), frost: no fit.
	check_equal(ShopScript.pick_buy(items, 100, 15, fits, PackedInt32Array(), {}), 1, "the best fit per coin")
	check_equal(ShopScript.pick_buy(items, 100, 15, fits, PackedInt32Array([2]), {}), 0, "one buy an altar a visit: the next best at another")
	check_equal(ShopScript.pick_buy(items, 30, 15, fits, PackedInt32Array([2]), {}), -1, "never past its reserve (26 of 30 leaves under 15)")
	check_equal(ShopScript.pick_buy(items, 41, 15, fits, PackedInt32Array([2]), {}), 0, "its reserve kept, it buys")
	items = [_item(21, 1, 8, &"homing"), _item(20, 2, 8, &"homing")]
	check_equal(ShopScript.pick_buy(items, 100, 15, fits, PackedInt32Array(), {}), 1, "as good: the lowest number")
	items = [_item(10, 1, 8, &"homing"), _item(11, 2, 30, &"ember_ward", ItemKinds.RELIC)]
	check_equal(ShopScript.pick_buy(items, 100, 15, fits, PackedInt32Array(), {}, false), 1, "with its card bag full, no card")
	items = [_item(30, 4, 30, &"ember_ward", ItemKinds.RELIC), _item(31, 4, 10, &"heal", &"potion")]
	check_equal(ShopScript.pick_buy(items, 100, 15, fits, PackedInt32Array(), {}), 0, "a relic is worth something, a potion nothing to a bot")


func test_a_bot_merges_a_pair_its_staffs_card_first() -> void:
	var pairs: Array[Dictionary] = [
		{"id": &"bolt", "from": 1, "price": 15},
		{"id": &"hammer", "from": 1, "price": 15},
		{"id": &"whip", "from": 2, "price": 40},
	]
	var on_staffs: Array[StringName] = [&"hammer", &"whip"]
	check_equal(ShopScript.pick_merge(pairs, 20, on_staffs, {}), 1, "the card on its staffs it can pay for first")
	check_equal(ShopScript.pick_merge(pairs, 50, on_staffs, {}), 1, "a staff's card, then the lowest id")
	check_equal(ShopScript.pick_merge(pairs, 20, [] as Array[StringName], {}), 0, "none on its staffs: the lowest id")
	check_equal(ShopScript.pick_merge(pairs, 10, on_staffs, {}), -1, "none it cannot pay for")


func test_a_bot_sells_a_useless_card_only_when_its_bag_is_full() -> void:
	var cards: RewardCards = _cards()
	# Its build: a bolt and a fire on its staffs, a homing and a second fire in its bag. Each fits with
	# its own copy counted out: the homing is a modifier its carrier is short of, the fire a copy held.
	var held: Array[StringName] = [&"bolt", &"fire", &"homing", &"fire"]
	var bag: Array[ItemStack] = [ItemStack.card(&"homing"), ItemStack.card(&"fire")]
	check_equal(ShopScript.pick_sale(bag, true, cards, held, {}), -1, "every card fits something: nothing sold")
	# Now the fire in its bag is its only one, and no element: of fit 0 once counted out.
	held = [&"bolt", &"homing", &"homing", &"homing", &"homing", &"fire"]
	bag = [ItemStack.card(&"homing"), ItemStack.card(&"fire")]
	check_equal(ShopScript.pick_sale(bag, true, cards, held, {}), 1, "the card of fit 0 for its build")
	check_equal(ShopScript.pick_sale(bag, false, cards, held, {}), -1, "never while the bag has room")


func test_a_fit_is_its_builds_and_a_copy_held_counts() -> void:
	var cards: RewardCards = _cards()
	var fits: Dictionary = ShopScript.fits_of(cards, [&"bolt", &"fire"] as Array[StringName])
	check(float(fits[&"fire"]) > float(fits[&"frost"]), "an element it holds fits better than one it does not")
	check(float(fits[&"homing"]) > 0.0, "a carrier short of modifiers wants one")
	check(float(fits[&"bolt"]) > 0.0, "a copy held counts (toward a merge)")


## The owner, on #1143: a bot rerolls a shop's altar when nothing there fits its build, keeping its
## reserve, at most once an altar a visit.
func test_a_bot_rerolls_an_altar_only_when_nothing_there_fits() -> void:
	var fits: Dictionary = {&"fire": 0.0, &"frost": 0.0, &"homing": 0.5}
	var altars := PackedInt32Array([1, 2])
	var none_fit: Array[Dictionary] = [_item(10, 1, 8, &"fire"), _item(11, 1, 8, &"frost"), _item(12, 2, 8, &"homing")]
	check_equal(ShopScript.pick_reroll(none_fit, altars, 50, 15, fits, 1, 0, PackedInt32Array(), PackedInt32Array(), {}), 1, "the altar where nothing fits")
	var one_fits: Array[Dictionary] = [_item(10, 1, 8, &"fire"), _item(11, 1, 8, &"homing")]
	check_equal(ShopScript.pick_reroll(one_fits, PackedInt32Array([1]), 50, 15, fits, 1, 0, PackedInt32Array(), PackedInt32Array(), {}), -1, "not where something fits")
	check_equal(ShopScript.pick_reroll(one_fits, PackedInt32Array([1]), 20, 15, fits, 1, 0, PackedInt32Array(), PackedInt32Array(), {}), 1, "what fits but is past its reserve counts as nothing")
	check_equal(ShopScript.pick_reroll(none_fit, altars, 50, 15, fits, 1, 0, PackedInt32Array([1]), PackedInt32Array(), {}), -1, "once an altar a visit (altar 2's homing fits)")
	check_equal(ShopScript.pick_reroll(none_fit, altars, 50, 15, fits, 0, 0, PackedInt32Array(), PackedInt32Array(), {}), -1, "never without a reroll to spend")
	check_equal(ShopScript.pick_reroll(none_fit, altars, 20, 15, fits, 1, 10, PackedInt32Array(), PackedInt32Array(), {}), -1, "never when its price would break its reserve")
	check_equal(ShopScript.pick_reroll(none_fit, altars, 14, 15, fits, 1, 0, PackedInt32Array(), PackedInt32Array(), {}), -1, "never below its reserve")
	check_equal(ShopScript.pick_reroll(none_fit, altars, 50, 15, fits, 1, 0, PackedInt32Array(), PackedInt32Array([1]), {}), -1, "not an altar it bought at")
	check_equal(ShopScript.pick_reroll(one_fits, PackedInt32Array([1]), 50, 15, fits, 1, 0, PackedInt32Array(), PackedInt32Array(), {}, false), 1, "a fitting card with no room for it counts as nothing")
	check_equal(ShopScript.pick_reroll(one_fits, PackedInt32Array([1]), 50, 15, fits, 1, 0, PackedInt32Array(), PackedInt32Array(), {ShopScript._key_of(ShopScript.Kind.BUY, 11, &"", CardLevels.FIRST): true}), 1, "a fitting ware it gave up on counts as nothing")
	check_equal(ShopScript.pick_reroll(none_fit, PackedInt32Array([7, 1]), 50, 15, fits, 1, 0, PackedInt32Array(), PackedInt32Array(), {}), 1, "never an altar standing empty")
	var relic: Array[Dictionary] = [_item(20, 1, 30, &"ember_ward", ItemKinds.RELIC)]
	check_equal(ShopScript.pick_reroll(relic, PackedInt32Array([1]), 50, 15, fits, 1, 0, PackedInt32Array(), PackedInt32Array(), {}), -1, "a relic it can pay for fits")


func test_a_bot_walks_over_runedust_and_blueprints() -> void:
	var area := Rect2(Vector2.ZERO, Vector2(400.0, 300.0))
	var lying: Dictionary[int, Vector2] = {}
	check_equal(ShopScript.pick_pickup(lying, area, FEET, {}), -1, "nothing lying, nothing to gather")
	var pile: int = ShopScript.pickup_key(false, 3)
	var sheet: int = ShopScript.pickup_key(true, 3)
	check(pile != sheet, "a pile and a sheet of one number are two pickups")
	lying[pile] = FEET + Vector2(80.0, 0.0)
	lying[sheet] = FEET + Vector2(20.0, 0.0)
	lying[ShopScript.pickup_key(false, 9)] = Vector2(900.0, 100.0)
	check_equal(ShopScript.pick_pickup(lying, area, FEET, {}), sheet, "the nearest in its room first")
	lying.erase(sheet)
	check_equal(ShopScript.pick_pickup(lying, area, FEET, {}), pile, "then the next; never one outside its room")
	var given_up: Dictionary = {ShopScript._key_of(ShopScript.Kind.GATHER, pile, &"", CardLevels.FIRST): true}
	check_equal(ShopScript.pick_pickup(lying, area, FEET, given_up), -1, "one it could not reach is given up")


func test_a_bot_stops_at_a_pool_only_hurt_and_while_it_holds_healing() -> void:
	check(ShopScript.wants_pool(0.4, 100.0), "hurt, by a pool with healing left")
	check(not ShopScript.wants_pool(1.0, 100.0), "whole: it walks on")
	check(not ShopScript.wants_pool(0.4, 0.0), "a dry pool is no use")

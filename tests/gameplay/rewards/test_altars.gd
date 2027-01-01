extends "res://tests/support/suite.gd"
## Tests for the shops' altars (docs/milestones/run-loop.md, RL4, "Altars: buying toward a build"; the
## owner, 2026-12-02): a shop's spots dealt to the altars of its table (`ShelfAltar`), each altar's
## items of its type (every item at a carrier altar a carrier...), an element altar's first item its
## element and its element leaning toward the party's; cards priced by complexity, times
## `price_scale`; selling (`card_sell_requested`): a fifth of the price into the seller's own stack,
## the copy gone, from the bag or a staff, refused out of reach or without the card, nothing changed;
## an altar's reward reroll (`altar_reroll_requested`): one spent, the altar stocked anew, the first
## seat in a tick, refused with none held or out of reach, nothing spent; the same seed the same
## altars, and through a snapshot.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
## Where a test shop's reroll sign stands: out of every wizard's reach.
const FAR: Vector2 = Vector2(0, 4000)
const BAG: StringName = &"currency"
const CARDS: StringName = &"cards"
## A whole shop's spots (the crypt's shop has ten: every altar of content/rewards/shelf.tres).
const SHOP_SPOTS: PackedVector2Array = [Vector2(0, 0), Vector2(32, 0), Vector2(64, 0), Vector2(96, 0), Vector2(128, 0), Vector2(160, 0), Vector2(192, 0), Vector2(224, 0), Vector2(256, 0), Vector2(288, 0)]
const STAFF_ALTAR: String = "Staff, sigil and relic altar"

var _world: Fixture
var _rewards: RewardsScript
var _sold: Array = []
var _sell_refused: Array = []
var _rerolled: Array = []
var _reroll_refused: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = _make(7)
	_sold.clear()
	_sell_refused.clear()
	_rerolled.clear()
	_reroll_refused.clear()
	_world.bus.card_sold.connect(func(player: int, card: StringName, coins: int) -> void: _sold.append([player, card, coins]))
	_world.bus.card_sell_refused.connect(func(player: int, reason: StringName) -> void: _sell_refused.append([player, reason]))
	_world.bus.altar_rerolled.connect(func(altar: int) -> void: _rerolled.append(altar))
	_world.bus.altar_reroll_refused.connect(func(player: int, reason: StringName) -> void: _reroll_refused.append([player, reason]))


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


func _make(seed: int) -> RewardsScript:
	var made := RewardsScript.new()
	made.events = _world.bus
	made.actors = _world.table
	made.projectiles = _world.projectiles
	made.spells = _world.spells
	made.registry = _world.registry
	made.sim = Sim.seeded(seed)
	root.add_child(made)
	return made


func _tick() -> void:
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)


func _open_shop(room: int, spots: PackedVector2Array = SHOP_SPOTS) -> void:
	_world.bus.special_room_opened.emit(room, RoomKind.FILL_SHOP, &"shelf", Rect2(), spots, FAR)


## Every seat's starting coins and reward rerolls (a run's rules), taken at the next tick.
func _fund(coins: int, rerolls: int = 0) -> void:
	_world.bus.run_stats_ruled.emit([StatChange.make(&"start_coins", float(coins)), StatChange.make(&"start_reward_rerolls", float(rerolls), StatChange.How.SET)] as Array[StatChange])
	_tick()


## The altar of the shop titled `title`'s view (`Rewards.altars_view`), the last stocked.
func _altar(title: String) -> Dictionary:
	var found: Dictionary = {}
	for altar: Dictionary in _rewards.altars_view():
		if String(altar["title"]) == title or (title == "element" and StringName(altar["element"]) != &""):
			found = altar
	return found


## The items on altar `number`, as [kind, id] rows.
func _items_of(number: int) -> Array:
	var out: Array = []
	for item: Dictionary in _rewards.shelf():
		if int(item["altar"]) == number:
			out.append([(item["choice"] as Dictionary)["kind"], (item["choice"] as Dictionary)["id"]])
	return out


## `body`'s card bag emptied (a test wizard starts with every card), its staffs' slots too.
func _empty_cards(body: Actor) -> void:
	for number: int in body.inventory.numbers():
		body.inventory.set_cards(number, [] as Array[StringName])
	for stack: ItemStack in body.inventory.stacks_in(CARDS):
		body.inventory.take(CARDS, stack.id, stack.count)


func _kind_of(card: StringName) -> StringName:
	var data := _world.registry.get_resource(&"spells", card) as SpellComponent
	return data.kind() if data != null else &""


func _complexity_of(card: StringName) -> int:
	return int(_world.registry.get_resource(&"spells", card).get(&"complexity"))


func test_each_altar_sells_its_type() -> void:
	var wanted: Dictionary = {"Carrier altar": [&"carrier"], "Modifier altar": [&"modifier", &"trigger", &"multicast", &"copy"]}
	for room in 24:
		_open_shop(room)
	var altars: Array[Dictionary] = _rewards.altars_view()
	check_equal(altars.size(), 24 * 5, "five altars a shop of ten spots")
	for altar: Dictionary in altars:
		var title: String = altar["title"]
		var items: Array = _items_of(int(altar["number"]))
		check_equal(items.size(), (altar["spots"] as PackedVector2Array).size(), "%s: an item a spot" % title)
		for row: Array in items:
			if wanted.has(title):
				check(row[0] == ItemKinds.CARD and (wanted[title] as Array).has(_kind_of(row[1])), "%s sells %s only (got %s)" % [title, wanted[title], row])
			elif title == STAFF_ALTAR:
				check(row[0] == ItemKinds.SIGIL or row[0] == ItemKinds.STAFF or row[0] == ItemKinds.RELIC, "the staff, sigil and relic altar sells sigils, staffs and relics (got %s)" % [row])
			elif title == "General altar":
				check(row[0] == ItemKinds.POTION or row[0] == ItemKinds.REROLL, "the general altar sells potions and the reward reroll (got %s)" % [row])
			else:
				check(StringName(altar["element"]) != &"" and row[0] == ItemKinds.CARD and _kind_of(row[1]) == &"element", "an element altar sells elements (got %s)" % [row])
		if title == STAFF_ALTAR:
			check_equal(items[0][0], ItemKinds.SIGIL, "its first item a sigil: every shop has one (RL5b)")
		if StringName(altar["element"]) != &"":
			check_equal(items[0], [ItemKinds.CARD, altar["element"]], "an element altar's first item is its element")
			check(title.ends_with(" altar") and title != "Element altar", "an element altar is named for its element (%s)" % title)


func test_a_shop_with_fewer_spots_leaves_the_last_altars_out() -> void:
	_open_shop(3, PackedVector2Array([Vector2(0, 0), Vector2(32, 0), Vector2(64, 0)]))
	var altars: Array[Dictionary] = _rewards.altars_view()
	check_equal(altars.size(), 2, "the carrier altar's two spots, then the modifier altar's one")
	check_equal((altars[1]["spots"] as PackedVector2Array).size(), 1, "the last takes what is left")
	check_equal(_rewards.shelf().size(), 3, "an item a spot")


func test_cards_are_priced_by_complexity_and_the_players_scale() -> void:
	_world.wizard(0, Vector2(-400, 0))
	_open_shop(2)
	var cards: int = 0
	for item: Dictionary in _rewards.shelf():
		var choice: Dictionary = item["choice"]
		if choice["kind"] == ItemKinds.CARD:
			cards += 1
			check_equal(int(item["price"]), Altars.card_price(_complexity_of(choice["id"])), "%s costs its complexity's price" % choice["id"])
	check(cards >= 6, "the card altars hold cards (%d)" % cards)
	check_equal([Altars.card_price(1), Altars.card_price(2), Altars.card_price(3), Altars.card_price(4), Altars.card_price(9)], [8, 12, 18, 26, 26], "a deeper card costs more")
	var item: Dictionary = _rewards.shelf()[0]
	_world.bus.run_stats_ruled.emit([StatChange.make(&"price_scale", 0.5, StatChange.How.TIMES)] as Array[StatChange])
	check_equal(_rewards.price_for(0, item["number"]), maxi(roundi(float(item["price"]) * 0.5), 1), "times the player's price_scale")


func test_a_sale_gives_a_fifth_to_the_sellers_own_stack_and_the_card_is_gone() -> void:
	var one: Actor = _world.wizard(0, Vector2(-400, 0))
	var two: Actor = _world.wizard(1, Vector2(-400, 60))
	_fund(0)
	_open_shop(2)
	_empty_cards(one)
	one.inventory.add(ItemStack.card(&"bolt", 2))
	var price: int = _rewards.sell_price_for(0, &"bolt")
	check_equal(price, maxi(Altars.card_price(_complexity_of(&"bolt")) / 5, 1), "a fifth of its altar price, at least 1")
	check_equal(Altars.sell_price(1, 1.0), 1, "an 8-coin card sells for 1")
	check_equal(Altars.sell_price(4, 1.0), 5, "a 26-coin card for 5")
	check(Altars.sell_price(1, 1.0) < Altars.sign_price(0), "a sale never pays for a reroll by itself")
	_world.bus.card_sell_requested.emit(0, &"bolt", 1)
	_tick()
	check_equal(_sell_refused, [[0, Altars.REFUSED_REACH]], "out of an altar's reach: refused")
	check_equal(one.inventory.count_of(CARDS, &"bolt"), 2, "nothing sold")
	_sell_refused.clear()
	Actor.set_local_place_of(one, SHOP_SPOTS[1] + Vector2(4, 0))
	_tick()
	_world.bus.card_sell_requested.emit(0, &"bolt", 1)
	_tick()
	check_equal(_sold, [[0, &"bolt", price]], "sold")
	check_equal(one.inventory.count_of(CARDS, &"bolt"), 1, "one copy gone")
	check_equal([_rewards.coins_of(0), _rewards.coins_of(1)], [price, 0], "the coins into the seller's own stack only")
	var shelf: int = _rewards.shelf().size()
	check_equal(shelf, SHOP_SPOTS.size(), "a sold card is never put on the shelf")
	_world.bus.card_sell_requested.emit(0, &"no_such_card", 1)
	_world.bus.card_sell_requested.emit(0, &"bolt", 2)
	_tick()
	check_equal(_sell_refused, [[0, Altars.REFUSED_NO_CARD], [0, Altars.REFUSED_NO_CARD]], "a card it holds none of, and a level it has none of, refused")
	check_equal(_rewards.coins_of(0), price, "nothing more paid")
	two.free()


func test_a_card_on_a_staff_sells_from_its_slot() -> void:
	var one: Actor = _world.wizard(0, Vector2(SHOP_SPOTS[0]))
	_fund(0)
	_open_shop(2)
	_empty_cards(one)
	one.inventory.add(ItemStack.card(&"bolt"))
	var number: int = one.inventory.numbers()[0]
	check(one.inventory.set_card(number, 0, &"bolt") == Inventory.Refusal.NONE, "put on the staff")
	check_equal(one.inventory.count_of(CARDS, &"bolt"), 0, "none left in the bag")
	_tick()
	_world.bus.card_sell_requested.emit(0, &"bolt", 1)
	_tick()
	check_equal(_sold.size(), 1, "sold from its slot")
	check(not one.inventory.cards_of(number).has(&"bolt"), "its slot empty")
	check_equal(one.inventory.count_of(CARDS, &"bolt"), 0, "and not back in the bag")
	check_equal(_rewards.coins_of(0), _rewards.sell_price_for(0, &"bolt"), "paid")


func test_a_reward_reroll_refreshes_an_altar_for_the_first_seat_in_a_tick() -> void:
	var one: Actor = _world.wizard(0, Vector2(-400, 0))
	var two: Actor = _world.wizard(1, Vector2(-400, 60))
	_fund(0, 2)
	_open_shop(2)
	var altar: Dictionary = _altar("Carrier altar")
	var number: int = altar["number"]
	var before: Array = _items_of(number)
	var others: Array = []
	for item: Dictionary in _rewards.shelf():
		if int(item["altar"]) != number:
			others.append(item["number"])
	_world.bus.altar_reroll_requested.emit(0, number)
	_tick()
	check_equal(_reroll_refused, [[0, Altars.REFUSED_REACH]], "out of reach: refused")
	check_equal(one.inventory.count_of(BAG, RerollBase.REWARD), 2, "nothing spent")
	_reroll_refused.clear()
	var spot: Vector2 = (altar["spots"] as PackedVector2Array)[0]
	Actor.set_local_place_of(one, spot)
	Actor.set_local_place_of(two, spot)
	_tick()
	_world.bus.altar_reroll_requested.emit(0, number)
	_world.bus.altar_reroll_requested.emit(1, number)
	_tick()
	check_equal(_rerolled, [number], "rerolled once")
	check_equal(_reroll_refused, [[1, Altars.REFUSED_TAKEN]], "the second seat in the same tick is refused")
	check_equal([one.inventory.count_of(BAG, RerollBase.REWARD), two.inventory.count_of(BAG, RerollBase.REWARD)], [1, 2], "only the first spends one")
	var after: Array = _items_of(number)
	check_equal(after.size(), before.size(), "every spot stocked")
	for row: Array in after:
		check(not before.has(row), "new items, not what it held (%s)" % [row])
		check(_kind_of(row[1]) == &"carrier", "still its type")
	var still: Array = []
	for item: Dictionary in _rewards.shelf():
		if int(item["altar"]) != number:
			still.append(item["number"])
	check_equal(still, others, "the other altars keep their items")
	# An item's number names its altar too; a seat with none left is refused.
	_reroll_refused.clear()
	_world.bus.altar_reroll_requested.emit(0, int(_rewards.shelf()[0]["number"]) if int(_rewards.shelf()[0]["altar"]) == number else number)
	_tick()
	_world.bus.altar_reroll_requested.emit(0, number)
	_tick()
	check_equal(_reroll_refused, [[0, Altars.REFUSED_NO_REROLL]], "none left: refused")
	check_equal(one.inventory.count_of(BAG, RerollBase.REWARD), 0, "the second one spent on the item's altar")


func test_selling_and_rerolling_work_at_an_altar_bought_empty() -> void:
	var one: Actor = _world.wizard(0, Vector2(-400, 0))
	_fund(200, 1)
	_open_shop(2)
	var altar: Dictionary = _altar(STAFF_ALTAR)
	var spot: Vector2 = (altar["spots"] as PackedVector2Array)[0]
	var near: Array = []
	_world.bus.shelf_near_changed.connect(func(seat: int, item: int, _at: Vector2, view: Dictionary) -> void:
		if seat == 0:
			near.append([item, view]))
	Actor.set_local_place_of(one, spot)
	_tick()
	var item: int = near.back()[0]
	check_equal(int((near.back()[1] as Dictionary)["altar"]), int(altar["number"]), "an altar's item says its altar")
	_world.bus.shelf_buy_requested.emit(0, item)
	_tick()
	var view: Dictionary = near.back()[1]
	check_equal(near.back()[0], int(altar["number"]), "its spot empty: the altar itself in reach")
	check_equal(view["kind"], RewardsScript.ALTAR_KIND, "a spot standing empty")
	check_equal(view["name"], STAFF_ALTAR, "named for its altar")
	var more: Array = view["more"]
	check(more.size() >= 1 and more[0]["what"] == RewardsScript.MORE_REROLL, "a reward reroll of the altar offered while one is held")
	one.inventory.add(ItemStack.card(&"bolt"))
	_tick()
	more = (near.back()[1] as Dictionary)["more"]
	var sells: Array = more.filter(func(entry: Dictionary) -> bool: return entry["what"] == RewardsScript.MORE_SELL and entry["id"] == &"bolt")
	check_equal(sells.size(), 1, "a card taken into the bag is offered for sale at once")
	check_equal(int(sells[0]["coins"]), _rewards.sell_price_for(0, &"bolt"), "with what it sells for")
	_world.bus.card_sell_requested.emit(0, &"bolt", 1)
	_world.bus.altar_reroll_requested.emit(0, int(altar["number"]))
	_tick()
	check_equal(_sold.size(), 1, "sold at the empty spot")
	check_equal(_rerolled, [int(altar["number"])], "rerolled from the empty spot: stocked again")
	check_equal(_items_of(int(altar["number"])).size(), (altar["spots"] as PackedVector2Array).size(), "its spots hold items again")


func test_the_element_altar_leans_toward_the_partys_element() -> void:
	var counts: Dictionary = {}
	var shops: int = 200
	var body: Actor = _world.wizard(0, Vector2(-400, 0))
	_empty_cards(body)
	body.inventory.add(ItemStack.card(&"frost", 6))
	_tick()
	for room in shops:
		_open_shop(room)
	for altar: Dictionary in _rewards.altars_view():
		var element: StringName = altar["element"]
		if element != &"":
			counts[element] = int(counts.get(element, 0)) + 1
	var elements: int = 0
	for card: Resource in _world.registry.get_all(&"spells"):
		if card is SpellComponent and (card as SpellComponent).kind() == &"element":
			elements += 1
	check(float(counts.get(&"frost", 0)) > 1.4 * float(shops) / float(elements), "the party's frost comes up more than its even share (%s of %d, %d elements)" % [counts.get(&"frost", 0), shops, elements])


func test_the_same_seed_stocks_and_rerolls_the_same_and_through_a_snapshot() -> void:
	var one: Actor = _world.wizard(0, Vector2(-400, 0))
	_fund(0, 6)
	_open_shop(2)
	var altar: int = int(_altar("Modifier altar")["number"])
	Actor.set_local_place_of(one, SHOP_SPOTS[2])
	_tick()
	var areas: Dictionary = {"Rewards": _rewards, "Actors": _world.table}
	var snapshot: Snapshot = Snapshot.take(areas)
	var seen: Array = []
	for i in 2:
		_world.bus.altar_reroll_requested.emit(0, altar)
		_tick()
		seen.append(_items_of(altar))
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	_rewards.rebuild_derived()
	var again: Array = []
	for i in 2:
		_world.bus.altar_reroll_requested.emit(0, altar)
		_tick()
		again.append(_items_of(altar))
	check_equal(again, seen, "the rerolls after the restore are the same")


func test_two_areas_of_one_seed_stock_one_shop_the_same() -> void:
	var other: RewardsScript = _make(7)
	_open_shop(5)
	check(not other.shelf().is_empty(), "both stocked it")
	check_equal(_rows(other.shelf()), _rows(_rewards.shelf()), "the same items and prices")
	check_equal(other.altars_view(), _rewards.altars_view(), "the same altars and elements")
	other.free()


static func _rows(shelf: Array[Dictionary]) -> Array:
	var out: Array = []
	for item: Dictionary in shelf:
		out.append([item["altar"], (item["choice"] as Dictionary)["kind"], (item["choice"] as Dictionary)["id"], item["price"]])
	return out


## The review's: a sale whose coins do not fit is refused before the card goes (nothing changed), and
## a refused altar reroll leaves the roll count as it was.
func test_a_refused_sale_or_reroll_changes_nothing() -> void:
	var one: Actor = _world.wizard(0, Vector2(SHOP_SPOTS[0]))
	_fund(0, 0)
	_open_shop(2)
	_empty_cards(one)
	one.inventory.add(ItemStack.card(&"bolt"))
	var number: int = one.inventory.numbers()[0]
	one.inventory.add(ItemStack.card(&"leap"))
	one.inventory.set_card(number, 0, &"leap")
	one.inventory.set_capacity(BAG, one.inventory.copies(BAG))
	_tick()
	_world.bus.card_sell_requested.emit(0, &"bolt", 1)
	_world.bus.card_sell_requested.emit(0, &"leap", 1)
	_tick()
	check_equal(_sell_refused, [[0, Altars.REFUSED_NO_ROOM], [0, Altars.REFUSED_NO_ROOM]], "no room for the coins: refused")
	check_equal(one.inventory.count_of(CARDS, &"bolt"), 1, "the card kept")
	check(one.inventory.cards_of(number).has(&"leap"), "the staff's card kept in its slot")
	check(_sold.is_empty(), "nothing sold")
	var rolls: PackedInt32Array = _rewards.altars.shop_rolls.duplicate()
	_world.bus.altar_reroll_requested.emit(0, int(_altar("Carrier altar")["number"]))
	_tick()
	check_equal(_reroll_refused, [[0, Altars.REFUSED_NO_REROLL]], "no reward reroll: refused")
	check_equal(_rewards.altars.shop_rolls, rolls, "and no roll counted")


## The owner, 2026-12-03: an element altar keeps its identity: after a reward reroll (and the sign's)
## its own element's card is first again, the rest other elements it did not hold.
func test_an_element_altar_rerolled_keeps_its_element_first() -> void:
	var one: Actor = _world.wizard(0, Vector2(-400, 0))
	_fund(200, 3)
	_open_shop(2)
	var altar: Dictionary = _altar("element")
	var number: int = altar["number"]
	var element: StringName = altar["element"]
	check(element != &"", "the shop has an element altar")
	var before: Array = _items_of(number)
	check_equal(before[0], [ItemKinds.CARD, element], "its element first as it opens")
	Actor.set_local_place_of(one, (altar["spots"] as PackedVector2Array)[0])
	_tick()
	for i in 2:
		_world.bus.altar_reroll_requested.emit(0, number)
		_tick()
		var after: Array = _items_of(number)
		check_equal(_rerolled.size(), i + 1, "rerolled")
		check_equal(after.size(), (altar["spots"] as PackedVector2Array).size(), "every spot stocked")
		check_equal(after[0], [ItemKinds.CARD, element], "its element first again after reroll %d" % (i + 1))
		for row: Array in after.slice(1):
			check(_kind_of(row[1]) == &"element" and row[1] != element, "the rest other elements (%s)" % [row])
			check(not before.has(row), "new ones, not what it held (%s)" % [row])
		before = after
	check_equal(_rewards.altars_view().filter(func(view: Dictionary) -> bool: return int(view["number"]) == number)[0]["title"], altar["title"], "still named for its element")


## Card levels (run loop RL6a): a card of a higher level costs what merging it would (two of the level
## below and the merge's price), sells for a fifth of that, and a line of a level 2 card stocks an altar
## with one, priced by its level, shown as one (a tier up) and bought as one.
func test_a_cards_level_prices_it_at_an_altar_and_in_a_sale() -> void:
	check_equal([Altars.card_price(1, 1), Altars.card_price(1, 2), Altars.card_price(1, 3)], [8, 31, 102], "a level up costs two of the level below and the merge's price (15, then 40)")
	check_equal(Altars.card_price(4, 2), 2 * 26 + 15, "for any complexity")
	check_equal(Altars.card_price(1, 9), Altars.card_price(1, 3), "past the top: the top's")
	check_equal(Altars.sell_price(1, 1.0, 2), 31 / 5, "a sale a fifth of its level's price")
	var table := RewardTable.new()
	table.id = &"levelled"
	var line := RewardEntry.make(ItemKinds.CARD, &"bolt")
	line.level = 2
	table.entries = [line] as Array[RewardEntry]
	check(line.problems("a level 2 bolt").is_empty(), "a card line of level 2 is a line")
	var potion := RewardEntry.make(ItemKinds.POTION, &"healing")
	potion.level = 2
	check(not potion.problems("a potion").is_empty(), "a level on any other line is not")
	check(_world.registry.add(&"rewards", table), "the table given")
	var one: Actor = _world.wizard(0, Vector2(-400, 0))
	_fund(200)
	_world.bus.special_room_opened.emit(2, RoomKind.FILL_SHOP, &"levelled", Rect2(), PackedVector2Array([Vector2(0, 0)]), FAR)
	var shelf: Array[Dictionary] = _rewards.shelf()
	check_equal(shelf.size(), 1, "the altar holds the bolt")
	if shelf.size() != 1:
		return
	var choice: Dictionary = shelf[0]["choice"]
	check_equal([choice["id"], choice["level"]], [&"bolt", 2], "a level 2 bolt")
	check_equal(int(shelf[0]["price"]), Altars.card_price(_complexity_of(&"bolt"), 2), "priced by its level")
	check_equal(String(choice["name"]).ends_with("level 2"), true, "named with its level")
	check_equal(int(choice["tier"]), LootTier.of_item(ItemKinds.CARD, &"bolt", _world.registry, _world.spells, 2), "its tier a step up")
	_empty_cards(one)
	Actor.set_local_place_of(one, Vector2(0, 0))
	_tick()
	_world.bus.shelf_buy_requested.emit(0, int(shelf[0]["number"]))
	_tick()
	check_equal([one.inventory.count_of(CARDS, &"bolt", 2), one.inventory.count_of(CARDS, &"bolt", 1)], [1, 0], "bought as a level 2 bolt")
	check_equal(_rewards.coins_of(0), 200 - Altars.card_price(_complexity_of(&"bolt"), 2), "for its level's price")
	one.inventory.add(ItemStack.card(&"bolt"))
	var more: Array = _rewards.call(&"_more_of", 0)
	var sells: Array = more.filter(func(entry: Dictionary) -> bool: return entry["what"] == RewardsScript.MORE_SELL and entry["id"] == &"bolt")
	check_equal(sells.size(), 2, "each level held its own sale")
	check_equal([int(sells[0]["level"]), int(sells[1]["level"])], [2, 1], "the bag's stacks in order: the bought one first")
	check_equal([int(sells[0]["coins"]), int(sells[1]["coins"])], [_rewards.sell_price_for(0, &"bolt", 2), _rewards.sell_price_for(0, &"bolt", 1)], "each for its level's price")
	var coins: int = _rewards.coins_of(0)
	_world.bus.card_sell_requested.emit(0, &"bolt", 2)
	_tick()
	check_equal(_sold.back(), [0, &"bolt", _rewards.sell_price_for(0, &"bolt", 2)], "a level 2 bolt sold for its level's fifth")
	check_equal([one.inventory.count_of(CARDS, &"bolt", 2), one.inventory.count_of(CARDS, &"bolt", 1)], [0, 1], "that copy gone, the level 1 one kept")
	check_equal(_rewards.coins_of(0), coins + _rewards.sell_price_for(0, &"bolt", 2), "paid")
	_world.bus.card_sell_requested.emit(0, &"bolt", 3)
	_tick()
	check_equal(_sell_refused.back(), [0, Altars.REFUSED_NO_CARD], "a level it holds none of: refused")


## Each shop counts its own rolls (2026-12-11, #1259): keyed by its room as before and counted by its
## own counters, so a shop's stock is the same whether another shop was stocked before it or not, and
## a reroll at one shop counts on that shop alone.
func test_each_shop_counts_its_own_rolls_and_shifts_no_other() -> void:
	var registry: Node = root.get_node("Registry")
	var content: RunContent = registry.call(&"run_content")
	var table := registry.call(&"get_resource", RewardsScript.TABLES, &"shelf") as RewardTable
	var shop_room: int = 7
	var other_room: int = 23
	var alone := Altars.new()
	alone.stock(shop_room, &"shelf", table, SHOP_SPOTS, Vector2.ZERO, Sim.seeded(5), content.cards, PackedFloat64Array(), registry)
	var after_other := Altars.new()
	var sim: Sim = Sim.seeded(5)
	after_other.stock(other_room, &"shelf", table, SHOP_SPOTS, Vector2.ZERO, sim, content.cards, PackedFloat64Array(), registry)
	after_other.stock(shop_room, &"shelf", table, SHOP_SPOTS, Vector2.ZERO, sim, content.cards, PackedFloat64Array(), registry)
	check_equal(_stock_of(after_other, shop_room), _stock_of(alone, shop_room), "a shop's stock is the same with another stocked before it")
	check_equal(after_other.shop_rolls[after_other.shop_of(shop_room)], alone.shop_rolls[alone.shop_of(shop_room)], "counted by its own counters")
	var before: PackedInt32Array = after_other.shop_rolls.duplicate()
	after_other.reroll_altar(after_other.altar_rooms.find(other_room), table, sim, content.cards, PackedFloat64Array(), registry)
	check_equal(after_other.shop_rolls[after_other.shop_of(shop_room)], before[after_other.shop_of(shop_room)], "a reroll at the other shop never counts on this one")
	check_equal(after_other.shop_rolls[after_other.shop_of(other_room)], before[after_other.shop_of(other_room)] + 1, "it counts on its own")


## The items of room `room`'s shop in `altars`: each one's kind, id, count and price, in order.
func _stock_of(altars: Altars, room: int) -> Array:
	var out: Array = []
	for at in altars.item_numbers.size():
		if altars.item_rooms[at] == room:
			out.append([altars.item_kinds[at], altars.item_ids[at], altars.item_counts[at], altars.item_prices[at]])
	return out

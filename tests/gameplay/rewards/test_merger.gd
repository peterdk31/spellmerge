extends "res://tests/support/suite.gd"
## Tests for the Spellmerger (docs/milestones/run-loop.md, RL6b, "Card levels and the Spellmerger"):
## a merge (`card_merge_requested`) takes two copies of a card at a level and the coins (15 to level 2,
## 40 to level 3, times `price_scale`) and gives one copy a level up where the higher-placed copy was
## (a staff's slot keeps its place); refused without coins, copies or reach, or at the top, nothing
## changed; four players merge in one tick; the stone in reach says what may be merged there
## (`merger_near_changed`), and is said again after a restore.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const COINS: StringName = &"currency"
const CARDS: StringName = &"cards"
## Where the test's Spellmerger's stone stands, and a place out of its reach.
const STONE: Vector2 = Vector2(0, 0)
const FAR: Vector2 = Vector2(-400, 0)

var _world: Fixture
var _rewards: RewardsScript
var _merged: Array = []
var _refused: Array = []
var _near: Dictionary = {}
var _shown: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(3)
	root.add_child(_rewards)
	_merged.clear()
	_refused.clear()
	_near.clear()
	_shown.clear()
	_world.bus.card_merged.connect(func(player: int, card: StringName, level: int, coins: int, at: Vector2) -> void: _merged.append([player, card, level, coins, at]))
	_world.bus.card_merge_refused.connect(func(player: int, reason: StringName) -> void: _refused.append([player, reason]))
	_world.bus.merger_near_changed.connect(func(player: int, near: bool, _at: Vector2, pairs: Array[Dictionary]) -> void: _near[player] = [near, pairs])
	_world.bus.merger_shown.connect(func(room: int, at: Vector2, shown: bool) -> void: _shown.append([room, at, shown]))


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


func _tick() -> void:
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)


func _open_merger(room: int = 5, at: Vector2 = STONE) -> void:
	_world.bus.special_room_opened.emit(room, RoomKind.FILL_MERGER, &"", Rect2(), PackedVector2Array(), at)


## Every seat's starting coins (a run's rules), taken at the next tick.
func _fund(coins: int) -> void:
	_world.bus.run_stats_ruled.emit([StatChange.make(&"start_coins", float(coins))] as Array[StatChange])
	_tick()


## `body`'s card bag emptied (a test wizard starts with every card), its staffs' slots too.
func _empty_cards(body: Actor) -> void:
	for number: int in body.inventory.numbers():
		body.inventory.set_cards(number, [] as Array[StringName])
	for stack: ItemStack in body.inventory.stacks_in(CARDS):
		body.inventory.take(CARDS, stack.id, stack.count, stack.level)


func _coins(body: Actor) -> int:
	return body.inventory.count_of(COINS, CoinBase.ID)


func _merge(seat: int, card: StringName, level: int) -> void:
	_world.bus.card_merge_requested.emit(seat, card, level)
	_tick()


func test_a_merge_takes_two_copies_and_the_coins_and_gives_one_a_level_up() -> void:
	var one: Actor = _world.wizard(0, STONE)
	_fund(100)
	_open_merger()
	_empty_cards(one)
	one.inventory.add(ItemStack.card(&"bolt", 3))
	_merge(0, &"bolt", 1)
	check_equal(_merged, [[0, &"bolt", 2, 15, STONE]], "merged to level 2 for 15, at the stone")
	check_equal(one.inventory.count_of(CARDS, &"bolt", 1), 1, "two of the three level 1 copies gone")
	check_equal(one.inventory.count_of(CARDS, &"bolt", 2), 1, "one level 2 copy")
	check_equal(_coins(one), 85, "15 coins paid")
	one.inventory.add(ItemStack.card(&"bolt", 1, 2))
	_merge(0, &"bolt", 2)
	check_equal(_merged[-1], [0, &"bolt", 3, 40, STONE], "two level 2s make a level 3 for 40")
	check_equal(one.inventory.count_of(CARDS, &"bolt", 3), 1, "one level 3 copy")
	check_equal(one.inventory.count_of(CARDS, &"bolt", 2), 0, "the level 2s gone")
	check_equal(_coins(one), 45, "40 more paid")
	check(_refused.is_empty(), "nothing refused: %s" % [_refused])


func test_the_merged_copy_takes_the_higher_placed_copys_place() -> void:
	var one: Actor = _world.wizard(0, STONE)
	_fund(100)
	_open_merger()
	_empty_cards(one)
	var first: int = one.inventory.numbers()[0]
	var second: int = one.inventory.numbers()[1]
	# One on a staff's third slot, one in the bag: the staff's copy is placed higher.
	one.inventory.add(ItemStack.card(&"bolt", 2))
	one.inventory.add(ItemStack.card(&"spark_bolt"))
	check(one.inventory.set_cards(first, [&"spark_bolt", &"", &"bolt"] as Array[StringName]) == Inventory.Refusal.NONE, "the staff holds a bolt in its third slot")
	_merge(0, &"bolt", 1)
	check_equal(one.inventory.cards_of(first)[2], &"bolt", "the bolt kept its slot")
	check_equal(CardLevels.level_at(one.inventory.levels_of(first), 2), 2, "at level 2")
	check_equal(one.inventory.cards_of(first)[0], &"spark_bolt", "the other slots as they were")
	check_equal(one.inventory.count_of(CARDS, &"bolt"), 0, "the bag's copy gone, nothing given back")
	# Both on staffs: the first staff's copy is placed higher; the second's slot is emptied.
	one.inventory.add(ItemStack.card(&"leap", 2))
	check(one.inventory.set_card(second, 1, &"leap") == Inventory.Refusal.NONE, "a leap on the second staff")
	check(one.inventory.set_card(first, 1, &"leap") == Inventory.Refusal.NONE, "a leap on the first staff")
	_merge(0, &"leap", 1)
	check_equal(one.inventory.cards_of(first)[1], &"leap", "the first staff's leap kept its slot")
	check_equal(CardLevels.level_at(one.inventory.levels_of(first), 1), 2, "at level 2")
	check_equal(one.inventory.cards_of(second)[1], &"", "the second staff's slot emptied")
	check_equal(one.inventory.count_of(CARDS, &"leap"), 0, "no leap left over in the bag")
	check_equal(_coins(one), 70, "two merges paid")


func test_a_merge_is_refused_without_coins_copies_or_reach_and_changes_nothing() -> void:
	var one: Actor = _world.wizard(0, STONE)
	var two: Actor = _world.wizard(1, FAR)
	_fund(10)
	_open_merger()
	for body: Actor in [one, two]:
		_empty_cards(body)
		body.inventory.add(ItemStack.card(&"bolt", 2))
	_merge(0, &"bolt", 1)
	check_equal(_refused, [[0, Merger.REFUSED_NO_COINS]], "10 coins buy no merge")
	one.inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 90))
	_merge(0, &"leap", 1)
	_merge(0, &"bolt", 2)
	one.inventory.add(ItemStack.card(&"bolt", 2, 3))
	_merge(0, &"bolt", 3)
	_merge(1, &"bolt", 1)
	check_equal(_refused.slice(1), [[0, Merger.REFUSED_NO_CARD], [0, Merger.REFUSED_NO_CARD], [0, Merger.REFUSED_NO_CARD], [1, Merger.REFUSED_REACH]], "no copies, one copy, the top level; out of reach")
	check(_merged.is_empty(), "nothing merged")
	check_equal(one.inventory.count_of(CARDS, &"bolt", 1), 2, "its copies kept")
	check_equal(_coins(one), 100, "its coins kept")
	check_equal(two.inventory.count_of(CARDS, &"bolt", 1), 2, "the far one's copies kept")
	check_equal(_coins(two), 10, "and its coins")


func test_four_players_merge_in_one_tick() -> void:
	var bodies: Array[Actor] = []
	for seat in 4:
		bodies.append(_world.wizard(seat, STONE + Vector2(float(seat) * 4.0, 0.0)))
	_fund(20)
	_open_merger()
	for body: Actor in bodies:
		_empty_cards(body)
		body.inventory.add(ItemStack.card(&"bolt", 2))
	for seat in 4:
		_world.bus.card_merge_requested.emit(seat, &"bolt", 1)
	_tick()
	check_equal(_merged.size(), 4, "every seat merged in the same tick")
	for seat in 4:
		check_equal(bodies[seat].inventory.count_of(CARDS, &"bolt", 2), 1, "seat %d: its own level 2" % seat)
		check_equal(_coins(bodies[seat]), 5, "seat %d: paid from its own coins" % seat)


func test_the_stone_in_reach_says_what_may_be_merged() -> void:
	var one: Actor = _world.wizard(0, FAR)
	_fund(20)
	_open_merger()
	_empty_cards(one)
	one.inventory.add(ItemStack.card(&"bolt", 2))
	one.inventory.add(ItemStack.card(&"leap", 2, 2))
	one.inventory.add(ItemStack.card(&"spark_bolt"))
	_tick()
	check(not bool((_near.get(0, [false]) as Array)[0]), "out of reach: no stone")
	one.set_place(STONE)
	_tick()
	var said: Array = _near.get(0, [false, []])
	check(bool(said[0]), "in reach of the stone")
	var pairs: Array = said[1]
	check_equal(pairs.size(), 2, "a pair of bolts and a pair of level 2 leaps; a lone card none")
	if pairs.size() == 2:
		check_equal([pairs[0]["id"], pairs[0]["from"], pairs[0]["level"], pairs[0]["price"], pairs[0]["afford"]], [&"bolt", 1, 2, 15, true], "the bolts, to level 2 for 15")
		check_equal([pairs[1]["id"], pairs[1]["from"], pairs[1]["level"], pairs[1]["price"], pairs[1]["afford"]], [&"leap", 2, 3, 40, false], "the leaps, to level 3 for 40, not paid for")
	one.inventory.take(CARDS, &"bolt", 1, 1)
	_tick()
	check_equal((_near[0][1] as Array).size(), 1, "said again as a pair goes")


func test_the_stone_is_said_again_after_a_restore() -> void:
	_open_merger(4, Vector2(10, 20))
	check_equal(_shown, [[4, Vector2(10, 20), true]], "the stone shown as its room opens")
	_open_merger(4, Vector2(99, 99))
	check_equal(_shown.size(), 1, "once a room")
	_shown.clear()
	_rewards.rebuild_derived()
	check_equal(_shown, [[-1, Vector2.ZERO, false], [4, Vector2(10, 20), true]], "forgotten, then said again")
	_shown.clear()
	_rewards.begin_run()
	check_equal(_shown, [[-1, Vector2.ZERO, false]], "a run's start takes it away")
	check_equal(_rewards.merger.stone_rooms.size(), 0, "no stone left")


func test_the_price_is_the_altars_level_price_times_the_scale() -> void:
	check_equal(Merger.merge_price(1), 15, "to level 2: 15")
	check_equal(Merger.merge_price(2), 40, "to level 3: 40")
	check_equal(Merger.merge_price(3), -1, "none past the top")
	check_equal(Merger.price_for(1, 2.0), 30, "times the scale")
	check_equal(Altars.card_price(1, 2), 2 * Altars.card_price(1, 1) + Merger.merge_price(1), "an altar's level 2 costs what merging it would")


## The review of RL6b: an empty card id matches empty staff slots; it is refused, nothing taken, nothing
## made.
func test_an_empty_card_is_refused_and_changes_nothing() -> void:
	var one: Actor = _world.wizard(0, STONE)
	_fund(100)
	_open_merger()
	_empty_cards(one)
	var copies: int = one.inventory.copies(CARDS)
	_merge(0, &"", 1)
	check_equal(_refused, [[0, Merger.REFUSED_NO_CARD]], "no card: refused")
	check_equal(_coins(one), 100, "no coins taken")
	check_equal(one.inventory.copies(CARDS), copies, "nothing put in the bag")

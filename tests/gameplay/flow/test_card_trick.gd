extends "res://tests/support/suite.gd"
## The Magician's card trick from the drum roll to its end (docs/milestones/magician.md, "A card in the hat";
## gameplay/flow/card_play.gd, gameplay/rewards/card_hat.gd): on the real autoloads, in the split test map with his
## room east of the nave (room 2). One card a player, and it ends when all have had their turn or by its clock.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const NAVE: int = 0
const ROOM: int = 2
const Phase := TrickLook.Phase
const CARDS: StringName = &"cards"

var flow: FlowScript
var tick: TickScript
var input: Node
var frames: Node
var events: EventBus
var rules: CardTrickBase
var due: Array = []
## Every card given, as [seat, way], and every one refused.
var given: Array = []
var refused: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	events = EventBus.of(root)
	rules = root.get_node("Registry").call("get_resource", TrickBase.FOLDER, &"card") as CardTrickBase
	due.clear()
	given.clear()
	refused.clear()
	events.trick_rewards_due.connect(_on_due)
	events.card_given.connect(_on_given)
	events.card_give_refused.connect(_on_refused)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.trick_rewards_due.disconnect(_on_due)
	events.card_given.disconnect(_on_given)
	events.card_give_refused.disconnect(_on_refused)
	flow.stop_run()
	for seat in 4:
		input.leave(seat)
	frames.call("begin_step", DT)
	flow.stop_run()
	flow.mode = FlowScript.MODE_RUN
	tick.begin_run()


func _on_due(room: int, table: StringName, seats: int, coins: PackedInt32Array, spots: PackedVector2Array) -> void:
	due.append([room, table, seats, coins, spots.size()])


func _on_given(player: int, _room: int, _card: StringName, _level: int, way: int, _got: StringName, _got_level: int, _count: int, _at: Vector2) -> void:
	given.append([player, way])


func _on_refused(player: int, reason: StringName) -> void:
	refused.append([player, reason])


## His room with `players` standing in it, away from the hat.
func _start(players: int) -> void:
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"), [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, &"crypt_magician"] as Array[StringName], [&"fight", &"start", &"magician"] as Array[StringName])
	for seat in players:
		input.add_virtual_device(seat)
	check(flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	_ticks(1)
	flow.tricks.begin(flow.biome, (root.get_node("Projectiles").call(&"grid") as RoomGrid), PackedInt32Array([ROOM]), [rules] as Array[TrickBase])
	check_equal(flow.tricks.tricks(), 1, "one trick")
	check_equal(flow.tricks.room_of(0), ROOM, "in his room")
	for seat in players:
		_put(seat, _aside(seat))
	_ticks(1)


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _put(seat: int, at: Vector2) -> void:
	Actor.set_local_place_of(_wizard(seat), flow.tricks.middle_of(0) + at)


## A place near the hats that picks none.
func _aside(seat: int) -> Vector2:
	return Vector2(-60.0 + seat * 40.0, 141.0)


## Runs until the trick is in `phase` (at most `seconds`); true when it got there.
func _until(phase: int, seconds: float) -> bool:
	for _i in ceili(seconds / DT):
		if flow.tricks.phases[0] == phase:
			return true
		_ticks(1)
	return flow.tricks.phases[0] == phase


func _begin(players: int) -> void:
	_start(players)
	_put(0, TrickLook.PLACES[TrickLook.MIDDLE])
	check(_until(Phase.ROLL, 2.0), "standing on the star starts him")


## The trick begun with `players` in his room, away from the hat.
func _cards(players: int) -> void:
	_begin(players)
	_put(0, _aside(0))
	check(_until(Phase.CARD, rules.roll_seconds + 0.2), "the drum roll, then the hat")


## Seat `seat` steps up to the hat and gives a bolt.
func _give(seat: int) -> void:
	_put(seat, TrickLook.HAT_AREA.get_center() + Vector2(seat * 8.0, 0.0))
	_wizard(seat).inventory.add(ItemStack.card(&"bolt"))
	_ticks(1)
	events.card_give_requested.emit(seat, &"bolt", 1)
	_ticks(1)


func test_it_ends_once_the_card_given_was_shown() -> void:
	_cards(1)
	_give(0)
	check_equal(given.size(), 1, "taken: %s" % [refused])
	check_equal(int(flow.tricks.played[0]), 1, "its turn is had")
	check_equal(int(flow.tricks.right[0]), 0 if given[0][1] == TrickLook.Way.RABBIT else 1, "well, unless it was the rabbit")
	_ticks(floori(rules.show_seconds / DT) - 4)
	check_equal(int(flow.tricks.phases[0]), Phase.CARD, "he shows what came out")
	_ticks(10)
	check(flow.tricks.phases[0] == Phase.FINALE, "then his end: nobody is left")
	check(_until(Phase.OVER, 8.0), "over")
	_ticks(2)
	for one: Array in due:
		check_equal(int(one[2]), 0, "no pick beside it")
		check_equal(one[3], PackedInt32Array([0, 0, 0, 0]), "and no coins")


func test_a_second_card_is_refused() -> void:
	_cards(2)
	_give(0)
	_give(0)
	check_equal(given.size(), 1, "one a visit")
	check_equal(refused, [[0, CardHat.REFUSED_REACH]], "the second refused")


func test_two_at_once_are_shown_one_after_the_other() -> void:
	_cards(2)
	for seat in 2:
		_put(seat, TrickLook.HAT_AREA.get_center() + Vector2(seat * 12.0, 0.0))
		_wizard(seat).inventory.add(ItemStack.card(&"bolt"))
	_ticks(1)
	for seat in 2:
		events.card_give_requested.emit(seat, &"bolt", 1)
	_ticks(1)
	check_equal(given.size(), 2, "both taken")
	_ticks(floori(rules.show_seconds * 2.0 / DT) - 5)
	check_equal(int(flow.tricks.phases[0]), Phase.CARD, "both are shown")
	check(_until(Phase.FINALE, 0.3), "and then it ends")


func test_nobody_need_give_and_he_waits_his_time() -> void:
	_cards(1)
	_ticks(floori(rules.wait_seconds / DT) - 5)
	check_equal(int(flow.tricks.phases[0]), Phase.CARD, "he waits")
	check(_until(Phase.FINALE, 0.3), "and ends by himself")
	check_equal(given.size(), 0, "with no card given")
	_put(0, TrickLook.HAT_AREA.get_center())
	_wizard(0).inventory.add(ItemStack.card(&"bolt"))
	events.card_give_requested.emit(0, &"bolt", 1)
	_ticks(1)
	check_equal(refused.size(), 1, "the hat is shut")


## Told again before he plays (as after a restore) and after his end, there is no hat (it would be state of a hat
## nobody opened).
func test_there_is_a_hat_only_while_he_plays() -> void:
	var hat := root.get_node("Rewards").get(&"card_hat") as CardHat
	_start(1)
	flow.tricks.card.tell(flow.tricks, 0)
	check_equal(hat.room, -1, "none before")
	_put(0, TrickLook.PLACES[TrickLook.MIDDLE])
	check(_until(Phase.CARD, rules.settle_seconds + rules.roll_seconds + 1.0), "he plays")
	check_equal(hat.room, ROOM, "his hat")
	check(_until(Phase.FINALE, rules.wait_seconds + rules.choosing_seconds + 1.0), "his end")
	check_equal(hat.room, -1, "and none after")
	flow.tricks.card.tell(flow.tricks, 0)
	check_equal(hat.room, -1, "told again or not")


func test_who_stands_at_the_hat_has_longer() -> void:
	_cards(1)
	_put(0, TrickLook.HAT_AREA.get_center())
	_ticks(floori((rules.wait_seconds + rules.choosing_seconds) / DT) - 5)
	check_equal(int(flow.tricks.phases[0]), Phase.CARD, "a player who chooses holds it")
	check(_until(Phase.FINALE, 0.3), "but not for ever")


func test_who_leaves_holds_nothing_up() -> void:
	_cards(2)
	_give(0)
	input.leave(1)
	check(_until(Phase.FINALE, rules.show_seconds + 0.5), "the one left has had their turn")


## Whoever takes a seat somebody left has a turn of their own, and the hat knows it at once.
func test_a_seat_left_has_its_turn_anew() -> void:
	_cards(2)
	_give(1)
	var hat := root.get_node("Rewards").get(&"card_hat") as CardHat
	check_equal(hat.seats & 2, 0, "had its turn")
	input.leave(1)
	_ticks(3)
	check_equal(int(flow.tricks.played[1]), 0, "nobody's now")
	check_equal(hat.seats, 15, "and open to who comes")


## The hat rolls `way` for seat `seat`'s next card.
func _next_is(seat: int, way: int) -> void:
	var rewards: Node = root.get_node("Rewards")
	var hat := rewards.get(&"card_hat") as CardHat
	hat.given = 0
	while hat.roll(seat, rewards.call(&"_sim") as Sim) != way:
		hat.given += 1


## The cards on the floor, as [id, level, count].
func _on_floor() -> Array:
	var out: Array = []
	for row: GroundItem in root.get_node("Items").call(&"lying"):
		if row.stack.kind == ItemKinds.CARD:
			out.append([row.stack.id, row.stack.level, row.stack.count])
	return out


## Seat `seat` at the hat with `bolts` bolts and nothing else in its card bag.
func _with_bolts(seat: int, bolts: int) -> Inventory:
	_put(seat, TrickLook.HAT_AREA.get_center() + Vector2(seat * 8.0, 0.0))
	var bag: Inventory = _wizard(seat).inventory
	for stack: ItemStack in bag.stacks_in(CARDS):
		bag.take(CARDS, stack.id, stack.count, stack.level)
	bag.set_capacity(CARDS, Inventory.UNLIMITED)
	bag.add(ItemStack.card(&"bolt", bolts))
	return bag


## A full bag: what comes out takes the place of the card given, and a copy past that lies at the feet, to
## be taken as soon as there is room for it alone.
func test_with_a_full_bag_nothing_that_comes_out_is_lost() -> void:
	for way in TrickLook.WAYS:
		_cards(1)
		var bag: Inventory = _with_bolts(0, 3)
		bag.set_capacity(CARDS, 3)
		_ticks(1)
		_next_is(0, way)
		given.clear()
		events.card_give_requested.emit(0, &"bolt", 1)
		_ticks(1)
		check_equal(given, [[0, way]], "picture %d came" % way)
		check_equal(bag.copies(CARDS), 2 if way == TrickLook.Way.RABBIT else 3, "picture %d: in the bag" % way)
		check_equal(_on_floor(), [[&"bolt", 1, 1]] if way == TrickLook.Way.TWICE else [], "picture %d: on the floor" % way)
		if way == TrickLook.Way.TWICE:
			_check_taken_up(bag)
		after_each()
		before_each()


## The one card on the floor is in reach of who gave it, and one free place is enough to take it.
func _check_taken_up(bag: Inventory) -> void:
	var item: int = root.get_node("Items").call(&"near_of", 0)
	check(item >= 0, "in reach of the feet")
	events.item_take_requested.emit(0, item)
	_ticks(1)
	check_equal(_on_floor().size(), 1, "no room yet: it stays")
	bag.take(CARDS, &"bolt", 1, 1)
	events.item_take_requested.emit(0, item)
	_ticks(1)
	check_equal(_on_floor(), [], "taken up")
	check_equal(bag.count_of(CARDS, &"bolt", 1), 3, "in the bag")


## Shrunk below what it holds (nothing fits): both copies lie there, each to be taken by itself.
func test_with_no_room_at_all_every_copy_lies_by_itself() -> void:
	_cards(1)
	var bag: Inventory = _with_bolts(0, 3)
	bag.set_capacity(CARDS, 1)
	_ticks(1)
	_next_is(0, TrickLook.Way.TWICE)
	events.card_give_requested.emit(0, &"bolt", 1)
	_ticks(1)
	check_equal(_on_floor(), [[&"bolt", 1, 1], [&"bolt", 1, 1]], "two on the floor")
	var spots: Array = root.get_node("Items").call(&"lying").map(func(row: GroundItem) -> Vector2: return row.at)
	check(spots[0] != spots[1], "not one on the other")


## Downed with the menu open, even as the card is given: it closes, the card stays, and the turn with it.
func test_downed_with_the_menu_open_keeps_the_card_and_the_turn() -> void:
	_cards(2)
	var bag: Inventory = _with_bolts(0, 1)
	_ticks(1)
	ViewLater.run()
	var hud: Node = root.get_node("Hud")
	hud.call(&"_open_card_hat", 0)
	var menu := hud.call(&"get_card_hat", 0) as Control
	check(menu.call(&"is_open"), "the menu is open")
	_wizard(0).set_down(true)
	events.card_give_requested.emit(0, &"bolt", 1)
	_ticks(1)
	ViewLater.run()
	check(not menu.call(&"is_open"), "it closes")
	check_equal(refused, [[0, CardHat.REFUSED_REACH]], "nothing is taken from who is down")
	check_equal(bag.count_of(CARDS, &"bolt", 1), 1, "the card is still theirs")
	_wizard(0).set_down(false)
	_ticks(1)
	_give(0)
	check_equal(given.size(), 1, "up again: the turn is still to be had")


## The card is in his hat only for show: what came out is its owner's from the first, downed or not.
func test_downed_while_the_card_is_shown_has_what_came_out() -> void:
	_cards(2)
	var bag: Inventory = _with_bolts(0, 1)
	_ticks(1)
	_next_is(0, TrickLook.Way.LEVEL_UP)
	events.card_give_requested.emit(0, &"bolt", 1)
	_ticks(10)
	_wizard(0).set_down(true)
	_ticks(ceili(rules.show_seconds / DT))
	check_equal(bag.count_of(CARDS, &"bolt", 2), 1, "a bolt, level 2")
	check_equal(bag.copies(CARDS), 1, "and nothing else")


## Leaving with the card in the hat, or on the very tick it is asked for: it is among what is kept for their
## return, as all they held is (`LeftPlayers`). What there was no room for lies on the floor still.
func test_who_leaves_keeps_what_came_out() -> void:
	for ticks: int in [0, 10]:
		_cards(2)
		var bag: Inventory = _with_bolts(1, 2)
		bag.set_capacity(CARDS, 2)
		_ticks(1)
		_next_is(1, TrickLook.Way.TWICE)
		given.clear()
		events.card_give_requested.emit(1, &"bolt", 1)
		_ticks(ticks)
		input.leave(1)
		_ticks(3)
		check(_wizard(1) == null, "gone")
		if ticks > 0:
			check_equal(given.size(), 1, "it was given")
		var kept: PlayerLoadout = flow.left_players.of(1)
		check(kept != null, "what they held is kept")
		check_equal(kept.stack_counts(CARDS)[kept.stack_ids(CARDS).find(&"bolt")], 2, "%d ticks after: both bolts of the bag" % ticks)
		check_equal(_on_floor().size(), given.size(), "and the one with no room on the floor")
		after_each()
		before_each()


## Where one stands to give is floor, whichever way: four side by side.
func test_the_hat_can_be_reached() -> void:
	_start(1)
	var grid := root.get_node("Projectiles").call(&"grid") as RoomGrid
	# A body's half off the stage's edge.
	var stands: Rect2 = TrickLook.HAT_AREA.grow_side(SIDE_TOP, -8.0)
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at: Vector2 = flow.tricks.middle_of(0) + stands.position + stands.size * corner
		check(not grid.circle_blocked(at, 6.0), "floor at %s" % at)

extends "res://tests/support/suite.gd"
## A bot's shopping played in a game (bench/bots/bot_shop.gd, bench/bots/bot.gd; run loop RL9b,
## docs/milestones/run-loop.md, "Bots keep up"): in CB3's split map with a shop west of the start room
## and a Spellmerger east of it, a fighter bot walks to the shop and buys there, walks to the stone and
## merges a pair, takes a fitting drop lying in its room (never racing a nearer wizard: it waits
## BOT_TAKE_WAIT for one standing nearer), and sells a card of no use when its bag is full, each
## through its seat's commands (the frames service puts them in the seat's frame, as the HUD's). The
## same run played twice is the same, tick for tick. The pure decisions are tests/bots/test_bot_shop.gd.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const ShopScript := preload("res://bench/bots/bot_shop.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")

const DT: float = 1.0 / 60.0
const WEST: int = 1
const EAST: int = 2
## The run's seed (a biome's run takes no replay's).
const RUN_SEED: int = 0x5ba1_9b01
## Ticks a run is given (a minute: the walks between the rooms and the errands).
const TICKS: int = 3600
const CARDS: StringName = &"cards"
const PILLAR := preload("res://content/props/crypt_pillar/crypt_pillar.tres")

var _flow: FlowScript
var _tick: TickScript
var _input: Node
var _frames: Node
var _events: EventBus
var _bot: BotScript = null
var _stand: StandStill = null
## What the game answered: buys (shelf item gone), merges, sales, takes, each with its tick.
var _log: Array = []
var _ticks: int = 0


## A seat that stands still (another wizard by a drop).
class StandStill:
	extends FrameSource

	func fill_frame(_frame: InputFrame, _delta: float) -> void:
		pass


func before_each() -> void:
	_flow = root.get_node("Flow") as FlowScript
	_tick = root.get_node("Tick") as TickScript
	_input = root.get_node("PlayerInput")
	_frames = root.get_node("Frames")
	_events = EventBus.of(root)
	_flow.world_parent = own(Node.new()) as Node
	root.add_child(_flow.world_parent)
	_log.clear()
	_ticks = 0
	_events.connect("card_merged", _on_merged)
	_events.connect("card_sold", _on_sold)
	_events.connect("shelf_changed", _on_shelf_changed)
	_events.connect("item_picked_up", _on_picked_up)
	_events.connect("altar_rerolled", _on_rerolled)


func after_each() -> void:
	_events.disconnect("card_merged", _on_merged)
	_events.disconnect("card_sold", _on_sold)
	_events.disconnect("shelf_changed", _on_shelf_changed)
	_events.disconnect("item_picked_up", _on_picked_up)
	_events.disconnect("altar_rerolled", _on_rerolled)
	if _bot != null:
		_bot.leave()
		_bot = null
	_stand = null
	_flow.stop_run()
	_flow.world_parent = null
	for seat in 4:
		_frames.call("set_source", seat, null)
		_input.leave(seat)
	_frames.call("begin_step", DT)
	await commands_applied()


func _on_merged(player: int, card: StringName, level: int, _coins: int, _at: Vector2) -> void:
	_log.append(["merged", _ticks, player, card, level])


func _on_sold(player: int, card: StringName, coins: int) -> void:
	_log.append(["sold", _ticks, player, card, coins])


func _on_shelf_changed(item: int, _at: Vector2, _choice: Dictionary, _price: int, lying: bool) -> void:
	if not lying:
		_log.append(["bought", _ticks, item])


func _on_rerolled(altar: int) -> void:
	_log.append(["rerolled", _ticks, altar])


func _on_picked_up(player: int, kind: StringName, id: StringName, _at: Vector2) -> void:
	_log.append(["picked", _ticks, player, kind, id])


## The split map, its west room `west_kind` and its east `east_kind`, no foes, and a fighter bot at
## seat 0 whose wizard holds `coins` coins and, in its card bag only, `bag` (one entry a copy). With
## `stander`, a second seat that stands still.
func _start(west_kind: StringName, east_kind: StringName, coins: int, bag: Array[StringName], stander: bool = false) -> Actor:
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"))
	map.room_kinds[WEST] = west_kind
	map.room_kinds[EAST] = east_kind
	_bot = BotScript.new()
	check(_bot.join(0, BotScript.Mode.FIGHTER, _input, _flow), "the bot takes seat 0")
	if stander:
		_input.add_virtual_device(1)
		_stand = StandStill.new()
		_frames.call("set_source", 1, _stand)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(_flow.start_biome(0, map, fights), "the biome starts")
	_tick.sim.run_seed = RUN_SEED
	# The last world's shelf went as this one started: not this run's.
	_log.clear()
	var wizard := _flow.get_wizard(0) as Actor
	if wizard == null:
		return null
	for stack: ItemStack in wizard.inventory.stacks_in(CARDS):
		wizard.inventory.take(CARDS, stack.id, stack.count, stack.level)
	for id: StringName in bag:
		wizard.inventory.add(ItemStack.card(id))
	wizard.inventory.take(&"currency", CoinBase.ID, wizard.inventory.count_of(&"currency", CoinBase.ID))
	if coins > 0:
		wizard.inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, coins))
	return wizard


## Run until `done` says so or TICKS pass.
func _run(done: Callable) -> void:
	while _ticks < TICKS and not bool(done.call()):
		_tick.run(DT)
		_ticks += 1


func _count(what: String) -> int:
	var total: int = 0
	for row: Array in _log:
		if row[0] == what:
			total += 1
	return total


func _coins(wizard: Actor) -> int:
	return wizard.inventory.count_of(&"currency", CoinBase.ID)


func test_a_bot_walks_to_a_shop_and_buys_the_best_fit_per_coin() -> void:
	var wizard: Actor = _start(&"shop", &"fight", 60, [] as Array[StringName])
	if wizard == null:
		return
	_run(func() -> bool: return _count("bought") > 0)
	check_equal(_count("bought"), 1, "the bot bought at the shop")
	check_equal(_bot.shop.buys, 1, "one buy request, its seat's command")
	check(wizard.room == WEST, "in the shop")
	check(_coins(wizard) < 60 and _coins(wizard) >= ShopScript.BOT_RESERVE, "it paid, its reserve kept (%d coins left)" % _coins(wizard))


func test_a_bot_walks_to_a_spellmerger_and_merges_a_pair() -> void:
	# Too poor for a shop's visit, rich enough for a merge to level 2.
	var wizard: Actor = _start(&"shop", &"spellmerger", 20, [&"homing", &"homing"] as Array[StringName])
	if wizard == null:
		return
	_run(func() -> bool: return _count("merged") > 0)
	check_equal(_count("merged"), 1, "the bot merged at the Spellmerger")
	check(wizard.room == EAST, "at the stone, not in the shop it is too poor for")
	check_equal(wizard.inventory.count_of(CARDS, &"homing", 2), 1, "one homing at level 2")
	check_equal(wizard.inventory.count_of(CARDS, &"homing", 1), 0, "both copies at level 1 merged")
	check_equal(_coins(wizard), 20 - 15, "it paid the merge's price")


func test_a_bot_takes_a_fitting_drop_in_its_room() -> void:
	var wizard: Actor = _start(&"fight", &"fight", 0, [] as Array[StringName])
	if wizard == null:
		return
	_events.emit_signal("loot_drop_requested", ItemStack.card(&"homing"), wizard.global_position + Vector2(48.0, 0.0), 0)
	_run(func() -> bool: return _count("picked") > 0)
	check_equal(_bot.shop.takes, 1, "one take request, its seat's command")
	check_equal(wizard.inventory.count_of(CARDS, &"homing"), 1, "the card in its bag")


func test_a_bot_never_races_a_nearer_wizard() -> void:
	var wizard: Actor = _start(&"fight", &"fight", 0, [] as Array[StringName], true)
	var other := _flow.get_wizard(1) as Actor
	if wizard == null or other == null:
		return
	var at: Vector2 = wizard.global_position + Vector2(64.0, 0.0)
	other.set_place(at + Vector2(0.0, 30.0))
	_events.emit_signal("loot_drop_requested", ItemStack.card(&"homing"), at, 0)
	_run(func() -> bool: return _count("picked") > 0)
	check_equal(_count("picked"), 1, "the bot took it in the end: nobody else did")
	check(_count("picked") > 0 and float(_log[0][1]) * DT >= ShopScript.BOT_TAKE_WAIT, "only after waiting %.0f s on the nearer wizard (took it at %.1f s)" % [ShopScript.BOT_TAKE_WAIT, float(_log[0][1]) * DT if not _log.is_empty() else -1.0])


func test_a_bot_sells_a_useless_card_when_its_bag_is_full() -> void:
	# Its build holds no element: a frost is of no use to it (with its own copy counted out), a homing
	# is a modifier its carriers want.
	var wizard: Actor = _start(&"shop", &"fight", 30, [&"frost", &"homing"] as Array[StringName])
	if wizard == null:
		return
	wizard.inventory.set_capacity(CARDS, 2)
	_run(func() -> bool: return _count("sold") > 0)
	check_equal(_count("sold"), 1, "the bot sold a card at an altar")
	check(_count("sold") > 0 and _log.filter(func(row: Array) -> bool: return row[0] == "sold")[0][3] == &"frost", "a card of no use to its build")


func test_the_same_bot_run_twice_is_the_same() -> void:
	var first: Array = await _play_both()
	await after_each()
	before_each()
	var second: Array = await _play_both()
	check(not first.is_empty(), "the first run did something")
	check_equal(second, first, "the second run, tick for tick")


## A run with a shop and a Spellmerger and a pair to merge: what the game answered and where the bot
## ended, its bag and coins.
func _play_both() -> Array:
	var wizard: Actor = _start(&"shop", &"spellmerger", 70, [&"homing", &"homing"] as Array[StringName])
	if wizard == null:
		return []
	_run(func() -> bool: return _count("merged") > 0 and _count("bought") > 0)
	var out: Array = _log.duplicate(true)
	out.append(wizard.global_position)
	out.append(_coins(wizard))
	for stack: ItemStack in wizard.inventory.stacks_in(CARDS):
		out.append([stack.id, stack.level, stack.count])
	return out


## The review of RL9b: a merge that worked is no failed try, so a bot merges the same card and level
## again (four copies, two merges).
func test_a_bot_merges_the_same_card_twice() -> void:
	# No shop on the way: its coins are the two merges'.
	var wizard: Actor = _start(&"fight", &"spellmerger", 15 + 15, [&"homing", &"homing", &"homing", &"homing"] as Array[StringName])
	if wizard == null:
		return
	_run(func() -> bool: return _count("merged") >= 2)
	check_equal(_count("merged"), 2, "two merges of the homing at level 1")
	check_equal(wizard.inventory.count_of(CARDS, &"homing", 2), 2, "two homings at level 2")


## The owner, on #1143: with reward rerolls but nothing it would buy (its coins down to its reserve, so
## no ware that fits is one it can pay for), a bot rerolls the shop's altars, each once this visit, and
## keeps its coins (an altar's reroll spends a reward reroll).
func test_a_bot_rerolls_an_altar_where_nothing_fits() -> void:
	var wizard: Actor = _start(&"shop", &"fight", 60, [] as Array[StringName])
	if wizard == null:
		return
	wizard.inventory.add(ItemStack.of(ItemKinds.REROLL, RerollBase.REWARD, 3))
	# Nothing it would buy: a fit above 0 is out of reach with its reserve.
	wizard.inventory.take(&"currency", CoinBase.ID, 60 - ShopScript.BOT_RESERVE)
	# Too poor to want a shop's visit: it is put inside it (through its door from the start room).
	var map: BiomeMap = _flow.biome.map
	wizard.set_place(BiomeMaps.socket_point(root.get_node("Registry"), map, WEST, RoomSocket.Facing.EAST) - RoomSocket.way(RoomSocket.Facing.EAST) * 40.0)
	_run(func() -> bool: return _count("rerolled") > 0 and _ticks > 600)
	check(_count("rerolled") > 0, "the bot rerolled an altar")
	var altars: Dictionary = {}
	for row: Array in _log:
		if row[0] == "rerolled":
			check(not altars.has(row[2]), "altar %d rerolled once this visit" % int(row[2]))
			altars[row[2]] = true
	check_equal(_bot.shop.buys, 0, "it bought nothing past its reserve")
	check_equal(_coins(wizard), ShopScript.BOT_RESERVE, "its reserve kept")
	check(_count("rerolled") <= 3, "no more rerolls than it held")


func test_a_bot_reaches_an_altar_set_against_a_pillar() -> void:
	# Regression (2026-12-05, shot_bot_shop.gd): the shop's carrier altar lays its wares beside the
	# room's middle pillar, nearer it than the route's cells a body's width clear of a wall, so the
	# walk to one found no way within REACH and the bot stood until GIVE_UP before going on to merge.
	var wizard: Actor = _start(&"shop", &"spellmerger", 70, [&"homing", &"homing"] as Array[StringName])
	if wizard == null:
		return
	# The crypt's middle pillar, where the game lays it in that room (this world lays no props); it
	# lays its footprint where it stands as it enters.
	var pillar: Actor = PropBody.make(PILLAR)
	pillar.position = _flow.biome.room_rect(WEST).get_center() + Vector2(-16.0, 0.0)
	wizard.get_parent().add_child(pillar)
	var foot: Vector2 = pillar.position + pillar.footprint.offset
	check(not wizard.projectiles.grid().walk_clear(foot, foot), "the pillar stands solid")
	_run(func() -> bool: return _count("merged") > 0)
	var bought: int = -1
	var rerolled: int = -1
	for row: Array in _log:
		if row[0] == "bought" and bought < 0:
			bought = int(row[1])
		if row[0] == "rerolled" and rerolled < 0:
			rerolled = int(row[1])
	check(bought >= 0 and rerolled >= 0, "it bought at the shop and rerolled an altar there")
	check(rerolled - bought < int(ShopScript.GIVE_UP * 0.5 / DT), "its reroll by the pillar came soon after its first buy (%d ticks), not after a walk given up" % (rerolled - bought))
	check(_count("merged") > 0, "then merged at the Spellmerger")


## Regression (2026-12-23): the bots walked past every pool of healing, the rest room's campfire
## (`RoomKind.holds`) and the fountain room's own.
func test_a_hurt_bot_heals_at_a_campfire_and_at_a_fountain() -> void:
	for kind: StringName in [&"rest", &"fountain"]:
		var wizard: Actor = _start(kind, &"fight", 0, [] as Array[StringName])
		if wizard == null:
			return
		var map: BiomeMap = _flow.biome.map
		wizard.set_place(BiomeMaps.socket_point(root.get_node("Registry"), map, WEST, RoomSocket.Facing.EAST) - RoomSocket.way(RoomSocket.Facing.EAST) * 40.0)
		wizard.health.health = wizard.health.max_health * 0.4
		var rewards: Node = root.get_node("Rewards")
		_run(func() -> bool: return _bot.shop.heals > 0 and _bot.shop.errand == ShopScript.Kind.NONE)
		check_equal(_bot.shop.heals, 1, "%s: the bot stood in the pool till it was done" % kind)
		check_equal(wizard.health.health, wizard.health.max_health, "%s: whole again" % kind)
		check(float(rewards.call(&"pool_left", WEST)) > 0.0, "%s: healing left in the pool" % kind)
		for _tick_more in 120:
			_tick.run(DT)
		check_equal(_bot.shop.errand, ShopScript.Kind.NONE, "%s: whole, it is done with the pool" % kind)
		await after_each()
		before_each()


func test_a_pool_told_before_its_new_wizards_first_step_is_drawn_on() -> void:
	var wizard: Actor = _start(&"fight", &"fight", 0, [] as Array[StringName])
	if wizard == null:
		return
	var shop: ShopScript = _bot.shop
	var rect: Rect2 = (_flow.biome as BiomeWorld).room_rect(wizard.room)
	shop._on_fountain_changed(wizard.room, Rect2(rect.get_center(), Vector2(64, 48)), 100.0, 100.0)
	shop.reset()
	wizard.health.health = wizard.health.max_health * 0.3
	for ticks in 120:
		shop.step(wizard, wizard.room, rect, PackedVector2Array(), null, null, null, DT)
	check_equal(shop.errand, ShopScript.Kind.HEAL, "a new wizard behind a door still sees the fountain")
	shop._on_fountain_changed(-1, Rect2(), 0.0, 0.0)
	shop.reset()
	shop.step(wizard, wizard.room, rect, PackedVector2Array(), null, null, null, DT)
	check_equal(shop.errand, ShopScript.Kind.NONE, "none of a world that is gone")

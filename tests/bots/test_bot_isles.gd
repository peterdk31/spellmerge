extends "res://tests/support/suite.gd"
## Bots and foes beside an island's gap (docs/milestones/across-the-void.md): on the real autoloads, in
## the split test map (tests/support/biome_maps.gd) with rooms that have an island for its two fights, a
## fighter bot walks to both, fights and clears them. Nobody falls into a gap, bot or foe, no foe stands
## on an island, and the island's chest, which the bot cannot reach, does not hold it up.
const BotScript := preload("res://bench/bots/bot.gd")
const BotShopScript := preload("res://bench/bots/bot_shop.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const TickScript := preload("res://core/sim/tick.gd")

const DT: float = 1.0 / 60.0
const IMP: StringName = &"ember_imp"
const MITE: StringName = &"crypt_mite"
## How long both fights may take (ticks).
const TICKS: int = 5400
## How long it goes on after the clears, the islands open (ticks).
const AFTER: int = 900

var _bot: BotScript
var _flow: Node
var _events: EventBus
var _tick: TickScript
var _input: Node
var _fell: Array[int] = []


func before_each() -> void:
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	_tick = root.get_node("Tick") as TickScript
	_input = root.get_node("PlayerInput")
	_fell.clear()
	_events.connect("body_fell", _on_fell)
	_flow.world_parent = own(Node.new()) as Node
	root.add_child(_flow.world_parent)


func after_each() -> void:
	_events.disconnect("body_fell", _on_fell)
	if _bot != null:
		_bot.leave()
		_bot = null
	_flow.stop_run()
	_flow.world_parent = null
	_input.leave(0)
	root.get_node("Frames").call("begin_step", DT)


func _on_fell(actor: int) -> void:
	_fell.append(actor)


func test_a_bot_clears_two_rooms_with_chests_across_and_nobody_falls() -> void:
	_play(&"chest")


func test_a_bot_with_coins_leaves_the_shop_across_alone() -> void:
	_play(&"shop")


func _play(kind: StringName) -> void:
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"), [0, 0, 0], [&"arena_08", BiomeMaps.MIDDLE, &"arena_07"] as Array[StringName])
	_bot = BotScript.new()
	check(_bot.join(0, BotScript.Mode.FIGHTER, _input, _flow), "the bot takes seat 0")
	var foes: Array[StringName] = [IMP, MITE, MITE]
	check(_flow.start_biome(0, map, [RoomFight.new(), RoomFight.of(foes), RoomFight.of(foes)] as Array[RoomFight]), "the biome starts")
	_tick.sim.run_seed = 7
	var wizard := _flow.get_wizard(0) as Actor
	wizard.health.hold(true)
	wizard.inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 500))
	var bought: Array[int] = []
	var hear := func(_seat: int, item: int) -> void: bought.append(item)
	_events.shelf_buy_requested.connect(hear)
	var isles: Isles = _flow.isles
	isles.kinds.fill(kind)
	var life: RoomLife = _flow.life
	var ticks: int = 0
	var on_isle: int = 0
	while ticks < TICKS and not (life.has(1, RoomLife.CLEARED) and life.has(2, RoomLife.CLEARED)):
		_tick.run(DT)
		ticks += 1
		for foe: Node in _flow.get(&"_enemies"):
			for isle in isles.isles():
				if is_instance_valid(foe) and isles.stages[isle] == Isles.Stage.WARDED and isles.area_of(isle).has_point((foe as Actor).local_place()):
					on_isle += 1
	check(life.has(1, RoomLife.CLEARED) and life.has(2, RoomLife.CLEARED), "both rooms cleared in %d ticks" % ticks)
	check_equal(on_isle, 0, "no foe ever stood on an island")
	# On with the islands open: it goes for nothing on them, and does not stand at a lip.
	for _i in AFTER:
		_tick.run(DT)
		check(_bot.shop.errand == BotShopScript.Kind.NONE or not isles.area_of(isles.isle_of(1)).has_point(_bot.shop.point) and not isles.area_of(isles.isle_of(2)).has_point(_bot.shop.point), "no errand on an island")
	_events.shelf_buy_requested.disconnect(hear)
	check_equal(bought, [] as Array[int], "nothing bought from across")
	check_equal(_fell, [] as Array[int], "nobody fell")


## A dash is pressed only where the way the bot truly walks ends on floor: the brain asked of the way it
## wanted, and the bot's own route, or the move keys' eight ways, may have turned it since (a bot dashed
## into arena_08's gap so, 2026-12-24).
func test_a_dash_the_bots_own_way_turns_over_the_gap_is_held() -> void:
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"), [0, 0, 0], [&"arena_08", BiomeMaps.MIDDLE, &"arena_07"] as Array[StringName])
	_bot = BotScript.new()
	check(_bot.join(0, BotScript.Mode.FIGHTER, _input, _flow), "the bot takes seat 0")
	check(_flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	for _i in 60:
		_tick.run(DT)
	var wizard := _flow.get_wizard(0) as Actor
	var isles: Isles = _flow.isles
	var isle: int = isles.isle_of(isles.room_of(0))
	# At the bridge's near end, facing the island: a dash of its reach the other way ends on floor.
	var toward: Vector2 = Vector2(signf(isles.plate_of(isle).x - isles.bridge_of(isle).get_center().x), 0.0)
	var bridge: Rect2 = isles.bridge_of(isle)
	wizard.set_local_place(Vector2(bridge.position.x - 40.0 if toward.x > 0.0 else bridge.end.x + 40.0, bridge.get_center().y))
	_tick.run(DT)
	var dash: int = -1
	for at in _bot.brain.staff_count:
		var sense: CastSense = _bot.brain.senses[at]
		if sense != null and sense.moves_caster:
			dash = at
	check(dash >= 0, "it has a dash")
	var wanted := ActorIntent.new()
	wanted.move = toward
	check_equal(_bot.held_moves(1 << dash, wanted), 0, "a dash into the gap is held")
	wanted.move = -toward
	check_equal(_bot.held_moves(1 << dash, wanted), 1 << dash, "one away from it goes")


## The floor never gives way under one who stands or walks at a gap's edge: a wizard set wherever it fits
## all along the edge of both rooms' gaps, stood still, then walked into the edge, stays on the floor.
func test_nobody_standing_at_a_gap_or_walking_into_it_falls() -> void:
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"), [0, 0, 0], [&"arena_08", BiomeMaps.MIDDLE, &"arena_07"] as Array[StringName])
	_bot = BotScript.new()
	check(_bot.join(0, BotScript.Mode.IDLER, _input, _flow), "seat 0 is driven")
	check(_flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	for _i in 60:
		_tick.run(DT)
	var wizard := _flow.get_wizard(0) as Actor
	var grid := root.get_node("Projectiles").call(&"grid") as RoomGrid
	var isles: Isles = _flow.isles
	var stood: int = 0
	var wanted := ActorIntent.new()
	for isle in isles.isles():
		var box: Rect2 = isles.area_of(isle).grow(72.0)
		# The nearest a body fits to the gap, looked for from each side on every third line of cells.
		for y in range(int(box.position.y), int(box.end.y), 24):
			for x in range(int(box.position.x), int(box.end.x), 4):
				var at := Vector2(float(x), float(y))
				if grid.circle_blocked(at, wizard.wall_radius(), true):
					continue
				var gap: Vector2 = Vector2.ZERO
				for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
					if gap == Vector2.ZERO and grid.is_hole(at + way * (wizard.wall_radius() + 4.0)):
						gap = way
				if gap == Vector2.ZERO:
					continue
				stood += 1
				wizard.set_local_place(at)
				wizard.velocity = Vector2.ZERO
				wanted.move = Vector2.ZERO
				for step in 16:
					if step == 6:
						wanted.move = gap
					_bot.send(wanted)
					_tick.run(DT)
				if not _fell.is_empty():
					check(false, "fell from the floor at %s, walking %s" % [at, gap])
					return
	var last: Vector2 = wizard.local_place()
	wanted.move = -wanted.move
	for _i in 10:
		_bot.send(wanted)
		_tick.run(DT)
	check(wizard.local_place().distance_to(last) > 5.0, "it does walk as told: %s from %s" % [wizard.local_place(), last])
	check(stood > 30, "the edges were walked: %d places" % stood)
	check(not wizard.is_down(), "still standing")

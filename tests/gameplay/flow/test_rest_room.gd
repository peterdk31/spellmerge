extends "res://tests/support/suite.gd"
## The rest room's campfire and shop (open-world OW11; the owner, 2026-12-11: each later biome's
## entrance, its rest room, holds a campfire and a shop; content/room_kinds/rest.tres `holds`), on the
## real autoloads:
## - every later biome's rest room, over several seeds and worlds of two and three biomes, is opened
##   with one fountain's pool (the campfire's heal) and one shop's shelf, laid at its template's zones
##   (crypt_start's `fountain`, `shelf` and `shelf_sign`), apart and inside the room;
## - walked into, it heals a hurt wizard standing in its pool and sells from its shelf;
## - its shop's rolls are keyed by its own room and counted by its own counters (`Altars`), so a normal
##   shop's stock is the same whether the rest room's was stocked before it or not.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const DT: float = 1.0 / 60.0
## Worlds checked, by how many biomes they hold.
const SEEDS_OF: Dictionary = {2: [1, 2, 3, 5], 3: [1, 4]}
## The shelf's spots in crypt_start (its `shelf` zones: the shop table's five altars of two).
const SHELF_SPOTS: int = 10

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var registry: Node
var rewards: Node
var _opened: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	rewards = root.get_node("Rewards")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_opened.clear()
	events.special_room_opened.connect(_on_opened)
	input.add_virtual_device(0)


func after_each() -> void:
	events.special_room_opened.disconnect(_on_opened)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _on_opened(room: int, fill: StringName, table: StringName, area: Rect2, spots: PackedVector2Array, board: Vector2) -> void:
	_opened.append([room, fill, table, area, spots, board])


## The shelf items lying in room `room` (`Rewards.shelf` views).
func _shelf_of(room: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in rewards.call(&"shelf"):
		if int(item["room"]) == room:
			out.append(item)
	return out


func test_every_later_biome_s_rest_room_holds_a_campfire_and_a_shop() -> void:
	for held: int in SEEDS_OF:
		for seed_value: int in SEEDS_OF[held]:
			var walk := WorldWalk.new(root)
			if not walk.begin(seed_value, held):
				check(false, "%d biomes, seed %d: the world starts" % [held, seed_value])
				continue
			var biome: BiomeWorld = flow.biome
			for of_biome in range(1, walk.map.world_biomes()):
				var rest: int = walk.map.first_room(of_biome)
				var what: String = "%d biomes, seed %d, biome %d's rest room %d" % [held, seed_value, of_biome, rest]
				check_equal(walk.map.room_kinds[rest], &"rest", "%s: of kind rest" % what)
				_opened.clear()
				flow.call(&"_open_special_room", rest)
				var fills: Array = _opened.map(func(row: Array) -> StringName: return row[1])
				check_equal(fills, [RoomKind.FILL_FOUNTAIN, RoomKind.FILL_SHOP], "%s: opened with one pool, then one shop" % what)
				if _opened.size() != 2:
					continue
				var room: Rect2 = biome.room_rect(rest)
				var pool: Rect2 = _opened[0][3]
				var spots: PackedVector2Array = _opened[1][4]
				check(pool.has_area() and room.encloses(pool), "%s: its pool inside the room" % what)
				check_equal(_opened[1][2], &"shelf", "%s: its shelf the shop table's" % what)
				check_equal(spots.size(), SHELF_SPOTS, "%s: a spot a shelf zone" % what)
				var apart: bool = true
				for spot: Vector2 in spots:
					apart = apart and room.has_point(spot) and not pool.grow(8.0).has_point(spot)
				check(apart, "%s: every shelf spot inside the room and off the pool" % what)
				check(float(rewards.call(&"pool_left", rest)) > 0.0, "%s: its pool filled" % what)
				check_equal(_shelf_of(rest).size(), SHELF_SPOTS, "%s: its shelf stocked" % what)
				_opened.clear()
				flow.call(&"_open_special_room", rest)
				check_equal(_shelf_of(rest).size(), SHELF_SPOTS, "%s: opened again, the same shelf" % what)
			flow.stop_run()


func test_the_rest_room_heals_and_sells_as_it_is_walked_into() -> void:
	var walk := WorldWalk.new(root)
	check(walk.start(1), "the world and its walk start")
	var rest: int = walk.map.first_room(1)
	for at in walk.places.size() + 2:
		walk.play(at)
	var wizard := flow.get_wizard(0) as Actor
	check_equal(wizard.room, rest, "the wizard stands in the second biome's rest room")
	var opened: Array = _opened.filter(func(row: Array) -> bool: return row[0] == rest)
	check_equal(opened.size(), 2, "entered: its pool and its shop opened")
	var shelf: Array[Dictionary] = _shelf_of(rest)
	check_equal(shelf.size(), SHELF_SPOTS, "its shelf stocked")
	var signs: Array = (rewards.call(&"signs") as Array).filter(func(row: Dictionary) -> bool: return int(row["room"]) == rest)
	check_equal(signs.size(), 1, "its reroll sign")
	var full: float = float(rewards.call(&"pool_left", rest))
	check(full > 0.0, "its pool filled")
	# The campfire's heal: a hurt wizard standing in the pool draws on it.
	var pool: Rect2 = opened[0][3]
	wizard.health.health = wizard.health.health * 0.5
	var hurt: float = wizard.health.health
	wizard.set_local_place(pool.get_center())
	for _tick in 60:
		tick.run(DT)
	check(wizard.health.health > hurt, "healed in the pool (%.1f from %.1f)" % [wizard.health.health, hurt])
	check(float(rewards.call(&"pool_left", rest)) < full, "the pool drawn on")
	# The shop sells: coins enough, at an item, A buys it.
	rewards.call(&"_add_coins", 0, 999)
	var item: Dictionary = shelf[0]
	wizard.set_local_place(item["at"])
	tick.run(DT)
	events.apply_command(&"shelf_buy_requested", [0, int(item["number"])])
	tick.run(DT)
	var left: Array[Dictionary] = _shelf_of(rest)
	check_equal(left.size(), SHELF_SPOTS - 1, "bought: one item fewer on its shelf")
	check(not left.any(func(row: Dictionary) -> bool: return row["number"] == item["number"]), "the item bought is gone")


func test_the_rest_room_s_shop_is_keyed_apart_and_shifts_no_other_shop() -> void:
	var content: RunContent = registry.call(&"run_content")
	var table := registry.call(&"get_resource", RewardsScript.TABLES, &"shelf") as RewardTable
	var spots := PackedVector2Array()
	for at in SHELF_SPOTS:
		spots.append(Vector2(32.0 * at, 0.0))
	var shop_room: int = 7
	var rest_room: int = 23
	var alone := Altars.new()
	alone.stock(shop_room, &"shelf", table, spots, Vector2.ZERO, Sim.seeded(5), content.cards, PackedFloat64Array(), registry)
	var after_rest := Altars.new()
	var sim: Sim = Sim.seeded(5)
	after_rest.stock(rest_room, &"shelf", table, spots, Vector2.ZERO, sim, content.cards, PackedFloat64Array(), registry)
	after_rest.stock(shop_room, &"shelf", table, spots, Vector2.ZERO, sim, content.cards, PackedFloat64Array(), registry)
	check_equal(_stock_of(after_rest, shop_room), _stock_of(alone, shop_room), "a shop's stock is the same with the rest room's stocked before it")
	check_equal(after_rest.shop_rolls[after_rest.shop_of(shop_room)], alone.shop_rolls[alone.shop_of(shop_room)], "counted by its own counters")
	# A reroll at the rest room's altar counts on its own shop alone.
	var before: PackedInt32Array = after_rest.shop_rolls.duplicate()
	var rest_altar: int = after_rest.altar_rooms.find(rest_room)
	after_rest.reroll_altar(rest_altar, table, sim, content.cards, PackedFloat64Array(), registry)
	check_equal(after_rest.shop_rolls[after_rest.shop_of(shop_room)], before[after_rest.shop_of(shop_room)], "a reroll at the rest room never counts on another shop")
	check_equal(after_rest.shop_rolls[after_rest.shop_of(rest_room)], before[after_rest.shop_of(rest_room)] + 1, "it counts on the rest room's own")
	check_equal(_stock_of(after_rest, rest_room).size(), SHELF_SPOTS, "the rest room's own shelf full")


## The items of room `room`'s shop in `altars`: each one's kind, id, count and price, in order.
func _stock_of(altars: Altars, room: int) -> Array:
	var out: Array = []
	for at in altars.item_numbers.size():
		if altars.item_rooms[at] == room:
			out.append([altars.item_kinds[at], altars.item_ids[at], altars.item_counts[at], altars.item_prices[at]])
	return out

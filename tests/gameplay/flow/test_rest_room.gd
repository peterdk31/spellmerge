extends "res://tests/support/suite.gd"
## The rest room's campfire (open-world OW11; the owner, 2026-12-11: each later biome's entrance, its
## rest room, holds a campfire, its heal, and no shop; content/room_kinds/rest.tres `holds`), on the
## real autoloads:
## - every later biome's rest room, over several seeds and worlds of two and three biomes, is opened
##   with one fountain's pool (the campfire's heal) and nothing else, laid at its template's `fountain`
##   zone inside the room, and holds no shelf;
## - walked into, it heals a hurt wizard standing in its pool.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const DT: float = 1.0 / 60.0
## Worlds checked, by how many biomes they hold.
const SEEDS_OF: Dictionary = {2: [1, 2, 3, 5], 3: [1, 4]}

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


func test_every_later_biome_s_rest_room_holds_a_campfire_and_no_shop() -> void:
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
				check_equal(fills, [RoomKind.FILL_FOUNTAIN], "%s: opened with one pool and nothing else" % what)
				if _opened.size() != 1:
					continue
				var pool: Rect2 = _opened[0][3]
				check(pool.has_area() and biome.room_rect(rest).encloses(pool), "%s: its pool inside the room" % what)
				check(float(rewards.call(&"pool_left", rest)) > 0.0, "%s: its pool filled" % what)
				check(_shelf_of(rest).is_empty(), "%s: no shelf" % what)
			flow.stop_run()


func test_the_rest_room_heals_as_it_is_walked_into() -> void:
	var walk := WorldWalk.new(root)
	check(walk.start(1), "the world and its walk start")
	var rest: int = walk.map.first_room(1)
	for at in walk.places.size() + 2:
		walk.play(at)
	var wizard := flow.get_wizard(0) as Actor
	check_equal(wizard.room, rest, "the wizard stands in the second biome's rest room")
	var opened: Array = _opened.filter(func(row: Array) -> bool: return row[0] == rest)
	check_equal(opened.size(), 1, "entered: its pool opened, and nothing else")
	check(_shelf_of(rest).is_empty(), "no shelf")
	check(not (rewards.call(&"signs") as Array).any(func(row: Dictionary) -> bool: return int(row["room"]) == rest), "no reroll sign")
	var full: float = float(rewards.call(&"pool_left", rest))
	check(full > 0.0, "its pool filled")
	if opened.is_empty():
		return
	# The campfire's heal: a hurt wizard standing in the pool draws on it.
	var pool: Rect2 = opened[0][3]
	wizard.health.health = wizard.health.health * 0.5
	var hurt: float = wizard.health.health
	wizard.set_local_place(pool.get_center())
	for _tick in 60:
		tick.run(DT)
	check(wizard.health.health > hurt, "healed in the pool (%.1f from %.1f)" % [wizard.health.health, hurt])
	check(float(rewards.call(&"pool_left", rest)) < full, "the pool drawn on")

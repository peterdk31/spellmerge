extends "res://tests/support/suite.gd"
## Every view draws only what it sees: the engine leaves a canvas item out of a view by the box of all
## it draws, so a look that draws things standing about the world on one item is drawn whole by each
## of four views, wherever they look (300 of 615 draw calls a frame were the puzzle boards', docs/LOG.md,
## 2026-12-24). Four wizards stand far apart in a world of three biomes, two by two in rooms of the
## same kind; no item but those of WHOLE_WORLD, each with its reason, may span more than a room.
##
## **When it names yours:** give each thing an item of its own (`gameplay/feel/place_items.gd`), or
## draw it in a batch. Only a look that costs a view a draw call or two may join WHOLE_WORLD.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const DT: float = 1.0 / 60.0
## A world with every kind of place, islands, puzzles, shrines, a shop and altars among them.
const WORLD_SEED: int = 4
const BIOMES: int = 3
## Ticks for a room's things to be told, laid and drawn.
const SETTLE: int = 6
## How much of the largest room an item may span: its things reach past the walls.
const ROOMS_SPANNED: float = 1.5
## Items that draw the whole world at a draw call or two a view, by name: why.
const WHOLE_WORLD: Dictionary[StringName, String] = {
	&"Dim": "plain rectangles, and one picture's cells as a room lifts",
	&"Landings": "plain rectangles",
	&"LockLooks": "plain rectangles",
	&"GatherDoors": "plain rectangles",
	&"MouthLooks": "plain rectangles, near places alone",
	&"MouthSymbols": "one sheet's pictures, one draw call",
	&"GateWorldMarks": "plain rectangles",
	&"LightApply": "one rectangle over the view",
	&"LightApplyView2": "one rectangle over its view",
	&"LightApplyView3": "one rectangle over its view",
	&"LightApplyView4": "one rectangle over its view",
}

## Looks told of a thing in each of two far rooms, and how many each says it draws. Their numbers begin
## where the game's never reach.
const TOLD: Dictionary[String, StringName] = {"GroundItems": &"count", "RewardItems": &"count", "RuneShrines": &"count", "SpecialRoomLooks": &"items"}
const TOLD_FROM: int = 9000

var feel: Node
var flow: FlowScript
var tick: TickScript
var input: Node


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	feel = root.get_node("Feel")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	for seat in 4:
		input.call(&"add_virtual_device", seat)


func after_each() -> void:
	var events: EventBus = EventBus.of(root)
	for index in 2:
		events.ground_item_changed.emit(TOLD_FROM + index, Vector2.ZERO, {})
		events.reward_item_changed.emit(index, TOLD_FROM + index, Vector2.ZERO, false, EventBus.GONE_QUIETLY, &"")
		events.rune_shrine_changed.emit(TOLD_FROM + index, Vector2.ZERO, 0, false)
		events.shelf_changed.emit(TOLD_FROM + index, Vector2.ZERO, {}, 0, false)
		events.key_shown.emit(TOLD_FROM + index, Vector2.ZERO, false)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.call(&"leave", seat)
	tick.begin_run()


func test_no_look_draws_the_whole_world_on_one_item() -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(WORLD_SEED, BIOMES), "the world starts")
	var room_most := Vector2.ZERO
	for room in walk.map.rooms():
		room_most = room_most.max(flow.biome.room_rect(room).size)
	var pairs: Array[PackedInt32Array] = _pairs(walk.map)
	check(pairs.size() >= 4, "several kinds of room stand twice in the world (%d)" % pairs.size())
	_stand_in(pairs[0] + pairs[1])
	tick.run(DT)
	await process_frame
	_tell_things(pairs[0])
	var wide: Dictionary[String, Vector2] = {}
	for at in range(0, pairs.size(), 2):
		var rooms := PackedInt32Array(pairs[at])
		rooms.append_array(pairs[(at + 1) % pairs.size()])
		_stand_in(rooms)
		for step in SETTLE:
			tick.run(DT)
			await process_frame
		_find_wide(room_most * ROOMS_SPANNED, wide)
	for look: String in TOLD:
		var held: int = (feel.get_node(look) as Object).call(TOLD[look])
		check(held >= 2, "%s has things to draw (%d)" % [look, held])
	for path: String in wide:
		check(false, "%s draws things all over the world on one item (its box %s): every view draws all of it" % [path, wide[path]])


## One thing of each look in each of `rooms`, told on the bus as the game tells it: a world just begun
## has no loot, no chests and no keys yet.
func _tell_things(rooms: PackedInt32Array) -> void:
	var events: EventBus = EventBus.of(root)
	for index in rooms.size():
		var at: Vector2 = flow.projectiles.grid().nearest_ground(flow.biome.room_rect(rooms[index]).get_center(), 400.0)
		var number: int = TOLD_FROM + index
		events.ground_item_changed.emit(number, at, {"tier": 1})
		events.reward_item_changed.emit(index, number, at, true, 1, &"treasure")
		events.rune_shrine_changed.emit(number, at, 1, true)
		events.shelf_changed.emit(number, at, {"kind": "potion"}, 5, true)
		events.key_shown.emit(number, at, true)


## By kind of room, the two of that kind farthest apart.
func _pairs(map: BiomeMap) -> Array[PackedInt32Array]:
	var rooms_of: Dictionary[StringName, PackedInt32Array] = {}
	for room in map.rooms():
		var kind: StringName = map.room_kinds[room]
		if not rooms_of.has(kind):
			rooms_of[kind] = PackedInt32Array()
		rooms_of[kind].append(room)
	var out: Array[PackedInt32Array] = []
	for kind: StringName in rooms_of:
		var best := PackedInt32Array()
		var far: float = 0.0
		for a in rooms_of[kind]:
			for b in rooms_of[kind]:
				var apart: float = flow.biome.room_rect(a).get_center().distance_to(flow.biome.room_rect(b).get_center())
				if apart > far:
					far = apart
					best = PackedInt32Array([a, b])
		if best.size() == 2:
			out.append(best)
	return out


## The four wizards in `rooms`, laid first, as a map teleport lays its target.
func _stand_in(rooms: PackedInt32Array) -> void:
	var middles := PackedVector2Array()
	for room in rooms:
		middles.append(flow.biome.room_rect(room).get_center())
	if flow.laying.want_near(middles):
		flow.call(&"_lay_pieces")
	for seat in 4:
		var wizard := flow.get_wizard(seat) as Actor
		wizard.set_place(flow.projectiles.grid().nearest_ground(middles[seat], 400.0))
		wizard.placed()
		wizard.find_room()


## Each shown item of the world, but a batch, that spans more than `most`, by its path into `wide`.
func _find_wide(most: Vector2, wide: Dictionary[String, Vector2]) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is SubViewport or (node is CanvasLayer and not (node as CanvasLayer).follow_viewport_enabled):
			continue
		stack.append_array(node.get_children(true))
		var item := node as CanvasItem
		if item == null or item is MultiMeshInstance2D or WHOLE_WORLD.has(item.name) or not item.is_visible_in_tree():
			continue
		var box: Rect2 = item.get_global_transform() * RenderingServer.debug_canvas_item_get_rect(item.get_canvas_item())
		if box.size.x > most.x or box.size.y > most.y:
			wide[str(root.get_path_to(item))] = box.size

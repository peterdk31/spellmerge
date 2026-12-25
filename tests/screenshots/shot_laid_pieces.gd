extends "res://tests/support/screenshot.gd"
## Screenshots of a crypt biome laid round the party (open-world OW10a, docs/milestones/open-world.md,
## "Laid around the players"), on the crypt's own map of seed PLAY_SEED:
## - `laid_set`: the map from above, each piece laid (light) or not (dark), the wizard and the reach
##   (`PieceLaying.LAY_DISTANCE`) round it, as the run starts;
## - `laid_map_full`: the large map (a tap of M), every room seen: the rooms not laid are drawn from
##   the map like the rest;
## - `laid_crossing` and `laid_crossing_after`: the wizard walking towards the far end, the frame a
##   piece ahead is laid and half a second later: nothing pops in (it is laid far past the picture);
##   `laid_set_crossing`, the map from above then.

const PLAY_SEED: int = 1
## The diagram's scale (world pixels a picture pixel).
const DIAGRAM: float = 8.0
## How far the wizard is put a frame on its walk (world pixels).
const WALK_STEP: float = 6.0

var _laid: Array[int] = []


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Hud", "Events"]):
		return
	var registry: Node = root.get_node("Registry")
	var crypt := registry.call("get_resource", &"runs", &"crypt") as RunDefinition
	var map: BiomeMap = BiomeGenerator.generate(crypt, registry.call("run_content"), registry.call("run_shapes", crypt), Sim.seeded(PLAY_SEED))
	settle_frames = 30
	root.get_node("PlayerInput").call("join", int(root.get_node("PlayerInput").get("KEYBOARD")))
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	var flow: Node = root.get_node("Flow")
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	EventBus.of(root).piece_laid.connect(func(_id: StringName, number: int, _layout: Node) -> void: _laid.append(number))
	await settle()
	save(_diagram(flow), "laid_set")
	await _map_full(map)
	await _crossing(flow, map)
	flow.call("stop_run")
	await settle(10)


## The large map over the whole biome, every room seen and cleared.
func _map_full(map: BiomeMap) -> void:
	var bus: EventBus = EventBus.of(root)
	for room in map.rooms():
		bus.room_cleared.emit(map.room_templates[room], room)
	var seen := PackedByteArray()
	seen.resize(map.rooms())
	seen.fill(2)
	bus.rooms_seen.emit(seen, false)
	await settle(20)
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(60)
	await shot("laid_map_full")
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(40)


## The wizard walks the rooms' and bridges' middles towards the room farthest from the start; the
## frame a piece is laid ahead is shot, and half a second after.
func _crossing(flow: Node, map: BiomeMap) -> void:
	var biome: BiomeWorld = flow.get("biome")
	var route: PackedVector2Array = _route(biome, map)
	var wizard := flow.call("get_wizard", 0) as Node2D
	var from: Vector2 = Actor.local_place_of(wizard)
	_laid.clear()
	for to: Vector2 in route:
		var steps: int = maxi(ceili(from.distance_to(to) / WALK_STEP), 1)
		for step in steps:
			var at: Vector2 = from.lerp(to, float(step + 1) / steps)
			(wizard as Actor).set_local_place(at)
			await frame_drawn()
			if not _laid.is_empty():
				await shot("laid_crossing")
				save(_diagram(flow), "laid_set_crossing")
				await settle(30)
				await shot("laid_crossing_after")
				return
		from = to
	fail("no piece was laid on the walk")


## The middles of the rooms and bridges from the start room to the room farthest from it by joins.
static func _route(biome: BiomeWorld, map: BiomeMap) -> PackedVector2Array:
	var came := PackedInt32Array()
	came.resize(map.rooms())
	came.fill(-2)
	came[0] = -1
	var order := PackedInt32Array([0])
	var at: int = 0
	while at < order.size():
		var room: int = order[at]
		at += 1
		for bridge in map.bridges():
			for end in 2:
				var other: int = map.end_room(bridge, 1 - end)
				if map.end_room(bridge, end) == room and came[other] == -2:
					came[other] = bridge
					order.append(other)
	var room: int = order[order.size() - 1]
	var back := PackedVector2Array()
	while room != 0 and came[room] >= 0:
		back.append(biome.room_rect(room).get_center())
		var bridge: int = came[room]
		back.append(biome.bridge_rect(bridge).get_center())
		room = map.end_room(bridge, 0) if map.end_room(bridge, 1) == room else map.end_room(bridge, 1)
	back.reverse()
	return back


## The biome from above: each piece laid (light) or not (dark), the wizard (white) and its reach.
func _diagram(flow: Node) -> Image:
	var biome: BiomeWorld = flow.get("biome")
	var area: Rect2 = biome.area().grow(PieceLaying.LAY_DISTANCE.x * 0.25)
	var size := Vector2i(ceili(area.size.x / DIAGRAM), ceili(area.size.y / DIAGRAM))
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.055, 0.047, 0.094))
	var rects: Array[Rect2] = biome.piece_rects()
	for piece in rects.size():
		var box := Rect2i(Vector2i((rects[piece].position - area.position) / DIAGRAM), Vector2i(rects[piece].size / DIAGRAM))
		var laid: bool = biome.is_laid(piece)
		var colour: Color = Color(0.85, 0.78, 0.55) if laid else Color(0.25, 0.22, 0.32)
		if piece >= biome.map.rooms():
			colour = Color(0.65, 0.58, 0.4) if laid else Color(0.2, 0.18, 0.26)
		image.fill_rect(box, colour)
	var wizard: Vector2 = (Actor.local_place_of(flow.call("get_wizard", 0) as Node2D) - area.position) / DIAGRAM
	var reach: Vector2 = PieceLaying.LAY_DISTANCE / DIAGRAM
	var line := Color(0.55, 0.8, 1.0)
	for side: float in [-1.0, 1.0]:
		image.fill_rect(Rect2i(Vector2i(wizard + Vector2(-reach.x, reach.y * side)), Vector2i(int(reach.x * 2.0), 1)), line)
		image.fill_rect(Rect2i(Vector2i(wizard + Vector2(reach.x * side, -reach.y)), Vector2i(1, int(reach.y * 2.0))), line)
	image.fill_rect(Rect2i(Vector2i(wizard) - Vector2i(3, 3), Vector2i(7, 7)), Color.WHITE)
	return image


func _key(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	root.get_node("PlayerInput").call("handle_event", press)

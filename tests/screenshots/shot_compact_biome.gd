extends "res://tests/support/screenshot.gd"
## Screenshots of the crypt's compact biome (the owner, 2026-12-08: the rooms almost wall to wall,
## floating with the void between them, every bridge a short 64 px neck; `MapRules.room_gap`,
## `longest_bridge`, `MapStyle.compact_pull`), made by the crypt's own rules.
##
## Shots: `compact_map_<seed>`, a whole crypt map of seeds 1 to 3, every room and bridge drawn at its
## place and mirroring by the game's ground drawing, a quarter the size (shot_biome_maps.gd's); in play
## on seed PLAY_SEED's map: `compact_bridge`, a wizard on the start room's bridge, the next room dimmed
## beyond it (its unseen dark), each mouth's sign; `compact_seam`, a wizard by a secret room's cracked
## wall (the first seed from SEAM_SEED whose map lays a seam), against a doorway's open mouth; and
## `compact_map_full`, the large map (a tap of M) over the whole biome, every room cleared and seen,
## each a room to teleport to.

const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const VOID := Color(0.055, 0.047, 0.094)
const SEEDS: Array[int] = [1, 2, 3]
## The seed the in-game shots play, and the first seed tried for a map with a seam.
const PLAY_SEED: int = 1
const SEAM_SEED: int = 1


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Hud", "Events"]):
		return
	var registry: Node = root.get_node("Registry")
	var crypt := registry.call("get_resource", &"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.call("run_content")
	var shapes: Dictionary = registry.call("piece_shapes", &"crypt")
	for seed_value: int in SEEDS:
		draw_map(registry, BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value)), "compact_map_%d" % seed_value)
	settle_frames = 30
	root.get_node("PlayerInput").call("join", int(root.get_node("PlayerInput").get("KEYBOARD")))
	var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(PLAY_SEED))
	if not await _start(map):
		return
	await _on_bridge(map, shapes)
	await _map_full(map)
	root.get_node("Flow").call("stop_run")
	await settle(20)
	for seed_value in range(SEAM_SEED, SEAM_SEED + 40):
		var with_seam: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value))
		var seam: int = _seam_of(with_seam, shapes)
		if seam >= 0:
			if await _start(with_seam):
				await _by_seam(with_seam, shapes, seam)
				root.get_node("Flow").call("stop_run")
			break
	await create_timer(0.3).timeout


func _start(map: BiomeMap) -> bool:
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	if not root.get_node("Flow").call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return false
	await settle()
	return true


## A wizard in the middle of the start room's first bridge.
func _on_bridge(map: BiomeMap, shapes: Dictionary) -> void:
	for bridge in map.bridges():
		if map.end_room(bridge, 0) != 0 and map.end_room(bridge, 1) != 0:
			continue
		var near: int = 0 if map.end_room(bridge, 0) == 0 else 1
		var from: Vector2 = socket_at(map, shapes, 0, map.end_socket(bridge, near))
		var to: Vector2 = socket_at(map, shapes, map.end_room(bridge, 1 - near), map.end_socket(bridge, 1 - near))
		Actor.set_place_of(root.get_node("Flow").call("get_wizard", 0) as Node2D, (from + to) * 0.5)
		await settle(60)
		await shot("compact_bridge")
		return
	fail("no bridge off the start room")


## The large map over the whole biome: every room seen and cleared, each one to teleport to.
func _map_full(map: BiomeMap) -> void:
	var bus: EventBus = EventBus.of(root)
	var grid: RoomGrid = root.get_node("Projectiles").call("grid") as RoomGrid
	var rooms := PackedInt32Array()
	var middles := PackedVector2Array()
	for room in map.rooms():
		bus.room_cleared.emit(map.room_templates[room], room)
		if room != 0:
			rooms.append(room)
			middles.append(grid.place_rect(room).get_center())
	bus.teleport_rooms_shown.emit(0, rooms, middles)
	# Every room entered, as after a whole biome walked (Flow tells the party's map so).
	var seen := PackedByteArray()
	seen.resize(map.rooms())
	seen.fill(2)
	bus.rooms_seen.emit(seen, false)
	await settle(20)
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(60)
	await shot("compact_map_full")
	_key(KEY_E, true)
	_key(KEY_E, false)
	await settle(20)


## A wizard in the room a seam leads from, by its cracked wall.
func _by_seam(map: BiomeMap, shapes: Dictionary, seam: int) -> void:
	var host: int = 0 if not _secret(map, map.end_room(seam, 0)) else 1
	var room: int = map.end_room(seam, host)
	var at: Vector2 = socket_at(map, shapes, room, map.end_socket(seam, host))
	var shape: PieceShape = (shapes[map.room_templates[room]] as PieceShape).mirrored(map.room_mirrors[room])
	Actor.set_place_of(root.get_node("Flow").call("get_wizard", 0) as Node2D, at - shape.way_of(map.end_socket(seam, host)) * 96.0)
	await settle(60)
	await shot("compact_seam")


func _seam_of(map: BiomeMap, shapes: Dictionary) -> int:
	if not map.is_made():
		return -1
	for bridge in map.bridges():
		var shape: PieceShape = shapes.get(map.bridge_templates[bridge]) as PieceShape
		if shape != null and shape.seam and (map.end_room(bridge, 0) == 0 or map.end_room(bridge, 1) == 0):
			return bridge
	return -1


static func _secret(map: BiomeMap, room: int) -> bool:
	return map.room_kinds[room] == &"secret"


func _key(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	root.get_node("PlayerInput").call("handle_event", press)


static func socket_at(map: BiomeMap, shapes: Dictionary, room: int, socket: int) -> Vector2:
	var shape: PieceShape = (shapes[map.room_templates[room]] as PieceShape).mirrored(map.room_mirrors[room])
	return map.room_places[room] + shape.socket_at[socket]


## A whole map, every piece drawn at its place, a quarter the size (shot_biome_maps.gd's).
func draw_map(registry: Node, map: BiomeMap, shot_name: String) -> void:
	if not map.is_made():
		fail("no map for %s" % shot_name)
		return
	var pieces: Array = []
	for room: int in map.rooms():
		pieces.append([map.room_templates[room], map.room_places[room], map.room_mirrors[room]])
	for bridge: int in map.bridges():
		pieces.append([map.bridge_templates[bridge], map.bridge_places[bridge], map.bridge_mirrors[bridge]])
	var size := Vector2i.ZERO
	var drawn: Array[Image] = []
	for piece: Array in pieces:
		var image: Image = _drawn(registry as RegistryScript, registry.call("get_resource", &"rooms", piece[0]) as RoomBase, piece[2])
		drawn.append(image)
		size = size.max(Vector2i(piece[1]) + image.get_size())
	var whole := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	whole.fill(VOID)
	for i: int in pieces.size():
		var image: Image = drawn[i]
		whole.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(pieces[i][1]))
	whole.resize(maxi(1, size.x / 4), maxi(1, size.y / 4), Image.INTERPOLATE_BILINEAR)
	save(whole, shot_name)


func _drawn(registry: RegistryScript, room: RoomBase, mirror: int) -> Image:
	var flip := Vector2i(1 if mirror & PieceShape.MIRROR_X else 0, 1 if mirror & PieceShape.MIRROR_Y else 0)
	var spec: Dictionary = ShapeScript.spec(room.ground_shape.data, room.scene, registry, flip)
	var art: Dictionary = ShapeScript.draw(spec)
	var w: int = art["width"]
	var h: int = art["height"]
	var image := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, art["under"])
	var floor_image := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, art["floor"])
	image.blend_rect(floor_image, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return image

extends "res://tests/support/screenshot.gd"
## PROTOTYPE (short-bridges mockup, 2026-12-08; not for merging): the crypt's biome with every room
## a short bridge from the next (gap 0 between templates, 64 px walkways only), against main's.
##
## Shots: `sb_map_main_<seed>` and `sb_map_short_<seed>`, a whole crypt map of the same seed with
## main's walkways and with the short ones, a quarter the size (as shot_biome_maps.gd); `sb_bridge`,
## a wizard on a short bridge in play; `sb_walk_<n>` and `sb_walk_strip`, the walk from the start room
## through its doorway into the next room.

const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const VOID := Color(0.055, 0.047, 0.094)
const SEEDS: Array[int] = [1, 2, 3]
const SHORT: Array[StringName] = [&"crypt_bridge_64", &"crypt_bridge_v64"]
## The seed the in-game shots play.
const PLAY_SEED: int = 1


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel"]):
		return
	var registry: Node = root.get_node("Registry")
	var crypt := registry.call("get_resource", &"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.call("run_content")
	var shapes: Dictionary = registry.call("piece_shapes", &"crypt")
	var main_ids: Array[StringName] = []
	for room: RoomBase in (crypt.biomes[0] as MapRules).biome_walkways(content, shapes):
		if not SHORT.has(room.id):
			main_ids.append(room.id)
	for seed_value: int in SEEDS:
		_use(32.0, main_ids)
		_draw_map(registry, BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value)), "sb_map_main_%d" % seed_value)
		_use(0.0, SHORT)
		_draw_map(registry, BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value)), "sb_map_short_%d" % seed_value)
	_use(0.0, SHORT)
	var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(PLAY_SEED))
	await _play(registry, map, shapes)


func _use(gap: float, ids: Array[StringName]) -> void:
	BiomeGenerator.gap = gap
	BiomeGenerator.walkway_ids = ids


## A wizard on bridge 0 (the start room's), then the walk across it.
func _play(registry: Node, map: BiomeMap, shapes: Dictionary) -> void:
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	input.call("join", int(input.get("KEYBOARD")))
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle()
	var bridge: int = -1
	for b in map.bridges():
		if map.end_room(b, 0) == 0 or map.end_room(b, 1) == 0:
			bridge = b
			break
	if bridge < 0:
		fail("no bridge off the start room")
		return
	var end: int = 0 if map.end_room(bridge, 0) == 0 else 1
	var from: Vector2 = _socket(map, shapes, 0, map.end_socket(bridge, end))
	var to: Vector2 = _socket(map, shapes, map.end_room(bridge, 1 - end), map.end_socket(bridge, 1 - end))
	var way: Vector2 = (to - from).normalized()
	var wizard := flow.call("get_wizard", 0) as Node2D
	Actor.set_place_of(wizard, (from + to) * 0.5)
	await settle(60)
	await shot("sb_bridge")
	# The walk: from inside the start room through its doorway into the next.
	Actor.set_place_of(wizard, from - way * 120.0)
	await settle(60)
	var key: Key = KEY_D
	if way.x < -0.5:
		key = KEY_A
	elif way.y > 0.5:
		key = KEY_S
	elif way.y < -0.5:
		key = KEY_W
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = true
	input.call("handle_event", press)
	var frames: Array[Image] = []
	for i in 7:
		var image: Image = await grab()
		save(image, "sb_walk_%d" % i)
		frames.append(image)
		await settle(22)
	press = InputEventKey.new()
	press.physical_keycode = key
	press.pressed = false
	input.call("handle_event", press)
	# The strip: each frame's middle half, side by side, at half size.
	var cell := Vector2i(640, 360)
	var strip := Image.create(cell.x / 2 * 4, cell.y / 2 * 2, false, Image.FORMAT_RGBA8)
	strip.fill(VOID)
	for i in mini(frames.size(), 8):
		var part: Image = frames[i].get_region(Rect2i(Vector2i(320, 180), cell))
		part.convert(Image.FORMAT_RGBA8)
		part.resize(cell.x / 2, cell.y / 2, Image.INTERPOLATE_BILINEAR)
		strip.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i((i % 4) * cell.x / 2, (i / 4) * cell.y / 2))
	save(strip, "sb_walk_strip")


func _socket(map: BiomeMap, shapes: Dictionary, room: int, socket: int) -> Vector2:
	var shape: PieceShape = (shapes[map.room_templates[room]] as PieceShape).mirrored(map.room_mirrors[room])
	return map.room_places[room] + shape.socket_at[socket]


## A whole map, every piece drawn at its place, a quarter the size (shot_biome_maps.gd's).
func _draw_map(registry: Node, map: BiomeMap, shot_name: String) -> void:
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

extends "res://tests/support/screenshot.gd"
## A debug picture of a run's world as data (open-world OW11a, `WorldGenerator`, `WorldMap`): not a
## game screen (nothing is laid yet: OW11b), the crypt's world of four biomes (the Vaults, the
## Graveyard, the Lost Shore and the Castle Gardens) drawn as rectangles in one world space, each biome's rooms in a colour
## of its own, its bridges darker, each main join white, each hidden join magenta, each rest room
## ringed in gold and the start room ringed white.
##
## Shot: `world_map_4`, the first seed from 0 whose 4-biome world has a hidden join (else seed 0).

const RegistryScript := preload("res://core/registry/registry.gd")
## The most seeds looked through for a world with a hidden join.
const SEEDS: int = 80
## The picture's longest side, in pixels.
const SIDE: float = 1600.0
## The places a world holds.
const PLACES: int = 4
const MARGIN: float = 24.0
const VOID := Color(0.055, 0.047, 0.094)
const BIOME_COLOURS: Array[Color] = [Color(0.36, 0.52, 0.78), Color(0.42, 0.7, 0.44), Color(0.78, 0.5, 0.34), Color(0.62, 0.78, 0.36)]
const MAIN := Color(1, 1, 1)
const HIDDEN := Color(0.95, 0.3, 0.85)
const REST := Color(1.0, 0.82, 0.3)


func take() -> void:
	if not need(["Registry"]):
		return
	var registry := root.get_node("Registry") as RegistryScript
	var crypt: RunDefinition = (registry.get_resource(&"runs", &"crypt") as RunDefinition).copied()
	crypt.world.biomes_held = PLACES
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var picked: WorldMap = null
	for seed_value in SEEDS:
		var world: WorldMap = WorldGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value), 1)
		if not world.is_made():
			continue
		if picked == null:
			picked = world
		if world.join_hidden.has(1):
			picked = world
			break
	if picked == null:
		fail("no 4-biome world was made")
		return
	if not save(_draw(picked, shapes), "world_map_4"):
		fail("the picture was not saved")


## `world` drawn to fit SIDE: rooms, bridges and joins as filled rectangles.
func _draw(world: WorldMap, shapes: Dictionary) -> Image:
	var rooms: Array = []  # [rect, colour, ring]
	var bridges: Array = []  # [rect, colour]
	var bounds := Rect2()
	var first: bool = true
	for biome in world.biomes():
		var map: BiomeMap = world.biome_maps[biome]
		var colour: Color = BIOME_COLOURS[biome % BIOME_COLOURS.size()]
		for room in map.rooms():
			var rect: Rect2 = map.room_shape(room, shapes).rect_at(world.room_place(biome, room))
			var ring: Color = Color(0, 0, 0, 0)
			if room == 0:
				ring = REST if map.room_kinds[0] == &"rest" else MAIN
			rooms.append([rect, colour, ring])
			bounds = rect if first else bounds.merge(rect)
			first = false
		for bridge in map.bridges():
			bridges.append([map.bridge_shape(bridge, shapes).rect_at(world.offsets[biome] + map.bridge_places[bridge]), colour.darkened(0.45)])
	for join in world.joins():
		var shape: PieceShape = (shapes[world.join_templates[join]] as PieceShape).mirrored(world.join_mirrors[join])
		bridges.append([shape.rect_at(world.join_places[join]), HIDDEN if world.is_hidden(join) else MAIN])
	var scale: float = (SIDE - 2.0 * MARGIN) / maxf(bounds.size.x, bounds.size.y)
	var size := Vector2i(ceili(bounds.size.x * scale + 2.0 * MARGIN), ceili(bounds.size.y * scale + 2.0 * MARGIN))
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	image.fill(VOID)
	var to_picture := func(rect: Rect2) -> Rect2i:
		var at: Vector2 = (rect.position - bounds.position) * scale + Vector2(MARGIN, MARGIN)
		return Rect2i(Vector2i(at.round()), Vector2i((rect.size * scale).round()).max(Vector2i(2, 2)))
	for room: Array in rooms:
		var area: Rect2i = to_picture.call(room[0])
		var ring: Color = room[2]
		if ring.a > 0.0:
			image.fill_rect(area.grow(4), ring)
		image.fill_rect(area, room[1])
		image.fill_rect(area.grow(-2), (room[1] as Color).lightened(0.15))
	for bridge: Array in bridges:
		image.fill_rect(to_picture.call(bridge[0]), bridge[1])
	return image

extends "res://tests/support/screenshot.gd"
## A debug picture of a chamber run's map as data (docs/milestones/chamber-runs.md, CH1b;
## `ChamberGenerator`, `ChamberMap`): not a game screen. A block a level, the first on top; a column a
## row of rooms, from the level's first room on the left to its boss on the right; each room its
## template's rectangle in its kind's colour, and a line for each door, from the room it stands in to
## the room it leads to (a boss's to the next level's first room is left out). (The rooms' real places are a square far apart, not this order.)
##
## Shots: `chamber_map_<seed>` for each of SEEDS.

const RegistryScript := preload("res://core/registry/registry.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const SEEDS: Array[int] = [0, 1]
## A room's cell in the picture, and the world pixels a picture's pixel is.
const CELL := Vector2(136.0, 104.0)
const WORLD_A_PIXEL: float = 13.0
const MARGIN: float = 24.0
const VOID := Color(0.055, 0.047, 0.094)
const DOOR := Color(0.62, 0.6, 0.72)
## A kind's colour (any other: grey).
const KINDS: Dictionary = {
	&"start": Color(0.92, 0.92, 0.95),
	&"chamber_cards": Color(0.36, 0.52, 0.78),
	&"shop": Color(0.95, 0.78, 0.3),
	&"spellmerger": Color(0.7, 0.42, 0.85),
	&"rest": Color(0.42, 0.74, 0.44),
	&"boss": Color(0.84, 0.32, 0.3),
}


func take() -> void:
	if not need(["Registry"]):
		return
	var registry := root.get_node("Registry") as RegistryScript
	var shapes: Dictionary = registry.run_shapes(ChamberMaps.definition(registry))
	for seed_value in SEEDS:
		var map: ChamberMap = ChamberMaps.made(registry, seed_value)
		if not map.is_made():
			fail("seed %d made no map" % seed_value)
			return
		if not save(_draw(map, shapes), "chamber_map_%d" % seed_value):
			fail("the picture was not saved")
			return


func _draw(map: ChamberMap, shapes: Dictionary) -> Image:
	# Each row's rooms, and the picture's size by the longest and the widest.
	var rows: Dictionary = {}
	var across: int = 0
	var columns: int = 0
	for room in map.rooms():
		var key := Vector2i(map.biome_of(room), map.row_of(room))
		if not rows.has(key):
			rows[key] = []
		(rows[key] as Array).append(room)
		across = maxi(across, (rows[key] as Array).size())
		columns = maxi(columns, key.y + 1)
	var block: float = float(across) * CELL.y + MARGIN
	var image := Image.create(ceili(float(columns) * CELL.x + 2.0 * MARGIN), ceili(float(map.biome_ids.size()) * block + MARGIN), false, Image.FORMAT_RGB8)
	image.fill(VOID)
	var middles := PackedVector2Array()
	middles.resize(map.rooms())
	for key: Vector2i in rows:
		var held: Array = rows[key]
		for at in held.size():
			var down: float = (float(across - held.size()) * 0.5 + float(at) + 0.5) * CELL.y
			middles[held[at]] = Vector2(MARGIN + (float(key.y) + 0.5) * CELL.x, MARGIN + float(key.x) * block + down)
	for door in map.doors():
		if map.biome_of(map.door_room(door)) == map.biome_of(map.door_to(door)):
			_line(image, middles[map.door_room(door)], middles[map.door_to(door)])
	for room in map.rooms():
		var size: Vector2 = map.room_shape(room, shapes).rect_at(Vector2.ZERO).size / WORLD_A_PIXEL
		var area := Rect2i(Vector2i((middles[room] - size * 0.5).round()), Vector2i(size.round()))
		var colour: Color = KINDS.get(map.room_kinds[room], Color(0.5, 0.5, 0.5))
		image.fill_rect(area.grow(3), VOID)
		image.fill_rect(area, colour.darkened(0.35))
		image.fill_rect(area.grow(-3), colour)
	return image


## A door's line, two pixels wide.
func _line(image: Image, from: Vector2, to: Vector2) -> void:
	var steps: int = ceili(from.distance_to(to))
	for step in steps + 1:
		image.fill_rect(Rect2i(Vector2i(from.lerp(to, float(step) / float(maxi(steps, 1))).round()), Vector2i(2, 2)), DOOR)

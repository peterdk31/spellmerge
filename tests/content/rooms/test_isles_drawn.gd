extends "res://tests/support/suite.gd"
## The rooms drawn with an island across a gap (docs/milestones/across-the-void.md; content/rooms/README.md,
## "An island across a gap"): found by their zones, each checked on the grid the game lays, every way it
## may be mirrored. The gap round it is a crossing's width everywhere (tests/content/rooms/test_ways_across.gd
## plays every way over it at GAP_LEAST to GAP_MOST), no walk reaches it from the room, one does once its
## bridge is up, and its ward leaves nobody a place to stand on it. Never in a boss's hall, and none a walk
## between the room's doors needs.

const RegistryScript := preload("res://core/registry/registry.gd")

const GAP_LEAST: float = 48.0
const GAP_MOST: float = 64.0
## A wizard's circle against the walls and lips.
const FEET: float = 6.0
## Worlds and chamber runs made.
const SEEDS: int = 8
const CELL: float = RoomGrid.WALL_CELL

var _registry: RegistryScript


func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _isled() -> Array[RoomBase]:
	var out: Array[RoomBase] = []
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.places().zone(IsleKind.ZONE_ISLE).has_area():
			out.append(room)
	return out


## `places`' room on a grid of its own, as the game lays one.
func _grid(room: RoomBase, places: RoomPlaces, mirror: int) -> RoomGrid:
	var grid := RoomGrid.new()
	grid.size_to(Rect2(Vector2.ZERO, places.size))
	var layout: Node = own(room.scene.instantiate()) as Node
	for wall: Rect2 in RoomPlaces.wall_rects(layout):
		grid.add_wall(RoomPlaces._flip_box(wall, mirror, places.size, Vector2.ZERO))
	for hole: Rect2 in places.holes:
		grid.add_hole(hole)
	return grid


## Every cell a walk from `from` comes to, a wizard's circle at each cell's middle.
func _walked(grid: RoomGrid, from: Vector2) -> Dictionary[Vector2i, bool]:
	var seen: Dictionary[Vector2i, bool] = {}
	var open: Array[Vector2i] = [Vector2i((from / CELL).floor())]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		var at: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * CELL
		if seen.has(cell) or not grid.bounds().has_point(at) or not _stands(grid, at):
			continue
		seen[cell] = true
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			open.append(cell + side)
	return seen


func _stands(grid: RoomGrid, at: Vector2) -> bool:
	return not grid.circle_blocked(at, FEET, true)


func _reaches(walked: Dictionary[Vector2i, bool], at: Vector2) -> bool:
	return walked.has(Vector2i((at / CELL).floor()))


func test_there_are_some_in_the_crypt_and_the_graveyard_and_none_in_a_bosss_hall() -> void:
	var biomes: Dictionary[StringName, int] = {}
	for room: RoomBase in _isled():
		biomes[room.biome] = biomes.get(room.biome, 0) + 1
		check(room.kinds.has(&"fight") and not room.kinds.has(&"boss"), "%s is a fight's room, never a boss's: %s" % [room.id, room.kinds])
	check(biomes.get(&"crypt", 0) >= 3, "the crypt has some: %s" % biomes)
	check(biomes.get(&"graveyard", 0) >= 2, "the graveyard has some: %s" % biomes)


func test_no_walk_reaches_an_island_until_its_bridge_is_up() -> void:
	for room: RoomBase in _isled():
		for mirror in 4:
			var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, room.places().size)
			var name: String = "%s mirrored %d" % [room.id, mirror]
			var isle: Rect2 = places.zone(IsleKind.ZONE_ISLE)
			var plate: Vector2 = places.zone(IsleKind.ZONE_PLATE).get_center().floor()
			var middle: Vector2 = places.zone(IsleKind.ZONE_GIFTS).get_center().floor()
			var bridge: Rect2 = places.zone(IsleKind.ZONE_BRIDGE)
			var grid: RoomGrid = _grid(room, places, mirror)
			var start: Vector2 = places.socket_at[0] if places.player_spawns.is_empty() else places.player_spawns[0]
			var walked: Dictionary[Vector2i, bool] = _walked(grid, start)
			check(walked.size() > 200, "%s: a walk from its start goes round the room (%d cells)" % [name, walked.size()])
			var stood: int = 0
			for at: Vector2 in Isles.floor_of(places, isle):
				if not grid.circle_blocked(at, 1.0, true):
					stood += 1
				check(not _reaches(walked, at), "%s: no walk comes to its island at %s" % [name, at])
			check(stood > 60, "%s: there is floor to stand on (%d cells)" % [name, stood])
			for spawn: Vector2 in places.enemy_spawns:
				check(_reaches(walked, spawn), "%s: the foe at %s stands in the room" % [name, spawn])
			for facing in places.socket_at.size():
				var inside: Vector2 = places.socket_at[facing] - RoomSocket.way(places.socket_facing[facing]) * 20.0
				check(_reaches(walked, inside), "%s: every door is walked to without the gap (%s)" % [name, inside])
			# What lies there, and its plate, on floor of the island.
			for kind: Resource in _registry.get_all(IsleKind.FOLDER):
				for spot: Vector2 in (kind as IsleKind).spots(middle):
					check(isle.has_point(spot) and _stands(grid, spot), "%s: %s's spot %s is on the island" % [name, (kind as IsleKind).id, spot])
			check(isle.has_point(plate) and _stands(grid, plate), "%s: its plate %s is on the island" % [name, plate])
			# Its ward's cells hold every place to stand.
			var wards := PackedInt32Array()
			for at: Vector2 in Isles.floor_of(places, isle):
				wards.append(grid.cell_of(at))
			grid.mark_cells(wards, 1)
			check(not _stands(grid, middle) and not _stands(grid, plate), "%s: warded, nobody stands on it" % name)
			grid.mark_cells(wards, -1)
			grid.cut(bridge)
			walked = _walked(grid, start)
			check(_reaches(walked, plate) and _reaches(walked, middle), "%s: over its bridge, a walk comes to it" % name)


## The gap measured cell by cell: from every place to stand on the island, straight out, the holes'
## cells to the first floor a walk of the room comes to.
func test_the_gap_is_a_crossings_width() -> void:
	for room: RoomBase in _isled():
		var places: RoomPlaces = room.places()
		var grid: RoomGrid = _grid(room, places, 0)
		var start: Vector2 = places.socket_at[0] if places.player_spawns.is_empty() else places.player_spawns[0]
		var walked: Dictionary[Vector2i, bool] = _walked(grid, start)
		var isle: Dictionary[Vector2i, bool] = _walked(grid, places.zone(IsleKind.ZONE_PLATE).get_center())
		check(isle.size() > 40 and isle.size() < 500, "%s: the island is one piece (%d cells)" % [room.id, isle.size()])
		# Every scrap of its floor lies in its box, so the ward leaves no sliver to land on.
		var box: Rect2 = places.zone(IsleKind.ZONE_ISLE)
		for cell: Vector2i in isle:
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var at: Vector2 = (Vector2(cell + Vector2i(dx, dy)) + Vector2(0.5, 0.5)) * CELL
					if not box.has_point(at):
						check(grid.circle_blocked(at, 1.0, true), "%s: no floor of the island outside its box at %s" % [room.id, at])
		var least: float = INF
		var crossings: int = 0
		for cell: Vector2i in isle:
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if isle.has(cell + way):
					continue
				var holes: int = 0
				for step in range(1, 16):
					var at: Vector2i = cell + way * step
					if grid.circle_blocked((Vector2(at) + Vector2(0.5, 0.5)) * CELL, 1.0):
						# The dark round the room, a wall: no way over there.
						break
					if walked.has(at):
						least = minf(least, float(holes) * CELL)
						if float(holes) * CELL <= GAP_MOST:
							crossings += 1
						break
					if grid.is_hole((Vector2(at) + Vector2(0.5, 0.5)) * CELL):
						holes += 1
		check(least >= GAP_LEAST, "%s: nowhere narrower than %s px (%s)" % [room.id, GAP_LEAST, least])
		check(crossings >= 6, "%s: a crossing's width in many places (%d, least %s)" % [room.id, crossings, least])


## About one fight room in six has one in the places with such rooms (the beach has none yet), over the worlds and the chamber runs the game makes; never a
## room that is not a fight's, and at most a few a biome.
func test_about_one_room_in_six_has_one() -> void:
	var run := _registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = _registry.run_content()
	var shapes: Dictionary = _registry.run_shapes(run)
	var isled: Array[StringName] = []
	var places: Array[StringName] = []
	for room: RoomBase in _isled():
		isled.append(room.id)
		places.append(room.biome)
	var rooms: int = 0
	var found: int = 0
	var fights: int = 0
	for seed_value in SEEDS:
		var world: WorldMap = WorldGenerator.generate(run, content, shapes, Sim.seeded(seed_value), 1)
		if not world.is_made():
			continue
		for map: BiomeMap in world.biome_maps:
			if not places.has(map.biome):
				continue
			for room in map.rooms():
				rooms += 1
				var is_fight: bool = map.room_kinds[room] == &"fight"
				fights += 1 if is_fight else 0
				if isled.has(map.room_templates[room]):
					found += 1
					check(map.room_kinds[room] != &"boss", "seed %d: never a boss's hall" % seed_value)
	check(float(found) / float(fights) > 0.1 and float(found) / float(fights) < 0.3, "about one fight in six: %d of %d" % [found, fights])
	var chambers := _registry.get_resource(&"runs", &"chambers") as RunDefinition
	shapes = _registry.run_shapes(chambers)
	found = 0
	rooms = 0
	for seed_value in SEEDS:
		var map: ChamberMap = ChamberGenerator.generate(chambers, content, shapes, Sim.seeded(seed_value), 1)
		for room in map.rooms():
			rooms += 1
			found += 1 if isled.has(map.room_templates[room]) else 0
	check(found > 0, "a chamber run has them too")


## The secret shop's look and every kind's numbers are sound, its table there.
func test_every_kind_is_sound() -> void:
	var holds: Dictionary[StringName, bool] = {}
	for item: Resource in _registry.get_all(IsleKind.FOLDER):
		var kind := item as IsleKind
		check(kind != null, "a kind")
		check_equal(kind.problems(), PackedStringArray(), "%s is sound" % kind.id)
		check(_registry.get_resource(&"rewards", kind.table) is RewardTable, "%s: its table %s is there" % [kind.id, kind.table])
		holds[kind.holds] = true
	check_equal(holds.size(), 3, "a chest, a shop and pedestals")
	check(_registry.get_resource(IsleKind.FOLDER, &"shop") != null, "the secret shop among them")

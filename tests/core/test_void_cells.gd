extends "res://tests/support/suite.gd"
## The void and built walls in the room grid (Void Step, the owner, 2026-12-09; core/projectiles/
## room_grid.gd, "The void and built walls"): every wall a room or a door lays is built
## (`RoomGrid.BUILT_CELL`); the dark between a biome's pieces and a piece's ground's edge off its slab
## are the void (a room wall alone); the grid's outer ring round the void is built. A body that walks
## the void minds no room's mark (`walk_mask`), so it crosses the void and stops at everything built,
## a mouth as it would and a solid shot's stone; to everything else the void is a wall as ever. The
## walk handed the kernel that mask gives the GDScript twin's bits (`walk_body`, `walk_place`), and a
## biome lays its pieces' edges as the void (`PieceShape.edge_walls`, `BiomeWorld`).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const CELL: float = RoomGrid.WALL_CELL
const AREA := Rect2(-256.0, -256.0, 512.0, 512.0)
const ROOM := Rect2(-192.0, -128.0, 160.0, 256.0)
const OTHER := Rect2(64.0, -128.0, 128.0, 256.0)

var _grid: RoomGrid


func before_each() -> void:
	_grid = RoomGrid.new()
	_grid.size_to(AREA)


func after_each() -> void:
	WallSlide.use_native(true)
	super.after_each()


func test_a_rooms_walls_are_built_and_its_edge_and_the_dark_are_the_void() -> void:
	_grid.add_wall(Rect2(-160.0, -64.0, 16.0, 16.0))
	_grid.add_wall(Rect2(-40.0, -128.0, 8.0, 256.0), false)
	_grid.wall_outside([ROOM, OTHER] as Array[Rect2])
	check_equal(_grid.cell_at(Vector2(-156.0, -60.0)), RoomGrid.ROOM_CELL | RoomGrid.BUILT_CELL, "a room's own wall is built")
	check_equal(_grid.cell_at(Vector2(-36.0, 0.0)), RoomGrid.ROOM_CELL, "its slab's edge is the void")
	check_equal(_grid.cell_at(Vector2(0.0, 0.0)), RoomGrid.ROOM_CELL, "the dark between the pieces is the void")
	check(_grid.is_void(Vector2(0.0, 0.0)) and _grid.is_void(Vector2(-36.0, 0.0)) and not _grid.is_void(Vector2(-156.0, -60.0)) and not _grid.is_void(Vector2(-100.0, 0.0)), "the void is told by its mark alone")
	check_equal(_grid.cell_at(AREA.position + Vector2(4.0, 4.0)), RoomGrid.ROOM_CELL | RoomGrid.BUILT_CELL, "the grid's outer ring is built")
	check_equal(_grid.cell_at(AREA.end - Vector2(4.0, 120.0)), RoomGrid.ROOM_CELL | RoomGrid.BUILT_CELL, "on every side")
	check_equal(_grid.cell_at(AREA.position + Vector2(12.0, 12.0)), RoomGrid.ROOM_CELL, "inside it, the void")
	check(not _grid.line_clear(Vector2(-100.0, 0.0), Vector2(100.0, 0.0)), "to a shot the void is a wall")
	check(not _grid.sight_clear(Vector2(-100.0, 0.0), Vector2(100.0, 0.0)), "and to sight")


func test_doors_cuts_and_a_restore_keep_the_built_mark_right() -> void:
	var mouth := Rect2(-32.0, -8.0, 8.0, 16.0)
	_grid.wall_outside([ROOM, OTHER, Rect2(-32.0, -8.0, 96.0, 16.0)] as Array[Rect2])
	_grid.add_mouth(mouth)
	_grid.shut_mouth(mouth, true)
	check_equal(_grid.cell_at(mouth.get_center()), RoomGrid.MOUTH_CELL | RoomGrid.ROOM_CELL | RoomGrid.BUILT_CELL, "a shut door is built: nobody walks it, a void walker neither")
	_grid.shut_mouth(mouth, false)
	check_equal(_grid.cell_at(mouth.get_center()), RoomGrid.MOUTH_CELL, "opened, a mouth alone again")
	_grid.add_wall(Rect2(-100.0, 40.0, 16.0, 16.0))
	_grid.cut(Rect2(-100.0, 40.0, 8.0, 16.0))
	check_equal(_grid.cell_at(Vector2(-96.0, 44.0)), 0, "a cut takes every mark")
	check_equal(_grid.cell_at(Vector2(-88.0, 44.0)), RoomGrid.ROOM_CELL | RoomGrid.BUILT_CELL, "beside it the wall stands, built")
	var stone := PackedInt32Array([_index(Vector2(-88.0, 44.0)), _index(Vector2(0.0, 100.0))])
	_grid.mark_cells(stone, 1)
	check_equal(_grid.cell_at(Vector2(0.0, 100.0)), RoomGrid.ROOM_CELL | 1, "a solid shot's stone on the void counts beside its mark")
	_grid.rebuild_derived()
	check_equal(_grid.cell_at(Vector2(-88.0, 44.0)), RoomGrid.ROOM_CELL | RoomGrid.BUILT_CELL, "a restore's recount keeps the built mark")
	check_equal(_grid.cell_at(Vector2(0.0, 100.0)), RoomGrid.ROOM_CELL, "and the void's")
	check_equal(RoomGrid.SOLID_MOST & RoomGrid.MARKS, 0, "the stones' count never reaches a mark")


func test_a_void_walker_minds_every_bit_but_the_rooms() -> void:
	_grid.add_mouth(Rect2(0.0, 0.0, 8.0, 8.0))
	check_equal(_grid.walk_mask(false, false), 255, "a body minds every bit")
	check_equal(_grid.walk_mask(true, false), RoomGrid.PAST_MOUTHS, "a wizard all but the mouth's")
	check_equal(_grid.walk_mask(true, true), RoomGrid.PAST_MOUTHS & ~RoomGrid.ROOM_CELL, "a void walker all but the mouth's and the room's")
	check_equal(_grid.walk_mask(false, true), 255 & ~RoomGrid.ROOM_CELL, "sealed in, the mouths stop it still")
	check((_grid.walk_mask(true, true) & RoomGrid.BUILT_CELL) != 0 and (_grid.walk_mask(true, true) & RoomGrid.SOLID_MOST) == RoomGrid.SOLID_MOST, "it minds a built wall and every stone")


func test_a_void_walker_slides_on_built_walls_and_stones_over_the_void() -> void:
	_grid.add_wall(Rect2(-40.0, -128.0, 8.0, 256.0), false)
	_grid.add_wall(Rect2(64.0, -16.0, 16.0, 32.0))
	_grid.wall_outside([ROOM, OTHER] as Array[Rect2])
	for native in [false, true]:
		WallSlide.use_native(native)
		var walked: Vector2 = _grid.slide_body(Vector2(-60.0, 0.0), Vector2(150.0, 0.0), 6.0, false, true, true)
		check_equal(walked.x, 58.0, "native %s: across the edge and the dark to the built wall's face" % native)
		check_equal(_grid.slide_body(Vector2(-60.0, 0.0), Vector2(150.0, 0.0), 6.0, false, true, false).x, -46.0, "native %s: without it, stopped at the slab's edge" % native)
	var stone: PackedInt32Array = _grid.lay_solid(Vector2(0.0, -40.0), Vector2(0.0, 40.0), 4.0, PackedInt32Array())
	check(not stone.is_empty(), "a Wall card's stone laid over the void")
	check(_grid.slide_body(Vector2(-60.0, 0.0), Vector2(150.0, 0.0), 6.0, false, true, true).x < 0.0, "it stops a void walker too")


## The walk handed the kernel with the void walker's mask gives its GDScript twin's bits, over a seeded
## spread of starts and moves round the edge, the dark, a built wall, a hole and a mouth.
func test_the_native_void_walk_gives_the_twins_bits() -> void:
	WallSlide.use_native(true)
	if not WallSlide.native_on():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	_grid.add_wall(Rect2(-40.0, -128.0, 8.0, 256.0), false)
	_grid.add_wall(Rect2(64.0, -16.0, 16.0, 32.0))
	_grid.add_mouth(Rect2(-32.0, 40.0, 8.0, 16.0))
	_grid.set_holes([Rect2(-120.0, 64.0, 24.0, 24.0)] as Array[Rect2])
	_grid.wall_outside([ROOM, OTHER, Rect2(-32.0, 40.0, 96.0, 16.0)] as Array[Rect2])
	_grid.add_place(ROOM)
	_grid.add_place(OTHER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1209
	var differ: int = 0
	for n in 400:
		var from := Vector2(rng.randf_range(-200.0, 200.0), rng.randf_range(-200.0, 200.0))
		var motion := Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(-60.0, 60.0))
		var crossed: Vector2 = motion * 0.5 if n % 4 == 0 else Vector2.ZERO
		var through: bool = n % 3 != 0
		var gd_body: Vector3 = _grid.gd_walk_body(from, motion, crossed, 6.0, through, 9.0, true)
		var gd_place: Vector4 = _grid.gd_walk_place(from, motion, crossed, 6.0, through, 9.0, true)
		if var_to_bytes(_grid.walk_body(from, motion, crossed, 6.0, through, 9.0, true)) != var_to_bytes(gd_body) or var_to_bytes(_grid.walk_place(from, motion, crossed, 6.0, through, 9.0, true)) != var_to_bytes(gd_place):
			differ += 1
	check_equal(differ, 0, "every void walk the same to the bit, native and GDScript")


## Every crypt template's ground edge walls are among its walls (so a biome lays each once, as the
## void), mirrored with them; a biome laid lays them as the void and its rooms' own walls built.
func test_a_biome_lays_its_pieces_edges_as_the_void() -> void:
	var registry: Node = root.get_node("Registry")
	var edged: int = 0
	for room: Resource in registry.get_all(&"rooms"):
		var shape: PieceShape = PieceShape.of_room(room as RoomBase)
		if shape == null:
			continue
		for rect: Rect2 in shape.edge_walls:
			check(shape.walls.has(rect), "%s: its edge wall %s is one of its walls" % [shape.id, rect])
		var flipped: PieceShape = shape.mirrored(PieceShape.MIRROR_X | PieceShape.MIRROR_Y)
		for rect: Rect2 in flipped.edge_walls:
			check(flipped.walls.has(rect), "%s mirrored: its edge wall %s is one of its walls" % [shape.id, rect])
		edged += int(not shape.edge_walls.is_empty())
	check(edged > 10, "the crypt's grounds have edges off their slabs (%d)" % edged)
	var projectiles: Node = root.get_node("Projectiles")
	var world: Node2D = own(Node2D.new()) as Node2D
	root.add_child(world)
	var biome: BiomeWorld = BiomeMaps.laid(registry, projectiles, world)
	var grid: RoomGrid = projectiles.call(&"grid") as RoomGrid
	var voids: int = 0
	var rect: Rect2 = biome.room_rect(0)
	for y in range(int(rect.position.y) + 4, int(rect.end.y), 8):
		for x in range(int(rect.position.x) + 4, int(rect.end.x), 8):
			var cell: int = grid.cell_at(Vector2(x, y))
			voids += int((cell & RoomGrid.MARKS) == RoomGrid.ROOM_CELL)
	check(voids > 0, "the start room's slab edges are the void (%d cells)" % voids)
	check(grid.is_void(Vector2(rect.end.x + 16.0, rect.get_center().y)) or grid.place_at(Vector2(rect.end.x + 16.0, rect.get_center().y)) >= 0, "past its rectangle, the dark or a bridge")
	biome.clear()
	world.queue_free()


## The wall grid's index of the cell at `point`.
func _index(point: Vector2) -> int:
	var at: Vector2i = Vector2i(((point - AREA.position) / CELL).floor())
	return at.y * _grid._wall_w + at.x

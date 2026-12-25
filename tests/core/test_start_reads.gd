extends "res://tests/support/suite.gd"
## What a run's start reads of every piece, made faster (2026-12-11, the run's start for three
## biomes), each read as it was, for every room template of the game in every mirroring:
##
## - a piece's cover placed (`CoverLayout.placed`, now row by row) is the cover placed cell by cell as
##   before, whole and within a smaller extent;
## - a layout's extent (`PieceShape.extent_of`, what a mirrored piece's rectangles flip within) is
##   the size of its whole shape (`PieceShape.of`);
## - a shape's reach check (`PieceShape._reach_problems`, its cells shut now by rows then columns)
##   names what the check of each cell's whole square named, for the game's shapes and a made-up
##   shape whose gap is too narrow.
const RegistryScript := preload("res://core/registry/registry.gd")
const GRASS: CoverKind = preload("res://tests/core/fixtures/cover_content/cover/test_grass/test_grass.tres")

const MIRRORS: Array[int] = [0, PieceShape.MIRROR_X, PieceShape.MIRROR_Y, PieceShape.MIRROR_X | PieceShape.MIRROR_Y]
const PLACE := Vector2(1952.0, -640.0)

var _registry: RegistryScript


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _rooms() -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in _registry.get_all(&"rooms"):
		if item is RoomBase and (item as RoomBase).scene != null:
			found.append(item as RoomBase)
	return found


## `placed` as it was, cell by cell.
static func _placed_before(cover: CoverLayout, at: Vector2, mirror: int, extent: Vector2) -> CoverLayout:
	var within: Vector2 = extent if extent.x > 0.0 and extent.y > 0.0 else cover.size
	var out := CoverLayout.new()
	out.size = within
	out.columns = cover.columns
	out.rows = cover.rows
	out.cells.resize(cover.cells.size())
	out.blocked.resize(cover.blocked.size())
	var flip_x: bool = (mirror & PieceShape.MIRROR_X) != 0
	var flip_y: bool = (mirror & PieceShape.MIRROR_Y) != 0
	for y in cover.rows:
		for x in cover.columns:
			var to: int = (cover.rows - 1 - y if flip_y else y) * cover.columns + (cover.columns - 1 - x if flip_x else x)
			var inside: bool = float((x + 1) * CoverLayout.CELL) <= within.x and float((y + 1) * CoverLayout.CELL) <= within.y
			out.cells[to] = cover.cells[y * cover.columns + x] if inside else 0
			out.blocked[to] = cover.blocked[y * cover.columns + x] if inside else CoverLayout.BLOCKED_WALL
	var reach := Vector2(float(cover.columns * CoverLayout.CELL), float(cover.rows * CoverLayout.CELL))
	out.origin = at + Vector2(within.x - reach.x if flip_x else 0.0, within.y - reach.y if flip_y else 0.0)
	return out


func test_a_cover_is_placed_as_it_was() -> void:
	var rooms: Array[RoomBase] = _rooms()
	check(rooms.size() > 10, "the game's rooms are read")
	for room in rooms:
		var kind := GRASS.duplicate() as CoverKind
		kind.biomes = [room.biome] as Array[StringName]
		kind.fill_density = 0.08
		var layout: Node = own(room.build()) as Node
		var cover: CoverLayout = CoverLayout.of_template(layout, room, [kind] as Array[CoverKind])
		var whole: Vector2 = cover.extent if cover.extent.x > 0.0 else cover.size
		for extent: Vector2 in [whole, whole - Vector2(24.0, 40.0)]:
			for mirror: int in MIRRORS:
				var now: CoverLayout = cover.placed(PLACE, mirror, extent)
				var before: CoverLayout = _placed_before(cover, PLACE, mirror, extent)
				var what: String = "%s mirrored %d within %s" % [room.id, mirror, extent]
				check(now.cells == before.cells and now.blocked == before.blocked, "%s: the same cells and blocking" % what)
				check_equal([now.origin, now.size, now.columns, now.rows], [before.origin, before.size, before.columns, before.rows], "%s: the same grid" % what)


func test_a_layouts_extent_is_its_shapes_size() -> void:
	for room in _rooms():
		var layout: Node = own(room.build()) as Node
		check_equal(PieceShape.extent_of(layout), PieceShape.of(layout).size, "%s: its extent is its shape's size" % room.id)


## The reach check as it was: each cell shut where its square of WAY cells holds a blocked one, then
## a flood from the first socket's landing.
static func _reach_before(shape: PieceShape, cells: PackedByteArray, w: int, h: int, named: String) -> PackedStringArray:
	var found := PackedStringArray()
	if shape.sockets() < 2:
		return found
	var blocked := PackedByteArray()
	blocked.resize(w * h)
	for cy in h:
		for cx in w:
			var shut: int = 0
			for dy in PieceShape.WAY:
				for dx in PieceShape.WAY:
					if cx + dx >= w or cy + dy >= h or cells[(cy + dy) * w + cx + dx] != 0:
						shut = 1
			blocked[cy * w + cx] = shut
	var seen := PackedByteArray()
	seen.resize(w * h)
	var queue := PackedInt32Array()
	for cell in shape._cells_in(shape.strip(0, -PieceShape.LANDING, 0.0), w, h):
		if blocked[cell] == 0 and seen[cell] == 0:
			seen[cell] = 1
			queue.append(cell)
	var head: int = 0
	while head < queue.size():
		var cell: int = queue[head]
		head += 1
		var cx: int = cell % w
		var cy: int = cell / w
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + step.x
			var ny: int = cy + step.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var next: int = ny * w + nx
			if blocked[next] == 0 and seen[next] == 0:
				seen[next] = 1
				queue.append(next)
	for i in range(1, shape.sockets()):
		var reached: bool = false
		for cell in shape._cells_in(shape.strip(i, -PieceShape.LANDING, 0.0), w, h):
			if seen[cell] != 0:
				reached = true
				break
		if not reached:
			found.append("%s's socket %d cannot be walked to from socket 0: open the floor between them." % [named, i])
	return found


func _check_reach(shape: PieceShape, what: String) -> void:
	var w: int = ceili(shape.size.x / PieceShape.CELL)
	var h: int = ceili(shape.size.y / PieceShape.CELL)
	var cells: PackedByteArray = shape.blocked_cells()
	check_equal(shape._reach_problems(cells, w, h, what), _reach_before(shape, cells, w, h, what), "%s: its reach named as before" % what)


func test_a_shapes_reach_is_checked_as_it_was() -> void:
	var checked: int = 0
	for room in _rooms():
		var shape: PieceShape = PieceShape.of_room(room)
		if shape == null:
			continue
		for mirror: int in MIRRORS:
			_check_reach(shape.mirrored(mirror), "%s mirrored %d" % [room.id, mirror])
			checked += 1
	check(checked > 40, "the game's shapes checked (%d)" % checked)
	# A made-up room: two sockets across a wall with a one-cell gap (too narrow), then a wide one.
	var made := PieceShape.new()
	made.size = Vector2(256.0, 128.0)
	made.socket_at = PackedVector2Array([Vector2(0.0, 64.0), Vector2(256.0, 64.0)])
	made.socket_facing = PackedInt32Array([RoomSocket.Facing.WEST, RoomSocket.Facing.EAST])
	made.walls = [Rect2(120.0, 0.0, 16.0, 56.0), Rect2(120.0, 64.0, 16.0, 64.0)] as Array[Rect2]
	_check_reach(made, "a one-cell gap")
	check(not _reach_before(made, made.blocked_cells(), 32, 16, "gap").is_empty(), "a one-cell gap is no way")
	made.walls = [Rect2(120.0, 0.0, 16.0, 40.0), Rect2(120.0, 88.0, 16.0, 40.0)] as Array[Rect2]
	_check_reach(made, "a wide gap")

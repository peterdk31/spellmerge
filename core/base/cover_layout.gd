class_name CoverLayout
extends RefCounted
## Where a room's ground cover grows (ground cover GC2, docs/milestones/ground-cover.md, rule 1): a
## grid of cells (`CELL` pixels, half a tile), each holding a cover kind or none, worked out from the
## room and never state. `of` is a pure function of the built room's layout, its `RoomBase` and the
## cover kinds there are, so the game (Flow's layout, heard through `room_built`), the editor's preview
## and every machine work out the same cover, and no roll of the run moves.
##
## Two sources, in order:
##
## 1. **The biome's fill** (when the room's `cover_fill` is on): each kind whose `biomes` names the
##    room's `biome`, in id order, fills the open floor by its own numbers: a cell starts a clump with
##    the chance `fill_density`, a clump reaches between half its `clump_size` and all of it (a disc
##    of cells), keeping `wall_gap` cells from a wall and `keep_gap` from a door, a spawn or a
##    placement. A cell keeps the first kind that fills it.
## 2. **The room's fields** (`CoverField`, its data a `CoverPatch`), in the tree's order, each
##    deciding the cells whose middles lie in its rectangle: its kind with the chance of its
##    `density`, else none (a field of no kind clears them).
## 3. **The floor** (the floor's first slice, docs/milestones/floor.md): the first kind in id order
##    that `fills_floor` takes every cell left, in every room, a door's, a spawn's and a placement's
##    cell too (never one under a wall or a hole).
##
## **At its place** (connected biomes CB3b): a biome lays a room's piece somewhere in the world and maybe
## mirrored (decision 6). `of_piece` reads that from the laid layout (its position and
## `PieceShape.GROUND_MIRROR_META`) and `placed` does it: the template's cells mirrored in whole
## cells, so its clumps are the template's own mirrored, and the grid's corner (`origin`) moved to
## the piece's place. Cells, rectangles and lookups are then world pixels; a room laid as its scene
## (the row run, the editor) has its origin at (0, 0), so world and room pixels are one.
##
## No source ever covers a cell under a wall or a hole (one a wall's or a hole's rectangle overlaps;
## a hole is blocked as a wall, `BLOCKED_WALL`, hub rework HR-H2) or, but for the floor's,
## the cell of a door, a spawn or a placement. The chances come from `hash4`, keyed by the room's id,
## the kind's id, the cell and what the roll is for (`ROLL_*`); never `sim.chance`.

## A cell's side, in pixels: half a tile.
const CELL: int = 16
## What a roll of `hash4` is for (its fourth key), so the rolls of one cell never repeat each other.
## Feel's tuft scatter (GC3) takes its own from `ROLL_TUFT` on.
const ROLL_CLUMP: int = 0
const ROLL_REACH: int = 1
const ROLL_FIELD: int = 2
const ROLL_TUFT: int = 16
## A roll's chance is out of this (the low bits of `hash4`).
const ROLL_RANGE: int = 65536

## The room's key in every roll of its cover (`name_hash` of its id; 0 with no room), Feel's tufts'
## and the editor's included (`CoverTufts`).
var room_key: int = 0
## Where the grid's top left corner lies, in world pixels (`placed`; (0, 0) for a room laid as its
## scene): every cell and rectangle is read from here.
var origin: Vector2 = Vector2.ZERO
## The room's size in pixels (`RoomPlaces.size`, from its corner), which a mirroring flips within.
var size: Vector2 = Vector2.ZERO
## Its size in cells.
var columns: int = 0
var rows: int = 0
## The kinds it was worked out with, in id order; a cell's kind is `kinds[cells[cell] - 1]`.
var kinds: Array[CoverKind] = []
## Each cell's kind, row by row from the top left: 0 for none, else its index in `kinds` plus one.
var cells: PackedByteArray = PackedByteArray()
## Each cell's place in the room: 0 open floor, `BLOCKED_WALL` under a wall, `BLOCKED_POINT` a door's,
## spawn's or placement's.
var blocked: PackedByteArray = PackedByteArray()
## The extent a piece's cover is kept within (`of_template`: its shape's size; zero: none worked out).
var extent: Vector2 = Vector2.ZERO
## How the room's sea looks (`RoomBase.sea`; null: none), for the look of the water on its floor. Drawn only.
var sea: RoomSea = null
var _problems: PackedStringArray = PackedStringArray()

const BLOCKED_WALL: int = 1
const BLOCKED_POINT: int = 2


## The cover of `layout_root`, the layout `room` built (an instance, in the tree or not, its
## placements and zones still in it; left as it is), with the cover kinds `all_kinds` (the registry's
## folder `cover`, in any order). It runs in the editor too: it reads only `room`'s properties (a
## `RoomBase` is not an editor script, so its methods do not run there) and calls the kinds' methods,
## which are editor scripts for that.
static func of(layout_root: Node, room: RoomBase, all_kinds: Array[CoverKind]) -> CoverLayout:
	var made := CoverLayout.new()
	for kind in all_kinds:
		if kind != null and kind.id != &"":
			made.kinds.append(kind)
	made.kinds.sort_custom(func(a: CoverKind, b: CoverKind) -> bool: return String(a.id) < String(b.id))
	var places: RoomPlaces = RoomPlaces.read(layout_root)
	made.size = places.size
	made.sea = room.sea if room != null else null
	made.columns = ceili(places.size.x / float(CELL))
	made.rows = ceili(places.size.y / float(CELL))
	made.cells.resize(made.columns * made.rows)
	made.blocked.resize(made.columns * made.rows)
	# A hole is blocked as a wall is (hub rework HR-H2): no cover grows over one, and a kind keeps its
	# `wall_gap` from a crack's lip as from a wall.
	var blocking: Array[Rect2] = RoomPlaces.wall_rects(layout_root)
	blocking.append_array(RoomPlaces.hole_rects(layout_root))
	made._block(blocking, places)
	made.room_key = name_hash(room.id) if room != null else 0
	if room != null and room.cover_fill and room.biome != &"":
		made._fill(made.room_key, room.biome)
	made._lay_fields(made.room_key, places)
	made._lay_floor()
	return made


## The cover of a piece as a biome laid it (connected biomes CB3b; `room_built`'s layout): `of` its
## layout, then `placed` where the layout node stands, mirrored as its `PieceShape.GROUND_MIRROR_META`
## says (a `Vector2i`, 1 on an axis mirrored). A layout at (0, 0) with no mirroring (the row run's
## room, the editor's) is `of`'s own.
##
## A piece a biome laid (it carries the mirror meta, even unmirrored) keeps its cover within its
## shape (`PieceShape.of`'s size: its floor and walls, the extent its walls and spawns are mirrored
## within, which `RoomPlaces.size` pads to a screen and past its spawns), so a bridge's or a room's
## cover never lies past its own floor over the dark or a neighbour.
static func of_piece(layout_root: Node, room: RoomBase, all_kinds: Array[CoverKind]) -> CoverLayout:
	var piece := layout_root as Node2D
	if piece == null or not piece.has_meta(PieceShape.GROUND_MIRROR_META):
		return of(layout_root, room, all_kinds)
	return of_template(layout_root, room, all_kinds).at_piece(layout_root)


## The cover of `layout_root`, a piece a biome laid, before it is placed (`of`), with the extent
## `at_piece` keeps it within (`extent`: its shape's size, `PieceShape.of`). A biome builds every piece
## of a template alike (`RoomBase.build` with no sim), so this is the template's: worked out once, it
## places every piece of it (`CoverTemplates`, open-world OW10c).
static func of_template(layout_root: Node, room: RoomBase, all_kinds: Array[CoverKind]) -> CoverLayout:
	var made: CoverLayout = of(layout_root, room, all_kinds)
	made.extent = PieceShape.of(layout_root).size
	return made


## This cover (`of_template`'s) laid where the piece `layout_root` stands, mirrored as it says
## (`of_piece`); itself when the layout is no piece a biome laid.
func at_piece(layout_root: Node) -> CoverLayout:
	var piece := layout_root as Node2D
	if piece == null or not piece.has_meta(PieceShape.GROUND_MIRROR_META):
		return self
	return at(piece.position, PieceShape.mirror_of(piece))


## This cover (`of_template`'s) laid as a piece at `place` mirrored by `mirror` (`PieceShape.MIRROR_X`,
## `MIRROR_Y`, both or 0), kept within its `extent` (its `size` when none was worked out).
func at(place: Vector2, mirror: int) -> CoverLayout:
	return placed(place, mirror, extent if extent.x > 0.0 and extent.y > 0.0 else size)


## This cover laid at `at` (world pixels, the room's corner) and mirrored by `mirror`
## (`PieceShape.MIRROR_X`, `MIRROR_Y`, both or 0) within `extent` (the piece's shape's size; its
## `size` when none is given): a new layout, its `size` the extent. A cell not wholly within the
## extent is left bare and blocked as a wall. A cell's kind and
## its blocking move to the mirrored cell (whole cells; the art is drawn again from them, never
## flipped, decision 6), and on a mirrored axis the grid's corner moves by what its last cell reaches
## past the room's size, so each cell covers the pixels its mirror image does. The rolls stay keyed
## by the template (`room_key`).
func placed(at: Vector2, mirror: int, extent: Vector2 = Vector2.ZERO) -> CoverLayout:
	var within: Vector2 = extent if extent.x > 0.0 and extent.y > 0.0 else size
	var out := CoverLayout.new()
	out.room_key = room_key
	out.size = within
	out.columns = columns
	out.rows = rows
	out.kinds = kinds
	out._problems = _problems
	out.sea = sea
	var flip_x: bool = (mirror & PieceShape.MIRROR_X) != 0
	var flip_y: bool = (mirror & PieceShape.MIRROR_Y) != 0
	# Row by row (a piece's cells are thousands; each row copied whole; `cells` and `blocked` hold
	# `rows` * `columns` each, as `of` makes them): a cell is within when its
	# far edge is, `(x + 1) * CELL <= within.x` (CELL a power of two: the division is exact), so the
	# first `inside_x` cells of each of the first `inside_y` rows; a mirrored row is the row reversed,
	# and mirrored rows come in reverse order.
	var inside_x: int = clampi(floori(within.x / float(CELL)), 0, columns)
	var inside_y: int = clampi(floori(within.y / float(CELL)), 0, rows)
	var bare := PackedByteArray()
	bare.resize(columns - inside_x)
	bare.fill(0)
	var walled := PackedByteArray()
	walled.resize(columns - inside_x)
	walled.fill(BLOCKED_WALL)
	var bare_row := PackedByteArray()
	bare_row.resize(columns)
	bare_row.fill(0)
	var walled_row := PackedByteArray()
	walled_row.resize(columns)
	walled_row.fill(BLOCKED_WALL)
	for k in rows:
		var y: int = rows - 1 - k if flip_y else k
		if y >= inside_y:
			out.cells.append_array(bare_row)
			out.blocked.append_array(walled_row)
			continue
		var row_cells: PackedByteArray = cells.slice(y * columns, y * columns + inside_x)
		row_cells.append_array(bare)
		var row_blocked: PackedByteArray = blocked.slice(y * columns, y * columns + inside_x)
		row_blocked.append_array(walled)
		if flip_x:
			row_cells.reverse()
			row_blocked.reverse()
		out.cells.append_array(row_cells)
		out.blocked.append_array(row_blocked)
	var reach: Vector2 = Vector2(float(columns * CELL), float(rows * CELL))
	out.origin = at + Vector2(within.x - reach.x if flip_x else 0.0, within.y - reach.y if flip_y else 0.0)
	return out


## The engine's hash of the four keys (integer code, the same on every machine and in the editor).
static func hash4(a: int, b: int, c: int, d: int) -> int:
	return hash(Vector4i(a, b, c, d))


## A name as a key of `hash4`: the hash of its string.
static func name_hash(name: StringName) -> int:
	return String(name).hash()


## True for a roll of `hash4(a, b, c, d)` under `chance` (0-1).
static func rolls(chance: float, a: int, b: int, c: int, d: int) -> bool:
	return (hash4(a, b, c, d) % ROLL_RANGE) < int(chance * float(ROLL_RANGE))


## The kind of cell `cell` (null for none or a cell outside it).
func kind_at(cell: int) -> CoverKind:
	if cell < 0 or cell >= cells.size() or cells[cell] == 0:
		return null
	return kinds[cells[cell] - 1]


## The cell at world pixel `at` (a room pixel for a room at (0, 0)), -1 outside the grid.
func cell_of(at: Vector2) -> int:
	var x: int = floori((at.x - origin.x) / float(CELL))
	var y: int = floori((at.y - origin.y) / float(CELL))
	if x < 0 or y < 0 or x >= columns or y >= rows:
		return -1
	return y * columns + x


## The rectangle of cell `cell`, in world pixels (room pixels for a room at (0, 0)).
func cell_rect(cell: int) -> Rect2:
	return Rect2(origin + Vector2(float((cell % columns) * CELL), float((cell / columns) * CELL)), Vector2(CELL, CELL))


## The rectangle the grid covers, in world pixels.
func rect() -> Rect2:
	return Rect2(origin, Vector2(float(columns * CELL), float(rows * CELL)))


## How many cells hold the kind `kind_id` (any kind: &"").
func count(kind_id: StringName = &"") -> int:
	if kind_id == &"":
		return cells.size() - cells.count(0)
	var found: int = 0
	for kind in kinds.size():
		if kinds[kind].id == kind_id:
			found += cells.count(kind + 1)
	return found


## What is wrong with the room's cover, one line each (empty when nothing is): a field naming a kind
## there is none of.
func problems() -> PackedStringArray:
	return _problems


## Mark the cells under `walls` and those of the doors, spawns and placements of `places`.
func _block(walls: Array[Rect2], places: RoomPlaces) -> void:
	for wall in walls:
		var x0: int = maxi(floori(wall.position.x / float(CELL)), 0)
		var y0: int = maxi(floori(wall.position.y / float(CELL)), 0)
		var x1: int = mini(ceili(wall.end.x / float(CELL)), columns)
		var y1: int = mini(ceili(wall.end.y / float(CELL)), rows)
		for y in range(y0, y1):
			for x in range(x0, x1):
				blocked[y * columns + x] = BLOCKED_WALL
	for list: PackedVector2Array in [places.player_spawns, places.enemy_spawns, places.doors, places.joiner_spawns, places.placed_at]:
		for at in list:
			var cell: int = cell_of(at)
			if cell >= 0 and blocked[cell] == 0:
				blocked[cell] = BLOCKED_POINT


## How far each cell is from the nearest cell that is `what` (Chebyshev, in cells; the room's edge
## counts as a wall's), by two passes.
func _distance_to(what: int) -> PackedInt32Array:
	var far: int = columns + rows
	var distance := PackedInt32Array()
	distance.resize(cells.size())
	for cell in cells.size():
		distance[cell] = 0 if blocked[cell] == what else far
	for y in rows:
		for x in columns:
			var cell: int = y * columns + x
			var best: int = distance[cell]
			if what == BLOCKED_WALL and (x == 0 or y == 0):
				best = mini(best, 1)
			if x > 0:
				best = mini(best, distance[cell - 1] + 1)
			if y > 0:
				best = mini(best, distance[cell - columns] + 1)
				if x > 0:
					best = mini(best, distance[cell - columns - 1] + 1)
				if x < columns - 1:
					best = mini(best, distance[cell - columns + 1] + 1)
			distance[cell] = best
	for y in range(rows - 1, -1, -1):
		for x in range(columns - 1, -1, -1):
			var cell: int = y * columns + x
			var best: int = distance[cell]
			if what == BLOCKED_WALL and (x == columns - 1 or y == rows - 1):
				best = mini(best, 1)
			if x < columns - 1:
				best = mini(best, distance[cell + 1] + 1)
			if y < rows - 1:
				best = mini(best, distance[cell + columns] + 1)
				if x < columns - 1:
					best = mini(best, distance[cell + columns + 1] + 1)
				if x > 0:
					best = mini(best, distance[cell + columns - 1] + 1)
			distance[cell] = best
	return distance


## The biome's fill (rule 1's first source): each kind filling `biome`, in id order, its clumps on the
## open floor it keeps to.
func _fill(room: int, biome: StringName) -> void:
	var from_wall: PackedInt32Array = _distance_to(BLOCKED_WALL)
	var from_point: PackedInt32Array = _distance_to(BLOCKED_POINT)
	for index in kinds.size():
		var kind: CoverKind = kinds[index]
		if not kind.fills(biome) or kind.fill_density <= 0.0:
			continue
		var kind_key: int = name_hash(kind.id)
		var mark: int = index + 1
		for centre in cells.size():
			if not _keeps(kind, centre, from_wall, from_point):
				continue
			if not rolls(kind.fill_density, room, kind_key, centre, ROLL_CLUMP):
				continue
			var most: int = maxi(kind.clump_size, 0)
			var least: int = (most + 1) / 2
			var reach: int = least + (hash4(room, kind_key, centre, ROLL_REACH) % (most - least + 1))
			var cx: int = centre % columns
			var cy: int = centre / columns
			for y in range(maxi(cy - reach, 0), mini(cy + reach + 1, rows)):
				for x in range(maxi(cx - reach, 0), mini(cx + reach + 1, columns)):
					var dx: int = x - cx
					var dy: int = y - cy
					# A disc a little rounder than its reach squared: a reach of 1 is a 3×3 square, 2 a round clump.
					if dx * dx + dy * dy > reach * reach + reach:
						continue
					var cell: int = y * columns + x
					if cells[cell] == 0 and _keeps(kind, cell, from_wall, from_point):
						cells[cell] = mark


## The floor's pass (source 3): the first kind that `fills_floor` gets every cell no source took
## that is not under a wall or a hole.
func _lay_floor() -> void:
	var mark: int = 0
	for index in kinds.size():
		if kinds[index].fills_floor:
			mark = index + 1
			break
	if mark == 0:
		return
	for cell in cells.size():
		if cells[cell] == 0 and blocked[cell] != BLOCKED_WALL:
			cells[cell] = mark


## True when `kind`'s fill may cover `cell`: open floor, far enough from a wall and from a door, a
## spawn or a placement.
func _keeps(kind: CoverKind, cell: int, from_wall: PackedInt32Array, from_point: PackedInt32Array) -> bool:
	return blocked[cell] == 0 and from_wall[cell] > kind.wall_gap and from_point[cell] > kind.keep_gap


## The room's fields (rule 1's second source), in the tree's order, over the fill.
func _lay_fields(room: int, places: RoomPlaces) -> void:
	for at in places.zones_of(CoverPatch):
		var patch := places.zone_data[at] as CoverPatch
		var rect: Rect2 = places.zone_rects[at]
		var mark: int = 0
		var kind_key: int = 0
		if patch.kind != &"":
			for index in kinds.size():
				if kinds[index].id == patch.kind:
					mark = index + 1
			if mark == 0:
				_problems.append("a cover field names the kind '%s', which there is none of." % patch.kind)
				continue
			kind_key = name_hash(patch.kind)
		for cell in cells.size():
			if blocked[cell] != 0:
				continue
			if not rect.has_point(cell_rect(cell).get_center()):
				continue
			cells[cell] = mark if mark != 0 and rolls(patch.density, room, kind_key, cell, ROLL_FIELD) else 0

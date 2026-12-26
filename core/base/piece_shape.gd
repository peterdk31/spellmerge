class_name PieceShape
extends RefCounted
## A template as a biome lays it (connected biomes CB2, docs/milestones/connected-biomes.md, "The
## model"): its size, its walls and holes and its sockets (`RoomSocket`), read from its layout and
## mirrored either way (decision 6), and the rules a biome's pieces keep:
##
## - **The 32 px rule** (decision 2): a template's size and its sockets sit on the GRID, so a piece
##   placed on it never shifts the 8 px wall cells or the 32 px tiles by part of a cell.
## - **Sockets on the lip:** in front of a socket, the LANDING strip inside it as wide as its mouth
##   is open floor; a room's socket has the slab end just past it (a wall or a hole within LANDING
##   out from it: the lip wanders), and a walkway's (`RoomBase.walkway`: a bridge) lies on its own edge, at an end.
## - **Every socket reaches every other** over the piece's open floor, by ways WAY cells wide.
##
## Where a biome joins a socket, the piece is cut open from the socket to its edge (`cut_rect`: a
## room's lip, so the bridge's floor goes on) and a mouth is laid just outside the socket
## (`mouth_rect`, on the bridge's floor: `RoomGrid.MOUTH_CELL`). Plain data, worked out from a layout
## (`of`, `of_room`); the art is not read (the ground is drawn from the mirrored shape at layout,
## connected biomes CB4).

## The placement grid (decision 2), in pixels: template sizes, sockets and places in a biome.
const GRID: float = 32.0
## The wall grid's cell (`RoomGrid.WALL_CELL`).
const CELL: float = 8.0
## How far inside a socket its landing reaches, in pixels: open floor there, across the mouth.
const LANDING: float = 16.0
## How deep a mouth is, out from its socket, in pixels (one wall cell: shots and walks are walked
## cell by cell, so one is enough to stop them).
const MOUTH_DEPTH: float = 8.0
## How many cells across a way between two sockets is at least (`problems`): 16 px, wider than a
## wizard (its footprint's circle is 12 px across).
const WAY: int = 2
## The mirror bits (decision 6): across (x) and up and down (y).
const MIRROR_X: int = 1
const MIRROR_Y: int = 2
## The four mirrorings.
const MIRRORINGS: PackedInt32Array = [0, MIRROR_X, MIRROR_Y, MIRROR_X | MIRROR_Y]
## Those of an upright room (`RoomBase.upright`): never up and down.
const UPRIGHT_MIRRORINGS: PackedInt32Array = [0, MIRROR_X]

## The meta a laid piece's layout carries for the view, how it is placed (`Vector2i`, x or y 1 where
## mirrored): Feel's `GroundShape.MIRROR_META` (connected biomes CB4), which draws its ground so.
const GROUND_MIRROR_META: StringName = &"ground_mirror"
## A layout's ground (the scene tools/ground_shape.py writes, instanced as `Floor`) and, in it, the
## art of the walls it draws (none: its edge is an invisible wall over the dark).
const GROUND_NODE: NodePath = ^"Floor"
const GROUND_WALL_ART: NodePath = ^"Walls/WallArt"
## What lies on a layout's ground, and the group it is in when it draws the walls round its floor too (a castle
## hall's papered wall and south board, content/rooms/castle/): what is past its floor is then its art, not the void.
const LYING_NODE: NodePath = ^"Lying"
const DRAWS_WALLS: StringName = &"draws_walls"
## A bridge's layout's meta, for the view (the owner, 2026-11-20: a secret room's bridge is hidden
## until found): the rooms its sockets 0 and 1 meet and those rooms' sockets' facings
## (`PackedInt32Array([room_a, facing_a, room_b, facing_b])`), and where they meet in the biome's
## world (`BRIDGE_JOINTS_META`, `PackedVector2Array([at_a, at_b])`). Set by Flow's `BiomeWorld`.
const BRIDGE_ENDS_META: StringName = &"bridge_ends"
const BRIDGE_JOINTS_META: StringName = &"bridge_joints"

## The template's id (`RoomBase.id`), whether it is a walkway, and its mirroring.
var id: StringName = &""
var walkway: bool = false
## Whether it is a seam (`RoomBase.seam`: a wall-to-wall join's doorway, a walkway of its own kind).
var seam: bool = false
var mirror: int = 0
## Whether islands stand off its floor (an area of `IsleKind.ZONE_ISLE`; `MapRules.with_isles`).
var isles: bool = false
## Its size from (0, 0), in pixels.
var size: Vector2 = Vector2.ZERO
## Its walls' and holes' rectangles, in its own pixels (`RoomPlaces.wall_rects`, `hole_rects`).
var walls: Array[Rect2] = []
var holes: Array[Rect2] = []
## Those of its walls that are its ground's edge, in its own pixels (`ground_wall_rects`: the invisible
## wall over the dark off its slab): the void, which a biome lays as no built wall
## (`RoomGrid.add_wall`'s `built` false), so a body that walks the void crosses it (Void Step,
## `RoomGrid.BUILT_CELL`). Each is one of `walls` too; `own_walls` are the rest (its walls of its own:
## a sarcophagus, a wall of bones), worked out once as the shape is read.
var edge_walls: Array[Rect2] = []
var own_walls: Array[Rect2] = []
## Its sockets: where each is and the way it faces (`RoomSocket.Facing`), in its own pixels.
var socket_at: PackedVector2Array = PackedVector2Array()
var socket_facing: PackedInt32Array = PackedInt32Array()
## The one walkway that leaves each (`RoomSocket.walkway`; empty: any).
var socket_walkway: Array[StringName] = []
## Whether it is never laid mirrored up and down (`RoomBase.upright`).
var upright: bool = false


## How the piece whose layout is `layout_root` is placed (MIRROR_X, MIRROR_Y, both or 0), from its
## GROUND_MIRROR_META (none: 0, as the template is).
static func mirror_of(layout_root: Node) -> int:
	if layout_root == null or not layout_root.has_meta(GROUND_MIRROR_META):
		return 0
	var flip: Vector2i = layout_root.get_meta(GROUND_MIRROR_META, Vector2i.ZERO) as Vector2i
	return (MIRROR_X if flip.x != 0 else 0) | (MIRROR_Y if flip.y != 0 else 0)


## The walls of a laid piece (`layout_root`, as `room_built` hands it) where the world has them:
## its layout's own (`RoomPlaces.wall_rects`, template pixels) mirrored as it is placed (`mirror_of`)
## and moved to where its node stands. The layout's wall bodies are never moved: they are the
## template's, read so by everyone who mirrors them.
static func laid_walls(layout_root: Node) -> Array[Rect2]:
	return _laid(layout_root, RoomPlaces.wall_rects(layout_root))


## The edge walls of a laid piece's ground alone, where the world has them, as `laid_walls`: the
## walls of its `Floor` (a ground drawn from a shape, tools/ground_shape.py) where it draws none (a
## floating room's edge: an invisible wall over the dark off its slab). None for a piece whose
## ground draws its walls (`Walls/WallArt`) or that has no such ground.
static func laid_ground_walls(layout_root: Node) -> Array[Rect2]:
	return _laid(layout_root, ground_wall_rects(layout_root))


## The edge walls of a layout's ground (as `laid_ground_walls`), in the template's own pixels, unmirrored:
## the walls of its `Floor` where it draws none. None for a ground that draws its walls, for a layout whose
## own art draws them (`DRAWS_WALLS`), or no ground.
static func ground_wall_rects(layout: Node) -> Array[Rect2]:
	var ground := layout.get_node_or_null(GROUND_NODE) as Node2D if layout != null else null
	if ground == null or ground.get_node_or_null(GROUND_WALL_ART) != null or _lies_with_walls(layout):
		return [] as Array[Rect2]
	var rects: Array[Rect2] = RoomPlaces.wall_rects(ground)
	for i in rects.size():
		rects[i] = Rect2(rects[i].position + ground.position, rects[i].size)
	return rects


static func _lies_with_walls(layout: Node) -> bool:
	var lying: Node = layout.get_node_or_null(LYING_NODE)
	return lying != null and lying.is_in_group(DRAWS_WALLS)


## Its holes (`RoomPlaces.hole_rects`) where the world has them, as `laid_walls`.
static func laid_holes(layout_root: Node) -> Array[Rect2]:
	return _laid(layout_root, RoomPlaces.hole_rects(layout_root))


static func _laid(layout_root: Node, rects: Array[Rect2]) -> Array[Rect2]:
	var mirror: int = mirror_of(layout_root)
	# A mirrored piece's rectangles flip within its shape's size (`flip_rect`), read alone (`extent_of`:
	# the whole shape, `of`, reads every placement of the layout too).
	var shape: PieceShape = null
	if mirror != 0:
		shape = PieceShape.new()
		shape.size = extent_of(layout_root)
	var piece := layout_root as Node2D
	var at: Vector2 = piece.position if piece != null else Vector2.ZERO
	for i in rects.size():
		var rect: Rect2 = shape.flip_rect(rects[i], mirror) if shape != null else rects[i]
		rects[i] = Rect2(rect.position + at, rect.size)
	return rects


## The size `of(layout)` gives its shape (`_extent` of its walls and holes), worked out alone.
static func extent_of(layout: Node) -> Vector2:
	return _extent(layout, RoomPlaces.wall_rects(layout), RoomPlaces.hole_rects(layout))


## The shape of `room`'s default layout, mirrored by `mirror`; null for a room with no scene.
static func of_room(room: RoomBase, mirror: int = 0) -> PieceShape:
	if room == null:
		return null
	var layout: Node = room.build()
	if layout == null:
		return null
	var shape: PieceShape = of(layout, room.id, room.walkway)
	shape.seam = room.walkway and room.seam
	shape.upright = room.upright
	layout.free()
	return shape.mirrored(mirror)


## The shape of `layout` (a template's layout, in the tree or not; left as it is), unmirrored.
static func of(layout: Node, template: StringName = &"", is_walkway: bool = false) -> PieceShape:
	var shape := PieceShape.new()
	shape.id = template
	shape.walkway = is_walkway
	var places: RoomPlaces = RoomPlaces.read(layout)
	shape.isles = places.zone(IsleKind.ZONE_ISLE).has_area()
	shape.walls = RoomPlaces.wall_rects(layout)
	shape.holes = RoomPlaces.hole_rects(layout)
	shape.edge_walls = ground_wall_rects(layout)
	for rect: Rect2 in shape.walls:
		if not _among(rect, shape.edge_walls):
			shape.own_walls.append(rect)
	shape.size = _extent(layout, shape.walls, shape.holes)
	shape.socket_at = places.socket_at.duplicate()
	shape.socket_facing = places.socket_facing.duplicate()
	shape.socket_walkway = places.socket_walkway.duplicate()
	return shape


## The template's own extent from (0, 0): its `Floor` sprite and its walls' and holes' rectangles (a
## room's camera size, `RoomPlaces.size`, is at least a screen; a walkway is smaller).
static func _extent(layout: Node, wall_rects: Array[Rect2], hole_rects: Array[Rect2]) -> Vector2:
	var most := Vector2.ZERO
	var floor_sprite := layout.get_node_or_null("Floor") as Sprite2D
	if floor_sprite != null and floor_sprite.texture != null:
		var extent: Vector2 = floor_sprite.region_rect.size if floor_sprite.region_enabled else floor_sprite.texture.get_size()
		most = most.max(floor_sprite.position + extent)
	for rect: Rect2 in wall_rects + hole_rects:
		most = most.max(rect.end)
	return most


## Whether `rect` is one of `rects` (the same body read twice: the same rectangle but for rounding).
static func _among(rect: Rect2, rects: Array[Rect2]) -> bool:
	for other: Rect2 in rects:
		if other.position.is_equal_approx(rect.position) and other.size.is_equal_approx(rect.size):
			return true
	return false


## This shape mirrored by `by` (MIRROR_X, MIRROR_Y, both or 0), on top of its own mirroring: a new
## shape (0: a copy).
func mirrored(by: int) -> PieceShape:
	var out := PieceShape.new()
	out.id = id
	out.walkway = walkway
	out.seam = seam
	out.isles = isles
	out.upright = upright
	out.socket_walkway = socket_walkway.duplicate()
	out.mirror = mirror ^ by
	out.size = size
	for rect: Rect2 in walls:
		out.walls.append(flip_rect(rect, by))
	for rect: Rect2 in holes:
		out.holes.append(flip_rect(rect, by))
	for rect: Rect2 in edge_walls:
		out.edge_walls.append(flip_rect(rect, by))
	for rect: Rect2 in own_walls:
		out.own_walls.append(flip_rect(rect, by))
	for i in socket_at.size():
		out.socket_at.append(flip_point(socket_at[i], by))
		out.socket_facing.append(RoomSocket.mirrored(socket_facing[i], by))
	return out


## `rect` (in this shape's pixels) mirrored by `by` within its size: where the mirror image of what
## covers it lies (a wall's box, a sprite's drawn box; a point's rectangle of no size is the point).
func flip_rect(rect: Rect2, by: int) -> Rect2:
	var at: Vector2 = rect.position
	if (by & MIRROR_X) != 0:
		at.x = size.x - rect.end.x
	if (by & MIRROR_Y) != 0:
		at.y = size.y - rect.end.y
	return Rect2(at, rect.size)


## `point` (in this shape's pixels) mirrored by `by` within its size.
func flip_point(point: Vector2, by: int) -> Vector2:
	return Vector2(size.x - point.x if (by & MIRROR_X) != 0 else point.x, size.y - point.y if (by & MIRROR_Y) != 0 else point.y)


## The mirrorings it may be laid in (MIRRORINGS, but for an upright one's).
func mirrorings() -> PackedInt32Array:
	return UPRIGHT_MIRRORINGS if upright else MIRRORINGS


## The mirrorings it is never laid in, a bit each.
func barred() -> int:
	return (1 << MIRROR_Y) | (1 << (MIRROR_X | MIRROR_Y)) if upright else 0


## True when socket `i` is a doorway anything may be joined to: not one with a walkway of its own (`way_on`).
func is_open_to_any(i: int) -> bool:
	return i >= socket_walkway.size() or socket_walkway[i] == &""


## The socket that is the one way on from it, by a walkway of its own (`RoomSocket.walkway`); -1 for none.
func way_on() -> int:
	for i in socket_walkway.size():
		if socket_walkway[i] != &"":
			return i
	return -1


## How many sockets it has.
func sockets() -> int:
	return socket_at.size()


## The way socket `i` faces, as a unit vector.
func way_of(i: int) -> Vector2:
	return RoomSocket.way(socket_facing[i])


## The rectangle across socket `i`'s mouth, from `from` to `to` pixels out along the way it faces
## (negative: inside), in its own pixels.
func strip(i: int, from: float, to: float) -> Rect2:
	var at: Vector2 = socket_at[i]
	var way: Vector2 = way_of(i)
	var side: Vector2 = Vector2(absf(way.y), absf(way.x)) * RoomSocket.MOUTH * 0.5
	var a: Vector2 = at + way * from - side
	var b: Vector2 = at + way * to + side
	return Rect2(a.min(b), (b - a).abs())


## What a biome cuts open where socket `i` is joined, in its own pixels: from LANDING inside the
## socket out to its edge (a room's lip and the dark round it: the bridge's floor goes on there). A
## walkway's socket is on its edge: nothing is cut.
func cut_rect(i: int) -> Rect2:
	if walkway:
		return Rect2()
	return strip(i, -LANDING, _out_to_edge(i))


## Where a biome lays the mouth of socket `i` when it is joined, in its own pixels: MOUTH_DEPTH out
## from the socket, across its mouth (a room's: on the bridge's floor past its lip; a walkway's:
## just inside its end).
func mouth_rect(i: int) -> Rect2:
	if walkway:
		return strip(i, -MOUTH_DEPTH, 0.0)
	return strip(i, 0.0, MOUTH_DEPTH)


## How far from socket `i` to the shape's edge along the way it faces, in pixels.
func _out_to_edge(i: int) -> float:
	var at: Vector2 = socket_at[i]
	match socket_facing[i]:
		RoomSocket.Facing.NORTH:
			return at.y
		RoomSocket.Facing.EAST:
			return size.x - at.x
		RoomSocket.Facing.SOUTH:
			return size.y - at.y
	return at.x


## Its rectangle at `place` (a biome's world pixels).
func rect_at(place: Vector2) -> Rect2:
	return Rect2(place, size)


## The shape's cells (CELL squares from its corner, `ceil(size.x / CELL)` across): 1 where a wall or
## a hole covers any part of the cell, as the room grid lays them; 0 for open floor.
func blocked_cells() -> PackedByteArray:
	var w: int = ceili(size.x / CELL)
	var h: int = ceili(size.y / CELL)
	var cells := PackedByteArray()
	cells.resize(w * h)
	for rect: Rect2 in walls + holes:
		var x0: int = maxi(floori(rect.position.x / CELL), 0)
		var y0: int = maxi(floori(rect.position.y / CELL), 0)
		var x1: int = mini(ceili(rect.end.x / CELL), w)
		var y1: int = mini(ceili(rect.end.y / CELL), h)
		for y in range(y0, y1):
			for x in range(x0, x1):
				cells[y * w + x] = 1
	return cells


## What breaks the rules (the class doc), one line each, mirroring named; empty when it keeps them.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var named: String = "%s (mirrored %d)" % [id, mirror]
	if fmod(size.x, GRID) != 0.0 or fmod(size.y, GRID) != 0.0:
		found.append("%s is %s: a template's size is whole %d px steps; size its room to them." % [named, size, int(GRID)])
	var w: int = ceili(size.x / CELL)
	var h: int = ceili(size.y / CELL)
	var blocked: PackedByteArray = blocked_cells()
	for i in sockets():
		var at: Vector2 = socket_at[i]
		var what: String = "%s's socket %d at %s facing %s" % [named, i, at, RoomSocket.name_of(socket_facing[i])]
		if fmod(at.x, GRID) != 0.0 or fmod(at.y, GRID) != 0.0:
			found.append("%s is off the %d px grid: move it onto it." % [what, int(GRID)])
			continue
		if not Rect2(Vector2.ZERO, size).grow(0.5).has_point(at):
			found.append("%s lies outside the template: move it onto its lip." % what)
			continue
		if _any(blocked, w, h, strip(i, -LANDING, 0.0)):
			found.append("%s has a wall or a hole on its landing (%d px inside it, %d px across): move it onto the lip, in front of open floor." % [what, int(LANDING), int(RoomSocket.MOUTH)])
		if walkway:
			if _out_to_edge(i) != 0.0:
				found.append("%s is not on the walkway's edge: a walkway's sockets are at its ends." % what)
		elif not _any(blocked, w, h, strip(i, 0.0, minf(LANDING, _out_to_edge(i)))):
			found.append("%s has open floor for %d px past it: a socket is on the slab's lip, where the slab ends." % [what, int(LANDING)])
	found.append_array(_reach_problems(blocked, w, h, named))
	return found


## True when a cell `rect` (its own pixels) covers is blocked in `cells` (a wall or a hole).
func _any(cells: PackedByteArray, w: int, h: int, rect: Rect2) -> bool:
	var x0: int = maxi(floori(rect.position.x / CELL), 0)
	var y0: int = maxi(floori(rect.position.y / CELL), 0)
	var x1: int = mini(ceili(rect.end.x / CELL), w)
	var y1: int = mini(ceili(rect.end.y / CELL), h)
	for y in range(y0, y1):
		for x in range(x0, x1):
			if cells[y * w + x] != 0:
				return true
	return false


## Every socket reaches every other over open floor a wizard fits through: a flood from the first
## socket's landing over the cells whose square of WAY cells is open (WAY cells is wider than any
## wizard's body, so a one-cell gap is no way).
func _reach_problems(cells: PackedByteArray, w: int, h: int, named: String) -> PackedStringArray:
	var found := PackedStringArray()
	if sockets() < 2:
		return found
	# A cell is shut where its square of WAY cells (it at the top left) holds a blocked cell or runs
	# past the shape: the rows' spans of WAY cells first, then the columns' of those.
	var across := PackedByteArray()
	across.resize(w * h)
	for cy in h:
		for cx in w:
			var shut: int = 0
			for dx in WAY:
				if cx + dx >= w or cells[cy * w + cx + dx] != 0:
					shut = 1
					break
			across[cy * w + cx] = shut
	var blocked := PackedByteArray()
	blocked.resize(w * h)
	for cy in h:
		for cx in w:
			var shut: int = 0
			for dy in WAY:
				if cy + dy >= h or across[(cy + dy) * w + cx] != 0:
					shut = 1
					break
			blocked[cy * w + cx] = shut
	# Every blocked or seen cell marked once in `seen` (2 blocked, 1 seen), so a step asks one byte.
	var seen := PackedByteArray()
	seen.resize(w * h)
	for cell in w * h:
		if blocked[cell] != 0:
			seen[cell] = 2
	var queue := PackedInt32Array()
	var first: Rect2 = strip(0, -LANDING, 0.0)
	for cell in _cells_in(first, w, h):
		if seen[cell] == 0:
			seen[cell] = 1
			queue.append(cell)
	var head: int = 0
	while head < queue.size():
		var cell: int = queue[head]
		head += 1
		var cx: int = cell % w
		if cx + 1 < w and seen[cell + 1] == 0:
			seen[cell + 1] = 1
			queue.append(cell + 1)
		if cx > 0 and seen[cell - 1] == 0:
			seen[cell - 1] = 1
			queue.append(cell - 1)
		if cell + w < w * h and seen[cell + w] == 0:
			seen[cell + w] = 1
			queue.append(cell + w)
		if cell - w >= 0 and seen[cell - w] == 0:
			seen[cell - w] = 1
			queue.append(cell - w)
	for i in range(1, sockets()):
		var reached: bool = false
		for cell in _cells_in(strip(i, -LANDING, 0.0), w, h):
			if seen[cell] == 1:
				reached = true
				break
		if not reached:
			found.append("%s's socket %d cannot be walked to from socket 0: open the floor between them." % [named, i])
	return found


func _cells_in(rect: Rect2, w: int, h: int) -> PackedInt32Array:
	var cells := PackedInt32Array()
	for y in range(maxi(floori(rect.position.y / CELL), 0), mini(ceili(rect.end.y / CELL), h)):
		for x in range(maxi(floori(rect.position.x / CELL), 0), mini(ceili(rect.end.x / CELL), w)):
			cells.append(y * w + x)
	return cells

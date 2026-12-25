class_name GroundPits
extends RefCounted
## A room's pits, drawn over its ground (content/edges/README.md, "shaft"): the twin of
## `tools/ground_pits.py`, the same bytes (which says what a pit looks like and why); some loops go another
## way round here, for speed (`_ragged`, `_shaft`). A
## pass of its own on what `GroundDrawing` or the native `GroundKernel` drew (`GroundShape.draw_with`),
## so neither knows of it. In the game the native module draws it (`GroundKernel.draw_pits`,
## native/src/ground_pits.cpp), to the bit; this is its reference and its fallback: change one and change
## the other (tests/gameplay/feel/test_native_ground_passes.gd). View only: where the holes are is the room's (`RoomPlaces.hole_rects`); this
## only draws them, from the same cells.
##
## Everything is worked out in whole art pixels and hashes of whole numbers, on whatever thread draws the
## ground. A mirrored room's pits are drawn again from its mirrored cells, so the light stays the upper
## left's.

const N := preload("res://gameplay/feel/ground/ground_noise.gd")
const GeometryScript := preload("res://gameplay/feel/ground/ground_geometry.gd")

## A hole cell's side in world pixels (`GroundGeometry.CELL`), the art's detail (ArtDetail) and a cell's
## side in art pixels.
const CELL: int = 8
const DETAIL: int = 2
const SIDE: int = CELL * DETAIL
## The most a corner of the opening is broken off, and a lip stone's edge strays, in art pixels.
const CORNER: int = 8
const JUTS: int = 3
## How far a north stone juts, and the most the broken edge wanders besides, in art pixels: together at
## most `CORNER`. The masonry begins this far below the hole's own side, under the slab.
const NORTH_JUTS: Array[int] = [-5, -2, 0, 1, 3, 6]
const RAGGED: int = 2
const WALL_FROM: int = 6
## The most a stone may hang over its own north side: the opening starting farther below a side was closed by
## another side, and no overhang is drawn there.
const HANG_MOST: int = 16
## How far in from the void a gap that runs out into it is swept clean of its lip (the most a lip wanders), and
## how far above its column a thing in the shaft needs floor to hang from: with none it is not drawn.
const SWEPT: int = 8
## How much floor of its own (world pixels of 64) a cell beside the pit needs to be laid with floor: a shape
## round a hole leaves far more, and less is a crumb at the edge of the void.
const FLOORED: int = 16
const RAG: int = 9131
const CRACK: int = 9132
const THING: int = 9133
## A row of a course of the far wall: its joint, its lit top row, or its blocks' faces.
const JOINT_ROW: int = 0
const LIT_ROW: int = 1
const FACE_ROW: int = 2
## A column of the opening whose own side has not begun (a stone broken back over it).
const NO_SIDE: int = -1048576
## The sides of a cell as the floor lies across them.
const NORTH: int = 0
const EAST: int = 1
const SOUTH: int = 2
const WEST: int = 3
const AWAY: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## What each hash is drawn for (its last number).
const LENGTH: int = 9101
const JUT: int = 9102
const DEPTH: int = 9103
const TONE: int = 9104
const KIND: int = 9105
const WORN: int = 9106
const BLOCK: int = 9107
const GONE: int = 9108
const LOOSE: int = 9109
const BELOW: int = 9110

var _w: int = 0
var _h: int = 0
var _floor: PackedByteArray
var _fine: PackedByteArray
var _under: PackedByteArray
var _seed: int = 0
var _tones: PackedInt64Array
var _lip_light: int = 0
var _lip_dark: int = 0
var _sunk: int = 0
var _stone_length: PackedInt32Array
var _stone_depth: PackedInt32Array
var _gone: int = 0
var _sinks: int = 0
var _loose_share: int = 0
var _deep: int = 0
var _cut: PackedInt64Array
var _courses: PackedInt32Array
var _missing: PackedInt32Array
var _block: PackedInt32Array
## Each course's faces, its lit top row and its joints, darker by the course; one more, the dark.
var _faces: Array[PackedInt64Array] = []
var _lights: PackedInt64Array
var _joints: PackedInt64Array
var _most: int = 0
var _shade: int = 0
var _glows: PackedInt64Array
var _rubble: PackedInt64Array
## The box one pit's opening is worked out in, and the opening (1 where it is open).
var _x0: int = 0
var _y0: int = 0
var _x1: int = 0
var _y1: int = 0
var _bw: int = 0
var _open: PackedByteArray
## The opening as its cells and their broken corners make it, before its edge is broken: what the
## masonry hangs from.
var _base: PackedByteArray
## What sticks out of the shafts, by the cell of its pit: [cell, kind, how far along (per cent)].
var _things: Array[Array] = []
## The colours of what sticks out of a shaft (`things`), by name.
var _stuff: Dictionary[String, PackedInt64Array] = {}


## One flagstone of the lip (`Stone`): the side of the hole it lies on, how far along (`a0` to `a1`),
## where its edge is, how far it juts over the hole (less than 0: broken back), how deep it lies on the
## floor, what it is (0 whole, 1 sunk, 2 gone), and where its straight run of sides starts and ends.
class Stone:
	extends RefCounted
	var way: int = 0
	var a0: int = 0
	var a1: int = 0
	var edge: int = 0
	var jut: int = 0
	var depth: int = 0
	var key: int = 0
	var kind: int = 0
	var first: int = 0
	var last: int = 0


## `art` (`GroundDrawing.result`'s) with the pits of `spec` (`GroundShape.spec`) drawn over its floors
## and its rock face, where their edge style has a `shaft`; as it is where it has none, or no pit.
static func draw(art: Dictionary, spec: Dictionary) -> Dictionary:
	var shape: Dictionary = spec["shape"]
	var style: Dictionary = (spec["styles"] as Array)[1]
	if not style.has("shaft") or (shape.get("pits", []) as Array).is_empty():
		return art
	var pits := new()
	pits._read(style["shaft"], spec["palette"])
	pits._seed = int(shape.get("seed", 0))
	pits._w = int(art["width"]) * DETAIL
	pits._h = int(art["height"]) * DETAIL
	pits._floor = art["floor"]
	pits._fine = art["fine_floor"]
	pits._under = art["fine_under"]
	var mirror_x: bool = bool(spec.get("mirror_x", false))
	var mirror_y: bool = bool(spec.get("mirror_y", false))
	var pit: PackedByteArray = pit_mask(shape, mirror_x, mirror_y)
	pits._things = _things_of(shape, int(art["width"]), int(art["height"]), mirror_x, mirror_y)
	pits._draw(pit, cells_of(pit, int(art["width"]), int(art["height"]), mirror_x, mirror_y))
	var out: Dictionary = art.duplicate()
	out["floor"] = pits._floor
	out["fine_floor"] = pits._fine
	out["fine_under"] = pits._under
	return out


## What `shape`'s pits name in their shafts (`shaft`), each by a cell of its pit, mirrored as the ground
## is.
static func _things_of(shape: Dictionary, w: int, h: int, mirror_x: bool, mirror_y: bool) -> Array[Array]:
	var found: Array[Array] = []
	for pit: Dictionary in shape["pits"]:
		if not pit.has("shaft"):
			# A pit drawn as an outline (`points`) needs a `centre`, a place in it, for its things alone.
			continue
		var cell := Vector2i(int(pit["centre"][0]) / CELL, int(pit["centre"][1]) / CELL)
		if mirror_x:
			cell.x = w / CELL - 1 - cell.x
		if mirror_y:
			cell.y = h / CELL - 1 - cell.y
		for thing: Dictionary in pit["shaft"]:
			found.append([cell, thing["kind"], 100 - int(thing["at"]) if mirror_x else int(thing["at"])])
	return found


## The world pixels of `shape`'s pits as it is placed, 1 at each (the tool's `Ground.pit`), mirrored as
## the ground is (`GroundDrawing`).
static func pit_mask(shape: Dictionary, mirror_x: bool, mirror_y: bool) -> PackedByteArray:
	var w: int = int((shape["size"] as Array)[0])
	var h: int = int((shape["size"] as Array)[1])
	var mask := PackedByteArray()
	mask.resize(w * h)
	for pit: Dictionary in shape["pits"]:
		GeometryScript.fill_polygon(mask, w, h, GeometryScript.outline_points(pit), 1)
	if not mirror_x and not mirror_y:
		return mask
	var mirrored := PackedByteArray()
	mirrored.resize(w * h)
	var at: int = mask.find(1)
	while at >= 0:
		var x: int = at % w
		var y: int = at / w
		mirrored[(h - 1 - y if mirror_y else y) * w + (w - 1 - x if mirror_x else x)] = 1
		at = mask.find(1, at + 1)
	return mirrored


## The hole cells (column, row) of a ground's pits (`pit_mask`), row by row (`cells_of`): those whose
## middle pixel lies in a pit. A cell's middle is its fifth pixel, or its fourth mirrored.
static func cells_of(pit: PackedByteArray, w: int, h: int, mirror_x: bool, mirror_y: bool) -> Array[Vector2i]:
	var middle := Vector2i(CELL / 2 - int(mirror_x), CELL / 2 - int(mirror_y))
	var found: Array[Vector2i] = []
	for r in h / CELL:
		for c in w / CELL:
			if pit[(r * CELL + middle.y) * w + c * CELL + middle.x] != 0:
				found.append(Vector2i(c, r))
	return found


func _read(spec: Dictionary, palette: Dictionary) -> void:
	var lip: Dictionary = spec["lip"]
	var wall: Dictionary = spec["wall"]
	var below: Dictionary = spec["below"]
	_tones = _colours(lip["tones"], palette)
	_lip_light = _word(N.colour(lip["light"], palette))
	_lip_dark = _word(N.colour(lip["dark"], palette))
	_sunk = _word(N.colour(lip["sunk"], palette))
	_stone_length = _numbers(lip["length"])
	_stone_depth = _numbers(lip["depth"])
	_gone = int(lip["gone"])
	_sinks = int(lip["sinks"])
	_loose_share = int(lip["loose"])
	_deep = _word(N.colour(spec["deep"], palette))
	_cut = _colours(spec["cut"], palette)
	_courses = _numbers(wall["courses"])
	_missing = _numbers(wall["missing"])
	_block = _numbers(wall["block"])
	var fades: PackedInt32Array = _numbers(wall["fade"])
	fades.append(100)
	var faces: PackedInt64Array = _colours(wall["faces"], palette)
	for fade: int in fades:
		var faded := PackedInt64Array()
		for face: int in faces:
			faded.append(_mix(face, _deep, fade))
		_faces.append(faded)
		_lights.append(_mix(_word(N.colour(wall["light"], palette)), _deep, fade))
		_joints.append(_mix(_word(N.colour(wall["joint"], palette)), _deep, fade))
	_most = int(wall["most"])
	_shade = int(wall["shade"])
	_glows = _colours(below["glow"], palette)
	_rubble = _colours(below["rubble"], palette)
	for name: String in spec["things"]:
		_stuff[name] = _colours(spec["things"][name], palette)


static func _numbers(list: Array) -> PackedInt32Array:
	var found := PackedInt32Array()
	for value: Variant in list:
		found.append(int(value))
	return found


static func _colours(list: Array, palette: Dictionary) -> PackedInt64Array:
	var found := PackedInt64Array()
	for value: String in list:
		found.append(_word(N.colour(value, palette)))
	return found


## The four bytes of an opaque RGBA pixel of colour `rgb` (0xRRGGBB) as the one number `encode_u32` writes.
static func _word(rgb: int) -> int:
	return ((rgb >> 16) & 0xFF) | (rgb & 0xFF00) | ((rgb & 0xFF) << 16) | 0xFF000000


## Every pit of the ground: its world pixels `pit` and its hole cells `cells`.
func _draw(pit: PackedByteArray, cells: Array[Vector2i]) -> void:
	var left: Dictionary = {}
	for cell: Vector2i in cells:
		left[cell] = true
	_lay(pit, left)
	for start: Vector2i in cells:
		if not left.has(start):
			continue
		left.erase(start)
		var found: Array[Vector2i] = [start]
		var k: int = 0
		while k < found.size():
			var at: Vector2i = found[k]
			k += 1
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var near := Vector2i(at.x + dx, at.y + dy)
					if left.has(near):
						left.erase(near)
						found.append(near)
		_draw_pit(found)


## Floor laid where the shape's ovals run past the hole cells `held`: a body stands there. Not in a cell
## with no floor of its own: that is the void a gap runs out into.
func _lay(pit: PackedByteArray, held: Dictionary) -> void:
	var wide: int = _w / DETAIL
	# As it was before any was laid.
	var was: PackedByteArray = _floor.duplicate()
	var floored: Dictionary[Vector2i, bool] = {}
	var at: int = pit.find(1)
	while at >= 0:
		var x: int = at % wide
		var y: int = at / wide
		var cell := Vector2i(x / CELL, y / CELL)
		if not held.has(cell) and not floored.has(cell):
			floored[cell] = _has_floor(was, cell, wide)
		if floored.get(cell, false):
			_lay_on(at)
			# And the seam between it and the floor, where a side drawn by points rounds to neither.
			for way: Vector2i in AWAY:
				var far := Vector2i(x, y) + way * 2
				if far.x < 0 or far.x >= wide or far.y < 0 or far.y >= _h / DETAIL:
					continue
				var q: int = at + way.x + way.y * wide
				if pit[q] == 0 and was[q * 4 + 3] == 0 and was[(far.y * wide + far.x) * 4 + 3] != 0 and not held.has((Vector2i(x, y) + way) / CELL):
					_lay_on(q)
		at = pit.find(1, at + 1)


## Plain floor on a world pixel.
func _lay_on(at: int) -> void:
	var wide: int = _w / DETAIL
	var first: int = (at / wide * DETAIL * _w + at % wide * DETAIL) * 4
	for q: int in [first, first + 4, first + _w * 4, first + _w * 4 + 4]:
		_fine.encode_u32(q, _tones[0])
		_under.encode_u32(q, 0)
	_floor.encode_u32(at * 4, _tones[0])


## Whether a cell has floor of its own (`FLOORED`) in `image`, the 1x floor, `wide` pixels wide.
static func _has_floor(image: PackedByteArray, cell: Vector2i, wide: int) -> bool:
	var count: int = 0
	for j in CELL:
		for i in CELL:
			if image[((cell.y * CELL + j) * wide + cell.x * CELL + i) * 4 + 3] != 0:
				count += 1
	return count >= FLOORED


func _draw_pit(cells: Array[Vector2i]) -> void:
	var held: Dictionary = {}
	var least: Vector2i = cells[0]
	var most: Vector2i = cells[0]
	for cell: Vector2i in cells:
		held[cell] = true
		least = least.min(cell)
		most = most.max(cell)
	# The box its opening is worked out in: the cells and one more round them (it may pass the ground's
	# border, where nothing is open), so a pixel of the opening has every neighbour in the box.
	_x0 = least.x * SIDE - SIDE
	_y0 = least.y * SIDE - SIDE
	_x1 = (most.x + 2) * SIDE
	_y1 = (most.y + 2) * SIDE
	_bw = _x1 - _x0
	_open = PackedByteArray()
	_open.resize(_bw * (_y1 - _y0))
	for cell: Vector2i in cells:
		_mark(cell.x * SIDE, cell.y * SIDE, (cell.x + 1) * SIDE, (cell.y + 1) * SIDE, 1)
	var stones: Array[Stone] = _stones(held)
	_cut_corners(held)
	_base = _open.duplicate()
	for stone: Stone in stones:
		_jut(stone)
	_ragged()
	_open_out(cells, held)
	_clear(held)
	for stone: Stone in stones:
		_draw_stone(stone)
	_loose(stones)
	_crack(stones)
	_bevel()
	_shaft(_levels((most.y - least.y + 1) * SIDE))
	_below(least.x * SIDE, least.y * SIDE, (most.x + 1) * SIDE, (most.y + 1) * SIDE)
	var left: int = _x0 + SIDE
	var right: int = _x1 - SIDE
	for thing: Array in _things:
		if held.has(thing[0]):
			var at: int = thing[2]
			_thing(thing[1], left + (right - left) * at / 100, 1 if at < 50 else -1)
	_coarse(_x0 - SIDE, _y0 - SIDE, _x1 + SIDE, _y1 + SIDE)


func _mark(x0: int, y0: int, x1: int, y1: int, value: int) -> void:
	for y in range(maxi(y0, 0), mini(y1, _h)):
		var row: int = (y - _y0) * _bw - _x0
		for x in range(maxi(x0, 0), mini(x1, _w)):
			_open[row + x] = value


## The lip's stones: every straight run of cell sides, broken into stones.
func _stones(held: Dictionary) -> Array[Stone]:
	var found: Array[Stone] = []
	for way: int in [NORTH, WEST, EAST, SOUTH]:
		var away: Vector2i = AWAY[way]
		var flat: bool = way == NORTH or way == SOUTH
		# Each side as (its line, how far along it), so the runs lie together sorted.
		var sides: Array[Vector2i] = []
		for cell: Vector2i in held:
			if not held.has(cell + away):
				sides.append(Vector2i(cell.y, cell.x) if flat else cell)
		sides.sort()
		var k: int = 0
		while k < sides.size():
			var line: int = sides[k].x
			var first: int = sides[k].y
			var last: int = first
			k += 1
			while k < sides.size() and sides[k].x == line and sides[k].y == last + 1:
				last += 1
				k += 1
			var edge: int = (line + (1 if way == EAST or way == SOUTH else 0)) * SIDE
			_break(found, way, first * SIDE, (last + 1) * SIDE, edge)
	return found


func _break(found: Array[Stone], way: int, a: int, end: int, edge: int) -> void:
	var low: int = _stone_length[0]
	var most: int = _stone_length[1]
	var first: int = a
	while a < end:
		var key: int = N.hash4(_seed, way, a, edge)
		var size: int = low + N.hash2(key, LENGTH) % (most - low + 1)
		if end - a - size < low:
			size = end - a
		var roll: int = N.hash2(key, KIND) % 100
		var stone := Stone.new()
		stone.way = way
		stone.a0 = a
		stone.a1 = a + size
		stone.edge = edge
		stone.jut = NORTH_JUTS[N.hash2(key, JUT) % NORTH_JUTS.size()] if way == NORTH else N.hash2(key, JUT) % (2 * JUTS + 1) - JUTS
		stone.depth = _stone_depth[0] + N.hash2(key, DEPTH) % (_stone_depth[1] - _stone_depth[0] + 1)
		stone.key = key
		stone.kind = 2 if roll < _gone else (1 if roll < _gone + _sinks else 0)
		stone.first = first
		stone.last = end
		found.append(stone)
		a += size


## The opening as `stone` leaves it: broken back, or jutting over; not at the ends of its run, which the
## corners' cuts shape.
func _jut(stone: Stone) -> void:
	var a0: int = maxi(stone.a0, stone.first + CORNER)
	var a1: int = mini(stone.a1, stone.last - CORNER)
	if a0 >= a1 or stone.jut == 0:
		return
	var e: int = stone.edge
	var j: int = absi(stone.jut)
	# Broken back it takes the floor's side of its edge, jutting over the hole's.
	var value: int = 1 if stone.jut < 0 else 0
	var before: bool = (stone.way == NORTH or stone.way == WEST) == (stone.jut < 0)
	var from: int = e - j if before else e
	if stone.way == NORTH or stone.way == SOUTH:
		_mark(a0, from, a1, from + j, value)
	else:
		_mark(from, a0, from + j, a1, value)


## A broken edge: `count` numbers of 0 to twice `reach`, wandering, here and there snapped.
static func _profile(key: int, count: int, reach: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var now: int = N.hash3(key, count, RAG) % (2 * reach + 1)
	while out.size() < count:
		var at: int = out.size()
		var step: int = 3 + N.hash3(key, at, RAG) % 7
		var then: int = N.hash3(key, at, JUT) % (2 * reach + 1)
		var snapped_off: bool = N.hash3(key, at, KIND) % 3 == 0
		for i in step:
			out.append(now if snapped_off else (now * (step - i) + then * i) / step)
		now = then
	out.resize(count)
	return out


## The opening's whole edge broken: each column's ends moved by a pixel or two, then each row's.
func _ragged() -> void:
	var least := Vector2i(_x0, _y0)
	# Each column's ends: the pixels of a row with none open over them, then under them.
	var key: int = N.hash4(_seed, _x0, _y0, NORTH)
	var starts: PackedInt32Array = _profile(key, _bw, RAGGED)
	var ends: PackedInt32Array = _profile(N.hash2(key, RAG), _bw, RAGGED)
	var was: PackedByteArray = _open.duplicate()
	var i: int = was.find(1)
	while i >= 0:
		var end: int = was.find(0, i)
		var y: int = i / _bw
		var over: int = was.find(0, i - _bw)
		while over >= 0 and over < end - _bw:
			_move_end(least + Vector2i(over % _bw, y), Vector2i(0, 1), 0, starts[over % _bw] - RAGGED, 0)
			over = was.find(0, over + 1)
		var under: int = was.find(0, i + _bw)
		while under >= 0 and under < end + _bw:
			_move_end(least + Vector2i(under % _bw, y), Vector2i(0, 1), 1, ends[under % _bw] - RAGGED, 1)
			under = was.find(0, under + 1)
		i = was.find(1, end)
	# Then each row's: its runs' own.
	key = N.hash4(_seed, _x0, _y0, WEST)
	starts = _profile(key, _y1 - _y0, RAGGED)
	ends = _profile(N.hash2(key, RAG), _y1 - _y0, RAGGED)
	was = _open.duplicate()
	i = was.find(1)
	while i >= 0:
		var end: int = was.find(0, i)
		var y: int = i / _bw
		_move_end(least + Vector2i(i % _bw, y), Vector2i(1, 0), 0, starts[y] - RAGGED, 0)
		_move_end(least + Vector2i((end - 1) % _bw, y), Vector2i(1, 0), 1, ends[y] - RAGGED, 1)
		i = was.find(1, end)


## The end `at` (`past` it: 1) moved by `off` pixels `along`: to `value` where it moves on, the
## other where it moves back.
func _move_end(at: Vector2i, along: Vector2i, past: int, off: int, value: int) -> void:
	for k in range(past + mini(0, off), past + maxi(0, off)):
		var to: Vector2i = at + along * k
		_mark(to.x, to.y, to.x + 1, to.y + 1, value if off > 0 else 1 - value)


## A flagstone here and there cracked through: a short dark line from the edge into the floor.
func _crack(stones: Array[Stone]) -> void:
	for stone: Stone in stones:
		if (stone.way != NORTH and stone.way != SOUTH) or N.hash2(stone.key, CRACK) % 8 != 0:
			continue
		var x: int = stone.a0 + N.hash3(stone.key, CRACK, 1) % (stone.a1 - stone.a0)
		var back: int = -1 if stone.way == NORTH else 1
		for i in CORNER * 2 + 4 + N.hash3(stone.key, CRACK, 2) % 8:
			var roll: int = N.hash4(stone.key, CRACK, 3, i) % 5
			x += 1 if roll == 0 else (-1 if roll == 1 else 0)
			var p: int = _floor_at(x, stone.edge + back * (i - CORNER))
			if p >= 0:
				_fine.encode_u32(p, _lip_dark)


## The opening's corners broken off by a few pixels, out of the floor and out of the hole.
func _cut_corners(held: Dictionary) -> void:
	var seen: Dictionary = {}
	for cell: Vector2i in held:
		for dx in 2:
			for dy in 2:
				seen[Vector2i(cell.x + dx, cell.y + dy)] = true
	var corners: Array = seen.keys()
	corners.sort()
	for corner: Vector2i in corners:
		var around: Array[Vector2i] = [corner + Vector2i(-1, -1), corner + Vector2i(0, -1), corner + Vector2i(-1, 0), corner]
		var count: int = 0
		for cell: Vector2i in around:
			if held.has(cell):
				count += 1
		if count != 1 and count != 3:
			continue
		var size: int = CORNER - N.hash4(_seed, corner.x, corner.y, KIND) % 3
		for i in 4:
			if held.has(around[i]) != (count == 1):
				continue
			for dy in size:
				for dx in size - dy:
					var x: int = corner.x * SIDE + (-1 - dx if i % 2 == 0 else dx)
					var y: int = corner.y * SIDE + (-1 - dy if i < 2 else dy)
					_mark(x, y, x + 1, y + 1, 0 if count == 1 else 1)


## Where the pit runs out of the room, no lip: with no floor beyond a cell's side, the opening goes to that
## side and no further (`_shaft` hangs no wall there either).
func _open_out(cells: Array[Vector2i], held: Dictionary) -> void:
	for way: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		for cell: Vector2i in cells:
			if held.has(cell + way):
				continue
			for k in SIDE:
				# The pixel just inside the cell's side, and out from it.
				var x: int = cell.x * SIDE + (k if way.x == 0 else (SIDE - 1 if way.x > 0 else 0))
				var y: int = cell.y * SIDE + (k if way.y == 0 else (SIDE - 1 if way.y > 0 else 0))
				if _floor_at(x + way.x, y + way.y) >= 0:
					continue
				for i in SWEPT:
					var inner := Vector2i(x, y) - way * i
					var outer := Vector2i(x, y) + way * (i + 1)
					_mark(inner.x, inner.y, inner.x + 1, inner.y + 1, 1)
					_mark(outer.x, outer.y, outer.x + 1, outer.y + 1, 0)


## The floor and the rock face cleared over the opening, and floor laid under what juts over it.
func _clear(held: Dictionary) -> void:
	for cell: Vector2i in held:
		for y in range(cell.y * SIDE, (cell.y + 1) * SIDE):
			var from: int = (y - _y0) * _bw + cell.x * SIDE - _x0
			var p: int = (y * _w + cell.x * SIDE - from) * 4
			var shut: int = _open.find(0, from)
			while shut >= 0 and shut < from + SIDE:
				_fine.encode_u32(p + shut * 4, _tones[0])
				_under.encode_u32(p + shut * 4, 0)
				shut = _open.find(0, shut + 1)
	# Row by row, a run of the opening at a time, two pixels at once: no floor, and the dark under it
	# (`_shaft` draws only what stands before it).
	var dark: int = _deep | _deep << 32
	var i: int = _open.find(1)
	while i >= 0:
		var end: int = _open.find(0, i)
		var p: int = ((i / _bw + _y0) * _w + i % _bw + _x0) * 4
		var last: int = p + (end - i - 1) * 4
		for at in range(p, last, 8):
			_fine.encode_u64(at, 0)
			_under.encode_u64(at, dark)
		_fine.encode_u32(last, 0)
		_under.encode_u32(last, _deep)
		i = _open.find(1, end)


## Where the floor's pixel (x, y) is in `_fine`, or -1 where there is none (the opening, the void).
func _floor_at(x: int, y: int) -> int:
	if x < 0 or x >= _w or y < 0 or y >= _h:
		return -1
	var p: int = y * _w + x
	return p * 4 if _fine[p * 4 + 3] != 0 else -1


## The floor's own broken edge: lit on the hole's south and east sides, dark on its west and north.
func _bevel() -> void:
	var dark: Array[Vector2i] = []
	var mid: Array[Vector2i] = []
	var lit: Array[Vector2i] = []
	var i: int = _open.find(1)
	while i >= 0:
		var end: int = _open.find(0, i)
		var y: int = i / _bw + _y0
		var x: int = i % _bw + _x0
		var past: int = x + end - i
		dark.append(Vector2i(x - 1, y))
		lit.append(Vector2i(past, y))
		mid.append(Vector2i(past + 1, y))
		var over: int = _open.find(0, i - _bw)
		while over >= 0 and over < end - _bw:
			dark.append(Vector2i(over % _bw + _x0, y - 1))
			over = _open.find(0, over + 1)
		var under: int = _open.find(0, i + _bw)
		while under >= 0 and under < end + _bw:
			var at: int = under % _bw + _x0
			lit.append(Vector2i(at, y + 1))
			mid.append(Vector2i(at, y + 2))
			dark.append(Vector2i(at, y + 3))
			under = _open.find(0, under + 1)
		i = _open.find(1, end)
	_put_all(dark, _lip_dark)
	_put_all(mid, _tones[_tones.size() - 1])
	_put_all(lit, _lip_light)


func _put_all(places: Array[Vector2i], word: int) -> void:
	for at: Vector2i in places:
		var p: int = _floor_at(at.x, at.y)
		if p >= 0:
			_fine.encode_u32(p, word)


func _draw_stone(stone: Stone) -> void:
	# The far lip is the floor's own flagstones, broken off: a stone set there would look built.
	if stone.kind == 2 or stone.way == NORTH:
		return
	var sunk: bool = stone.kind == 1
	match stone.way:
		NORTH:
			_slab(stone.a0, stone.edge - stone.depth, stone.a1, stone.edge + stone.jut, stone.key, sunk)
		SOUTH:
			_slab(stone.a0, stone.edge - stone.jut, stone.a1, stone.edge + stone.depth, stone.key, sunk)
		WEST:
			_slab(stone.edge - stone.depth, stone.a0, stone.edge + stone.jut, stone.a1, stone.key, sunk)
		_:
			_slab(stone.edge - stone.jut, stone.a0, stone.edge + stone.depth, stone.a1, stone.key, sunk)


## A flagstone lying in the rectangle: its tone, its sides leaning and its corners broken; lit along its
## top and left and dark along its foot and right (`sunk`: the other way round, and darker).
func _slab(x0: int, y0: int, x1: int, y1: int, key: int, sunk: bool) -> void:
	var tone: int = _sunk if sunk else _tones[N.hash2(key, TONE) % _tones.size()]
	var first: int = _lip_dark if sunk else _lip_light
	var last: int = _lip_light if sunk else _lip_dark
	var cuts := PackedInt32Array()
	for i in 4:
		cuts.append(N.hash3(key, WORN, i) % 6)
	# How far in each side starts and ends (left, right, top, bottom), so no stone is square.
	var lean := PackedInt32Array()
	for i in 8:
		lean.append(N.hash3(key, WORN, 4 + i) % 4)
	var wide: int = maxi(1, x1 - x0)
	var high: int = maxi(1, y1 - y0)
	# A pit worn into its face.
	var speck_x: int = x0 + 3 + N.hash3(key, WORN, 12) % maxi(1, x1 - x0 - 5)
	var speck_y: int = y0 + 3 + N.hash3(key, WORN, 13) % maxi(1, y1 - y0 - 5)
	var speck: int = _mix(tone, _lip_dark, 40)
	var tops := PackedInt32Array()
	var bottoms := PackedInt32Array()
	for along in wide:
		tops.append(y0 + (lean[4] * (wide - along) + lean[5] * along) / wide)
		bottoms.append(y1 - (lean[6] * (wide - along) + lean[7] * along) / wide)
	for y in range(maxi(0, y0), mini(_h, y1)):
		var down: int = y - y0
		var left: int = x0 + (lean[0] * (high - down) + lean[1] * down) / high
		var right: int = x1 - (lean[2] * (high - down) + lean[3] * down) / high
		for x in range(maxi(0, left), mini(_w, right)):
			var up: int = y - tops[x - x0]
			var below: int = bottoms[x - x0] - 1 - y
			var p: int = (y * _w + x) * 4
			if up < 0 or below < 0 or _fine[p + 3] == 0:
				continue
			var from_left: int = x - left
			var from_right: int = right - 1 - x
			var corner: int = mini(from_left, from_right) + mini(up, below) - cuts[(1 if from_left > from_right else 0) + (2 if up > below else 0)]
			if corner < 0:
				continue
			var word: int = tone
			if below == 0 or from_right == 0:
				word = last if not sunk or below == 0 else tone
			elif up == 0 or from_left == 0 or corner == 0:
				word = first
				if not sunk and N.hash4(x / 3, y / 3, key, WORN) % 4 == 0:
					word = tone
			elif x == speck_x and y == speck_y:
				word = speck
			_fine.encode_u32(p, word)


## A few stones of the floor round the pit, sunk or lifted.
func _loose(stones: Array[Stone]) -> void:
	for stone: Stone in stones:
		if N.hash2(stone.key, LOOSE) % 100 >= _loose_share:
			continue
		var away: Vector2i = AWAY[stone.way]
		var out: int = _stone_depth[1] + 6 + N.hash3(stone.key, LOOSE, 1) % 20
		var middle: int = (stone.a0 + stone.a1) / 2 + N.hash3(stone.key, LOOSE, 2) % 13 - 6
		var cx: int = (middle if away.x == 0 else stone.edge) + away.x * out
		var cy: int = (middle if away.y == 0 else stone.edge) + away.y * out
		var sw: int = 7 + N.hash3(stone.key, LOOSE, 3) % 5
		var sh: int = 5 + N.hash3(stone.key, LOOSE, 4) % 4
		_slab(cx - sw, cy - sh, cx + sw, cy + sh, N.hash3(stone.key, LOOSE, 5), N.hash3(stone.key, LOOSE, 6) % 3 != 0)
		_coarse(cx - sw, cy - sh, cx + sw, cy + sh)


## How dark each course of the far wall of a pit `high` art pixels high is: as many courses as fill
## `most` per cent of it, one at least, running through the whole fade.
func _levels(high: int) -> PackedInt32Array:
	var count: int = 0
	var run: int = _cut.size()
	for height: int in _courses:
		run += height
		if count > 0 and run * 100 > high * _most:
			break
		count += 1
	var levels := PackedInt32Array()
	for course in count:
		levels.append(course * _courses.size() / count)
	return levels


## The slab's broken face and the far wall under every edge that faces down, and the dark below them. The
## slab's face follows the broken edge, as thick as it broke; the masonry begins level under it, hung
## from the hole's own sides (`_base`).
func _shaft(levels: PackedInt32Array) -> void:
	# What each row of the masonry is: its course and its row in the course (the joint at its foot, the
	# lit row at its head), so a pixel only looks it up.
	var course_of := PackedInt32Array()
	var kind_of := PackedInt32Array()
	# The blocks of a course: one width, every other course shifted by half.
	var sizes := PackedInt32Array()
	var shifts := PackedInt32Array()
	for course in levels.size():
		var height: int = _courses[course]
		for row in height:
			course_of.append(course)
			kind_of.append(JOINT_ROW if row == height - 1 else (LIT_ROW if row == 0 else FACE_ROW))
		var size: int = _block[0] + N.hash3(_seed, course, BLOCK) % (_block[1] - _block[0] + 1)
		sizes.append(size)
		shifts.append((size / 2 if course % 2 != 0 else 0) + N.hash3(_seed, course, LENGTH) % size)
	var walled: int = course_of.size()
	# Each block's tone (-1: it is missing).
	var blocks: Dictionary = {}
	var thick: PackedInt32Array = _profile(N.hash4(_seed, _x0, _y0, DEPTH), _bw, 2)
	# Each column's: where the opening starts, how deep the masonry hangs from there, whether a joint of
	# the floor runs out through the slab, and how far the slab hangs over.
	var tops := PackedInt32Array()
	var drops := PackedInt32Array()
	var hangs := PackedInt32Array()
	var jointed := PackedByteArray()
	for list: PackedInt32Array in [tops, drops, hangs]:
		list.resize(_bw)
	jointed.resize(_bw)
	# Whether it opens to the void there: no floor above it, so no slab and no wall under one.
	var bare := PackedByteArray()
	bare.resize(_bw)
	# Down each column from where it opens, and again from where a side of the pit starts in it, only as
	# far as its masonry goes: `_clear` laid the dark behind.
	for start: int in _column_starts():
		var k: int = start % _bw
		var y: int = start / _bw + _y0
		if _open[start - _bw] == 0:
			tops[k] = y
			bare[k] = 1 if _floor_at(k + _x0, y - 1) < 0 else 0
			jointed[k] = 1 if _jointed(k + _x0, y - 3) else 0
			hangs[k] = 0
			# How far below its own side the masonry is here: less than 0, no side yet.
			drops[k] = NO_SIDE
			if _base[start] != 0:
				drops[k] = 0
				while _base[start - (drops[k] + 1) * _bw] != 0:
					drops[k] += 1
				hangs[k] = drops[k] if drops[k] <= HANG_MOST else 0
		else:
			drops[k] = tops[k] - y
		if bare[k] != 0:
			continue
		var t: int = 3 + thick[k]
		var sided: bool = drops[k] != NO_SIDE
		var dark_from: int = tops[k] + maxi(t + 3 + hangs[k], WALL_FROM + walled - drops[k]) if sided else _h
		# The block the column runs through in the course it is in.
		var course: int = -1
		var tone: int = -1
		var seam: bool = false
		var at: int = start
		while y < dark_from and _open[at] != 0 and (at == start or _base[at] == 0 or _base[at - _bw] != 0):
			var d: int = y - tops[k]
			var word: int = _deep
			if d == 0:
				word = _cut[0] if N.hash3(_seed, (k + _x0) / 5, THING) % 4 != 0 else _cut[1]
			elif d < t:
				word = _joints[0] if jointed[k] != 0 else _cut[mini(d, 4)]
			elif d < t + 3 + hangs[k]:
				word = _cut[5 + mini(d - t, 2)]
			else:
				var hung: int = d + drops[k] - WALL_FROM if sided else -1
				var row: int = maxi(0, hung)
				if row < walled:
					if course != course_of[row]:
						course = course_of[row]
						var along: int = k + _x0 + shifts[course]
						seam = along % sizes[course] == 0
						var id: int = along / sizes[course] * 16 + course
						tone = blocks.get(id, -2)
						if tone == -2:
							var key: int = N.hash4(_seed, along / sizes[course], course, GONE)
							tone = -1 if N.hash2(key, GONE) % 100 < _missing[levels[course]] else N.hash2(key, TONE) % _faces[0].size()
							blocks[id] = tone
					if tone >= 0:
						var level: int = levels[course]
						# How far from the left end of the opening's run.
						var since: int = at - _open.rfind(0, at) - 1
						if since < _shade:
							level = mini(level + (2 if since < _shade / 2 else 1), _faces.size() - 1)
						if kind_of[row] == JOINT_ROW or seam:
							word = _joints[level]
						elif kind_of[row] == LIT_ROW and hung >= 0:
							word = _lights[level]
						else:
							word = _faces[level][tone]
			_under.encode_u32((y * _w + k + _x0) * 4, word)
			at += _bw
			y += 1


## The opening's pixels a column of the shaft starts from, row by row: those with none open over them,
## and those where a side of the pit starts under the open.
func _column_starts() -> PackedInt32Array:
	var starts := PackedInt32Array()
	for sides: bool in [false, true]:
		var mask: PackedByteArray = _base if sides else _open
		var i: int = mask.find(1)
		while i >= 0:
			var end: int = mask.find(0, i)
			var over: int = mask.find(0, i - _bw)
			while over >= 0 and over < end - _bw:
				if not sides or (_open[over] != 0 and _open[over + _bw] != 0):
					starts.append(over + _bw)
				over = mask.find(0, over + 1)
			i = mask.find(1, end)
	starts.sort()
	return starts


## Whether the floor's pixel (x, y) is of a joint between its flagstones, or a crack.
func _jointed(x: int, y: int) -> bool:
	var p: int = _floor_at(x, y)
	return p >= 0 and (_fine[p] + _fine[p + 1] + _fine[p + 2]) * 4 < _light_of(_tones[0]) * 3


static func _light_of(word: int) -> int:
	return (word & 0xFF) + ((word >> 8) & 0xFF) + ((word >> 16) & 0xFF)


# --- What sticks out of a shaft ---------------------------------------------------------------------

## What a pit names in its shaft (`shaft`), on its far wall at column x, leaning `way` (1 right, -1
## left): nothing where no floor lies over it (`SWEPT`).
func _thing(kind: String, x: int, way: int) -> void:
	var at: int = x - _x0
	while at < _base.size() and _base[at] == 0:
		at += _bw
	if at >= _base.size():
		return
	var y: int = at / _bw + _y0
	if _floor_at(x, y - SWEPT) < 0:
		return
	var key: int = N.hash4(_seed, x, y, THING)
	match kind:
		"beam":
			_beam(x, y, way, key)
		"stair":
			_stair(x, y, way, key)
		"roots":
			_roots(x, y, way, key)
		"pillar":
			_pillar(x, y, way, key)


## A pixel in the shaft, `dark` per cent gone into the dark.
func _paint(x: int, y: int, word: int, dark: int) -> void:
	if x >= _x0 and x < _x1 and y >= _y0 and y < _y1 and _open[(y - _y0) * _bw + x - _x0] != 0:
		_under.encode_u32((y * _w + x) * 4, _mix(word, _deep, mini(100, dark)))


## A floor beam of the storey, its end in the wall, broken off over the drop.
func _beam(x: int, y: int, way: int, key: int) -> void:
	var wood: PackedInt64Array = _stuff["wood"]
	y += 17
	for j in range(-2, 9):
		for i in range(-3, 2):
			_paint(x + i * way, y + j, _deep, 0)
	var length: int = 24 + N.hash2(key, 1) % 12
	for j in 9:
		for i in length - N.hash3(key, 2, j / 2) % 7:
			var word: int = wood[1] if j < 6 else _deep
			if j == 0:
				word = wood[0]
			elif j == 6 or N.hash3(key, i / 5, j) % 6 == 0:
				word = wood[2]
			_paint(x + i * way, y + i * 2 / 5 + j, word, 8 + i / 2)


## A stair's stump along the wall: a few steps down, the last one broken.
func _stair(x: int, y: int, way: int, key: int) -> void:
	var stone: PackedInt64Array = _stuff["stone"]
	var steps: int = 4 + N.hash2(key, 1) % 2
	for s in steps:
		var whole: bool = s < steps - 1
		for i in (10 if whole else 5):
			var deep: int = 9 if whole else 5 + N.hash3(key, 2, i / 2) % 4
			for j in deep + 3:
				var word: int = stone[0] if j == 0 else (stone[1] if j < 3 else (stone[2] if j < deep else _deep))
				_paint(x + (s * 10 + i) * way, y + 13 + s * 6 + j, word, 10 + s * 13)


## Roots hanging in from under the slab, thinning as they go down.
func _roots(x: int, y: int, way: int, key: int) -> void:
	var root: PackedInt64Array = _stuff["root"]
	var count: int = 4 + N.hash2(key, 1) % 3
	for r in count:
		var at: int = x + (r * 34 / count - 16 + N.hash3(key, 2, r) % 5) * way
		var length: int = 14 + N.hash3(key, 3, r) % 26
		for i in length:
			if i % 3 == 2:
				at += N.hash4(key, 4, r, i) % 3 - 1
			_paint(at, y + 5 + i, root[0], i * 2)
			if i * 2 < length:
				_paint(at + 1, y + 5 + i, root[1], i * 2)


## A broken pillar's end standing up out of the dark, its shaft fluted.
func _pillar(x: int, y: int, way: int, key: int) -> void:
	var stone: PackedInt64Array = _stuff["stone"]
	for i in 16:
		var gone: int = N.hash3(key, 1, i / 3) % 7 + (i if way < 0 else 15 - i) / 3
		for j in range(gone, 46):
			var word: int = stone[0] if j < gone + 2 else (stone[2] if i % 5 == 0 or i > 12 else stone[1])
			_paint(x - 8 + i, y + 24 + j, word, 12 + (j - gone) * 2)


## Far down: a pool of cold light on the storey below, and stumps and fallen stones in it.
func _below(left: int, top: int, right: int, bottom: int) -> void:
	var cx: int = (left + right) / 2 + (right - left) / 16
	var cy: int = top + (bottom - top) * 74 / 100
	var rx: int = maxi(8, (right - left) * 34 / 100)
	var ry: int = maxi(5, (bottom - top) * 17 / 100)
	for y in range(maxi(_y0, cy - ry), mini(_y1, cy + ry + 1)):
		var down: int = ((y - cy) * (y - cy) * 100) / (ry * ry)
		var ragged: int = 0
		var ragged_at: int = -1
		# No farther to a side than its light reaches in this row, unragged.
		var reach: int = 0
		while reach < rx and ((reach + 1) * (reach + 1) * 100) / (rx * rx) + down < 104:
			reach += 1
		for x in range(maxi(_x0, cx - reach), mini(_x1, cx + reach + 1)):
			# Only where the shaft is dark: `_deepen`'s own question, asked first.
			if _open[(y - _y0) * _bw + x - _x0] == 0:
				continue
			var now: int = _under.decode_u32((y * _w + x) * 4)
			if now != _deep and not _glows.has(now):
				continue
			# Its edge ragged by blocks of 4 by 2 pixels.
			if x / 4 != ragged_at:
				ragged_at = x / 4
				ragged = N.hash4(ragged_at, y / 2, _seed, BELOW) % 24
			var far: int = ((x - cx) * (x - cx) * 100) / (rx * rx) + down + ragged
			var k: int = 2 if far < 34 else (1 if far < 68 else (0 if far < 104 else -1))
			# What it falls on: the storey's own flagstones, their joints a step darker.
			var u: int = x - cx + rx
			var v: int = y - cy + ry
			if v % 7 == 0 or (u + v / 7 * 9 + v) % 19 == 0:
				k -= 1
			if k >= 0:
				_under.encode_u32((y * _w + x) * 4, _glows[k])
	for i in 2 + (right - left) / 40:
		var key: int = N.hash4(_seed, left, top, BELOW + i)
		var x: int = cx - rx * 3 / 4 + N.hash2(key, 1) % maxi(1, rx * 3 / 2)
		var y: int = cy - ry / 2 + N.hash2(key, 2) % maxi(1, ry)
		var sw: int = 5 + N.hash2(key, 3) % 8
		var tall: int = 2 + N.hash2(key, 4) % 5
		for yy in range(y - 2, y + tall):
			for xx in range(x, x + sw):
				_deepen(xx, yy, _rubble[0] if yy < y else _rubble[1])


## A pixel of what lies far down, where the shaft is dark there.
func _deepen(x: int, y: int, word: int) -> void:
	if x < _x0 or x >= _x1 or y < _y0 or y >= _y1 or _open[(y - _y0) * _bw + x - _x0] == 0:
		return
	var p: int = (y * _w + x) * 4
	var now: int = _under.decode_u32(p)
	if now == _deep or _glows.has(now):
		_under.encode_u32(p, word)


## The 1x floor as the 2x one is in a box of art pixels: each world pixel its upper left one.
func _coarse(x0: int, y0: int, x1: int, y1: int) -> void:
	var wide: int = _w / DETAIL
	var first: int = maxi(0, x0) / DETAIL
	var last: int = mini(_w, x1 + 1) / DETAIL
	for y in range(maxi(0, y0) / DETAIL, mini(_h, y1 + 1) / DETAIL):
		var from: int = (y * DETAIL * _w + first * DETAIL) * 4
		for p in range((y * wide + first) * 4, (y * wide + last) * 4, 4):
			_floor.encode_u32(p, _fine.decode_u32(from))
			from += DETAIL * 4


## Pixel word `a` taken `percent` per cent of the way to `b`, a channel at a time, halves up (`_mix`).
static func _mix(a: int, b: int, percent: int) -> int:
	var out: int = 0xFF000000
	for shift: int in [16, 8, 0]:
		out |= (((a >> shift) & 0xFF) * (100 - percent) + ((b >> shift) & 0xFF) * percent + 50) / 100 << shift
	return out

class_name GroundMarks
extends RefCounted
## What time and hands left on a laid room's floor (content/grounds/README.md, "marks"): worn paths,
## stains, sunk, lifted and missing flagstones, inlays, roots. The twin of `tools/ground_marks.py`, line
## by line, the same bytes (which says what each looks like and why). A pass of its own over a drawn
## ground, before its pits (`GroundPits`): `GroundDrawing` knows nothing of it. In the game the native
## module draws it (`GroundKernel.draw_marks`, native/src/ground_marks.cpp), to the bit; this is its
## reference and its fallback: change one and change the other (tests/gameplay/feel/test_native_ground_passes.gd).
## On any thread: it reads only what it is handed.

const N := preload("res://gameplay/feel/ground/ground_noise.gd")

const DETAIL: int = 2
## A path's blocks and a stain's, in art pixels.
const STEP: int = 4
const DAB: int = 2
## The furthest a flagstone reaches from its point: further, and the fill ran out through a joint hidden
## under dust.
const SLAB_REACH: int = 90
## Where a flagstone is looked for, off its point, in turn: a mirrored room's own flagstones lie
## elsewhere, so its point may be on a joint.
const TRIES: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(20, 0), Vector2i(0, 20), Vector2i(-20, 0), Vector2i(0, -20),
	Vector2i(32, 32), Vector2i(-32, 32), Vector2i(32, -32), Vector2i(-32, -32),
	Vector2i(60, 0), Vector2i(0, 60), Vector2i(-60, 0), Vector2i(0, -60),
]
## An inlay's pieces: lost, or worn, one by one.
const PIECE := Vector2i(12, 8)
## What each hash is drawn for (its last number).
const SLAB: int = 9203
const INLAY: int = 9204
const ROOT: int = 9205

var _w: int = 0
var _h: int = 0
var _floor: PackedByteArray
var _fine: PackedByteArray
var _seed: int = 0
## The material's colours, as the number `encode_u32` writes for a pixel of each.
var _colours: Dictionary[String, PackedInt64Array] = {}
## A pixel darker than this is a joint's (its green, times eight; the void's is none).
var _dark: int = 0
## Tints worked out: by the pixel's colour and, over it, the tint and its share.
var _tints: Dictionary[int, int] = {}


## `art` (`GroundDrawing.result`'s) with the marks of `spec`'s shape (`GroundShape.spec`) on its floors;
## as it is where the shape names none. Drawn into `art`'s own floors, which nothing else holds yet.
static func draw(art: Dictionary, spec: Dictionary) -> Dictionary:
	var shape: Dictionary = spec["shape"]
	if (shape.get("marks", []) as Array).is_empty():
		return art
	var marks := new()
	marks._seed = int(shape.get("seed", 0))
	marks._w = int(art["width"]) * DETAIL
	marks._h = int(art["height"]) * DETAIL
	marks._floor = art["floor"]
	marks._fine = art["fine_floor"]
	var looks: Dictionary = ((spec["grounds"] as Array)[0] as Dictionary)["marks"]
	for name: String in looks:
		var found := PackedInt64Array()
		for value: String in looks[name]:
			var rgb: int = N.colour(value, spec["palette"])
			found.append(((rgb >> 16) & 0xFF) | (rgb & 0xFF00) | ((rgb & 0xFF) << 16) | 0xFF000000)
		marks._colours[name] = found
	marks._dark = ((marks._colours["stone"][0] >> 8) & 0xFF) * 7
	marks._draw(shape["marks"], bool(spec.get("mirror_x", false)), bool(spec.get("mirror_y", false)))
	var out: Dictionary = art.duplicate()
	out["floor"] = marks._floor
	out["fine_floor"] = marks._fine
	return out


func _draw(marks: Array, mirror_x: bool, mirror_y: bool) -> void:
	for index in marks.size():
		var mark: Dictionary = marks[index]
		var key: int = N.hash3(_seed, index, SLAB)
		var points: Array[Vector2i] = []
		for at: Array in mark["at"]:
			var x: int = int(at[0]) * DETAIL
			var y: int = int(at[1]) * DETAIL
			points.append(Vector2i(_w - 1 - x if mirror_x else x, _h - 1 - y if mirror_y else y))
		var kind: String = mark["kind"]
		match kind:
			"path":
				_path(points, int(mark["width"]) * DETAIL / 2, key)
			"stain":
				_stain(points[0], int(mark["radii"][0]) * DETAIL, int(mark["radii"][1]) * DETAIL, _colours[mark["of"]][0], key)
			"sunk", "lifted", "gone":
				for at: Vector2i in points:
					for off: Vector2i in TRIES:
						if _slab(at + off, kind):
							break
			"inlay":
				_inlay(points[0], int(mark["radius"]) * DETAIL, mark["pattern"], key)
			"roots":
				_roots(points[0], points[1], key)


# --- What they are drawn with -----------------------------------------------------------------------

## Smooth noise over a box of pixels, 0 to 255, its hills `cell` pixels apart: each corner hashed once.
class Hills:
	var _cell: int
	var _x: int
	var _y: int
	var _wide: int
	var _corners := PackedInt32Array()

	func _init(least: Vector2i, most: Vector2i, cell: int, key: int) -> void:
		_cell = cell
		_x = maxi(0, least.x) / cell
		_y = maxi(0, least.y) / cell
		_wide = maxi(0, most.x) / cell - _x + 2
		for iy in range(_y, maxi(0, most.y) / cell + 2):
			for ix in range(_x, _x + _wide):
				_corners.append(N.hash3(ix, iy, key) % 256)

	func at(x: int, y: int) -> int:
		var fx: int = x % _cell
		var fy: int = y % _cell
		var k: int = (y / _cell - _y) * _wide + x / _cell - _x
		var top: int = _corners[k] * (_cell - fx) + _corners[k + 1] * fx
		var foot: int = _corners[k + _wide] * (_cell - fx) + _corners[k + _wide + 1] * fx
		return (top * (_cell - fy) + foot * fy) / (_cell * _cell)


## The floor's pixel taken `percent` per cent of the way to `to`; none where there is no floor.
func _tint(x: int, y: int, to: int, percent: int) -> void:
	if x < 0 or x >= _w or y < 0 or y >= _h:
		return
	var p: int = (y * _w + x) * 4
	var now: int = _fine.decode_u32(p)
	if now >> 24 == 0:
		return
	var word: int = _tints.get((now & 0xFFFFFF) | ((to & 0xFFFFFF) << 24) | (percent << 48), 0)
	if word == 0:
		word = _tinted(now, to, percent)
	_fine.encode_u32(p, word)
	if (x | y) & 1 == 0:
		_floor.encode_u32((y / DETAIL * (_w / DETAIL) + x / DETAIL) * 4, word)


## What a mark makes of a flagstone's pixel and of a joint's: a colour and how far toward it (per cent).
class Look:
	var stone: int
	var stone_percent: int
	var joint: int
	var joint_percent: int
	## Two pixels side by side as one number, to what they become.
	var pairs: Dictionary[int, int] = {}

	func _init(to: int, percent: int, joint_to: int, joint_share: int) -> void:
		stone = to
		stone_percent = percent
		joint = joint_to
		joint_percent = joint_share


## A square of `DAB` art pixels, a world pixel, by `look`; x and y even and in the room.
func _dab(x: int, y: int, look: Look) -> void:
	var p: int = (y * _w + x) * 4
	for row in DAB:
		var pair: int = _fine.decode_u64(p)
		var word: int = look.pairs.get(pair, 0)
		if word == 0:
			word = _pair(pair, look)
		_fine.encode_u64(p, word)
		# The 1x floor is drawn on its own: a joint that is left as it is stays its own there.
		if row == 0 and (look.joint_percent > 0 or ((pair >> 8) & 0xFF) * 8 >= _dark):
			_floor.encode_u32((y / DETAIL * (_w / DETAIL) + x / DETAIL) * 4, word & 0xFFFFFFFF)
		p += _w * 4


func _pair(pair: int, look: Look) -> int:
	var word: int = _looked(pair & 0xFFFFFFFF, look) | (_looked((pair >> 32) & 0xFFFFFFFF, look) << 32)
	look.pairs[pair] = word
	return word


func _looked(now: int, look: Look) -> int:
	if now >> 24 == 0:
		return now
	if ((now >> 8) & 0xFF) * 8 >= _dark:
		return _tinted(now, look.stone, look.stone_percent)
	return _tinted(now, look.joint, look.joint_percent)


func _tinted(now: int, to: int, percent: int) -> int:
	# A colour is three bytes and a share under 128, so the three fit one number.
	var id: int = (now & 0xFFFFFF) | ((to & 0xFFFFFF) << 24) | (percent << 48)
	var found: int = _tints.get(id, 0)
	if found == 0:
		found = 0xFF000000
		for shift: int in [0, 8, 16]:
			found |= (((now >> shift) & 0xFF) * (100 - percent) + ((to >> shift) & 0xFF) * percent + 50) / 100 << shift
		_tints[id] = found
	return found


## Whether the floor's pixel is a flagstone's own, not a joint's and not the void's.
func _is_stone(x: int, y: int) -> bool:
	return x >= 0 and x < _w and y >= 0 and y < _h and _fine[(y * _w + x) * 4 + 1] * 8 >= _dark


# --- The marks --------------------------------------------------------------------------------------

func _path(points: Array[Vector2i], half: int, key: int) -> void:
	var blocks: Dictionary[int, int] = {}
	var reach: int = half * 13 / 10
	var cols: int = _w / STEP
	var hills := Hills.new(Vector2i.ZERO, Vector2i(maxi(_w, _h), 440), 44, key)
	var grit := Hills.new(Vector2i.ZERO, Vector2i(maxi(_w, _h), 440), 10, key)
	for k in points.size() - 1:
		var a: Vector2i = points[k]
		var b: Vector2i = points[k + 1]
		# Along the way it mostly runs, block by block, and across it as far as it may reach.
		var flat: bool = absi(b.x - a.x) >= absi(b.y - a.y)
		var from := Vector2i(a.x, b.x) if flat else Vector2i(a.y, b.y)
		var side := Vector2i(a.y, b.y) if flat else Vector2i(a.x, b.x)
		var limits := Vector2i(_w, _h) if flat else Vector2i(_h, _w)
		var n: int = maxi(1, absi(from.y - from.x))
		var lean: int = _square(side.y - side.x)
		# How much nearer the path is than it is straight across, squared, in 256ths; and across, its reach.
		var near: int = n * n * 256 / (n * n + lean)
		var aside: int = reach + reach * lean / (2 * n * n) + STEP
		for main in range(maxi(0, mini(from.x, from.y) - reach) / STEP, mini(limits.x, maxi(from.x, from.y) + reach) / STEP):
			var along: int = (main * STEP + 2 - from.x) * (1 if from.y >= from.x else -1)
			var on: int = clampi(along, 0, n)
			var middle: int = (side.x * (n - on) + side.y * on) / n
			var past: int = _square(along - on)
			# How wide it is worn here, on its one side and the other: its sides wander on their own.
			var over: int = half * (35 + hills.at(main * STEP, 0) * 70 / 255 + grit.at(main * STEP, 0) * 25 / 255) / 100
			var under: int = half * (35 + hills.at(main * STEP, 440) * 70 / 255 + grit.at(main * STEP, 440) * 25 / 255) / 100
			for cross in range(maxi(0, middle - aside) / STEP, mini(limits.y, middle + aside) / STEP):
				var off: int = cross * STEP + 2 - middle
				var far: int = off * off * near / 256 + past
				if far >= reach * reach:
					continue
				var col: int = main if flat else cross
				var row: int = cross if flat else main
				var wide: int = under if off < 0 else over
				var worn: int = 3 if far * 25 < wide * wide * 9 else (2 if far * 25 < wide * wide * 16 else (1 if far < wide * wide else 0))
				if worn > blocks.get(row * cols + col, 0):
					blocks[row * cols + col] = worn
	var looks: Array[Look] = [null]
	for worn in [1, 2, 3]:
		looks.append(Look.new(_colours["worn"][0], worn * 13, _colours["worn"][1], worn * 26))
	for block: int in blocks:
		var x: int = block % cols * STEP
		var y: int = block / cols * STEP
		# `_dab` for the block's four, written out: a path has thousands.
		var look: Look = looks[blocks[block]]
		var pairs: Dictionary[int, int] = look.pairs
		var p: int = (y * _w + x) * 4
		var q: int = (y / DETAIL * (_w / DETAIL) + x / DETAIL) * 4
		for row in STEP:
			var left: int = _fine.decode_u64(p)
			var right: int = _fine.decode_u64(p + 8)
			var first: int = pairs.get(left, 0)
			if first == 0:
				first = _pair(left, look)
			var last: int = first
			if right != left:
				last = pairs.get(right, 0)
				if last == 0:
					last = _pair(right, look)
			_fine.encode_u64(p, first)
			_fine.encode_u64(p + 8, last)
			if row & 1 == 0:
				_floor.encode_u32(q, first & 0xFFFFFFFF)
				_floor.encode_u32(q + 4, last & 0xFFFFFFFF)
				q += _w / DETAIL * 4
			p += _w * 4


func _stain(at: Vector2i, rx: int, ry: int, to: int, key: int) -> void:
	var out := Vector2i(rx, ry) * 5 / 4
	var rim := Look.new(to, 58, to, 58)
	var middle := Look.new(to, 46, to, 46)
	var between := Look.new(to, 34, to, 34)
	var hills := Hills.new(at - out - Vector2i(DAB, DAB), at + out, 34, key)
	for y in range(maxi(0, at.y - ry * 5 / 4) / DAB * DAB, mini(_h, at.y + ry * 5 / 4), DAB):
		var down: int = (y - at.y) * (y - at.y) * 100 / (ry * ry)
		for x in range(maxi(0, at.x - rx * 5 / 4) / DAB * DAB, mini(_w, at.x + rx * 5 / 4), DAB):
			var far: int = (x - at.x) * (x - at.x) * 100 / (rx * rx) + down
			if far > 156:
				continue
			far += hills.at(x, y) * 170 / 255
			if far >= 156:
				continue
			_dab(x, y, rim if far >= 142 else (middle if far < 80 else between))


## The flagstone at a point; false, and nothing drawn, where there is none to find.
func _slab(at: Vector2i, kind: String) -> bool:
	if not _is_stone(at.x, at.y):
		return false
	# Filled row by row from the point, each run of the stone, then the runs that touch it: 1 at each of
	# its pixels in a box round the point, with room for the rim's looks past it.
	var half: int = SLAB_REACH + 8
	var wide: int = half * 2 + 1
	var inside := PackedByteArray()
	inside.resize(wide * wide)
	var corner: Vector2i = at - Vector2i(half, half)
	var runs: Array[Vector3i] = []
	var left: Array[Vector2i] = [at]
	while not left.is_empty():
		var from: Vector2i = left.pop_back()
		var y: int = from.y
		var row: int = (y - corner.y) * wide - corner.x
		if inside[row + from.x] != 0:
			continue
		var line: int = y * _w * 4 + 1
		var first: int = from.x
		var last: int = from.x
		while first > 0 and _fine[line + (first - 1) * 4] * 8 >= _dark:
			first -= 1
		while last < _w - 1 and _fine[line + (last + 1) * 4] * 8 >= _dark:
			last += 1
		if at.x - first > SLAB_REACH or last - at.x > SLAB_REACH or absi(y - at.y) > SLAB_REACH:
			return false
		for i in range(first, last + 1):
			inside[row + i] = 1
		runs.append(Vector3i(first, last, y))
		for next: int in [y - 1, y + 1]:
			if next < 0 or next >= _h:
				continue
			var next_line: int = next * _w * 4 + 1
			var next_row: int = (next - corner.y) * wide - corner.x
			if inside.find(0, next_row + first) > next_row + last:
				continue
			var before: bool = false
			for i in range(first, last + 1):
				var stone: bool = _fine[next_line + i * 4] * 8 >= _dark
				if stone and not before and inside[next_row + i] == 0:
					left.append(Vector2i(i, next))
				before = stone
	var light: int = _colours["edge"][0]
	var dark: int = _colours["edge"][1]
	var earth: PackedInt64Array = _colours["earth"]
	var rim: int = 6 if kind == "gone" else 3
	# What a pixel becomes, by its colour, where on the stone it is (0 within, 1 upper left, 2 lower
	# right) and, of a missing one, which earth lies there.
	var becomes: Dictionary[int, int] = {}
	var plain: Look = null
	if kind == "sunk":
		plain = Look.new(dark, 36, dark, 36)
	elif kind == "lifted":
		plain = Look.new(light, 26, light, 26)
	for run: Vector3i in runs:
		var y: int = run.z
		var row: int = (y - corner.y) * wide - corner.x
		var above: int = row - rim * wide
		var below: int = row + 2 * wide
		var p: int = (y * _w + run.x) * 4
		var soil: int = 0
		var x: int = run.x - 1
		while x < run.y:
			x += 1
			var part: int = 1 if inside[above + x] == 0 or x - rim < run.x else 0
			if (part == 0 or kind == "lifted") and (inside[below + x] == 0 or x + 2 > run.y):
				part = 2
			if kind == "gone" and (x == run.x or x % 3 == 0):
				var roll: int = N.hash4(x / 3, y / 2, _seed, SLAB)
				soil = roll % (earth.size() - 1) + (8 if roll / 64 % 23 == 0 else 0)
			if part == 0 and plain != null and x & 1 == 0:
				# As far as nothing but the stone itself is near, two pixels at a time.
				var last: int = mini(run.y - 2, mini(inside.find(0, above + x) - above, inside.find(0, below + x) - below) - 1)
				while x < last:
					var pair: int = _fine.decode_u64(p)
					var both: int = plain.pairs.get(pair, 0)
					if both == 0:
						both = _pair(pair, plain)
					_fine.encode_u64(p, both)
					if y & 1 == 0:
						_floor.encode_u32((y / DETAIL * (_w / DETAIL) + x / DETAIL) * 4, both & 0xFFFFFFFF)
					x += 2
					p += 8
				if x > last:
					x -= 1
					continue
			var now: int = _fine.decode_u32(p)
			var id: int = now | (part << 32) | (soil << 34)
			var word: int = becomes.get(id, 0)
			if word == 0:
				word = now
				if kind == "lifted":
					word = _tinted(word, light, 55 if part == 1 else 26)
				elif kind == "gone":
					word = _tinted(word, earth[soil % 8], 78)
					if soil >= 8:
						word = _tinted(word, earth[earth.size() - 1], 70)
				else:
					word = _tinted(word, dark, 36)
				if part != 0 and kind != "lifted":
					word = _tinted(word, dark if part == 1 else light, 60 if part == 1 else 55)
				elif part == 2:
					word = _tinted(word, dark, 60)
				becomes[id] = word
			_fine.encode_u32(p, word)
			if (x | y) & 1 == 0:
				_floor.encode_u32((y / DETAIL * (_w / DETAIL) + x / DETAIL) * 4, word)
			p += 4
	return true


func _inlay(at: Vector2i, r: int, pattern: String, key: int) -> void:
	var stones: PackedInt64Array = _colours["inlay"]
	# How it looks where it is worn and where it is not, by the stone; a joint is left as it is.
	var worn: Array[Look] = []
	var kept: Array[Look] = []
	for stone: int in stones:
		worn.append(Look.new(stone, 50, stone, 0))
		kept.append(Look.new(stone, 78, stone, 0))
	var pieces: Dictionary[Vector2i, Array] = {}
	var hills := Hills.new(at - Vector2i(r + DETAIL, r + DETAIL), at + Vector2i(r, r), 40, key)
	for y in range(maxi(0, at.y - r) / DETAIL * DETAIL, mini(_h, at.y + r + 1), DETAIL):
		for x in range(maxi(0, at.x - r) / DETAIL * DETAIL, mini(_w, at.x + r + 1), DETAIL):
			var what: int = _pattern(pattern, x - at.x, y - at.y, r)
			if what == 0:
				continue
			var piece := Vector2i(x / PIECE.x, y / PIECE.y)
			if not pieces.has(piece):
				var lost: bool = N.hash4(piece.x, piece.y, key, INLAY) % 100 < 14
				pieces[piece] = [] if lost else (worn if hills.at(x, y) > 150 else kept)
			var looks: Array = pieces[piece]
			if not looks.is_empty():
				_dab(x, y, looks[what - 1])


func _roots(at: Vector2i, to: Vector2i, key: int) -> void:
	var flat: bool = absi(to.x - at.x) >= absi(to.y - at.y)
	var n: int = maxi(1, maxi(absi(to.x - at.x), absi(to.y - at.y)))
	var hills := Hills.new(Vector2i.ZERO, Vector2i(n, 0), 24, key)
	var twigs := Hills.new(Vector2i.ZERO, Vector2i(48, n), 9, key)
	for i in n:
		var wander: int = hills.at(i, 0) * 28 / 255 - 14
		var x: int = (at.x * (n - i) + to.x * i) / n
		var y: int = (at.y * (n - i) + to.y * i) / n
		if flat:
			y += wander
		else:
			x += wander
		if i % 26 == 13:
			var twig: int = N.hash3(key, i, ROOT)
			var side: int = 1 if twig % 2 != 0 else -1
			var on: int = (1 if to.x >= at.x else -1) if flat else (1 if to.y >= at.y else -1)
			for j in 14 + twig / 8 % 34:
				var off: int = side * (j * 7 / 10 + twigs.at(j, i) * 6 / 255)
				_root(x + (j * on if flat else off), y + (off if flat else j * on), 2 if j < 9 else 1, flat)
		_root(x, y, 1 + (n - i) * 5 / n, flat)


func _root(x: int, y: int, thick: int, flat: bool) -> void:
	var bark: PackedInt64Array = _colours["root"]
	for k in thick + 2:
		var to: int = _colours["edge"][1]
		var percent: int = 25
		if k < thick:
			to = bark[0] if k == 0 and thick > 1 else bark[1]
			percent = 80
		_tint(x if flat else x + k, y + k if flat else y, to, percent)


## What an inlay is at (dx, dy) from its middle: 0 the floor, 1 dark stone, 2 pale stone, 3 the groove
## round them.
static func _pattern(name: String, dx: int, dy: int, r: int) -> int:
	var ax: int = absi(dx)
	var ay: int = absi(dy)
	var along_x: bool = ax >= ay
	if not along_x:
		ax = ay
		ay = absi(dx)
	var d2: int = ax * ax + ay * ay
	if name == "squares":
		if ax > r - 8:
			return 2 if ax < r - 2 else 3
		if ax + ay > r - 12 and ax + ay < r - 2:
			return 1
		if ax < r * 34 / 100:
			return 3 if ax > r * 34 / 100 - 3 else 1 + ((dx + 1200) / 14 + (dy + 1200) / 14) % 2
		return 0
	if d2 > r * r:
		return 0
	if d2 >= (r - 7) * (r - 7):
		return 2
	if d2 >= (r - 10) * (r - 10):
		return 3
	var n: int = r - 14
	if d2 > n * n:
		return 0
	match name:
		"star":
			if ay * 100 < (n - ax) * 24:
				return 1 + int((dx * dy > 0) == along_x)
			var along: int = (ax + ay) * 71 / 100
			var across: int = (ax - ay) * 71 / 100
			if across * 100 < (n * 68 / 100 - along) * 30:
				return 1 + int(along_x)
			return 3 if d2 > _square(n * 46 / 100) and d2 < _square(n * 46 / 100 + 3) else 0
		"moon":
			if d2 < _square(n * 84 / 100) and _square(dx - n * 34 / 100) + dy * dy > _square(n * 64 / 100):
				return 2
			return 1 if absi(dx - n * 40 / 100) + absi(dy) < n * 16 / 100 else 0
		"cross":
			if d2 < _square(n * 30 / 100):
				return 2 if d2 < _square(n * 30 / 100 - 3) else 3
			var edge: int = 5 + ax * 26 / 100
			return 0 if ay > edge else (3 if ay > edge - 3 else 1)
		"sun":
			if d2 < _square(n * 36 / 100):
				return 2 if d2 < _square(n * 36 / 100 - 3) else 3
			if d2 < _square(n * 44 / 100):
				return 0
			if ay * 100 < ax * 13 or (ax - ay) * 100 < (ax + ay) * 13:
				return 1
			return 2 if absi(ay * 1000 - ax * 414) < ax * 90 and d2 < _square(n * 76 / 100) else 0
		"rosette":
			var c: int = n / 2
			var one: int = _square(ax - c) + ay * ay - c * c
			var two: int = ax * ax + _square(ay - c) - c * c
			if mini(absi(one), absi(two)) < c * 4:
				return 3
			return 2 if one < 0 and two < 0 else (1 if d2 < _square(n * 20 / 100) else 0)
	return 0


static func _square(value: int) -> int:
	return value * value

extends RefCounted
## What the rooms' low lights do not reach, worked out anew each frame as numbers (the owner, 2026-12-26: "one
## shared light"; core/display/room_shade.gdshaderinc reads them, shade_field.gd hands them over):
##
##     things   `lit_shades.gd` keeps their rows: those near a view are copied in
##     bodies   a slot each (body_shades.gd gives them out): how far its shade has come, the room whose light throws
##              it, and a tile of `drawn`, its shape as it is drawn now, put together from its own sprites' pixels
##     cells    which rows come near each CELL square of the world, wrapping round it
##
## **A row** (WIDE numbers, eight texels): a box's corners, sides, light, length and blur; or, its light endlessly far,
## a swept box's ground, way across, reach to either side, one over how far it falls, length and blur; or a shape's foot, way,
## picture, left side, width, length and light's distance (0 to 11); how dark, how much gone at its end, its KIND,
## how high its thing is (12 to 15); the ground that is the thing's own, or the body's number (16 to 19); its colour
## (20 to 23); its room's place and its floor's on the floors' page (24 to 27), that floor's size (28, 29), where a
## body's begins, or below 0 how far before its thing's foot a shape does (30), and how much of it its floor shows (31).
##
## **A body's:** every body throws its whole shade, however many there are (the owner: "Always full shadows"). One that
## comes, goes, dies, falls, fades or walks into another light's room does so over FADE. Where another shade from the
## same light already lies, that much of the light is gone: it throws that much less, so none shows inside another.
##
## `gather` reads the bodies' sprites, on the main thread; `work` may run on another: nothing it reads is written
## meanwhile (shade_field.gd). Both have a native twin (`LightKernel.shade_gather`, `shade_work`,
## native/src/shade_rows.cpp), the same to the bit: tests/gameplay/feel/test_shade_rows.gd. View only.

const NativeScript := preload("res://core/native/native.gd")
const RoomsScript := preload("res://gameplay/feel/shade_rooms.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const ROWS: int = 256
const WIDE: int = 32
const KIND_SWEPT: float = -1.0
const KIND_BOX: float = 0.0
const KIND_SHAPE: float = 1.0
const KIND_BODY: float = 2.0
const CELL: float = 32.0
const CELLS_X: int = 64
const CELLS_Y: int = 32
## The most rows a square names: far more than ever met in a crowd of forty (`lost`).
const NAMES: int = 32
## The most bodies that throw one at once, and the most sprites of one.
const BODIES: int = 96
const PARTS: int = 48
## A sprite's numbers: from a place off its body's feet to its texture's pixels (0 to 5), its frame there (6 to 9),
## and the box it is drawn in, off the feet (10 to 13).
const PART: int = 14
## The bodies' picture: so many texels wide and tall, a bit each, two a world pixel across and one up (a shade is drawn
## out at least twice).
const DRAWN_WIDE: int = 512
const DRAWN_TALL: int = 1024
const ACROSS: float = 2.0
## What of a body its tile holds at most: so far to either side of its feet, and so high (px).
const SIDE_MOST: float = 124.0
const TOP_MOST: float = 240.0
## The texels drawn anew in a frame, the bodies by turns; those that have none yet always. And in how many frames
## each has its turn at the soonest: a pose is a few frames old at most, its place never.
const TEXELS_A_FRAME: int = 40000
const TURNS: int = 3

## How long a body's shade is at most (px).
const BODY_LONG: float = 100.0
## Of several lights, one that gives less than the first share of a body's throws no shade of it (eased to the second).
const FAINT_FROM: float = 0.12
const FAINT_TO: float = 0.3
## No nearer than this is a light to a body (px).
const NEAREST: float = 24.0
const FADE: float = 0.4
## How soon a body's shade gives way inside another (s), and how soon its length follows how high it is drawn (a second).
const UNDER_SECONDS: float = 0.25
const LONGER: float = 4.0
## Lights whose ways to a place turn less than this (its cosine) are one.
const SAME_WAY: float = 0.98
## How high on a body it is asked how much of the light reaches it (its share).
const ASKED_AT: float = 0.35
const VIEW_MARGIN: float = 16.0
## The other scripts' numbers the native twin holds too (`check_shade_rows`).
const OTHERS: PackedFloat64Array = [
	ActorsScript.ACTORS, ShadeLight.MOST, ShadeLight.ENDLESS, RoomsScript.ROW, RoomsScript.R_LONG, RoomsScript.R_FADE, RoomsScript.R_COLOUR,
	RoomsScript.R_FLOOR_AT, RoomsScript.R_LIGHTS, RoomsScript.R_POINTS, RoomsScript.R_BACK, RoomsScript.R_SHOWN, RoomsScript.R_BODY_DARK, RoomsScript.R_BODY_FADE,
	RoomsScript.POINT, RoomsScript.WHOLE_TO,
]

## What is handed over: this frame's rows and cells, and the last frame's (read by `work`).
var rows: PackedFloat32Array = PackedFloat32Array()
var rows_was: PackedFloat32Array = PackedFloat32Array()
var cells: PackedByteArray = PackedByteArray()
var cells_was: PackedByteArray = PackedByteArray()
## Each body's ground place, half width and height by its number (its actor id and 1); then how many, and the numbers.
var stands: PackedFloat32Array = PackedFloat32Array()
## The bodies' shapes as drawn: a bit a texel, row by row, the lowest first (a tile starts and ends on whole bytes).
var drawn: PackedByteArray = PackedByteArray()
## The rows in use, the things' of them, and those there was no room for. Read only.
var used: int = 0
var things: int = 0
var lost: int = 0

## The things' (`lit_shades.gd`), the rooms' (`shade_rooms.gd`), the shapes' page (LA8), and the views' boxes.
var thing_rows: PackedFloat32Array = PackedFloat32Array()
var thing_quads: PackedVector2Array = PackedVector2Array()
var thing_rooms: PackedInt32Array = PackedInt32Array()
var rooms: PackedFloat32Array = PackedFloat32Array()
var pictures: PackedByteArray = PackedByteArray()
var pictures_wide: int = 1
var views: PackedVector4Array = PackedVector4Array()

## By actor id: how far its long shade has come (0 to 1). Read only.
var long_shown: PackedFloat32Array = PackedFloat32Array()

## By slot: the actor id (-1: free), its node, whether it is there still, how many sprites.
var slot_id: PackedInt32Array = PackedInt32Array()
var slot_node: PackedInt64Array = PackedInt64Array()
var slot_live: PackedByteArray = PackedByteArray()
var slot_parts: PackedInt32Array = PackedInt32Array()
## Where it is drawn standing, its foot's radius, how much it is to throw (body_shades.gd, each frame); how far that
## has come, and its room (-1: none).
var slot_x: PackedFloat32Array = PackedFloat32Array()
var slot_y: PackedFloat32Array = PackedFloat32Array()
var slot_radius: PackedFloat32Array = PackedFloat32Array()
var slot_strength: PackedFloat32Array = PackedFloat32Array()
var slot_come: PackedFloat32Array = PackedFloat32Array()
var slot_room: PackedInt32Array = PackedInt32Array()
var slot_longer: PackedFloat32Array = PackedFloat32Array()
## How much of each light is gone where it stands (`ShadeLight.MOST` a slot).
var slot_under: PackedFloat32Array = PackedFloat32Array()
## Each body's share of each flame as shown, which follows what it is over UNDER_SECONDS (below 0: not known yet).
var slot_share: PackedFloat32Array = PackedFloat32Array()
## Its tile (x, y, wide, tall: texels; none: 0 wide), the tile's left side off its feet (px), and what of it is
## drawn (first and last column, top row counted from the ground).
var slot_tile: PackedInt32Array = PackedInt32Array()
var slot_left: PackedFloat32Array = PackedFloat32Array()
var slot_used: PackedInt32Array = PackedInt32Array()
## Whether nothing of it showed as it was last to be drawn (1): it keeps the shape it had, while its shade goes.
var slot_bare: PackedByteArray = PackedByteArray()
## Whether it must be gathered (1), and whether it is to be drawn anew (1).
var slot_due: PackedByteArray = PackedByteArray()
var slot_draw: PackedByteArray = PackedByteArray()
## The box its sprites are drawn in, when its tile does not hold it (left, right, top).
var slot_box: PackedFloat32Array = PackedFloat32Array()
## The slots `gather` could not do: a tile or a texture's pixels are wanted.
var needs: PackedInt32Array = PackedInt32Array()
## By slot and sprite: its node, its texture (instance ids), that texture's place in `bits` (bytes; -1: none), its
## size, and its numbers (PART; its frame 0 wide: not drawn).
var part_node: PackedInt64Array = PackedInt64Array()
var part_texture: PackedInt64Array = PackedInt64Array()
var part_bits: PackedInt32Array = PackedInt32Array()
var part_size: PackedInt32Array = PackedInt32Array()
var parts: PackedFloat32Array = PackedFloat32Array()
## Which pixels show of every texture used, a bit each (`TexturePage.shown_of`).
var bits: PackedByteArray = PackedByteArray()
## The slot gathered next.
var next: int = 0

var _counts: PackedByteArray = PackedByteArray()
var _kernel: Object = null


func _init() -> void:
	rows.resize(ROWS * WIDE)
	rows_was.resize(ROWS * WIDE)
	cells.resize(CELLS_X * CELLS_Y * NAMES)
	cells_was.resize(CELLS_X * CELLS_Y * NAMES)
	_counts.resize(CELLS_X * CELLS_Y)
	stands.resize((ActorsScript.ACTORS + 1) * 8)
	drawn.resize(DRAWN_WIDE * DRAWN_TALL / 8)
	long_shown.resize(ActorsScript.ACTORS)
	slot_id.resize(BODIES)
	slot_id.fill(-1)
	slot_room.resize(BODIES)
	slot_room.fill(-1)
	for column: Variant in [slot_node, slot_live, slot_parts, slot_x, slot_y, slot_radius, slot_strength, slot_come, slot_longer, slot_left, slot_bare, slot_due, slot_draw, needs]:
		column.resize(BODIES)
	slot_under.resize(BODIES * ShadeLight.MOST)
	slot_share.resize(BODIES * ShadeLight.MOST)
	slot_tile.resize(BODIES * 4)
	slot_used.resize(BODIES * 3)
	slot_box.resize(BODIES * 3)
	part_node.resize(BODIES * PARTS)
	part_texture.resize(BODIES * PARTS)
	part_bits.resize(BODIES * PARTS)
	part_size.resize(BODIES * PARTS * 2)
	parts.resize(BODIES * PARTS * PART)
	use_native(true)


func use_native(on: bool) -> bool:
	_kernel = NativeScript.light_kernel() if on else null
	if _kernel != null and not _kernel.has_method(&"check_shade_rows"):
		_kernel = null
	if _kernel != null:
		var wrong: PackedStringArray = _kernel.call(&"check_shade_rows", self)
		if not wrong.is_empty():
			push_error("Shade rows: the native module does not know this script: %s" % ", ".join(wrong))
			_kernel = null
	return _kernel != null


## The sprites of the bodies whose turn it is read as they are drawn now (`due_only`: only those that must be), for
## `work` to draw. How many slots of `needs` it could not do.
func gather(due_only: bool) -> int:
	return int(_kernel.call(&"shade_gather", self, due_only)) if _kernel != null else _gather(due_only)


## This frame's rows, cells and shapes, `delta` seconds on. The last frame's change places with them first.
func work(delta: float) -> void:
	var swap: PackedFloat32Array = rows_was
	rows_was = rows
	rows = swap
	var swap_cells: PackedByteArray = cells_was
	cells_was = cells
	cells = swap_cells
	if _kernel != null:
		_kernel.call(&"shade_work", self, delta)
	else:
		_work(delta)


## Another world: no shade, and none of the last frame's.
func clear() -> void:
	rows.fill(0.0)
	cells.fill(0)
	stands.fill(0.0)
	long_shown.fill(0.0)
	slot_id.fill(-1)
	slot_room.fill(-1)
	slot_tile.fill(0)
	slot_live.fill(0)
	slot_come.fill(0.0)
	used = 0
	things = 0


func _gather(due_only: bool) -> int:
	var wanted: int = 0
	var texels: int = 0
	var turn: int = BODIES
	if not due_only:
		slot_draw.fill(0)
		turn = (BODIES - slot_id.count(-1) + TURNS - 1) / TURNS
	var from: int = next
	for k in BODIES:
		var s: int = (from + k) % BODIES
		if slot_id[s] < 0 or slot_live[s] == 0 or slot_room[s] < 0 or slot_parts[s] == 0:
			continue
		if due_only:
			if slot_due[s] == 0:
				continue
		elif (texels >= TEXELS_A_FRAME or turn <= 0) and slot_due[s] == 0:
			continue
		if not _read_parts(s):
			slot_due[s] = 1
			needs[wanted] = s
			wanted += 1
			continue
		slot_due[s] = 0
		slot_draw[s] = 1
		if not due_only and texels < TEXELS_A_FRAME and turn > 0:
			next = (s + 1) % BODIES
		texels += slot_tile[s * 4 + 2] * slot_tile[s * 4 + 3]
		turn -= 1
	return wanted


## The numbers of slot `s`'s sprites; false: a texture's pixels are not known, or they do not fit its tile.
func _read_parts(s: int) -> bool:
	var least: float = 0.0
	var most: float = 0.0
	var top: float = 0.0
	var known: bool = true
	var body := instance_from_id(slot_node[s]) as Node2D
	if body == null:
		slot_parts[s] = 0
		return true
	var at_x: float = body.global_position.x
	var at_y: float = body.global_position.y
	for k in slot_parts[s]:
		var p: int = s * PARTS + k
		var i: int = p * PART
		parts[i + 8] = 0.0
		var sprite := instance_from_id(part_node[p]) as Sprite2D
		if sprite == null or not sprite.is_visible_in_tree() or sprite.modulate.a * sprite.self_modulate.a < 0.5:
			continue
		var texture: Texture2D = sprite.texture
		if texture == null:
			continue
		if texture.get_instance_id() != part_texture[p]:
			known = false
			continue
		if part_bits[p] < 0:
			continue
		var box: Rect2 = sprite.get_rect()
		var turn: Transform2D = sprite.global_transform
		var a: float = turn.x.x
		var b: float = turn.x.y
		var c: float = turn.y.x
		var d: float = turn.y.y
		var det: float = a * d - b * c
		var wide: float = box.size.x
		var tall: float = box.size.y
		if absf(det) < 0.000001 or wide < 1.0 or tall < 1.0:
			continue
		var ox: float = turn.origin.x - at_x
		var oy: float = turn.origin.y - at_y
		# Its frame on its texture (`ArtPixels.frame_of`).
		var sheet_x: float = 0.0
		var sheet_y: float = 0.0
		if sprite.region_enabled:
			sheet_x = floorf(sprite.region_rect.position.x)
			sheet_y = floorf(sprite.region_rect.position.y)
		var across: int = maxi(sprite.hframes, 1)
		var frame: int = sprite.frame
		var frame_x: float = sheet_x + float(frame % across) * floorf(wide)
		var frame_y: float = sheet_y + float(frame / across) * floorf(tall)
		# From off the feet to its own place, then on its texture; flipped, from the other side.
		var ux: float = d / det
		var uy: float = -c / det
		var u0: float = -(ux * ox + uy * oy) - box.position.x
		var vx: float = -b / det
		var vy: float = a / det
		var v0: float = -(vx * ox + vy * oy) - box.position.y
		if sprite.flip_h:
			ux = -ux
			uy = -uy
			u0 = wide - u0
		if sprite.flip_v:
			vx = -vx
			vy = -vy
			v0 = tall - v0
		parts[i] = ux
		parts[i + 1] = uy
		parts[i + 2] = u0 + frame_x
		parts[i + 3] = vx
		parts[i + 4] = vy
		parts[i + 5] = v0 + frame_y
		parts[i + 6] = frame_x
		parts[i + 7] = frame_y
		parts[i + 8] = floorf(wide)
		parts[i + 9] = floorf(tall)
		var x0: float = box.position.x
		var y0: float = box.position.y
		var x1: float = x0 + wide
		var y1: float = y0 + tall
		var left: float = ox + minf(a * x0, a * x1) + minf(c * y0, c * y1)
		var right: float = ox + maxf(a * x0, a * x1) + maxf(c * y0, c * y1)
		var over: float = oy + minf(b * x0, b * x1) + minf(d * y0, d * y1)
		var under: float = oy + maxf(b * x0, b * x1) + maxf(d * y0, d * y1)
		parts[i + 10] = left
		parts[i + 11] = right
		parts[i + 12] = over
		parts[i + 13] = under
		least = minf(least, left)
		most = maxf(most, right)
		top = maxf(top, -over)
	if not known:
		return false
	least = maxf(least, -SIDE_MOST)
	most = minf(most, SIDE_MOST)
	top = minf(top, TOP_MOST)
	var t: int = s * 4
	var tile_left: float = slot_left[s]
	if slot_tile[t + 2] == 0 or least < tile_left + 1.0 or most > tile_left + float(slot_tile[t + 2]) / ACROSS - 1.0 or top > float(slot_tile[t + 3]) - 1.0:
		slot_box[s * 3] = least
		slot_box[s * 3 + 1] = most
		slot_box[s * 3 + 2] = top
		return false
	return true


func _work(delta: float) -> void:
	cells.fill(0)
	_counts.fill(0)
	lost = 0
	_clear_stands()
	var n: int = 0
	for t in thing_rooms.size():
		var room: int = thing_rooms[t]
		if room < 0 or thing_rows[t * WIDE + 12] <= 0.0 or not _is_near(t * 4):
			continue
		if n >= ROWS - 1:
			lost += 1
			continue
		n += 1
		for k in WIDE - 1:
			rows[n * WIDE + k] = thing_rows[t * WIDE + k]
		rows[n * WIDE + WIDE - 1] = rooms[room * RoomsScript.ROW + RoomsScript.R_SHOWN]
		var q: int = t * 4
		_enter(n, thing_quads[q].x, thing_quads[q].y, thing_quads[q + 1].x, thing_quads[q + 1].y, thing_quads[q + 2].x, thing_quads[q + 2].y, thing_quads[q + 3].x, thing_quads[q + 3].y)
	things = n
	used = n
	for s in BODIES:
		if slot_id[s] >= 0:
			if slot_draw[s] != 0:
				_draw_shape(s)
			_step_body(s, delta)


## Whether the box round the things' corners from `q` on comes near a view (no view: yes).
func _is_near(q: int) -> bool:
	if views.is_empty():
		return true
	var x0: float = minf(minf(thing_quads[q].x, thing_quads[q + 1].x), minf(thing_quads[q + 2].x, thing_quads[q + 3].x)) - VIEW_MARGIN
	var x1: float = maxf(maxf(thing_quads[q].x, thing_quads[q + 1].x), maxf(thing_quads[q + 2].x, thing_quads[q + 3].x)) + VIEW_MARGIN
	var y0: float = minf(minf(thing_quads[q].y, thing_quads[q + 1].y), minf(thing_quads[q + 2].y, thing_quads[q + 3].y)) - VIEW_MARGIN
	var y1: float = maxf(maxf(thing_quads[q].y, thing_quads[q + 1].y), maxf(thing_quads[q + 2].y, thing_quads[q + 3].y)) + VIEW_MARGIN
	for view: Vector4 in views:
		if x1 >= view.x and x0 <= view.z and y1 >= view.y and y0 <= view.w:
			return true
	return false


func _clear_stands() -> void:
	var list: int = (ActorsScript.ACTORS + 1) * 4
	for k in int(stands[list]):
		stands[int(stands[list + (k + 1) * 4]) * 4 + 3] = 0.0
	stands[list] = 0.0


## Slot `s`'s sprites drawn into its tile: a texel is on where one of them shows.
func _draw_shape(s: int) -> void:
	slot_bare[s] = 1
	for k in slot_parts[s]:
		if parts[(s * PARTS + k) * PART + 8] > 0.0:
			slot_bare[s] = 0
	if slot_bare[s] != 0:
		return
	var tile_x: int = slot_tile[s * 4]
	var tile_y: int = slot_tile[s * 4 + 1]
	var wide: int = slot_tile[s * 4 + 2]
	var tall: int = slot_tile[s * 4 + 3]
	var left: float = slot_left[s]
	for j in tall:
		var row: int = ((tile_y + j) * DRAWN_WIDE + tile_x) >> 3
		for i in wide >> 3:
			drawn[row + i] = 0
	var first: int = wide
	var last: int = -1
	var top: int = 0
	for k in slot_parts[s]:
		var p: int = s * PARTS + k
		var n: int = p * PART
		var frame_wide: float = parts[n + 8]
		if frame_wide <= 0.0:
			continue
		var from: int = part_bits[p]
		var sheet_wide: int = part_size[p * 2]
		var sheet_tall: int = part_size[p * 2 + 1]
		var u_least: float = parts[n + 6]
		var v_least: float = parts[n + 7]
		var u_most: float = minf(u_least + frame_wide, float(sheet_wide))
		var v_most: float = minf(v_least + parts[n + 9], float(sheet_tall))
		var i0: int = maxi(floori((parts[n + 10] - left) * ACROSS), 0)
		var i1: int = mini(ceili((parts[n + 11] - left) * ACROSS), wide)
		var j0: int = maxi(floori(parts[n + 12] + float(tall)), 0)
		var j1: int = mini(ceili(parts[n + 13] + float(tall)), tall)
		var ux: float = parts[n] / ACROSS
		var vx: float = parts[n + 3] / ACROSS
		for j in range(j0, j1):
			var ry: float = float(j) + 0.5 - float(tall)
			var rx: float = left + 0.5 / ACROSS
			var u0: float = parts[n] * rx + parts[n + 1] * ry + parts[n + 2]
			var v0: float = parts[n + 3] * rx + parts[n + 4] * ry + parts[n + 5]
			var row: int = (tile_y + j) * DRAWN_WIDE + tile_x
			for i in range(i0, i1):
				var u: float = u0 + ux * float(i)
				var v: float = v0 + vx * float(i)
				if u < u_least or v < v_least or u >= u_most or v >= v_most:
					continue
				var bit: int = int(v) * sheet_wide + int(u)
				if (bits[from + (bit >> 3)] >> (bit & 7)) & 1 == 0:
					continue
				drawn[(row + i) >> 3] |= 1 << ((row + i) & 7)
				first = mini(first, i)
				last = maxi(last, i)
				top = maxi(top, tall - j)
	slot_used[s * 3] = first
	slot_used[s * 3 + 1] = last + 1
	slot_used[s * 3 + 2] = top


## The room with a light that a place is in (-1: none); `was` while it is still in that.
func _room_at(x: float, y: float, was: int) -> int:
	if was >= 0 and _is_in(was, x, y):
		return was
	for r in rooms.size() / RoomsScript.ROW:
		if _is_in(r, x, y):
			return r
	return -1


func _is_in(r: int, x: float, y: float) -> bool:
	var i: int = r * RoomsScript.ROW
	return i + 3 < rooms.size() and x >= rooms[i] and y >= rooms[i + 1] and x < rooms[i + 2] and y < rooms[i + 3]


## How strong the point light whose numbers begin at `p` is, `off` px from it (`LitRoom.strength_at`).
func _strong_at(p: int, off: float) -> float:
	var reach: float = rooms[p + 3]
	return rooms[p + 2] * (_smooth((1.0 - off / reach) / (1.0 - RoomsScript.WHOLE_TO)) if reach > 0.0 else 1.0)


## What its strength is divided by, `squared` px far: of flames the nearest counts nearly alone (`LitRoom.weight_at`).
func _far_of(p: int, squared: float) -> float:
	var far: float = maxf(squared, 1.0)
	return far * far if rooms[p + 3] > 0.0 else far


static func _smooth(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


## Slot `s` `delta` seconds on, and its shades' rows, one a light.
func _step_body(s: int, delta: float) -> void:
	var id: int = slot_id[s]
	var x: float = slot_x[s]
	var y: float = slot_y[s]
	var live: bool = slot_live[s] != 0
	var first: int = slot_used[s * 3]
	var last: int = slot_used[s * 3 + 1]
	var high: float = float(slot_used[s * 3 + 2])
	var has_shape: bool = slot_tile[s * 4 + 2] > 0 and last > first and high > 0.0
	var come: float = slot_come[s]
	var target: float = slot_strength[s] if live and has_shape and slot_bare[s] == 0 else 0.0
	var room: int = slot_room[s]
	if live:
		var here: int = _room_at(x, y, room)
		if here != room or here < 0:
			# Another light's, or none's: the shade goes, then comes from there.
			target = 0.0
			if come <= 0.0:
				room = here
				slot_room[s] = here
	come = move_toward(come, target, delta / FADE)
	slot_come[s] = come
	var shown: float = _smooth(come)
	if live:
		long_shown[id] = shown
		_stand(id + 1, x, y + 1.0, maxf(maxf(-(slot_left[s] + float(first) / ACROSS), slot_left[s] + float(last) / ACROSS), 4.0) if has_shape else 12.0, maxf(high, 8.0) if has_shape else 32.0)
	elif come <= 0.0:
		slot_id[s] = -1
		return
	if come <= 0.0 or room < 0 or not has_shape:
		return
	var r: int = room * RoomsScript.ROW
	var longer_to: float = minf(rooms[r + RoomsScript.R_LONG], BODY_LONG / high)
	var longer: float = slot_longer[s]
	longer = longer_to if longer <= 0.0 else longer + (longer_to - longer) * minf(delta * LONGER, 1.0)
	slot_longer[s] = longer
	var lights: int = int(rooms[r + RoomsScript.R_LIGHTS])
	var endless: bool = lights == 0
	lights = maxi(lights, 1)
	var all: float = 0.0
	if not endless:
		for k in lights:
			var p: int = r + RoomsScript.R_POINTS + k * RoomsScript.POINT
			var dx: float = x - rooms[p]
			var dy: float = y - rooms[p + 1]
			all += _strong_at(p, sqrt(dx * dx + dy * dy)) / _far_of(p, dx * dx + dy * dy)
	for k in lights:
		var way_x: float = -rooms[r + RoomsScript.R_BACK]
		var way_y: float = -rooms[r + RoomsScript.R_BACK + 1]
		var far: float = ShadeLight.ENDLESS
		var share: float = 1.0
		var u: int = s * ShadeLight.MOST + k
		if not endless:
			var p: int = r + RoomsScript.R_POINTS + k * RoomsScript.POINT
			var dx: float = x - rooms[p]
			var dy: float = y - rooms[p + 1]
			var off: float = sqrt(dx * dx + dy * dy)
			var strong: float = _strong_at(p, off)
			share = strong / _far_of(p, dx * dx + dy * dy) / all if strong > 0.0 else 0.0
			way_x = dx / off if off > 0.001 else 0.0
			way_y = dy / off if off > 0.001 else 1.0
			far = maxf(off, NEAREST)
			share *= _smooth((share - FAINT_FROM) / (FAINT_TO - FAINT_FROM)) * strong
			if rooms[p + 3] > 0.0:
				# As one of two flames goes out, all of the shade is the other's in no time: it takes some.
				share = share if slot_share[u] < 0.0 else move_toward(slot_share[u], share, delta / UNDER_SECONDS)
				slot_share[u] = share
				if share <= 0.0:
					slot_under[u] = 0.0
					continue
		var gone: float = clampf(_darkest_was(x, y + 1.0, high * ASKED_AT, id + 1, way_x, way_y) / maxf(share, 0.01), 0.0, 1.0)
		slot_under[u] = move_toward(slot_under[u], gone, delta / UNDER_SECONDS)
		var dark: float = share * shown * rooms[r + RoomsScript.R_BODY_DARK] * (1.0 - slot_under[u])
		if dark <= 0.01:
			continue
		if used >= ROWS - 1:
			lost += 1
			continue
		used += 1
		var i: int = used * WIDE
		var long: float = high * longer
		var left: float = slot_left[s] + float(first) / ACROSS
		var wide: float = float(last - first) / ACROSS
		rows[i] = x
		rows[i + 1] = y
		rows[i + 2] = way_x
		rows[i + 3] = way_y
		rows[i + 4] = slot_tile[s * 4] + first
		rows[i + 5] = slot_tile[s * 4 + 1] + slot_tile[s * 4 + 3] - slot_used[s * 3 + 2]
		rows[i + 6] = last - first
		rows[i + 7] = high
		rows[i + 8] = left
		rows[i + 9] = wide
		rows[i + 10] = long
		rows[i + 11] = far
		rows[i + 12] = dark
		rows[i + 13] = rooms[r + RoomsScript.R_BODY_FADE]
		rows[i + 14] = KIND_BODY
		rows[i + 15] = high
		rows[i + 16] = id + 1
		rows[i + 17] = 0.0
		rows[i + 18] = 0.0
		rows[i + 19] = 0.0
		for c in 4:
			rows[i + 20 + c] = rooms[r + RoomsScript.R_COLOUR + c]
		rows[i + 24] = rooms[r]
		rows[i + 25] = rooms[r + 1]
		for c in 4:
			rows[i + 26 + c] = rooms[r + RoomsScript.R_FLOOR_AT + c]
		# How far the small shadow under its foot reaches that way (`BodyShadows`: its disc, and its drop).
		var foot: float = maxf(slot_radius[s], 4.0) + 1.0
		rows[i + 30] = foot * 0.4 / sqrt(way_y * way_y + way_x * way_x * 0.16) + 2.0 * maxf(way_y, 0.0)
		rows[i + 31] = rooms[r + RoomsScript.R_SHOWN]
		var side_x: float = way_y if way_y > 0.0 else -way_y
		var side_y: float = -way_x if way_y > 0.0 else way_x
		var wider: float = 1.0 + long / far
		var l: float = left - 1.0
		var m: float = left + wide + 1.0
		var end_x: float = x + way_x * (long + 1.0)
		var end_y: float = y + way_y * (long + 1.0)
		_enter(used, x + side_x * l - way_x, y + side_y * l - way_y, x + side_x * m - way_x, y + side_y * m - way_y, end_x + side_x * m * wider, end_y + side_y * m * wider, end_x + side_x * l * wider, end_y + side_y * l * wider)


## Body `number` stands at `x`, `y`, `wide` to either side at most and `tall` high.
func _stand(number: int, x: float, y: float, wide: float, tall: float) -> void:
	stands[number * 4] = x
	stands[number * 4 + 1] = y
	stands[number * 4 + 2] = wide
	stands[number * 4 + 3] = tall
	var list: int = (ActorsScript.ACTORS + 1) * 4
	var count: int = int(stands[list]) + 1
	stands[list] = count
	stands[list + count * 4] = number


## How dark the darkest shade was a frame ago, `height` over the ground place `x`, `y`, of those a light at the other
## end of `way` throws, body `number`'s own aside.
func _darkest_was(x: float, y: float, height: float, number: int, way_x: float, way_y: float) -> float:
	var cell: int = (((floori(y / CELL) & (CELLS_Y - 1)) * CELLS_X) + (floori(x / CELL) & (CELLS_X - 1))) * NAMES
	var darkest: float = 0.0
	for k in NAMES:
		var row: int = cells_was[cell + k]
		if row == 0:
			break
		darkest = maxf(darkest, _dark_was(row * WIDE, x, y, height, number, way_x, way_y))
	return darkest


## `shade_row_at` of room_shade.gdshaderinc for what stands, on the last frame's row at `i`.
func _dark_was(i: int, x: float, y: float, height: float, number: int, way_x: float, way_y: float) -> float:
	var kind: float = rows_was[i + 14]
	var high: float = rows_was[i + 15]
	var up: float = height / high
	var along: float = 0.0
	var lies: float = 0.0
	var from_x: float = x - rows_was[i]
	var from_y: float = y - rows_was[i + 1]
	if kind < -0.5:
		# A box swept one way: from where, back toward the light, the ground is met, to where it is left (shares of its length).
		if rows_was[i + 4] * way_y - rows_was[i + 5] * way_x < SAME_WAY:
			return 0.0
		var x0: float = from_x * rows_was[i + 8]
		var x1: float = (x - rows_was[i + 2]) * rows_was[i + 8]
		var y0: float = from_y * rows_was[i + 9]
		var y1: float = (y - rows_was[i + 3]) * rows_was[i + 9]
		var met: float = maxf(minf(x0, x1), minf(y0, y1))
		var left_at: float = minf(maxf(x0, x1), maxf(y0, y1))
		along = maxf(met, 0.0)
		if met > left_at or left_at < 0.0 or along + up >= 1.0:
			return 0.0
		var side: float = x * rows_was[i + 4] + y * rows_was[i + 5]
		lies = minf(minf(side - rows_was[i + 6], rows_was[i + 7] - side) / maxf(rows_was[i + 11] * along * rows_was[i + 10], 1.5), 1.0)
	elif kind < 0.5:
		var ray_x: float = x - rows_was[i + 8]
		var ray_y: float = y - rows_was[i + 9]
		var off: float = sqrt(ray_x * ray_x + ray_y * ray_y)
		if ray_x * way_x + ray_y * way_y < off * SAME_WAY:
			return 0.0
		var out_x: float = -(rows_was[i + 3] - rows_was[i + 1])
		var out_y: float = rows_was[i + 2] - rows_was[i]
		var past: float = (out_x * ray_x + out_y * ray_y) / (out_x * (rows_was[i] - rows_was[i + 8]) + out_y * (rows_was[i + 1] - rows_was[i + 9]))
		if not past >= 1.0:
			return 0.0
		var gone: float = off * (1.0 - 1.0 / past)
		var in_by: float = minf(rows_was[i + 4] * from_x + rows_was[i + 5] * from_y, rows_was[i + 6] * (x - rows_was[i + 2]) + rows_was[i + 7] * (y - rows_was[i + 3]))
		along = gone / rows_was[i + 10]
		if in_by <= 0.0 or along + up >= 1.0:
			return 0.0
		lies = minf(in_by / maxf(rows_was[i + 11] * gone, 1.5), 1.0)
	else:
		if kind > 1.5 and int(rows_was[i + 16]) == number:
			return 0.0
		var fall_x: float = rows_was[i + 2]
		var fall_y: float = rows_was[i + 3]
		if fall_x * way_x + fall_y * way_y < SAME_WAY:
			return 0.0
		var down: float = from_x * fall_x + from_y * fall_y
		var side_x: float = fall_y if fall_y > 0.0 else -fall_y
		var side_y: float = -fall_x if fall_y > 0.0 else fall_x
		var over: float = ((from_x * side_x + from_y * side_y) / maxf(1.0 + down / rows_was[i + 11], 0.01) - rows_was[i + 8]) / rows_was[i + 9]
		along = down / rows_was[i + 10]
		var top: float = along + up
		if along < 0.0 or top >= 1.0 or over < 0.0 or over >= 1.0:
			return 0.0
		var texel_x: int = int(rows_was[i + 4] + over * rows_was[i + 6])
		var texel_y: int = int(rows_was[i + 5] + (1.0 - top) * rows_was[i + 7])
		if kind > 1.5:
			var spot: int = texel_y * DRAWN_WIDE + texel_x
			lies = 1.0 if spot >> 3 < drawn.size() and (drawn[spot >> 3] >> (spot & 7)) & 1 != 0 else 0.0
		else:
			var spot: int = (texel_y * pictures_wide + texel_x) * 2 + 1
			lies = 1.0 if spot < pictures.size() and pictures[spot] >= 128 else 0.0
	var begins: float = rows_was[i + 30]
	if begins > 0.0:
		lies *= _smooth((along * rows_was[i + 10] / begins - 0.35) / 0.65)
	elif along * rows_was[i + 10] < -begins:
		return 0.0
	return lies * rows_was[i + 12] * (1.0 - rows_was[i + 13] * clampf(along, 0.0, 1.0))


## `row` named in every square its corners' shape (convex) comes into.
func _enter(row: int, ax: float, ay: float, bx: float, by: float, cx: float, cy: float, dx: float, dy: float) -> void:
	var top: float = minf(minf(ay, by), minf(cy, dy))
	var bottom: float = maxf(maxf(ay, by), maxf(cy, dy))
	# (Higher than the world of squares is, each of them once.)
	var from: int = floori(top / CELL)
	var to: int = mini(floori(bottom / CELL), from + CELLS_Y - 1)
	for line in range(from, to + 1):
		_least = INF
		_most = -INF
		var y0: float = maxf(line * CELL, top)
		var y1: float = minf((line + 1) * CELL, bottom)
		_reach(ax, ay, bx, by, y0, y1)
		_reach(bx, by, cx, cy, y0, y1)
		_reach(cx, cy, dx, dy, y0, y1)
		_reach(dx, dy, ax, ay, y0, y1)
		if _least > _most:
			continue
		var first: int = floori(_least / CELL)
		var last: int = mini(floori(_most / CELL), first + CELLS_X - 1)
		for column in range(first, last + 1):
			var cell: int = (line & (CELLS_Y - 1)) * CELLS_X + (column & (CELLS_X - 1))
			var had: int = _counts[cell]
			if had >= NAMES:
				lost += 1
				continue
			cells[cell * NAMES + had] = row
			_counts[cell] = had + 1


var _least: float = 0.0
var _most: float = 0.0


## How far across the side from a to b reaches between `y0` and `y1`.
func _reach(ax: float, ay: float, bx: float, by: float, y0: float, y1: float) -> void:
	if maxf(ay, by) < y0 or minf(ay, by) > y1:
		return
	var from: float = ax
	var to: float = bx
	if absf(by - ay) > 0.001:
		from = ax + (bx - ax) * clampf((y0 - ay) / (by - ay), 0.0, 1.0)
		to = ax + (bx - ax) * clampf((y1 - ay) / (by - ay), 0.0, 1.0)
	_least = minf(_least, minf(from, to))
	_most = maxf(_most, maxf(from, to))

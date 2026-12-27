extends RefCounted
## Which bodies have a place among the long shades' numbers (`ShadeRows`' slots): each one near a view gets a slot as it
## comes, its sprites listed (`LitBodies.parts_of`), the pixels of their textures, and a tile of the shades' picture
## big enough for how it is drawn. A body needs nothing said of it: what is drawn of it is what it throws. One
## that is gone keeps its slot until its shade has faded where it fell; another body under its id gets one of its own.
##
## How much of a shade it throws is the bodies' small shadows' to say (`BodyShadows.throws`): none while it spawns,
## lies in wait, is a ghost or dies, less as it falls or fades, none with "Shadows" off. It still stands in others'.
## View only.

const RowsScript := preload("res://gameplay/feel/shade_rows.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const LitBodiesScript := preload("res://gameplay/feel/lit_bodies.gd")
const BodyShadowsScript := preload("res://gameplay/feel/body_shadows.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## Tiles are whole blocks of the picture, so many texels a side.
const BLOCK: int = 32
## Room round a body as it is first drawn, for its next pose (px).
const SPARE: float = 6.0
## Past this many bytes the textures' pixels are read again in the next world.
const BITS_MOST: int = 4 * 1024 * 1024

var _rows: RowsScript = null
var _slot_of: PackedInt32Array = PackedInt32Array()
## By slot: its place in `LitBodies`' changes, and the step it was last seen.
var _changes: PackedInt32Array = PackedInt32Array()
var _seen: PackedInt32Array = PackedInt32Array()
var _steps: int = 0
## Past every slot in use.
var _most: int = 0
var _reach: Array[Rect2] = []
## The blocks of the picture taken (1), row by row.
var _blocks: PackedByteArray = PackedByteArray()
## Where each texture's pixels begin in `ShadeRows.bits` (bytes), by its instance id.
var _bits_of: Dictionary[int, int] = {}
## The bodies there was no slot or no tile for, all told (for tests).
var lost: int = 0


func _init(rows: RowsScript) -> void:
	_rows = rows
	_slot_of.resize(ActorsScript.ACTORS)
	_slot_of.fill(-1)
	_changes.resize(RowsScript.BODIES)
	_seen.resize(RowsScript.BODIES)
	_blocks.resize(RowsScript.DRAWN_WIDE / BLOCK * RowsScript.DRAWN_TALL / BLOCK)


## Another world.
func clear() -> void:
	_rows.clear()
	_slot_of.fill(-1)
	_blocks.fill(0)
	_most = 0
	if _rows.bits.size() > BITS_MOST:
		_rows.bits.clear()
		_bits_of.clear()


## Once a frame, before `ShadeRows.work`: the slots of the bodies of `table` near a view (`near`; `seen`: the views,
## `bodies`: what they are made of; `shadows`: null while bodies throw none).
func step(table: ActorsView, near: NearBodiesScript, seen: ViewBoxesScript, bodies: LitBodiesScript, shadows: BodyShadowsScript) -> void:
	_steps += 1
	if table != null and near != null and bodies != null:
		var nodes: PackedInt64Array = table.nodes()
		var places: PackedVector2Array = table.places
		_take_reach(seen)
		var everywhere: bool = _reach.is_empty()
		# The columns read once (each is the rows' own: written here, written there).
		var slot_id: PackedInt32Array = _rows.slot_id
		var slot_node: PackedInt64Array = _rows.slot_node
		var slot_x: PackedFloat32Array = _rows.slot_x
		var slot_y: PackedFloat32Array = _rows.slot_y
		var slot_strength: PackedFloat32Array = _rows.slot_strength
		var slot_radius: PackedFloat32Array = _rows.slot_radius
		var changes: PackedInt32Array = bodies.parts_changes
		var parts_node: PackedInt64Array = bodies.parts_node
		var drawn: DrawnPlaces = table.drawn
		for n in near.mover_count:
			var id: int = near.movers[n]
			var node: int = nodes[id]
			if parts_node[id] != node:
				continue
			# By the tick's place: where it is drawn is no farther off than a tick's step, a snap aside.
			var place: Vector2 = places[id]
			var near_view: bool = everywhere
			for reach: Rect2 in _reach:
				near_view = near_view or reach.has_point(place)
			if not near_view:
				continue
			var at: Vector2 = drawn.drawn_of(id, node, place)
			var s: int = _slot_of[id]
			if s < 0 or slot_id[s] != id or slot_node[s] != node:
				s = _begin(id, node)
				if s < 0:
					lost += 1
					continue
			_seen[s] = _steps
			if _changes[s] != changes[id]:
				_changes[s] = changes[id]
				_list(s, bodies.parts_of(id))
			slot_x[s] = at.x
			slot_y[s] = at.y
			if shadows != null:
				slot_strength[s] = shadows.throws(id)
				slot_radius[s] = shadows.foot_of(id)
			else:
				slot_strength[s] = 0.0
	_let_go()
	_gather()


## The views' boxes as far round them as a body's shade may reach in.
func _take_reach(seen: ViewBoxesScript) -> void:
	_reach.clear()
	if seen == null:
		return
	for k in seen.count:
		if seen.boxes[k].has_area():
			_reach.append(seen.boxes[k].grow(RowsScript.BODY_LONG + RowsScript.CELL))


## The slots of the bodies not seen this step fade; those that have faded give their tiles back.
func _let_go() -> void:
	var slot_id: PackedInt32Array = _rows.slot_id
	var slot_tile: PackedInt32Array = _rows.slot_tile
	for s in _most:
		var id: int = slot_id[s]
		if id < 0:
			if slot_tile[s * 4 + 2] > 0:
				_free_tile(s)
		elif _seen[s] != _steps and _rows.slot_live[s] != 0:
			_rows.slot_live[s] = 0
			if _slot_of[id] == s:
				_slot_of[id] = -1
				_rows.long_shown[id] = 0.0
	while _most > 0 and slot_id[_most - 1] < 0:
		_most -= 1


## The sprites read; what a slot wants for it (a texture's pixels, a tile, a bigger one) is found and it is read again.
func _gather() -> void:
	var wanted: int = _rows.gather(false)
	# First its textures, then its tile, and once more for a tile whose textures changed with it.
	for again in 2:
		if wanted == 0:
			return
		for k in wanted:
			var s: int = _rows.needs[k]
			if not _find_textures(s):
				_find_tile(s)
		wanted = _rows.gather(true)


func _begin(id: int, node: int) -> int:
	for s in RowsScript.BODIES:
		if _rows.slot_id[s] >= 0:
			continue
		if _rows.slot_tile[s * 4 + 2] > 0:
			_free_tile(s)
		_rows.slot_id[s] = id
		_rows.slot_node[s] = node
		_rows.slot_live[s] = 1
		_rows.slot_parts[s] = 0
		_rows.slot_come[s] = 0.0
		_rows.slot_room[s] = -1
		_rows.slot_longer[s] = 0.0
		_rows.slot_radius[s] = 0.0
		_rows.slot_due[s] = 1
		_rows.slot_bare[s] = 0
		for k in ShadeLight.MOST:
			_rows.slot_under[s * ShadeLight.MOST + k] = 0.0
			_rows.slot_share[s * ShadeLight.MOST + k] = -1.0
		for k in 3:
			_rows.slot_used[s * 3 + k] = 0
		_changes[s] = -1
		_slot_of[id] = s
		_most = maxi(_most, s + 1)
		return s
	return -1


func _list(s: int, sprites: PackedInt64Array) -> void:
	var count: int = mini(sprites.size(), RowsScript.PARTS)
	_rows.slot_parts[s] = count
	_rows.slot_due[s] = 1
	for k in count:
		var p: int = s * RowsScript.PARTS + k
		_rows.part_node[p] = sprites[k]
		_rows.part_texture[p] = 0
		_rows.part_bits[p] = -1


## The pixels of the textures slot `s`'s sprites show now; whether any was another than before.
func _find_textures(s: int) -> bool:
	var any: bool = false
	for k in _rows.slot_parts[s]:
		var p: int = s * RowsScript.PARTS + k
		var sprite := instance_from_id(_rows.part_node[p]) as Sprite2D
		if sprite == null or sprite.texture == null or sprite.texture.get_instance_id() == _rows.part_texture[p]:
			continue
		any = true
		var texture: Texture2D = sprite.texture
		_rows.part_texture[p] = texture.get_instance_id()
		_rows.part_size[p * 2] = texture.get_width()
		_rows.part_size[p * 2 + 1] = texture.get_height()
		_rows.part_bits[p] = _bits(texture)
	return any


## Where the pixels of `texture` begin in the rows' `bits` (-1: they cannot be read).
func _bits(texture: Texture2D) -> int:
	var source: Texture2D = TexturePage.source_of(texture)
	var key: int = source.get_instance_id()
	if not _bits_of.has(key):
		var shown: PackedByteArray = TexturePage.shown_of(source)
		_bits_of[key] = _rows.bits.size() if shown.size() * 8 >= texture.get_width() * texture.get_height() and not shown.is_empty() else -1
		if _bits_of[key] >= 0:
			_rows.bits.append_array(shown)
	return _bits_of[key]


## A tile for slot `s` that holds the box its sprites are drawn in now, and what its last one held. With no room for a
## bigger one it keeps the one it has, its shape as it was, and asks again the next frame.
func _find_tile(s: int) -> void:
	var least: float = _rows.slot_box[s * 3] - SPARE
	var most: float = _rows.slot_box[s * 3 + 1] + SPARE
	var top: float = _rows.slot_box[s * 3 + 2] + SPARE
	var t: int = s * 4
	var had: PackedInt32Array = _rows.slot_tile.slice(t, t + 4)
	if had[2] > 0:
		least = minf(least, _rows.slot_left[s])
		most = maxf(most, _rows.slot_left[s] + float(_rows.slot_tile[t + 2]) / RowsScript.ACROSS)
		top = maxf(top, float(_rows.slot_tile[t + 3]))
		_free_tile(s)
	least = maxf(floorf(least), -RowsScript.SIDE_MOST - 4.0)
	most = minf(most, RowsScript.SIDE_MOST + 4.0)
	var wide: int = clampi(ceili((most - least) * RowsScript.ACROSS / BLOCK), 1, RowsScript.DRAWN_WIDE / BLOCK)
	var tall: int = clampi(ceili(top / BLOCK), 1, ceili((RowsScript.TOP_MOST + 1.0) / BLOCK))
	var spot: Vector2i = _place(wide, tall)
	if spot.x < 0:
		lost += 1
		if had[2] > 0:
			_mark(_blocks_of(had), 1)
			for k in 4:
				_rows.slot_tile[t + k] = had[k]
		return
	_rows.slot_left[s] = least
	_rows.slot_tile[t] = spot.x * BLOCK
	_rows.slot_tile[t + 1] = spot.y * BLOCK
	_rows.slot_tile[t + 2] = wide * BLOCK
	_rows.slot_tile[t + 3] = tall * BLOCK


## The first place `wide` by `tall` blocks fit, taken (x below 0: none).
func _place(wide: int, tall: int) -> Vector2i:
	var across: int = RowsScript.DRAWN_WIDE / BLOCK
	for y in RowsScript.DRAWN_TALL / BLOCK - tall + 1:
		for x in across - wide + 1:
			if _is_free(x, y, wide, tall):
				_mark(Rect2i(x, y, wide, tall), 1)
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _is_free(x: int, y: int, wide: int, tall: int) -> bool:
	for j in tall:
		for i in wide:
			if _blocks[(y + j) * (RowsScript.DRAWN_WIDE / BLOCK) + x + i] != 0:
				return false
	return true


func _mark(blocks: Rect2i, taken: int) -> void:
	for y in range(blocks.position.y, blocks.end.y):
		for x in range(blocks.position.x, blocks.end.x):
			_blocks[y * (RowsScript.DRAWN_WIDE / BLOCK) + x] = taken


func _free_tile(s: int) -> void:
	var t: int = s * 4
	_mark(_blocks_of(_rows.slot_tile.slice(t, t + 4)), 0)
	for k in 4:
		_rows.slot_tile[t + k] = 0


## The blocks a tile (texels) takes.
static func _blocks_of(tile: PackedInt32Array) -> Rect2i:
	return Rect2i(tile[0] / BLOCK, tile[1] / BLOCK, tile[2] / BLOCK, tile[3] / BLOCK)

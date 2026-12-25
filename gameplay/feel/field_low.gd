extends Node2D
## The magic field at low effects (hub awakening HA-R, docs/milestones/hub-awakening.md, "The
## low-effects path"): no shader; one canvas item draws the field's motes and runes the glow field
## holds at **lit and flare** only (no half, no dim, no jitter, no shimmer), a mote a one-pixel rect, a
## rune its strokes' pixels, each in its colour (Bone's light at flare; at lit its family's light or
## the spell ramp's), so Godot batches them. **At most MOST a frame, in this order:** walking's texels
## up to WALK_MOST, the ripples' up to RIPPLE_MOST, the shots' with what is left. The awakening's rings
## are drawn as HA5's ring line alone (`awakening_rings.gd`); the places' runes at rest are the floor's.
##
## **What lies under a texel** is read from the mask's bytes the first time it is drawn (a texel's
## block of the mask and the strokes of the runes whose anchor is in it), at most SCANS_MOST texels a
## frame, and kept in a pool of fixed size (POOL entries; a texel past it is not drawn): no allocation a
## frame once it is made. View only.

const FieldLook := preload("res://gameplay/feel/field_look.gd")
const FieldGlow := preload("res://gameplay/feel/field_glow.gd")

const MOST: int = 600
const WALK_MOST: int = 300
const RIPPLE_MOST: int = 150
const SCANS_MOST: int = 256
const POOL: int = 98304
## The most pixels drawn a frame (a rune is up to its box's 25).
const RECTS_MOST: int = 4096
## A rune's box (art pixels a side, at 2x: tools/magic_field.py's GLYPH) and the most anchors a texel holds.
const GLYPH: int = 5
const ANCHORS_MOST: int = 8

## The items drawn this frame: each an entry (see `_entry`) and its colour; how many. Read only.
var item_entry: PackedInt64Array = PackedInt64Array()
var item_colour: PackedColorArray = PackedColorArray()
var items: int = 0
## How many of this frame's items were walking's, the ripples' and the shots' (for tests).
var walk_items: int = 0
var ripple_items: int = 0
var shot_items: int = 0

var _mask: PackedByteArray = PackedByteArray()
var _width: int = 0
var _height: int = 0
var _detail: int = 2
var _origin: Vector2 = Vector2.ZERO
## Per glow texel: its first entry in the pool (-1: not read yet) and how many.
var _first: PackedInt32Array = PackedInt32Array()
var _count: PackedByteArray = PackedByteArray()
var _pool: PackedInt64Array = PackedInt64Array()
var _pool_used: int = 0
var _scans: int = 0
var _anchor: PackedInt32Array = PackedInt32Array()
var _glyph: PackedInt64Array = PackedInt64Array()
var _glow_width: int = 0


func _init() -> void:
	item_entry.resize(MOST)
	item_colour.resize(MOST)
	_anchor.resize(ANCHORS_MOST)
	_glyph.resize(ANCHORS_MOST)


## The mask it draws from: `grey_alpha` (2 bytes a pixel, `width` by `height`), `detail` art pixels a
## world unit from `origin`, over a glow field `glow_width` by `glow_height` texels. Everything read
## before is forgotten.
func use_mask(grey_alpha: PackedByteArray, width: int, height: int, detail: int, origin: Vector2, glow_width: int, glow_height: int) -> void:
	_mask = grey_alpha
	_width = width
	_height = height
	_detail = detail
	_origin = origin
	_glow_width = glow_width
	_first.resize(glow_width * glow_height)
	_first.fill(-1)
	_count.resize(glow_width * glow_height)
	_count.fill(0)
	if _pool.size() != POOL:
		_pool.resize(POOL)
	_pool_used = 0


## True once a mask is in use.
func has_mask() -> bool:
	return not _mask.is_empty()


## This frame's items from `glow`, in their order, at most MOST.
func step(glow: FieldGlow) -> void:
	items = 0
	_scans = 0
	walk_items = _take(glow, glow.walk_list, glow.walk_count, -1, WALK_MOST)
	ripple_items = _take(glow, glow.spell_list, glow.spell_count, FieldGlow.Source.RIPPLE, RIPPLE_MOST)
	# The rest of the spells' list: the shots', and a walking stamp refreshed in place on it.
	shot_items = _take(glow, glow.spell_list, glow.spell_count, -FieldGlow.Source.RIPPLE - 1, MOST - items)
	queue_redraw()


## The items of the texels of `list` (of `who` only; -1 any; below -1 any but -who - 1) at lit or
## flare, at most `most`; how many.
func _take(glow: FieldGlow, list: PackedInt32Array, count: int, who: int, most: int) -> int:
	var taken: int = 0
	for i in count:
		var t: int = list[i]
		var level: int = glow.level_of(t)
		if level < FieldLook.LIT or (who >= 0 and glow.source[t] != who) or (who < -1 and glow.source[t] == -who - 1):
			continue
		if _first[t] < 0 and not _scan(t):
			continue
		var spell: int = glow.colour_of(t)
		for k in _count[t]:
			if taken >= most or items >= MOST:
				return taken
			var entry: int = _pool[_first[t] + k]
			item_entry[items] = entry
			item_colour[items] = FieldLook.colour_of(level, false, (entry >> 23) & 7, spell)
			items += 1
			taken += 1
	return taken


## Read what lies under texel `t` into the pool: false when this frame's reads or the pool ran out.
func _scan(t: int) -> bool:
	if _scans >= SCANS_MOST:
		return false
	_scans += 1
	var block: int = int(FieldGlow.CELL) * _detail
	var x0: int = (t % _glow_width) * block
	var y0: int = (t / _glow_width) * block
	var start: int = _pool_used
	var anchors: int = 0
	for y in range(y0, mini(y0 + block + GLYPH - 1, _height)):
		for x in range(x0, mini(x0 + block + GLYPH - 1, _width)):
			var p: int = y * _width + x
			var grey: int = _mask[p * 2]
			var kind: int = grey & 3
			if kind == FieldLook.KIND_MOTE and x < x0 + block and y < y0 + block:
				if _pool_used >= POOL:
					return false
				_pool[_pool_used] = _entry(p, FieldLook.family_of(grey), false, 0)
				_pool_used += 1
			elif kind == FieldLook.KIND_RUNE:
				var offset: int = _mask[p * 2 + 1] - 1
				var dx: int = offset / 5
				var dy: int = offset % 5
				var ax: int = x - dx
				var ay: int = y - dy
				if ax < x0 or ay < y0 or ax >= x0 + block or ay >= y0 + block:
					continue
				var a: int = ay * _width + ax
				var k: int = 0
				while k < anchors and _anchor[k] != a:
					k += 1
				if k == anchors:
					if anchors >= ANCHORS_MOST:
						continue
					_anchor[k] = a
					_glyph[k] = (grey & ~3) | FieldLook.KIND_RUNE
					anchors += 1
				_glyph[k] |= 1 << (8 + dx * GLYPH + dy)
	for k in anchors:
		if _pool_used >= POOL:
			return false
		_pool[_pool_used] = _entry(_anchor[k], FieldLook.family_of(_glyph[k] & 255), true, _glyph[k] >> 8)
		_pool_used += 1
	_first[t] = start
	_count[t] = mini(_pool_used - start, 255)
	return true


## An entry: its pixel (or a rune's anchor), family, whether a rune and its strokes (bit dx * 5 + dy).
static func _entry(pixel: int, family: int, is_rune: bool, strokes: int) -> int:
	return pixel | (family << 23) | ((1 if is_rune else 0) << 26) | (strokes << 27)


func _draw() -> void:
	var size: float = 1.0 / float(_detail)
	var pixel_size := Vector2(size, size)
	var rects: int = 0
	for i in items:
		if rects >= RECTS_MOST:
			return
		var entry: int = item_entry[i]
		var p: int = entry & 0x7FFFFF
		var at: Vector2 = _origin + Vector2(p % _width, p / _width) * size
		if (entry >> 26) & 1 == 0:
			draw_rect(Rect2(at, pixel_size), item_colour[i])
			rects += 1
			continue
		var strokes: int = entry >> 27
		for bit in GLYPH * GLYPH:
			if strokes & (1 << bit) != 0:
				draw_rect(Rect2(at + Vector2(bit / GLYPH, bit % GLYPH) * size, pixel_size), item_colour[i])
				rects += 1

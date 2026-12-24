extends Node
## One laid floor's bake, cut into tiles (`FloorBake`'s; a child of the layout root, named
## `FloorBake.BAKE`): each tile a SubViewport of one of a few sizes, laid a few a frame, so no frame
## makes a render target of a whole floor or sends a whole floor's art to the graphics card (up to
## 28 MB and 17 MB at once before; the short hitches of a walk, #1582).
##
## - **The cuts** (`cuts`): TILE bake pixels, the last of a row or a column what is left, each in a
##   target of the smallest SIDES that hold it. So every target is one of twelve sizes, and one let go
##   fits a later tile of nearly any floor (`FloorBake`'s pool). TILE was chosen on a walk through four
##   crypts (2026-12-24): smaller tiles are more draw calls a view, larger ones more memory unused.
## - **What it draws** (`add`): the ground's layers and shades, in the order drawn, each with its place
##   in the bake. A layer that wears its texture is drawn from it; one that wears none is handed over
##   with its picture (an Image, off the graphics card), of which each tile sends the part it shows
##   (`_part_copy`), let go once the tile is drawn. A view that comes first has the layers wear their
##   pictures whole (`wear`), as a floor not baked is drawn.
## - **The same picture to the pixel** as the floor drawn into one viewport: a tile's copies lie where
##   they would there, moved by the tile's corner, a whole number of pixels.
##
## View only, and it decides nothing: when a tile is laid and shown is `FloorBake`'s.

## A tile's size in bake pixels, and the sides a target may have.
const TILE := Vector2i(768, 512)
const SIDES: Array[int] = [128, 256, 512, 768]
## The bytes a pixel of a render target takes: its colour and its depth buffer.
const TARGET_BYTES: int = 8
## The pixels a part is cut wider than its tile on each side.
const PART_MARGIN: int = 1

## The bake pixels a world pixel.
var by: int = 1
## Each tile's place in the bake (what it shows of it: its viewport may be larger), and its viewport
## (null till it is laid).
var rects: Array[Rect2i] = []
var viewports: Array[SubViewport] = []
## The tiles laid so far, and the frames drawn as the last of them was (-1: not all laid).
var laid: int = 0
var last_laid_at: int = -1
## The floor's box in the world (its place in the queue, `FloorBake.step`).
var box: Rect2 = Rect2()

## What it draws, in order (`add`): each node, its place in the bake, the material its copy is drawn
## with (null: none) and its picture while it wears no texture (null: it wears one).
var _items: Array[CanvasItem] = []
var _places: Array[Transform2D] = []
var _materials: Array[Material] = []
var _pictures: Array[Image] = []


## The lengths a floor `length` bake pixels long is cut in, `most` each.
static func cuts(length: int, most: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var left: int = length
	while left > 0:
		out.append(mini(left, most))
		left -= most
	return out


## The side of the target that holds `length` bake pixels (a tile's at most).
static func target_side(length: int) -> int:
	for side in SIDES:
		if side >= length:
			return side
	return SIDES[-1]


## The size of the target that holds a tile of `tile` bake pixels.
static func target_size(tile: Vector2i) -> Vector2i:
	return Vector2i(target_side(tile.x), target_side(tile.y))


## The bytes `viewport`'s render target takes.
static func bytes_of(viewport: SubViewport) -> int:
	return viewport.size.x * viewport.size.y * TARGET_BYTES


## Cut a floor of `floor_size` bake pixels, `scale` a world pixel.
func cut(floor_size: Vector2i, scale: int) -> void:
	by = scale
	var y: int = 0
	for high: int in cuts(floor_size.y, TILE.y):
		var x: int = 0
		for wide: int in cuts(floor_size.x, TILE.x):
			rects.append(Rect2i(x, y, wide, high))
			viewports.append(null)
			x += wide
		y += high


## Draw `item` (a Sprite2D or a Polygon2D) next, `place` its transform to the bake's pixels, with
## `material`; `picture` its art while it wears no texture.
func add(item: CanvasItem, place: Transform2D, material: Material = null, picture: Image = null) -> void:
	_items.append(item)
	_places.append(place)
	_materials.append(material)
	_pictures.append(picture)


## Whether a layer waits bare for its bake (`add`'s picture not worn): it must not be seen so.
func is_bare() -> bool:
	for picture in _pictures:
		if picture != null:
			return true
	return false


## The bare layers wear their pictures whole, each marked `let_go_meta` (let go again once the bake shows).
func wear(let_go_meta: StringName) -> void:
	for i in _items.size():
		if _pictures[i] == null:
			continue
		var layer := _items[i] as Sprite2D
		layer.texture = ArtDetail.mark(ImageTexture.create_from_image(_pictures[i]), ArtDetail.DETAIL)
		layer.set_meta(let_go_meta, true)
		_pictures[i] = null


func is_all_laid() -> bool:
	return laid == rects.size()


## The size of the next tile's target.
func next_target_size() -> Vector2i:
	return target_size(rects[laid].size)


## Lay the next tile in `viewport` (of `next_target_size`), to be drawn once.
func lay_next(viewport: SubViewport) -> void:
	var rect: Rect2i = rects[laid]
	var to_tile := Transform2D(0.0, -Vector2(rect.position))
	for i in _items.size():
		var place: Transform2D = to_tile * _places[i]
		var copy: CanvasItem = null
		if _items[i] is Polygon2D:
			copy = _shade_copy(_items[i] as Polygon2D, place)
		elif _pictures[i] != null:
			copy = _part_copy(_items[i] as Sprite2D, _pictures[i], place, Vector2(rect.size))
		else:
			var layer := _items[i] as Sprite2D
			copy = _copy(layer, layer.texture, place)
		copy.material = _materials[i]
		viewport.add_child(copy)
	viewport.name = "Tile%d" % laid
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewports[laid] = viewport
	laid += 1
	add_child(viewport)


## The tiles shown on sprites under a new node, each where its part of the floor lies in `ground`'s own
## pixels, drawn with `material`: no node of the floor's but this one draws it.
func shown(ground: Sprite2D, material: Material) -> Node2D:
	var holder := Node2D.new()
	var corner: Vector2 = ground.get_rect().position
	for i in rects.size():
		var baked: ViewportTexture = viewports[i].get_texture()
		ArtDetail.mark(baked, by)
		var sprite := Sprite2D.new()
		sprite.texture = baked
		sprite.centered = false
		sprite.position = corner + Vector2(rects[i].position) / float(by)
		sprite.texture_filter = ground.texture_filter
		# Only what the tile holds of the floor: its target may be larger.
		sprite.region_enabled = true
		sprite.region_rect = Rect2(Vector2.ZERO, Vector2(rects[i].size))
		ArtDetail.fit(sprite)
		sprite.material = material
		holder.add_child(sprite)
	return holder


## The bake is drawn: every tile's copies and the pictures go, and its target is drawn no more. Its
## viewports leave the renderer's list too (their targets stay): a frame need not pass over them.
func rest() -> void:
	for viewport in viewports:
		empty(viewport)
		RenderingServer.viewport_set_active(viewport.get_viewport_rid(), false)
	_items.clear()
	_places.clear()
	_materials.clear()
	_pictures.clear()


## `viewport`'s copies freed, and drawn no more.
static func empty(viewport: SubViewport) -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for copy: Node in viewport.get_children():
		viewport.remove_child(copy)
		copy.queue_free()


## The viewports laid, taken out of this (for the pool).
func take_viewports() -> Array[SubViewport]:
	var out: Array[SubViewport] = []
	for i in laid:
		remove_child(viewports[i])
		out.append(viewports[i])
	viewports.clear()
	rects.clear()
	laid = 0
	return out


## A copy of `layer`, which wears no texture, placed by `place` in a tile of `tile_size`: of the part of
## its `picture` under the tile, sent to the graphics card for it. Drawn nearest, so the part's edge
## changes no pixel (`FloorBake` hands over no other layer bare).
static func _part_copy(layer: Sprite2D, picture: Image, place: Transform2D, tile_size: Vector2) -> Sprite2D:
	var whole := Vector2(picture.get_size())
	var corner: Vector2 = layer.offset - (whole * 0.5 if layer.centered else Vector2.ZERO)
	var under: Rect2 = place.affine_inverse() * Rect2(Vector2.ZERO, tile_size)
	under.position -= corner
	var part := Rect2i(Rect2(under.position.floor(), Vector2.ZERO).expand(under.end.ceil()).grow(PART_MARGIN)).intersection(Rect2i(Vector2i.ZERO, picture.get_size()))
	var copy: Sprite2D = _copy(layer, ImageTexture.create_from_image(picture.get_region(part)) if part.has_area() else null, place)
	copy.centered = false
	copy.offset = corner + Vector2(part.position)
	return copy


## A copy of `sprite`'s drawing (not its children), of `texture`, placed by `xf`.
static func _copy(sprite: Sprite2D, texture: Texture2D, xf: Transform2D) -> Sprite2D:
	var copy := Sprite2D.new()
	copy.texture = texture
	copy.centered = sprite.centered
	copy.offset = sprite.offset
	copy.texture_filter = sprite.texture_filter
	copy.modulate = sprite.modulate
	copy.self_modulate = sprite.self_modulate
	copy.transform = xf
	return copy


static func _shade_copy(shade: Polygon2D, xf: Transform2D) -> Polygon2D:
	var copy := Polygon2D.new()
	copy.polygon = shade.polygon
	copy.color = shade.color
	copy.offset = shade.offset
	copy.modulate = shade.modulate
	copy.self_modulate = shade.self_modulate
	copy.antialiased = shade.antialiased
	copy.transform = xf
	return copy

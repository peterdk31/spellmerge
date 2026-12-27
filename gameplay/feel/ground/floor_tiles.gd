extends Node
## One laid floor's bake, drawn in tiles (`FloorBake`'s; a child of the layout root, named
## `FloorBake.BAKE`): one SubViewport of the floor's size, its tiles drawn into it a few a frame, so no
## frame sends a whole floor's art to the graphics card (up to 17 MB at once before; the short hitches
## of a walk, #1582).
##
## - **One target a floor**, so a floor in view is one draw call. A target a tile was tried first: 7
##   draws a frame more with four players, 0.7 ms a frame on the web (2026-12-24).
## - **A tile** (`cut`) is TILE bake pixels, the last of a row or a column what is left. Its copies lie
##   under a holder that clips them to it (`lay_next`), and the target is cleared before the first tile
##   alone, so each tile's pixels are drawn once and those drawn before stay.
## - **What it draws** (`add`): the ground's layers and shades, in the order drawn, each with its place
##   in the bake. A layer that wears its texture is drawn from it; one that wears none is handed over
##   with its picture (an Image, off the graphics card), of which each tile sends the part it shows
##   (`_part_copy`), let go once the tile is drawn. A view that comes first has the layers wear their
##   pictures whole (`wear`), as a floor not baked is drawn.
##
## View only, and it decides nothing: when a tile is laid and the bake shown is `FloorBake`'s.

## A tile's size in bake pixels.
const TILE := Vector2i(768, 512)
## The bytes a pixel of a render target takes: its colour and its depth buffer.
const TARGET_BYTES: int = 8
## The pixels a part is cut wider than its tile on each side.
const PART_MARGIN: int = 1

## The bake pixels a world pixel.
var by: int = 1
## The bake's size, and each tile's place in it.
var size: Vector2i = Vector2i.ZERO
var rects: Array[Rect2i] = []
## The target, of `size` (null till the first tile is laid: `take`).
var viewport: SubViewport = null
## The tiles laid so far, and the frames drawn as the last of them was (-1: none laid).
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


## The bytes the render target of `target` takes.
static func bytes_of(target: SubViewport) -> int:
	return target.size.x * target.size.y * TARGET_BYTES


## Cut a floor of `floor_size` bake pixels, `scale` a world pixel.
func cut(floor_size: Vector2i, scale: int) -> void:
	by = scale
	size = floor_size
	var y: int = 0
	for high: int in cuts(floor_size.y, TILE.y):
		var x: int = 0
		for wide: int in cuts(floor_size.x, TILE.x):
			rects.append(Rect2i(x, y, wide, high))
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


## `target` (a viewport of `size`) is what the tiles are drawn into, cleared before the first.
func take(target: SubViewport) -> void:
	viewport = target
	# By the bake's name, so the GPU census tells whose it is, kept in the pool too.
	viewport.name = name
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	add_child(viewport)


## Lay the next tile, to be drawn once, with `drawn` frames drawn so far. The copies of the tiles laid
## before go once a frame was drawn with them.
func lay_next(drawn: int) -> void:
	if drawn > last_laid_at:
		_drop_copies(viewport)
	last_laid_at = drawn
	var rect: Rect2i = rects[laid]
	var clip := Control.new()
	clip.name = "Tile%d" % laid
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.position = Vector2(rect.position)
	clip.size = Vector2(rect.size)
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
		clip.add_child(copy)
	viewport.add_child(clip)
	# The copies' order said now, not left to a deferred call: the tile may be drawn in this very frame.
	for copy: Node in clip.get_children():
		RenderingServer.canvas_item_set_draw_index((copy as CanvasItem).get_canvas_item(), copy.get_index())
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	laid += 1


## The bake on a sprite that lies where the floor lies in `ground`'s own pixels, drawn with `material`.
func shown(ground: Sprite2D, material: Material) -> Sprite2D:
	var baked: ViewportTexture = viewport.get_texture()
	ArtDetail.mark(baked, by)
	var sprite := Sprite2D.new()
	sprite.texture = baked
	sprite.centered = false
	sprite.position = ground.get_rect().position
	sprite.texture_filter = ground.texture_filter
	ArtDetail.fit(sprite)
	sprite.material = material
	return sprite


## The bake is drawn: its copies and the pictures go, and its target is drawn no more. Its viewport
## leaves the renderer's list too (the target stays): a frame need not pass over it.
func rest() -> void:
	empty(viewport)
	RenderingServer.viewport_set_active(viewport.get_viewport_rid(), false)
	_items.clear()
	_places.clear()
	_materials.clear()
	_pictures.clear()


## `target`'s copies freed, and drawn no more.
static func empty(target: SubViewport) -> void:
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_drop_copies(target)


static func _drop_copies(target: SubViewport) -> void:
	for tile: Node in target.get_children():
		target.remove_child(tile)
		tile.queue_free()


## The target, taken out of this (for the pool; null: no tile was laid).
func let_go() -> SubViewport:
	var out: SubViewport = viewport
	if out != null:
		remove_child(out)
	viewport = null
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
	copy.region_enabled = sprite.region_enabled
	copy.region_rect = sprite.region_rect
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

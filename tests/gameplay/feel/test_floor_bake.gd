extends "res://tests/support/suite.gd"
## A laid room's floor baked into one texture (gameplay/feel/ground/floor_bake.gd; the owner's choice
## of 2026-11-21, after #900: "a room in view is ~1 call for its floor instead of ~7"): the bake is
## one viewport drawn in tiles (floor_tiles.gd), each tile holding copies of the floor, its 2x art, its rock face,
## its glow (added, by the bake's material) and its shades, in that order, each where it lies on the
## floor; a tile is laid a frame, the floor nearest the picture first, and a floor whose art is not on
## the graphics card yet sends each tile its part; once every tile was drawn the floor shows the bake
## and the layers are hidden (a drawn layer's art let go); Feel's ground part bakes every layout `room_built` hands over; with no renderer
## nothing is baked; a layout it cannot draw whole is left as it is; no room's shade lies over art
## drawn before it (which the bake would put under it). Pixels: the suite runs headless, which
## draws no viewport, so the bake's pixels (its blend, the glow's add, the order) are checked only by
## tests/screenshots/shot_baked_floors.gd, which holds the bake against the layers in one frame.
const BakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const TilesScript := preload("res://gameplay/feel/ground/floor_tiles.gd")
const LayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const GroundArtScript := preload("res://gameplay/feel/ground/ground_art.gd")

## Tiles enough a frame for any floor here.
const ALL: int = 1000

## A crypt room with a floor, a rock face, a glow and shades (640 x 448: one tile at 1, four at 2).
const ROOM: StringName = &"arena_03"


func _room() -> RoomBase:
	return (root.get_node("/root/Registry") as RegistryScript).get_resource(&"rooms", ROOM) as RoomBase


## `room`'s layout as a laid piece near a view has it: its layers' art put on (ground_art.gd; their art
## is named by path in the ground scene, loaded only near a view). ROOM without what lies in it: a test lays its own.
func _built(room: RoomBase) -> Node:
	var layout: Node = room.build()
	if room.id == ROOM:
		layout.get_node(NodePath(BakeScript.LYING)).free()
	GroundArtScript.wear_now(layout, root.get_node("/root/Registry") as RegistryScript)
	return layout


func _bake(picture_scale: int = 1) -> BakeScript:
	var bake := BakeScript.new()
	bake.enabled = true
	bake.picture_scale = picture_scale
	bake.tiles_a_frame = ALL
	return bake


## `node`'s transform from `layout`.
func _in(node: Node, layout: Node) -> Transform2D:
	var xf := Transform2D.IDENTITY
	var at: Node = node
	while at != layout:
		if at is Node2D:
			xf = (at as Node2D).transform * xf
		at = at.get_parent()
	return xf


## The canvas items of the floor's stack shown: the floor, its 2x art, its rock face and glow, the shades.
func _stack_shown(layout: Node) -> int:
	var shown: int = 0
	var ground := layout.get_node("Floor") as Sprite2D
	var items: Array[CanvasItem] = [ground, ground.get_node_or_null(NodePath(BakeScript.DETAIL)), ground.get_node("Glow"), ground.find_child("Underside", true, false), ground.get_node_or_null(NodePath(BakeScript.SHOWN))]
	for shade: Node in layout.get_node("Shade").get_children():
		items.append(shade as CanvasItem)
	for item: CanvasItem in items:
		if item != null and _shown(item, layout) and (not (item is Sprite2D) or (item as Sprite2D).texture != null):
			shown += 1
	return shown


## True when `item` and every holder up to `layout` are shown.
func _shown(item: Node, layout: Node) -> bool:
	var at: Node = item
	while at != null and at != layout:
		if at is CanvasItem and not (at as CanvasItem).visible:
			return false
		at = at.get_parent()
	return true


func test_a_tile_holds_the_floor_s_layers_in_order_where_they_lie() -> void:
	var layout: Node = own(_built(_room()))
	var ground := layout.get_node("Floor") as Sprite2D
	var shades: Array[Polygon2D] = BakeScript.shades(layout)
	check(shades.size() >= 2, "the room has shades to bake (%d)" % shades.size())
	var bake: BakeScript = _bake()
	var tiles: TilesScript = bake.bake(layout)
	check(tiles != null and tiles.get_parent() == layout, "a bake on the layout")
	if tiles == null:
		return
	check_equal(tiles.rects, [Rect2i(0, 0, 640, 448)] as Array[Rect2i], "cut to cover the floor's size")
	check(tiles.viewport == null and tiles.get_child_count() == 0, "nothing made yet")
	root.add_child(layout)
	bake.step(10)
	check(tiles.is_all_laid(), "laid")
	var viewport: SubViewport = tiles.viewport
	check_equal(viewport.size, Vector2i(640, 448), "one target, of the floor's size")
	check(viewport.transparent_bg and viewport.render_target_update_mode == SubViewport.UPDATE_ONCE, "clear, drawn once")
	for at in tiles.rects.size():
		var corner := Transform2D(0.0, -Vector2(tiles.rects[at].position))
		var clip := viewport.get_child(at) as Control
		check(clip.clip_contents and Rect2i(clip.get_rect()) == tiles.rects[at], "its copies clipped to the tile")
		var copies: Array[Node] = clip.get_children()
		check_equal(copies.size(), 4 + shades.size(), "the floor, its 2x art, its rock face, its glow and every shade")
		check((copies[0] as Sprite2D).texture == ground.texture, "the floor first")
		var detail := ground.get_node(NodePath(BakeScript.DETAIL)) as Sprite2D
		check((copies[1] as Sprite2D).texture == detail.texture, "then its 2x art (ART3)")
		check((copies[1] as Sprite2D).transform.is_equal_approx(corner * _in(detail, layout)), "the 2x art where it lies, at half its size")
		check((copies[2] as Sprite2D).texture == (ground.find_child("Underside", true, false) as Sprite2D).texture, "then its rock face")
		var glow := copies[3] as Sprite2D
		check(glow.texture == (ground.get_node("Glow") as Sprite2D).texture and glow.material == BakeScript.glow_material(), "then its glow, added by the bake's material")
		check(glow.transform.is_equal_approx(corner * _in(ground.get_node("Glow"), layout)), "the glow where it lies (its scale too)")
		var to_bake: Transform2D = corner * Transform2D(0.0, -ground.get_rect().position) * _in(ground, layout).affine_inverse()
		for i in shades.size():
			var copy := copies[4 + i] as Polygon2D
			check(copy != null and copy.polygon == shades[i].polygon and copy.color == shades[i].color, "shade %d copied" % i)
			if copy != null:
				check(copy.transform.is_equal_approx(to_bake * _in(shades[i], layout)), "shade %d where it lies on the floor" % i)
	check_equal(_stack_shown(layout), 4 + shades.size(), "until it is drawn the layers show")
	check(_bake().bake(layout) == null, "baked once a layout")
	root.remove_child(layout)


## The cuts: a floor of any size is covered once, by tiles of TILE at most.
func test_a_floor_is_cut_in_tiles() -> void:
	for size: Vector2i in [Vector2i(1, 1), Vector2i(128, 129), Vector2i(512, 513), Vector2i(1280, 896), Vector2i(3200, 2176), Vector2i(1920, 1024), Vector2i(704, 300)]:
		var tiles: TilesScript = own(TilesScript.new()) as TilesScript
		tiles.cut(size, 2)
		var area: int = 0
		for at in tiles.rects.size():
			var rect: Rect2i = tiles.rects[at]
			area += rect.get_area()
			check(rect.size.x <= TilesScript.TILE.x and rect.size.y <= TilesScript.TILE.y, "%s: a tile at most" % rect)
			check(Rect2i(Vector2i.ZERO, size).encloses(rect), "inside the floor")
			for other in at:
				check(not rect.intersects(tiles.rects[other]), "no two over each other")
		check_equal(area, size.x * size.y, "%s covered" % size)


## One target a floor (a draw a floor in view, not one a tile: 0.7 ms a frame on the web with four
## players): cleared before its first tile alone, a tile's copies there till a frame was drawn with them.
func test_the_tiles_are_drawn_into_one_target() -> void:
	var layout: Node = own(_built(_room()))
	var bake: BakeScript = _bake(2)
	bake.tiles_a_frame = 1
	var tiles: TilesScript = bake.bake(layout)
	root.add_child(layout)
	bake.step(10)
	var target: SubViewport = tiles.viewport
	check_equal(target.size, Vector2i(1280, 896), "of the bake's size")
	check_equal(target.render_target_clear_mode, SubViewport.CLEAR_MODE_ONCE, "cleared once")
	# As the renderer leaves it: a tile laid later must not ask for it again.
	target.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	bake.step(10)
	check_equal(_names(target), PackedStringArray(["Tile0", "Tile1"]), "no frame drawn between: both tiles still to draw")
	bake.step(11)
	check_equal(_names(target), PackedStringArray(["Tile2"]), "a frame drawn: theirs gone")
	bake.step(12)
	check_equal(_names(target), PackedStringArray(["Tile3"]), "the last")
	check(tiles.viewport == target and tiles.get_child_count() == 1, "the one target")
	check_equal(target.render_target_clear_mode, SubViewport.CLEAR_MODE_NEVER, "the tiles before kept")
	check_equal(target.render_target_update_mode, SubViewport.UPDATE_ONCE, "drawn again for it")
	bake.step(13)
	check(BakeScript.is_baked(layout), "shown")
	bake.release(layout)
	tiles = bake.bake(layout)
	bake.step(14)
	check(tiles.viewport == target, "taken again for a later bake")
	check_equal(target.render_target_clear_mode, SubViewport.CLEAR_MODE_ONCE, "and cleared of the last one")
	root.remove_child(layout)


func _names(of: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child in of.get_children():
		out.append(child.name)
	return out


## A layer whose art is not on the graphics card yet (#1582: a whole floor's art and a whole floor's
## target landed in one frame): bare while no view shows it, its art sent a tile's part at a time, one
## tile a frame, and each part the picture's own pixels where the tile shows them.
func test_a_bare_floor_sends_a_tile_s_part_a_frame() -> void:
	var layout: Node = own(_built(_room()))
	var ground := layout.get_node("Floor") as Sprite2D
	var bare: Array[Sprite2D] = [ground.get_node(NodePath(BakeScript.DETAIL)) as Sprite2D, ground.find_child("Underside", true, false) as Sprite2D]
	var pictures: Dictionary = {}
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for layer in bare:
		# Its own noise, so a part cut or put a pixel off shows.
		var picture := Image.create_from_data(layer.texture.get_width(), layer.texture.get_height(), false, Image.FORMAT_RGBA8, _noise(layer.texture.get_width() * layer.texture.get_height() * 4, random))
		pictures[layout.get_path_to(layer)] = picture
		layer.texture = null
	var bake: BakeScript = _bake(2)
	bake.tiles_a_frame = 1
	bake.see(Rect2(-9000.0, 0.0, 640.0, 360.0))
	var tiles: TilesScript = bake.bake(layout, pictures)
	root.add_child(layout)
	check(tiles.is_bare() and bare[0].texture == null, "off the picture: nothing sent")
	check_equal(tiles.rects.size(), 4, "four tiles at the picture's scale")
	for at in tiles.rects.size():
		bake.step(10 + at)
		check_equal(tiles.laid, at + 1, "one tile a frame")
		var clip := tiles.viewport.get_child(0) as Control
		check(clip.clip_contents and Rect2i(clip.get_rect()) == tiles.rects[at], "tile %d where it lies in the bake, clipped to it" % at)
		var sent: int = 0
		for k in 2:
			var copy := tiles.viewport.get_child(0).get_child(1 + k) as Sprite2D
			var part: Image = copy.texture.get_image()
			sent += part.get_data_size()
			# The part's pixel at the tile's (x, y) is the picture's at the bake's (x, y): 2x art in a 2x bake.
			var to_part: Transform2D = Transform2D(0.0, -copy.offset) * copy.transform.affine_inverse()
			var whole: Image = pictures[layout.get_path_to(bare[k])]
			var lies: Transform2D = Transform2D(0.0, -bare[k].get_rect().position) * _in(bare[k], layout).affine_inverse() * _in(ground, layout) * Transform2D(0.0, Vector2(0.5, 0.5), 0.0, ground.get_rect().position)
			var wrong: int = 0
			for pixel: Vector2i in [Vector2i.ZERO, Vector2i(3, 5), tiles.rects[at].size / 2, tiles.rects[at].size - Vector2i.ONE]:
				var here: Vector2i = Vector2i((to_part * (Vector2(pixel) + Vector2(0.5, 0.5))).floor())
				var there: Vector2i = Vector2i((lies * (Vector2(tiles.rects[at].position + pixel) + Vector2(0.5, 0.5))).floor())
				if part.get_pixelv(here) != whole.get_pixelv(there):
					wrong += 1
			check_equal(wrong, 0, "tile %d, %s: the picture's own pixels" % [at, bare[k].name])
		check(sent <= 2 * 770 * 514 * 4, "a tile's part of each and a pixel round (%d bytes)" % sent)
	check(not BakeScript.is_baked(layout), "not shown before the last tile was drawn")
	bake.step(20)
	check(BakeScript.is_baked(layout), "then shown")
	check(bare[0].texture == null and not bare[0].visible, "its layers never dressed")
	layout.get_parent().remove_child(layout)


func _noise(bytes: int, random: RandomNumberGenerator) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(bytes)
	for at in range(0, bytes, 4):
		out.encode_u32(at, random.randi())
	return out


## A floor whose bake is not drawn yet is never seen bare: as the picture reaches it, or with no
## picture known, its layers wear their art whole.
func test_a_bare_floor_the_picture_reaches_wears_its_art() -> void:
	for how: StringName in [&"begun in it", &"reached later", &"no picture"]:
		var layout: Node = own(_built(_room()))
		var detail := layout.get_node("Floor").get_node(NodePath(BakeScript.DETAIL)) as Sprite2D
		var pictures: Dictionary = {layout.get_path_to(detail): detail.texture.get_image()}
		detail.texture = null
		var bake: BakeScript = _bake(2)
		bake.tiles_a_frame = 1
		var here: Rect2 = LayoutScript.box_of(layout)
		if how != &"no picture":
			bake.see(here if how == &"begun in it" else Rect2(here.end + Vector2(100.0, 0.0), Vector2(640.0, 360.0)))
		var tiles: TilesScript = bake.bake(layout, pictures)
		root.add_child(layout)
		if how == &"reached later":
			bake.step(10)
			check(detail.texture == null, "bare off the picture")
			bake.see(here)
		check(detail.texture != null and ArtDetail.of(detail.texture) == 2 and not tiles.is_bare(), "%s: dressed" % how)
		for at in 4:
			bake.step(11 + at)
		bake.step(20)
		check(BakeScript.is_baked(layout) and detail.texture == null, "%s: baked all the same, and its art let go" % how)
		layout.get_parent().remove_child(layout)


func test_the_floor_nearest_the_picture_is_laid_first() -> void:
	var bake: BakeScript = _bake()
	bake.tiles_a_frame = 1
	bake.see(Rect2(5000.0, 0.0, 640.0, 360.0))
	bake.picture_scale = 2
	var laid: Array[TilesScript] = []
	for x: float in [0.0, 4000.0]:
		var layout := own(_built(_room())) as Node2D
		layout.position.x = x
		laid.append(bake.bake(layout))
		root.add_child(layout)
	bake.step(10)
	check(laid[1].laid == 1 and laid[0].laid == 0, "the near one first")
	for at in 4:
		bake.step(11 + at)
	check(laid[1].is_all_laid() and laid[0].laid == 1, "then the far one")
	check_equal(bake.pending_count(), 1, "the near one shown")
	for tiles in laid:
		root.remove_child(tiles.get_parent())


## At the picture's scale (the shipped 1280 x 720 picture: 2, ART0): the viewport is that many
## times the floor's size and the layers are drawn into it that much bigger; shown, the floor stands
## where it stood (its world rect the same), its texture marked at that detail; unshown, as it was.
func test_the_bake_is_drawn_at_the_picture_s_scale_and_stands_where_the_floor_stood() -> void:
	var layout: Node = own(_built(_room()))
	var ground := layout.get_node("Floor") as Sprite2D
	var world_rect: Rect2 = ground.transform * ground.get_rect()
	var offset: Vector2 = ground.offset
	var scale_before: Vector2 = ground.scale
	var bake: BakeScript = _bake(2)
	bake.keep_layers = true
	var tiles: TilesScript = bake.bake(layout)
	check(tiles != null, "baked")
	if tiles == null:
		return
	root.add_child(layout)
	bake.step(10)
	var last: Rect2i = tiles.rects.back()
	check_equal(last.end, Vector2i(ground.texture.get_size() * 2.0), "twice the floor's size each way")
	var base := Transform2D(0.0, Vector2(2.0, 2.0), 0.0, -ground.get_rect().position * 2.0 - Vector2(last.position))
	var viewport: Node = tiles.viewport.get_child(-1)
	check((viewport.get_child(0) as Sprite2D).transform.is_equal_approx(base), "the floor drawn twice as big from the tile's corner")
	check((viewport.get_child(3) as Sprite2D).transform.is_equal_approx(base * _in(ground, layout).affine_inverse() * _in(ground.get_node("Glow"), layout)), "the glow twice as big where it lies")
	check((viewport.get_child(1) as Sprite2D).transform.is_equal_approx(base * _in(ground, layout).affine_inverse() * _in(ground.get_node(NodePath(BakeScript.DETAIL)), layout)), "the 2x art pixel for pixel in the bake")
	var children: Array[Transform2D] = []
	for child: Node in ground.get_children():
		if child is Node2D:
			children.append((child as Node2D).transform)
	bake.step(11)
	var shown := ground.get_node_or_null(NodePath(BakeScript.SHOWN)) as Sprite2D
	check(shown != null and shown.get_index() == 0, "the bake on a sprite of its own, the floor's first child")
	if shown == null:
		return
	check_equal(ArtDetail.of(shown.texture), 2, "the bake's texture is marked at the picture's detail")
	check((ground.transform * shown.transform * shown.get_rect()).is_equal_approx(world_rect), "the baked floor stands where the floor stood")
	check(ground.offset.is_equal_approx(offset) and ground.scale.is_equal_approx(scale_before), "the floor's own offset and scale untouched (its children are the room's: holes, mote lines)")
	var at: int = 0
	for child: Node in ground.get_children():
		if child is Node2D and child != shown:
			check((child as Node2D).transform.is_equal_approx(children[at]), "%s where it was" % child.name)
			at += 1
	check(BakeScript.unshow(layout), "unshown")
	check(ground.get_node_or_null(NodePath(BakeScript.SHOWN)) == null or ground.get_node(NodePath(BakeScript.SHOWN)).is_queued_for_deletion(), "its sprite gone")
	check((ground.transform * ground.get_rect()).is_equal_approx(world_rect), "the floor's art where it stood")
	root.remove_child(layout)


func test_drawn_the_floor_shows_the_bake_alone() -> void:
	var layout: Node = own(_built(_room()))
	var bake: BakeScript = _bake(2)
	var tiles: TilesScript = bake.bake(layout)
	bake.step(10)
	bake.step(11)
	check(tiles.laid == 0 and not BakeScript.is_baked(layout), "nothing laid nor shown while its layout is out of the tree")
	root.add_child(layout)
	bake.step(10)
	bake.step(10)
	check(not BakeScript.is_baked(layout), "nor before a frame is drawn after it was in the tree")
	bake.step(11)
	check(BakeScript.is_baked(layout), "shown once a frame was drawn")
	check_equal(bake.shown, 1, "counted")
	var ground := layout.get_node("Floor") as Sprite2D
	check(ground.texture == null, "the floor draws nothing more")
	var part := ground.get_node(NodePath(BakeScript.SHOWN)) as Sprite2D
	check(part.texture == tiles.viewport.get_texture() and part.material == BakeScript.shown_material() and part.get_child_count() == 0, "one sprite, premultiplied")
	check_equal(_stack_shown(layout), 1, "of the floor's whole stack only the bake is drawn")
	# Loaded from a file as a texture (the glow, which its loader holds anyway): kept, hidden, so a bake
	# let go puts it back; one made a texture here is let go.
	for layer: Sprite2D in [ground.get_node("Glow"), ground.find_child("Underside", true, false), ground.get_node(NodePath(BakeScript.DETAIL))] as Array[Sprite2D]:
		check(not layer.visible and (layer.texture != null) == (layer.name == &"Glow"), "%s hidden, its art kept only from a file" % layer.name)
	check_equal(tiles.viewport.render_target_update_mode, SubViewport.UPDATE_DISABLED, "never drawn again")
	check_equal(tiles.viewport.get_child_count(), 0, "its copies freed")
	layout.get_parent().remove_child(layout)


func test_a_drawn_layer_s_art_is_let_go_and_a_released_bake_puts_the_floor_back() -> void:
	var layout: Node = own(_built(_room()))
	var ground := layout.get_node("Floor") as Sprite2D
	var glow := ground.get_node("Glow") as Sprite2D
	# A layer drawn at run time (a mirrored piece's), not loaded from a file.
	glow.texture = ImageTexture.create_from_image(glow.texture.get_image())
	var floor_art: Texture2D = ground.texture
	var before: int = _stack_shown(layout)
	var bake: BakeScript = _bake(2)
	var tiles: TilesScript = bake.bake(layout)
	root.add_child(layout)
	bake.step(10)
	bake.step(11)
	check(BakeScript.is_baked(layout), "shown")
	var viewport: SubViewport = tiles.viewport
	check(glow.texture == null, "the drawn glow let go")
	check(BakeScript.keeps_art(layout), "the floor's own art from a file kept")
	check(bake.release(layout), "released: the floor has its art back")
	check_equal(bake.released, 1, "counted")
	check(not layout.has_node(NodePath(BakeScript.BAKE)), "its bake gone")
	check(not viewport.is_inside_tree() and not viewport.is_queued_for_deletion() and viewport.get_child_count() == 0, "its viewport out of the tree, empty, kept for a later bake")
	check(not BakeScript.is_baked(layout), "no longer shown")
	check(ground.texture == floor_art, "the floor's art from a file back")
	check(glow.visible and (ground.find_child("Underside", true, false) as Sprite2D).visible and (layout.get_node("Shade") as CanvasItem).visible, "the layers and the shades shown again")
	check_equal(_stack_shown(layout), before - 3, "the stack as it was laid, but the drawn layers (drawn again before a bake)")
	check(not bake.release(layout), "nothing more to let go")
	glow.texture = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
	tiles = bake.bake(layout)
	bake.step(12)
	check(tiles.viewport == viewport, "baked again in the viewport kept")
	check_equal(bake.reused, 1, "counted")
	bake.step(13)
	check(BakeScript.is_baked(layout), "and shown")
	layout.get_parent().remove_child(layout)


## A bake let go before it showed, its big layers still bare: a bake alone would not show them again.
func test_a_bare_bake_let_go_says_its_floor_wants_its_art() -> void:
	var layout: Node = own(_built(_room()))
	var detail := layout.get_node("Floor").get_node(NodePath(BakeScript.DETAIL)) as Sprite2D
	var pictures: Dictionary = {layout.get_path_to(detail): detail.texture.get_image()}
	detail.texture = null
	var bake: BakeScript = _bake(2)
	bake.tiles_a_frame = 1
	bake.see(Rect2(-9000.0, 0.0, 640.0, 360.0))
	bake.bake(layout, pictures)
	root.add_child(layout)
	bake.step(10)
	check(not bake.release(layout), "it must be put on again first")
	check(not layout.has_node(NodePath(BakeScript.BAKE)) and bake.pending_count() == 0 and bake.kept_count() == 1, "gone, its target kept")
	bake.step(11)
	root.remove_child(layout)


## The owner, 2026-12-14: "pool 2 bake render targets"; since 2026-12-24 the last ones let
## go are kept up to a size in memory: a floor of a size kept takes the newest kept (no render target
## made in its frame), one of another size makes its own, and the oldest goes past the size.
func test_the_last_viewports_let_go_are_kept_for_a_floor_of_their_size() -> void:
	var bake: BakeScript = _bake(2)
	var layouts: Array[Node] = []
	var viewports: Array[SubViewport] = []
	for k in 4:
		var layout: Node = own(_built(_room()))
		layouts.append(layout)
		var tiles: TilesScript = bake.bake(layout)
		root.add_child(layout)
		bake.step(10 + k)
		viewports.append(tiles.viewport)
	var bytes: int = 0
	for viewport in viewports:
		bytes += TilesScript.bytes_of(viewport)
	check(bytes > BakeScript.POOL_BYTES, "more laid than is kept (%d)" % bytes)
	for layout in layouts:
		bake.release(layout)
	check(bake.kept_bytes() <= BakeScript.POOL_BYTES and bake.kept_bytes() > BakeScript.POOL_BYTES / 2, "kept up to the size (%d)" % bake.kept_bytes())
	check(viewports[0].is_queued_for_deletion() and not viewports[-1].is_queued_for_deletion(), "the oldest freed, the last kept")
	var before: int = bake.kept_count()
	var again: TilesScript = bake.bake(layouts[0])
	bake.step(20)
	check_equal(bake.reused, 1, "a floor of the same size makes no target")
	check_equal(bake.kept_count(), before - 1, "it took the newest kept")
	check(again.viewport == viewports[-1] and again.viewport.render_target_update_mode == SubViewport.UPDATE_ONCE, "drawn once more")
	bake.forget_kept()
	check_equal(bake.kept_count(), 0, "forgotten")
	for layout in layouts:
		layout.get_parent().remove_child(layout)


## The pool's own rules, by targets of any size: the oldest goes first, the newest of a size is taken, a
## floor of another size makes its own, and one too large to keep puts none of the others out.
func test_the_pool_keeps_the_newest_and_no_giant() -> void:
	var bake: BakeScript = _bake()
	var third := Vector2i(1024, 768)
	check(third.x * third.y * TilesScript.TARGET_BYTES * 3 > BakeScript.POOL_BYTES, "two of three fit")
	var made: Array[SubViewport] = []
	for size: Vector2i in [third, Vector2i(256, 128), third]:
		made.append(bake._kept_viewport(size))
	for viewport in made:
		bake._keep(viewport)
	check_equal(bake.kept_viewports(), made, "all three kept")
	var giant: SubViewport = bake._kept_viewport(Vector2i(2048, 2048))
	check(not made.has(giant) and bake.kept_count() == 3, "another size: its own")
	bake._keep(giant)
	check(giant.is_queued_for_deletion(), "too large to keep")
	check_equal(bake.kept_viewports(), made, "and the others still kept")
	check(bake._kept_viewport(third) == made[2], "the newest of its size taken")
	bake._keep(made[2])
	var more: SubViewport = bake._kept_viewport(Vector2i(1024, 512))
	bake._keep(more)
	check_equal(bake.kept_viewports(), [made[1], made[2], more] as Array[SubViewport], "past the size the oldest goes")
	check(made[0].is_queued_for_deletion(), "freed")
	bake.forget_kept()


func test_a_hidden_layer_stays_hidden_when_a_bake_is_let_go() -> void:
	var layout: Node = own(_built(_room()))
	var glow := layout.get_node("Floor/Glow") as Sprite2D
	glow.visible = false
	var bake: BakeScript = _bake()
	bake.bake(layout)
	root.add_child(layout)
	bake.step(10)
	bake.step(11)
	bake.release(layout)
	check(not glow.visible, "hidden as it was laid")
	layout.get_parent().remove_child(layout)


func test_feel_s_ground_part_lets_far_bakes_go_and_bakes_them_again_as_the_picture_nears() -> void:
	var events: EventsScript = own(EventsScript.new()) as EventsScript
	var part: LayoutScript = own(LayoutScript.new()) as LayoutScript
	part.events = events
	part.registry = root.get_node("/root/Registry") as RegistryScript
	part.bake.enabled = true
	part.bake.picture_scale = 1
	part.bake.tiles_a_frame = ALL
	part._ready()
	var room: RoomBase = _room()
	var plain: Node2D = own(_built(room)) as Node2D
	var mirrored: Node2D = own(_built(room)) as Node2D
	mirrored.set_meta(&"ground_mirror", Vector2i(1, 0))
	mirrored.position = Vector2(4000.0, 0.0)
	events.room_built.emit(room.id, 0, plain)
	events.room_built.emit(room.id, 1, mirrored)
	root.add_child(plain)
	root.add_child(mirrored)
	# Their boxes as laid (a shown bake's floor has no texture of its own to measure).
	var box: Rect2 = LayoutScript.box_of(plain)
	var mirrored_box: Rect2 = LayoutScript.box_of(mirrored)
	check(box.has_area() and mirrored_box.has_area(), "the floors measured")
	part.bake.step(10)
	part.bake.step(11)
	check(BakeScript.is_baked(plain) and BakeScript.is_baked(mirrored), "both shown")
	part.keep_near(Rect2())
	check_equal(part.let_go(), 0, "no picture: every bake kept")
	part.keep_near(Rect2(box.get_center() - Vector2(320.0, 180.0), Vector2(640.0, 360.0)))
	check(BakeScript.is_baked(plain), "the piece in the picture keeps its bake")
	check(not mirrored.has_node(NodePath(BakeScript.BAKE)), "the far one lets it go")
	check_equal(part.let_go(), 1, "one let go")
	var floor_art := (mirrored.get_node("Floor") as Sprite2D)
	check(floor_art.texture == null, "its drawn floor with it")
	var away := Rect2(Vector2(-20000.0, 0.0), Vector2(640.0, 360.0))
	part.keep_near(away)
	check(not plain.has_node(NodePath(BakeScript.BAKE)) and (plain.get_node("Floor") as Sprite2D).texture != null, "the plain piece far too: its art from files back")
	check_equal(part.let_go(), 2, "both let go")
	part.keep_near(Rect2(mirrored_box.end + Vector2(LayoutScript.RETURN_MARGIN - 10.0, 0.0), Vector2(640.0, 360.0)))
	check(mirrored.has_node(NodePath(BakeScript.BAKE)), "within the margin: drawn again and baked (no later: at once)")
	check(floor_art.texture != null, "its floor drawn again")
	check((floor_art.get_node(NodePath(BakeScript.DETAIL)) as Sprite2D).texture == null, "its 2x art not sent whole, off the picture")
	check(not plain.has_node(NodePath(BakeScript.BAKE)), "the far one still let go")
	part.keep_near(box.merge(mirrored_box))
	check(plain.has_node(NodePath(BakeScript.BAKE)), "the plain one baked again from its kept art")
	check_equal(part.let_go(), 0, "every bake back")
	part.bake.step(20)
	part.bake.step(21)
	check(BakeScript.is_baked(plain) and BakeScript.is_baked(mirrored), "and shown again")
	plain.get_parent().remove_child(plain)
	mirrored.get_parent().remove_child(mirrored)
	part.keep_near(away)
	check_equal(part.let_go(), 0, "pieces out of the tree are left as they are")
	check(plain.has_node(NodePath(BakeScript.BAKE)), "their bakes kept until they are back")
	plain.free()
	mirrored.free()
	part.keep_near(Rect2(away.position * 2.0, away.size))
	check_equal(part._pieces.size(), 0, "pieces freed are forgotten")


## Under a picture that stands, every piece is still asked within PIECE_TURNS frames (one baked far off lets its bake go);
## a picture that jumps asks every piece in that very frame.
func test_a_standing_picture_asks_a_share_of_the_pieces_a_frame_and_a_jump_all() -> void:
	var part: LayoutScript = own(LayoutScript.new()) as LayoutScript
	var pieces: Array[Node] = []
	for k in 3:
		var node := Node2D.new()
		own(node)
		root.add_child(node)
		pieces.append(node)
		part._pieces.append(node)
		part._piece_rooms.append(null)
		part._piece_boxes.append(Rect2(50000.0 * k, 0.0, 100.0, 100.0))
		part._piece_floors.append(part._piece_boxes[k])
		part._piece_state.append(LayoutScript.PIECE_KEPT)
	var here := Rect2(0.0, 0.0, 640.0, 360.0)
	part.keep_near(here)
	pieces[1].free()
	var frames: int = 0
	while part._pieces.size() == 3 and frames < 100:
		part.keep_near(here)
		frames += 1
	check(frames > 0 and frames <= LayoutScript.PIECE_TURNS, "a piece freed is forgotten within its turn (%d frames)" % frames)
	part.keep_near(here)
	pieces[2].free()
	var there := Rect2(here.position + Vector2(LayoutScript.PICTURE_STEP + 1.0, 0.0), here.size)
	part.keep_near(there)
	check_equal(part._pieces.size(), 1, "a picture moved asks every piece at once")
	pieces[0].free()
	part.keep_near(Rect2(there.position, Vector2(64.0, 36.0)))
	check_equal(part._pieces.size(), 0, "one drawn smaller too")


## A piece `later` reaches off the picture is baked with none of its big art sent whole, one tile a
## frame; one in the picture wears its art in that frame (#1582, and the room-load hitches of
## 2026-12-14). Mirrored (drawn) and as its scene names its art by path, alike.
func test_a_piece_off_the_picture_is_baked_bare_and_one_in_it_is_dressed() -> void:
	for mirrored: bool in [true, false]:
		for in_picture: bool in [false, true]:
			var told: String = "%s, %s" % ["mirrored" if mirrored else "plain", "in the picture" if in_picture else "off it"]
			var events: EventsScript = own(EventsScript.new()) as EventsScript
			var later: LaidLooksScript = own(LaidLooksScript.new()) as LaidLooksScript
			var part: LayoutScript = own(LayoutScript.new()) as LayoutScript
			part.events = events
			part.registry = root.get_node("/root/Registry") as RegistryScript
			part.later = later
			part.bake.enabled = true
			part.bake.picture_scale = 2
			part._ready()
			var room: RoomBase = _room()
			var piece: Node2D = own(room.build()) as Node2D
			if mirrored:
				piece.set_meta(&"ground_mirror", Vector2i(1, 0))
			events.room_built.emit(room.id, 0, piece)
			root.add_child(piece)
			var floor_art := piece.get_node("Floor") as Sprite2D
			var box: Rect2 = LayoutScript.box_of(piece)
			var picture := Rect2(box.position if in_picture else box.end + Vector2(100.0, 0.0), Vector2(640.0, 360.0))
			check(not piece.has_node(NodePath(BakeScript.BAKE)), "%s: nothing baked as it is heard" % told)
			var guard: int = 0
			while not piece.has_node(NodePath(BakeScript.BAKE)) and guard < 100:
				guard += 1
				part.keep_near(picture)
				later.step(picture)
				part.art.step()
				part.drawings.step()
				await process_frame
			var tiles := piece.get_node_or_null(NodePath(BakeScript.BAKE)) as TilesScript
			check(tiles != null, "%s: its bake begun" % told)
			if tiles == null:
				return
			for layer: Sprite2D in [floor_art.get_node(NodePath(BakeScript.DETAIL)), floor_art.find_child("Underside", true, false)] as Array[Sprite2D]:
				check_equal(layer.texture != null, in_picture, "%s: %s dressed only where it is seen" % [told, layer.name])
			for at in 4:
				part.bake.step(10 + at)
				check_equal(tiles.laid, at + 1, "%s: a tile a frame" % told)
			part.bake.step(20)
			check(BakeScript.is_baked(piece), "%s: and it shows" % told)
			part.keep_near(Rect2(Vector2(-20000.0, 0.0), Vector2(640.0, 360.0)))
			check_equal(part.let_go(), 1, "%s: far off: let go" % told)
			part.keep_near(picture)
			later.step(picture)
			check(piece.has_node(NodePath(BakeScript.BAKE)), "%s: back near: baked again" % told)
			check_equal(part.let_go(), 0, "%s: and kept again" % told)
			check_equal(later.finish(), 0, "%s: nothing left waiting" % told)
			piece.get_parent().remove_child(piece)


func test_feel_s_ground_part_bakes_every_layout_it_hears() -> void:
	var events: EventsScript = own(EventsScript.new()) as EventsScript
	var part: LayoutScript = own(LayoutScript.new()) as LayoutScript
	part.events = events
	part.registry = root.get_node("/root/Registry") as RegistryScript
	part.native = false
	part.bake.enabled = true
	part._ready()
	var room: RoomBase = _room()
	var layout: Node = own(_built(room))
	events.room_built.emit(room.id, 0, layout)
	check(layout.has_node(NodePath(BakeScript.BAKE)), "its floor's bake laid")
	var hub: RoomBase = (root.get_node("/root/Registry") as RegistryScript).get_resource(&"rooms", &"hub") as RoomBase
	if hub != null:
		var hub_layout: Node = own(_built(hub))
		events.room_built.emit(hub.id, 1, hub_layout)
		check(hub_layout.has_node(NodePath(BakeScript.BAKE)), "the hub's baked art is baked too")


func test_with_no_renderer_nothing_is_baked() -> void:
	var bake := BakeScript.new()
	check_equal(bake.enabled, DisplayServer.get_name() != "headless", "off in a headless run")
	var layout: Node = own(_built(_room()))
	if not bake.enabled:
		check(bake.bake(layout) == null and not layout.has_node(NodePath(BakeScript.BAKE)), "nothing laid")


## The pixels of `layout`'s shades that lie over a shown sprite drawn before them on screen (a wall's
## art, `Walls` before `Shade`, at z 0): baked under the floor's, they would no longer darken it.
func _shade_over_art(layout: Node) -> PackedStringArray:
	var found := PackedStringArray()
	var holder: Node = layout.get_node_or_null("Shade")
	if holder == null:
		return found
	var before: Array[Sprite2D] = []
	for node: Node in layout.find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		if sprite.texture == null or layout.get_node("Floor").is_ancestor_of(sprite) or sprite == layout.get_node("Floor"):
			continue
		if _index_path(sprite, layout) < _index_path(holder, layout) and _shown(sprite, layout) and not (sprite.z_as_relative == false and sprite.z_index < -2):
			before.append(sprite)
	var images: Dictionary = {}
	for shade: Polygon2D in BakeScript.shades(layout):
		var xf: Transform2D = _in(shade, layout)
		var points: PackedVector2Array = xf * shade.polygon
		var box := Rect2(points[0], Vector2.ZERO)
		for p: Vector2 in points:
			box = box.expand(p)
		for sprite: Sprite2D in before:
			var to_sprite: Transform2D = _in(sprite, layout).affine_inverse()
			var rect: Rect2 = sprite.get_rect()
			if not (_in(sprite, layout) * rect).intersects(box):
				continue
			if not images.has(sprite.texture):
				var image: Image = sprite.texture.get_image()
				image.convert(Image.FORMAT_RGBA8)
				images[sprite.texture] = image
			var image: Image = images[sprite.texture]
			for y in range(floori(box.position.y), ceili(box.end.y)):
				for x in range(floori(box.position.x), ceili(box.end.x)):
					var at := Vector2(x + 0.5, y + 0.5)
					if not Geometry2D.is_point_in_polygon(at, points):
						continue
					var local: Vector2 = to_sprite * at - rect.position
					var texel := Vector2i(floori(local.x), floori(local.y))
					if texel.x < 0 or texel.y < 0 or texel.x >= image.get_width() or texel.y >= image.get_height():
						continue
					if image.get_pixelv(texel).a > 0.0:
						found.append("%s over %s at %s" % [shade.name, sprite.name, at])
	return found


## `node`'s place in the tree's drawing order under `layout` (its indices from the top).
func _index_path(node: Node, layout: Node) -> Array:
	var path: Array = []
	var at: Node = node
	while at != layout:
		path.push_front(at.get_index())
		at = at.get_parent()
	return path


func test_no_room_s_shade_lies_over_art_drawn_before_it() -> void:
	var registry := root.get_node("/root/Registry") as RegistryScript
	var rooms: int = 0
	for item: Resource in registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.scene == null:
			continue
		var layout: Node = own(_built(room))
		if BakeScript.shades(layout).is_empty():
			continue
		rooms += 1
		var over: PackedStringArray = _shade_over_art(layout)
		check(over.is_empty(), "%s: a shade over a wall's art, which the bake would put under it (%d px; %s)" % [room.id, over.size(), ", ".join(over.slice(0, 3))])
	check(rooms >= 5, "rooms with shades checked (%d)" % rooms)


func test_what_lies_on_the_floor_is_baked_over_its_layers_and_hidden_with_them() -> void:
	var layout: Node = own(_built(_room()))
	var lying := Node2D.new()
	lying.name = BakeScript.LYING
	layout.add_child(lying)
	var thing := Sprite2D.new()
	var art := PlaceholderTexture2D.new()
	art.size = Vector2(64.0, 64.0)
	thing.texture = art
	thing.position = Vector2(120.0, 90.0)
	thing.scale = Vector2(0.5, 0.5)
	thing.region_enabled = true
	thing.region_rect = Rect2(4, 8, 40, 24)
	lying.add_child(thing)
	var bake: BakeScript = _bake(2)
	var tiles: TilesScript = bake.bake(layout)
	check(tiles != null, "baked")
	if tiles == null:
		return
	root.add_child(layout)
	bake.step(10)
	for tile: Node in tiles.viewport.get_children():
		var copy := tile.get_child(4) as Sprite2D
		check(copy != null and copy.texture == thing.texture, "after the floor, its 2x art, rock face and glow, before the shades")
		check(copy != null and copy.region_enabled and copy.region_rect == thing.region_rect, "cut out of its picture as it is")
		check_equal(tile.get_child_count(), 5 + BakeScript.shades(layout).size(), "once a tile")
	bake.step(11)
	check(not lying.visible, "hidden once the bake shows")
	bake.release(layout)
	check(lying.visible, "shown again as it is let go")
	thing.flip_h = true
	check(not BakeScript.bakeable(layout), "one the bake would draw otherwise: not baked")
	thing.flip_h = false
	check(BakeScript.bakeable(layout), "as it was: baked")
	thing.region_rect.size.x = 100.0
	check(not BakeScript.bakeable(layout), "cut wider than its picture, which would repeat: not baked")
	root.remove_child(layout)


## A shade by a room's edge (`ON_FLOOR`) is copied with a material that shows it only where the floor's own
## picture is; anything else that lies there is copied plainly.
func test_what_must_stay_on_the_floor_is_masked_by_its_picture() -> void:
	var layout: Node = own(_built(_room()))
	var lying := Node2D.new()
	lying.name = BakeScript.LYING
	layout.add_child(lying)
	for i in 3:
		var thing := Sprite2D.new()
		thing.texture = PlaceholderTexture2D.new()
		lying.add_child(thing)
		if i > 0:
			thing.add_to_group(BakeScript.ON_FLOOR)
	var bake: BakeScript = _bake(2)
	var tiles: TilesScript = bake.bake(layout)
	check(tiles != null, "baked")
	if tiles == null:
		return
	root.add_child(layout)
	bake.step(10)
	var tile: Node = tiles.viewport.get_child(0)
	check((tile.get_child(4) as Sprite2D).material == null, "a plain thing: plainly")
	var kept := (tile.get_child(5) as Sprite2D).material as ShaderMaterial
	check(kept != null and kept.shader == BakeScript.ON_FLOOR_SHADER, "a shade: masked")
	if kept != null:
		check_equal(kept.get_shader_parameter(&"ground"), (layout.get_node("Floor") as Sprite2D).texture, "by the floor's picture")
		check_equal(kept.get_shader_parameter(&"size"), Vector2(tiles.viewport.size), "laid over the whole bake")
		check((tile.get_child(6) as Sprite2D).material == kept, "one material a floor")
	root.remove_child(layout)


func test_a_layout_the_bake_cannot_draw_whole_is_left_as_it_is() -> void:
	var layout: Node = own(_built(_room()))
	check(BakeScript.bakeable(layout), "the crypt room bakes")
	var odd := Node2D.new()
	layout.get_node("Shade").add_child(odd)
	check(not BakeScript.bakeable(layout) and _bake().bake(layout) == null, "a shade holder with something but plain polygons: not baked")
	odd.free()
	(layout.get_node("Floor") as Sprite2D).material = CanvasItemMaterial.new()
	check(_bake().bake(layout) == null, "a floor with a material of its own: not baked")


func test_the_shader_draws_premultiplied_and_adds_the_glow() -> void:
	var code: String = BakeScript.SHADER.code
	check(code.contains("render_mode blend_premul_alpha"), "drawn premultiplied")
	check(BakeScript.glow_material().get_shader_parameter(&"glow") == true and BakeScript.shown_material().get_shader_parameter(&"glow") != true, "the glow's material adds, the floor's shows")

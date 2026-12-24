extends "res://tests/support/suite.gd"
## A laid room's floor baked into one texture (gameplay/feel/ground/floor_bake.gd; the owner's choice
## of 2026-11-21, after #900: "a room in view is ~1 call for its floor instead of ~7"): the bake's
## viewport holds copies of the floor, its rock face, its glow (added, by the bake's material) and
## its shades, in that order, each where it lies on the floor; once a frame was drawn after it was in
## the tree the floor shows the bake and the layers are hidden (a drawn layer's art let go), so the
## floor stack is one
## item drawn; Feel's ground part bakes every layout `room_built` hands over; with no renderer
## nothing is baked; a layout it cannot draw whole is left as it is; no room's shade lies over art
## drawn before it (which the bake would put under it). Pixels: the suite runs headless, which
## draws no viewport, so the bake's pixels (its blend, the glow's add, the order) are checked only by
## tests/screenshots/shot_baked_floors.gd, which holds the bake against the layers in one frame.
const BakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const LayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const GroundArtScript := preload("res://gameplay/feel/ground/ground_art.gd")

## A crypt room with a floor, a rock face, a glow and shades.
const ROOM: StringName = &"arena_03"


func _room() -> RoomBase:
	return (root.get_node("/root/Registry") as RegistryScript).get_resource(&"rooms", ROOM) as RoomBase


## `room`'s layout as a laid piece near a view has it: its layers' art put on (ground_art.gd; their art
## is named by path in the ground scene, loaded only near a view).
func _built(room: RoomBase) -> Node:
	var layout: Node = room.build()
	GroundArtScript.wear_now(layout, root.get_node("/root/Registry") as RegistryScript)
	return layout


func _bake(picture_scale: int = 1) -> BakeScript:
	var bake := BakeScript.new()
	bake.enabled = true
	bake.picture_scale = picture_scale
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


func test_the_bake_holds_the_floor_s_layers_in_order_where_they_lie() -> void:
	var layout: Node = own(_built(_room()))
	var ground := layout.get_node("Floor") as Sprite2D
	var shades: Array[Polygon2D] = BakeScript.shades(layout)
	check(shades.size() >= 2, "the room has shades to bake (%d)" % shades.size())
	var viewport: SubViewport = _bake().bake(layout)
	check(viewport != null and viewport.get_parent() == layout, "a viewport on the layout")
	if viewport == null:
		return
	check_equal(viewport.size, Vector2i(ground.texture.get_size()), "the floor's size")
	check(viewport.transparent_bg and viewport.render_target_update_mode == SubViewport.UPDATE_ONCE, "clear, drawn once")
	var copies: Array[Node] = viewport.get_children()
	check_equal(copies.size(), 4 + shades.size(), "the floor, its 2x art, its rock face, its glow and every shade")
	check((copies[0] as Sprite2D).texture == ground.texture, "the floor first")
	var detail := ground.get_node(NodePath(BakeScript.DETAIL)) as Sprite2D
	check((copies[1] as Sprite2D).texture == detail.texture, "then its 2x art (ART3)")
	check((copies[1] as Sprite2D).transform.is_equal_approx(_in(detail, layout)), "the 2x art where it lies, at half its size")
	check((copies[2] as Sprite2D).texture == (ground.find_child("Underside", true, false) as Sprite2D).texture, "then its rock face")
	var glow := copies[3] as Sprite2D
	check(glow.texture == (ground.get_node("Glow") as Sprite2D).texture and glow.material == BakeScript.glow_material(), "then its glow, added by the bake's material")
	check(glow.transform.is_equal_approx(_in(ground.get_node("Glow"), layout)), "the glow where it lies (its scale too)")
	var to_bake: Transform2D = Transform2D(0.0, -ground.get_rect().position) * _in(ground, layout).affine_inverse()
	for i in shades.size():
		var copy := copies[4 + i] as Polygon2D
		check(copy != null and copy.polygon == shades[i].polygon and copy.color == shades[i].color, "shade %d copied" % i)
		if copy != null:
			check(copy.transform.is_equal_approx(to_bake * _in(shades[i], layout)), "shade %d where it lies on the floor" % i)
	check_equal(_stack_shown(layout), 4 + shades.size(), "until it is drawn the layers show")
	check(_bake().bake(layout) == null, "baked once a layout")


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
	var viewport: SubViewport = bake.bake(layout)
	check(viewport != null, "baked")
	if viewport == null:
		return
	check_equal(viewport.size, Vector2i(ground.texture.get_size() * 2.0), "twice the floor's size each way")
	var base := Transform2D(0.0, Vector2(2.0, 2.0), 0.0, -ground.get_rect().position * 2.0)
	check((viewport.get_child(0) as Sprite2D).transform.is_equal_approx(base), "the floor drawn twice as big from the viewport's corner")
	check((viewport.get_child(3) as Sprite2D).transform.is_equal_approx(base * _in(ground, layout).affine_inverse() * _in(ground.get_node("Glow"), layout)), "the glow twice as big where it lies")
	check((viewport.get_child(1) as Sprite2D).transform.is_equal_approx(base * _in(ground, layout).affine_inverse() * _in(ground.get_node(NodePath(BakeScript.DETAIL)), layout)), "the 2x art pixel for pixel in the bake")
	var children: Array[Transform2D] = []
	for child: Node in ground.get_children():
		if child is Node2D:
			children.append((child as Node2D).transform)
	bake.show_bake(viewport)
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


func test_drawn_the_floor_shows_the_bake_and_its_stack_is_one_item() -> void:
	var layout: Node = own(_built(_room()))
	var bake: BakeScript = _bake()
	var viewport: SubViewport = bake.bake(layout)
	bake.step(10)
	check(not BakeScript.is_baked(layout), "not shown while its layout is out of the tree")
	root.add_child(layout)
	bake.step(10)
	bake.step(10)
	check(not BakeScript.is_baked(layout), "nor before a frame is drawn after it was in the tree")
	bake.step(11)
	check(BakeScript.is_baked(layout), "shown once a frame was drawn")
	check_equal(bake.shown, 1, "counted")
	var ground := layout.get_node("Floor") as Sprite2D
	var shown := ground.get_node_or_null(NodePath(BakeScript.SHOWN)) as Sprite2D
	check(shown != null and shown.texture == viewport.get_texture() and shown.material == BakeScript.shown_material() and ground.texture == null, "a sprite under the floor draws the bake, premultiplied; the floor nothing more")
	check_equal(_stack_shown(layout), 1, "the floor's whole stack is one item drawn (one draw call)")
	# Loaded from files (an unmirrored room's art, which the registry holds anyway): kept, hidden, so
	# a bake let go puts them back; a drawn one is let go (`test_a_drawn_layer_s_art_is_let_go_...`).
	for layer: Sprite2D in [ground.get_node("Glow"), ground.find_child("Underside", true, false), ground.get_node(NodePath(BakeScript.DETAIL))] as Array[Sprite2D]:
		check(not layer.visible and layer.texture != null and layer.texture.resource_path != "", "%s hidden, its art from a file kept" % layer.name)
	check_equal(viewport.render_target_update_mode, SubViewport.UPDATE_DISABLED, "never drawn again")
	await process_frame
	check_equal(viewport.get_child_count(), 0, "its copies freed")
	layout.get_parent().remove_child(layout)


func test_a_drawn_layer_s_art_is_let_go_and_a_released_bake_puts_the_floor_back() -> void:
	var layout: Node = own(_built(_room()))
	var ground := layout.get_node("Floor") as Sprite2D
	var glow := ground.get_node("Glow") as Sprite2D
	# A layer drawn at run time (a mirrored piece's), not loaded from a file.
	glow.texture = ImageTexture.create_from_image(glow.texture.get_image())
	var floor_art: Texture2D = ground.texture
	var under_art: Texture2D = (ground.find_child("Underside", true, false) as Sprite2D).texture
	var before: int = _stack_shown(layout)
	var bake: BakeScript = _bake()
	var viewport: SubViewport = bake.bake(layout)
	root.add_child(layout)
	bake.step(10)
	bake.step(11)
	check(BakeScript.is_baked(layout), "shown")
	check(glow.texture == null, "the drawn glow let go")
	check(BakeScript.keeps_art(layout), "the floor's own art from a file kept")
	check(bake.release(layout), "released: the floor has its art back")
	check_equal(bake.released, 1, "counted")
	check(not layout.has_node(NodePath(BakeScript.BAKE)) and not viewport.is_inside_tree() and not viewport.is_queued_for_deletion(), "its viewport out of the tree, kept for a later bake")
	check_equal(viewport.get_child_count(), 0, "with nothing in it")
	check(not BakeScript.is_baked(layout), "no longer shown")
	check(ground.texture == floor_art and (ground.find_child("Underside", true, false) as Sprite2D).texture == under_art, "the floor's art from files back")
	check(glow.visible and (ground.find_child("Underside", true, false) as Sprite2D).visible and (layout.get_node("Shade") as CanvasItem).visible, "the layers and the shades shown again")
	check_equal(_stack_shown(layout), before - 1, "the stack as it was laid, but the drawn glow (drawn again before a bake)")
	check(not bake.release(layout), "nothing more to let go")
	glow.texture = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
	check(bake.bake(layout) == viewport, "baked again in the viewport kept")
	check_equal(bake.reused, 1, "counted")
	layout.get_parent().remove_child(layout)


func test_the_last_two_viewports_let_go_are_kept_for_a_bake_of_their_size() -> void:
	# The owner, 2026-12-14: "pool 2 bake render targets". A bake of a size kept takes the kept one (no
	# render target made in its frame); one of another size makes its own; the oldest goes past two.
	var bake: BakeScript = _bake()
	var layouts: Array[Node] = []
	var viewports: Array[SubViewport] = []
	for k in 3:
		var layout: Node = own(_room().build())
		layouts.append(layout)
		viewports.append(bake.bake(layout))
		root.add_child(layout)
	for layout in layouts:
		bake.release(layout)
	check_equal(bake.kept_count(), BakeScript.POOL_MOST, "two kept")
	check(viewports[0].is_queued_for_deletion(), "the oldest freed")
	check(not viewports[1].is_queued_for_deletion() and not viewports[2].is_queued_for_deletion(), "the last two kept")
	var again: SubViewport = bake.bake(layouts[0])
	check(again == viewports[2], "a bake of the same size takes the newest kept")
	check(again.render_target_update_mode == SubViewport.UPDATE_ONCE and again.get_parent() == layouts[0], "drawn once more, in its new layout")
	check_equal(bake.kept_count(), 1, "one left")
	var small: Node = own(_room().build())
	(small.get_node("Floor") as Sprite2D).scale = Vector2.ONE
	var floor_art := small.get_node("Floor") as Sprite2D
	floor_art.texture = ImageTexture.create_from_image(Image.create_empty(64, 32, false, Image.FORMAT_RGBA8))
	var own_viewport: SubViewport = bake.bake(small)
	check(own_viewport != null and own_viewport != viewports[1], "another size makes its own")
	check_equal(bake.kept_count(), 1, "and leaves the kept one")
	bake.forget_kept()
	check_equal(bake.kept_count(), 0, "forgotten")
	for layout in layouts:
		layout.get_parent().remove_child(layout)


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
	check(floor_art.texture != null and (floor_art.get_node(NodePath(BakeScript.DETAIL)) as Sprite2D).texture != null, "its floor drawn again")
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
	part.keep_near(away)
	check_equal(part.let_go(), 0, "pieces freed are forgotten")


func test_a_piece_s_floor_is_drawn_in_one_frame_and_baked_in_the_next() -> void:
	# The room-load hitches of 2026-12-14: drawing a mirrored piece's floor (its textures put on) and
	# making its bake's viewport each took 2 to 14 ms of the web's frame, and landed in one frame. With
	# Feel's look-ahead (`later`) the bake is a job of its own, done a frame later; so is a let-go
	# bake's when its piece comes back.
	var events: EventsScript = own(EventsScript.new()) as EventsScript
	var later: LaidLooksScript = own(LaidLooksScript.new()) as LaidLooksScript
	var part: LayoutScript = own(LayoutScript.new()) as LayoutScript
	part.events = events
	part.registry = root.get_node("/root/Registry") as RegistryScript
	part.native = false
	part.later = later
	part.bake.enabled = true
	part.bake.picture_scale = 1
	part._ready()
	var room: RoomBase = _room()
	var mirrored: Node2D = own(_built(room)) as Node2D
	mirrored.set_meta(&"ground_mirror", Vector2i(1, 0))
	events.room_built.emit(room.id, 0, mirrored)
	root.add_child(mirrored)
	var floor_art := mirrored.get_node("Floor") as Sprite2D
	var picture := Rect2(Vector2(-320.0, -180.0), Vector2(640.0, 360.0))
	var as_built: Texture2D = floor_art.texture
	check(not mirrored.has_node(NodePath(BakeScript.BAKE)), "nothing baked as it is heard")
	later.step(picture)
	check(floor_art.texture != null and floor_art.texture != as_built, "the frame that reaches it draws its floor mirrored")
	check(not mirrored.has_node(NodePath(BakeScript.BAKE)), "but makes no bake in that frame")
	check_equal(later.waiting(), 1, "its bake waits for the next")
	later.step(picture)
	check(mirrored.has_node(NodePath(BakeScript.BAKE)), "the next frame bakes it")
	part.bake.step(10)
	part.bake.step(11)
	check(BakeScript.is_baked(mirrored), "and it shows")
	part.keep_near(Rect2(Vector2(-20000.0, 0.0), Vector2(640.0, 360.0)))
	check_equal(part.let_go(), 1, "far off: let go")
	part.keep_near(picture)
	later.step(picture)
	check(floor_art.texture != null, "back near: drawn again in one frame")
	check(not mirrored.has_node(NodePath(BakeScript.BAKE)), "with no bake made in it")
	later.step(picture)
	check(mirrored.has_node(NodePath(BakeScript.BAKE)), "baked in the next")
	check_equal(part.let_go(), 0, "and kept again")
	check_equal(later.finish(), 0, "nothing left waiting")
	mirrored.get_parent().remove_child(mirrored)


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
	thing.texture = PlaceholderTexture2D.new()
	thing.position = Vector2(120.0, 90.0)
	thing.scale = Vector2(0.5, 0.5)
	lying.add_child(thing)
	var bake: BakeScript = _bake(2)
	var viewport: SubViewport = bake.bake(layout)
	check(viewport != null, "baked")
	if viewport == null:
		return
	var copy := viewport.get_child(4) as Sprite2D
	check(copy != null and copy.texture == thing.texture, "after the floor, its 2x art, rock face and glow, before the shades")
	check_equal(viewport.get_child_count(), 5 + BakeScript.shades(layout).size(), "once")
	bake.show_bake(viewport)
	check(not lying.visible, "hidden once the bake shows")
	bake.release(layout)
	check(lying.visible, "shown again as it is let go")
	thing.flip_h = true
	check(not BakeScript.bakeable(layout), "one the bake would draw otherwise: not baked")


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

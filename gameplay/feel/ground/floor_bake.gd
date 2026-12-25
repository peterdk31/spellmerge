extends RefCounted
## A laid room's floor baked into one texture (the owner's choice of 2026-11-21, after #900: "bake
## each room's floor"), so a room in view draws its floor in one call, not seven: the floor art (its 2x `Detail` over it), the
## rock face under it (`Underside`), the edges' glow (`Glow`, added), what lies flat on it
## (`Lying`'s sprites: ripples, tracks, a palm's shade) and the shades its walls cast (`Shade`'s polygons) are drawn once, in that order (the order the screen draws them in), into a
## viewport of the floor's size (`bake`), and from the frame after it was drawn (`step`) a sprite under the `Floor`
## sprite shows that viewport's texture and the four layers are hidden, their textures let go.
##
## The texture is premultiplied (`floor_bake.gdshader`): the layers' colours summed as the screen
## would sum them, over a clear pixel (the void seen through a pit) the glow only light. Drawn
## premultiplied it puts the same pixels on screen as the layers did, but where something drawn
## between them on screen lies over them: a floor mark, ground cover, a floor prop or a shot on the
## floor now lies over the glow, what lies on the floor and the shades, not under (docs/LOG.md, 2026-11-21, "Baked floors").
##
## Until the bake is drawn the layers show as before, so nothing is ever missing for a frame. With
## no renderer (a headless run, whose viewports are never drawn) nothing is baked (`enabled`), and a
## layout whose layers it cannot copy exactly is left as it is drawn (`bakeable`). A fade of the
## layout (its modulate's alpha) scales the premultiplied texture whole, as it would the layers.
## **At the picture's scale** (the owner's answer on #904, done with the 1280 x 720 picture of
## 2026-11-25): the viewport is `picture_scale` times the floor's size each way and the layers are
## drawn into it that much bigger, so the glow and the shades keep the smoothness the picture can show;
## a sprite of its own under the floor (`SHOWN`, its first child) shows it at its size in the world
## (the texture marked at that detail, `ArtDetail`), and the floor draws nothing more: its own
## transform is never touched, since its children are the room's (holes, mote lines, wall art). The
## art itself is sampled nearest, so its pixels are the same.
## Memory: one RGBA8 render target of the floor's size times `picture_scale` squared a piece, with its
## depth buffer as big again (a 704×448 crypt room 2.4 MB at 1, 9.6 MB at 2, the shipped picture), in
## place of the floor's, the rock face's and the glow's drawn art (a layer's art loaded for the bake,
## `LET_GO_META`, is let go too; the floor's own 1x art from a file is kept). So a bake is kept only while its piece is near a view: far
## off, `release` lets it go and the floor is as it was laid, drawn again and baked again as a view
## comes near (`GroundLayout.keep_near`). **Kept for the next bake** (the owner, 2026-12-14: "pool 2
## bake render targets"): the last POOL_MOST viewports let go are kept out of the tree, their render
## targets with them, and a bake of the same size takes one back (`reused`) rather than make a new
## render target in its frame (on the web 2 to 14 ms of the game's thread and 10 to 13 MB of video
## memory made and cleared, the room-load hitches of 2026-12-14); the oldest goes as another comes.
## View only: it
## changes no node the simulation reads (the walls, holes and places stay the layout's).

const SHADER: Shader = preload("res://gameplay/feel/ground/floor_bake.gdshader")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")

## The layout's nodes it bakes (the ground scene's, `GroundShape`; the template's shades).
const FLOOR: StringName = &"Floor"
const GLOW: StringName = &"Glow"
## The floor's 2x art over its 1x texture (`GroundShape.DETAIL`), baked first of its layers.
const DETAIL: StringName = &"Detail"
const UNDERSIDE: StringName = &"Underside"
const SHADE: StringName = &"Shade"
## The template's flat things that are part of the ground, plain sprites (content/rooms/README.md, "Lying").
const LYING: StringName = &"Lying"
## The viewport's name on the layout root (one a layout).
const BAKE: StringName = &"FloorBake"
## The floor's own texture, kept on it while `keep_layers` is on.
const KEPT_META: StringName = &"floor_bake_kept"
## On each layer the bake hid (shown again as the bake is let go).
const HIDDEN_META: StringName = &"floor_bake_hidden"
## The sprite that shows the bake, the floor's first child.
const SHOWN: StringName = &"FloorBakeShown"
## On a layer whose art was loaded for the bake (`GroundArt`, the near-only ground art): let go once
## the bake shows, as drawn art is (`GroundArt` keeps it a while, and puts it on again for a new bake).
const LET_GO_META: StringName = &"floor_bake_let_go"
## The bake pixels a world pixel of a bake's viewport (`picture_scale` as it was baked).
const SCALE_META: StringName = &"floor_bake_scale"

## Whether floors are baked (off without a renderer; a test may set it).
var enabled: bool = DisplayServer.get_name() != "headless"
## How many bake pixels a world pixel each way: the picture's scale (PictureGrid; 2 in the shipped
## 1280 x 720 picture), read as a floor is baked; a test may set it.
var picture_scale: int = 0
## The most viewports let go kept for a bake of the same size (`_pool`; the class doc).
const POOL_MOST: int = 2

## The bakes laid and not yet shown, and the frame each was first seen in the tree (-1: not yet).
var _pending: Array[SubViewport] = []
var _seen_at: PackedInt64Array = PackedInt64Array()
## How many floors were baked and shown, and how many bakes were let go (for tests and the benchmarks).
var shown: int = 0
var released: int = 0
## How many bakes took a kept viewport (`_pool`) in place of a new one.
var reused: int = 0
## Whether the hidden layers keep their textures, so `unshow` can show them again (for the
## screenshots that hold the bake against the layers in one frame; off: they are let go).
var keep_layers: bool = false

## The viewports let go and kept out of the tree, oldest first (the class doc).
var _pool: Array[SubViewport] = []

static var _shown_material: ShaderMaterial = null
static var _glow_material: ShaderMaterial = null


func _init() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)


func _notification(what: int) -> void:
	# As it goes no method of its own can be called: a static one frees them.
	if what == NOTIFICATION_PREDELETE:
		_free_all(_pool)


## Every viewport kept for a later bake freed (a test's; and as this goes).
func forget_kept() -> void:
	_free_all(_pool)


static func _free_all(pool: Array[SubViewport]) -> void:
	for viewport in pool:
		if is_instance_valid(viewport):
			viewport.free()
	pool.clear()


## How many viewports are kept for a later bake (for tests and the benchmarks).
func kept_count() -> int:
	return _pool.size()


## The viewports kept for a later bake, out of the tree (the GPU census counts their targets).
func kept_viewports() -> Array[SubViewport]:
	return _pool.duplicate()


## Lay the bake of `root`'s floor (a layout as `room_built` hands it over, its ground drawn): the
## viewport holding copies of the layers, drawn once. Null when there is nothing to bake (no plain
## `Floor` sprite with a texture, baked already, or `enabled` off).
func bake(root: Node) -> SubViewport:
	if not enabled or root == null or root.has_node(NodePath(BAKE)):
		return null
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D
	if ground == null or not bakeable(root):
		return null
	var rect: Rect2 = ground.get_rect()
	var tree := Engine.get_main_loop() as SceneTree
	var by: int = picture_scale if picture_scale > 0 else PictureGrid.scale_in(tree.root if tree != null else null)
	var viewport: SubViewport = _kept_viewport(Vector2i(rect.size * float(by)), by)
	# The floor's own pixels at the viewport's (0, 0), `by` bake pixels each.
	var base := Transform2D(0.0, Vector2(by, by), 0.0, -rect.position * float(by))
	var to_floor: Transform2D = _in(ground, root).affine_inverse()
	viewport.add_child(_sprite_copy(ground, base))
	for layer: Sprite2D in layers(root):
		var copy := _sprite_copy(layer, base * to_floor * _in(layer, root))
		if layer.name == GLOW:
			copy.material = glow_material()
		viewport.add_child(copy)
	for thing: Sprite2D in lying(root):
		viewport.add_child(_sprite_copy(thing, base * to_floor * _in(thing, root)))
	for shade: Polygon2D in shades(root):
		var copy := Polygon2D.new()
		copy.polygon = shade.polygon
		copy.color = shade.color
		copy.offset = shade.offset
		copy.modulate = shade.modulate
		copy.self_modulate = shade.self_modulate
		copy.antialiased = shade.antialiased
		copy.transform = base * to_floor * _in(shade, root)
		viewport.add_child(copy)
	root.add_child(viewport)
	# The copies' order said now: a viewport's own children are given theirs in a deferred call, after a
	# bake drawn in this very frame, and until then all are one: past 16 of them the engine's sort then
	# lays them in any order (the floor over its own 2x art and all that lies on it).
	for copy: Node in viewport.get_children():
		RenderingServer.canvas_item_set_draw_index((copy as CanvasItem).get_canvas_item(), copy.get_index())
	_pending.append(viewport)
	_seen_at.append(-1)
	return viewport


## Show each bake drawn since it was laid (a frame drawn after it was first in the tree): its
## floor shows the baked texture and the layers in it are hidden. Every frame; nothing is made.
## `drawn` is the frames drawn so far (the engine's; a test hands its own).
func step(drawn: int = Engine.get_frames_drawn()) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		var viewport: SubViewport = _pending[i]
		if not is_instance_valid(viewport):
			_drop(i)
			continue
		if not viewport.is_inside_tree():
			continue
		if _seen_at[i] < 0:
			_seen_at[i] = drawn
		elif drawn > _seen_at[i]:
			show_bake(viewport)
			_drop(i)


## Show the bake `viewport` (laid by `bake`) on its layout's floor in place of the layers.
func show_bake(viewport: SubViewport) -> void:
	var root: Node = viewport.get_parent()
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D if root != null else null
	if ground == null:
		return
	for layer: Sprite2D in layers(root):
		layer.visible = false
		layer.set_meta(HIDDEN_META, true)
		if not keep_layers and (not _from_file(layer.texture) or layer.has_meta(LET_GO_META)):
			layer.texture = null
	if keep_layers or _from_file(ground.texture):
		ground.set_meta(KEPT_META, ground.texture)
	_show_holders(root, false)
	# The bake on a sprite of its own, the floor's first child, at its size in the world: `by` times
	# finer than the floor's art (ArtDetail), its own scale a 1/by. The floor itself keeps its
	# transform (its children are the room's holes, mote lines and wall art) and draws nothing more.
	var by: int = int(viewport.get_meta(SCALE_META, 1))
	var baked: ViewportTexture = viewport.get_texture()
	ArtDetail.mark(baked, by)
	var shown_sprite := Sprite2D.new()
	shown_sprite.name = SHOWN
	shown_sprite.texture = baked
	shown_sprite.centered = ground.centered
	shown_sprite.offset = ground.offset * float(by)
	shown_sprite.texture_filter = ground.texture_filter
	ArtDetail.fit(shown_sprite)
	shown_sprite.material = shown_material()
	ground.add_child(shown_sprite)
	ground.move_child(shown_sprite, 0)
	ground.texture = null
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for copy: Node in viewport.get_children():
		viewport.remove_child(copy)
		copy.queue_free()
	shown += 1


## The layers shown again in place of the bake on `root`'s floor, baked with `keep_layers` on (for
## the screenshots; false when they were not kept).
static func unshow(root: Node) -> bool:
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D if root != null else null
	if ground == null or not ground.has_meta(KEPT_META):
		return false
	_restore(root, ground)
	return true


## `root`'s bake let go (its piece far from every view; `GroundLayout.keep_near`): the sprite showing it
## is freed and its viewport taken out of the tree and kept for a later bake (`_keep`), and its floor is as it was laid, the layers and the shades shown again.
## A layer whose art came from a file has it back; one drawn at run time (a mirrored piece's) or loaded
## for the bake (`LET_GO_META`, an unmirrored piece's) was let go when the bake showed, so it draws
## nothing until it is drawn or put on again (off the picture: `GroundLayout.keep_near`). True when the floor has its art back, so a `bake` alone shows it
## again; false when it must be drawn again first; and false with nothing to let go.
func release(root: Node) -> bool:
	var viewport := root.get_node_or_null(NodePath(BAKE)) as SubViewport if root != null else null
	if viewport == null:
		return false
	var at: int = _pending.find(viewport)
	if at >= 0:
		_drop(at)
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D
	# The sprite showing it goes first (`_restore`), then the viewport out of the tree, kept.
	if ground != null:
		_restore(root, ground)
	root.remove_child(viewport)
	_keep(viewport)
	if ground == null:
		return false
	released += 1
	return ground.texture != null


## True when `root`'s floor keeps its own art while its bake shows (loaded from a file, or
## `keep_layers`), so a `release` puts it back.
static func keeps_art(root: Node) -> bool:
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D if root != null else null
	return ground != null and (ground.has_meta(KEPT_META) or (ground.texture != null and ground.get_node_or_null(NodePath(SHOWN)) == null))


## `root`'s floor shows its layers again in place of the bake: the shown sprite freed, the floor's own
## texture back when it was kept, each layer that has its art and the shades shown.
static func _restore(root: Node, ground: Sprite2D) -> void:
	var shown_sprite := ground.get_node_or_null(NodePath(SHOWN))
	if shown_sprite != null:
		ground.remove_child(shown_sprite)
		shown_sprite.queue_free()
	if ground.has_meta(KEPT_META):
		ground.texture = ground.get_meta(KEPT_META)
		ground.remove_meta(KEPT_META)
	var detail := ground.get_node_or_null(NodePath(DETAIL)) as Sprite2D
	var under := ground.find_child(String(UNDERSIDE), true, false) as Sprite2D
	var glow := ground.get_node_or_null(NodePath(GLOW)) as Sprite2D
	for layer: Sprite2D in [detail, under, glow]:
		if layer != null and layer.has_meta(HIDDEN_META):
			layer.remove_meta(HIDDEN_META)
			layer.visible = true
	_show_holders(root, true)


## `root`'s baked holders (what lies on its floor, the shades) shown or hidden, whole.
static func _show_holders(root: Node, on: bool) -> void:
	for named: StringName in [LYING, SHADE]:
		var holder := root.get_node_or_null(NodePath(named)) as CanvasItem
		if holder != null:
			holder.visible = on


## True for a texture loaded from a file (kept by whoever loaded it, so keeping it costs nothing).
static func _from_file(texture: Texture2D) -> bool:
	return texture != null and texture.resource_path != ""


## True when `root`'s floor shows its bake.
static func is_baked(root: Node) -> bool:
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D if root != null else null
	var shown_sprite := ground.get_node_or_null(NodePath(SHOWN)) as Sprite2D if ground != null else null
	return shown_sprite != null and shown_sprite.texture is ViewportTexture and shown_sprite.material == _shown_material and _shown_material != null


## True when everything `bake` would hide draws as it copies it, so the bake draws it all: a plain
## `Floor` with a texture and no material or tint; a rock face drawn plainly, a glow added
## (`CanvasItemMaterial`, add), each plain, shown or not; every child of `Lying` a plain shown sprite; every child of `Shade` a plain shown
## polygon of one colour (no texture, material, vertex colours, sub-polygons, inversion or children)
## and the holder shown. Anything else is left as it is drawn: not baked.
static func bakeable(root: Node) -> bool:
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D if root != null else null
	if ground == null or ground.texture == null or not _plain(ground) or ground.material != null \
			or ground.modulate != Color.WHITE or ground.self_modulate != Color.WHITE:
		return false
	var detail := ground.get_node_or_null(NodePath(DETAIL)) as Sprite2D
	if detail != null and (not _plain(detail) or detail.material != null or detail.top_level):
		return false
	var under := ground.find_child(String(UNDERSIDE), true, false) as Sprite2D
	if under != null and (not _plain(under) or under.material != null or under.top_level):
		return false
	var glow := ground.get_node_or_null(NodePath(GLOW)) as Sprite2D
	if glow != null:
		var add := glow.material as CanvasItemMaterial
		if not _plain(glow) or add == null or add.blend_mode != CanvasItemMaterial.BLEND_MODE_ADD or glow.top_level:
			return false
	var lies := root.get_node_or_null(NodePath(LYING)) as CanvasItem
	if lies != null:
		if not _plain_holder(lies):
			return false
		for child: Node in lies.get_children():
			var thing := child as Sprite2D
			if thing == null or not thing.visible or not _plain(thing) or thing.material != null or thing.get_child_count() > 0 or thing.top_level:
				return false
	var holder := root.get_node_or_null(NodePath(SHADE)) as CanvasItem
	if holder == null:
		return true
	if not _plain_holder(holder):
		return false
	for child: Node in holder.get_children():
		var shade := child as Polygon2D
		if shade == null or not shade.visible or shade.texture != null or shade.material != null or shade.get_child_count() > 0 \
				or not shade.vertex_colors.is_empty() or not shade.polygons.is_empty() or shade.invert_enabled or shade.top_level \
				or not shade.skeleton.is_empty():
			return false
	return true


## True for a holder shown and drawn with no material or tint of its own.
static func _plain_holder(holder: CanvasItem) -> bool:
	return holder.visible and holder.material == null and holder.modulate == Color.WHITE and holder.self_modulate == Color.WHITE


## The floor's layers baked with it, in the order drawn: its 2x art, its rock face, then its glow
## (shown ones).
static func layers(root: Node) -> Array[Sprite2D]:
	var found: Array[Sprite2D] = []
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D
	if ground == null:
		return found
	var detail := ground.get_node_or_null(NodePath(DETAIL)) as Sprite2D
	var under := ground.find_child(String(UNDERSIDE), true, false) as Sprite2D
	var glow := ground.get_node_or_null(NodePath(GLOW)) as Sprite2D
	for layer: Sprite2D in [detail, under, glow]:
		if layer != null and layer.visible and layer.texture != null and _plain(layer):
			found.append(layer)
	return found


## What lies on the floor and is baked with it (its `Lying`'s sprites; `bakeable` holds that they are
## every child and plain).
static func lying(root: Node) -> Array[Sprite2D]:
	var found: Array[Sprite2D] = []
	var holder := root.get_node_or_null(NodePath(LYING))
	if holder == null:
		return found
	for child: Node in holder.get_children():
		if child is Sprite2D:
			found.append(child as Sprite2D)
	return found


## The template's shades baked with the floor (its `Shade`'s polygons; `bakeable` holds that they
## are every child and plain).
static func shades(root: Node) -> Array[Polygon2D]:
	var found: Array[Polygon2D] = []
	var holder := root.get_node_or_null(NodePath(SHADE))
	if holder == null:
		return found
	for child: Node in holder.get_children():
		if child is Polygon2D:
			found.append(child as Polygon2D)
	return found


static func shown_material() -> ShaderMaterial:
	if _shown_material == null:
		_shown_material = ShaderMaterial.new()
		_shown_material.shader = SHADER
	return _shown_material


static func glow_material() -> ShaderMaterial:
	if _glow_material == null:
		_glow_material = ShaderMaterial.new()
		_glow_material.shader = SHADER
		_glow_material.set_shader_parameter(&"glow", true)
	return _glow_material


## A viewport of `size` for a bake at `by`: one kept of that size (the newest), else a new one.
func _kept_viewport(size: Vector2i, by: int) -> SubViewport:
	for at in range(_pool.size() - 1, -1, -1):
		var kept: SubViewport = _pool[at]
		if not is_instance_valid(kept):
			_pool.remove_at(at)
		elif kept.size == size and int(kept.get_meta(SCALE_META, 0)) == by:
			_pool.remove_at(at)
			reused += 1
			kept.render_target_update_mode = SubViewport.UPDATE_ONCE
			return kept
	var viewport := SubViewport.new()
	viewport.name = BAKE
	viewport.size = size
	viewport.set_meta(SCALE_META, by)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	return viewport


## `viewport`, let go and out of the tree, kept for a later bake (its copies freed: a bake not yet
## shown still holds them), the oldest kept freed past POOL_MOST.
func _keep(viewport: SubViewport) -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for copy: Node in viewport.get_children():
		viewport.remove_child(copy)
		copy.queue_free()
	_pool.append(viewport)
	while _pool.size() > POOL_MOST:
		var oldest: SubViewport = _pool.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


func _drop(i: int) -> void:
	_pending.remove_at(i)
	_seen_at.remove_at(i)


## A sprite drawn as a plain texture: no frames, region, flip or skew (its material is `bakeable`'s
## to judge; its children are drawn on their own).
static func _plain(sprite: Sprite2D) -> bool:
	return not sprite.region_enabled and sprite.hframes == 1 and sprite.vframes == 1 \
		and not sprite.flip_h and not sprite.flip_v and sprite.skew == 0.0


## A copy of `sprite`'s drawing (not its children) placed by `xf` in the viewport.
static func _sprite_copy(sprite: Sprite2D, xf: Transform2D) -> Sprite2D:
	var copy := Sprite2D.new()
	copy.texture = sprite.texture
	copy.centered = sprite.centered
	copy.offset = sprite.offset
	copy.texture_filter = sprite.texture_filter
	copy.modulate = sprite.modulate
	copy.self_modulate = sprite.self_modulate
	copy.transform = xf
	return copy


## `node`'s transform from `root` (its layout root; not in the tree yet when it is baked).
static func _in(node: Node, root: Node) -> Transform2D:
	var xf := Transform2D.IDENTITY
	var at: Node = node
	while at != null and at != root:
		if at is Node2D:
			xf = (at as Node2D).transform * xf
		at = at.get_parent()
	return xf

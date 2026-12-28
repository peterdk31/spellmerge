extends RefCounted
## A laid room's floor baked into one texture (the owner's choice of 2026-11-21, after #900: "bake
## each room's floor"), so a room in view draws its floor in one call, not seven: the floor art (its 2x `Detail` over it), the
## rock face under it (`Underside`), the edges' glow (`Glow`, added), what lies flat on it (`Lying`'s
## sprites: ripples, tracks, a palm's shade) and the shades its walls cast (`Shade`'s polygons) are drawn once, in that order (the order the screen draws them in), into a
## render target (`bake`), and from the frame after it was drawn (`step`) a sprite under the `Floor`
## sprite shows it and the four layers are hidden, their textures let go.
##
## **In tiles, one a frame** (#1582, the short hitches of a walk; `floor_tiles.gd`): the target is drawn in
## tiles (`FloorTiles.TILE` at most), and `step` lays TILES_A_FRAME of them a frame, the nearest floor to the picture first; the bake shows once all are drawn. A layer whose
## art is not on the graphics card yet is handed over as its picture (`bake`'s `pictures`) and sent a
## tile's part at a time. Until its bake shows such a floor is bare, so as the picture reaches it
## (`see`, or `bake` itself) its layers wear their art whole at once, as any floor not baked is drawn.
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
## 2026-11-25): the bake is `picture_scale` times the floor's size each way and the layers are
## drawn into it that much bigger, so the glow and the shades keep the smoothness the picture can show;
## a node of its own under the floor (`SHOWN`, its first child) shows it at the
## floor's size in the world (its texture marked at that detail, `ArtDetail`), and the floor draws nothing more: its own
## transform is never touched, since its children are the room's (holes, mote lines, wall art). The
## art itself is sampled nearest, so its pixels are the same.
## Memory: an RGBA8 target of the floor's size times `picture_scale` squared a piece, with its depth
## buffer as big again (a 704x448 crypt room about 10 MB at 2,
## the shipped picture), in place of the floor's, the rock face's and the glow's art (a layer's art put
## on for the bake, `LET_GO_META`, is let go too; the floor's own 1x art from a file is let go by `GroundArt`). So a bake
## is kept only while its piece is near a view: far off, `release` lets it go and the floor is as it was
## laid, drawn again and baked again as a view comes near (`GroundLayout.keep_near`). **Kept for the next
## bake** (the owner, 2026-12-14: "pool 2 bake render targets"; by size in memory since): the last viewports let
## go, POOL_BYTES of them, are kept out of the tree, their render targets with them, and a floor of the
## same size takes one back (`reused`) rather than make a new one; the oldest goes as another comes.
## View only: it
## changes no node the simulation reads (the walls, holes and places stay the layout's).

const SHADER: Shader = preload("res://gameplay/feel/ground/floor_bake.gdshader")
## How the bake is shown: the same, with the spells' light on it (gameplay/feel/spell_glow.gd).
const LIT_SHADER: Shader = preload("res://gameplay/feel/ground/lit_floor.gdshader")
const ON_FLOOR_SHADER: Shader = preload("res://gameplay/feel/ground/on_floor.gdshader")
const FloorTilesScript := preload("res://gameplay/feel/ground/floor_tiles.gd")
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
## The group of what lies there and is drawn only where the floor is (a long shade by the edge), so none falls
## on the void (`on_floor.gdshader`).
const ON_FLOOR: StringName = &"on_floor"
## The bake's name on the layout root (one a layout; `floor_tiles.gd`).
const BAKE: StringName = &"FloorBake"
## The floor's own texture, kept on it while `keep_layers` is on.
const KEPT_META: StringName = &"floor_bake_kept"
## On each layer the bake hid (shown again as the bake is let go).
const HIDDEN_META: StringName = &"floor_bake_hidden"
## The sprite that shows the bake, the floor's first child.
const SHOWN: StringName = &"FloorBakeShown"
## Where `SHOWN` is under a room (`is_baked`, asked often).
static var _shown_path: NodePath = NodePath("%s/%s" % [FLOOR, SHOWN])
## On a layer whose art was loaded for the bake (`GroundArt`, the near-only ground art): let go once
## the bake shows, as drawn art is (`GroundArt` keeps it a while, and puts it on again for a new bake).
const LET_GO_META: StringName = &"floor_bake_let_go"
## The tiles laid a frame, and while a new world settles behind its loading screen.
const TILES_A_FRAME: int = 1
const TILES_SETTLING: int = 4

## Whether floors are baked (off without a renderer; a test may set it).
var enabled: bool = DisplayServer.get_name() != "headless"
## How many bake pixels a world pixel each way: the picture's scale (PictureGrid; 2 in the shipped
## 1280 x 720 picture), read as a floor is baked; a test may set it.
var picture_scale: int = 0
## The bytes of the viewports let go kept for a later floor of their size (`_pool`; the class doc).
const POOL_BYTES: int = 16 * 1024 * 1024
## The tiles `step` lays a frame (`GroundLayout`'s to set; a test's).
var tiles_a_frame: int = TILES_A_FRAME

## The bakes not yet shown.
var _pending: Array[FloorTilesScript] = []
## The world shown, as last told (`see`; empty: none yet, so any floor may be seen).
var _picture: Rect2 = Rect2()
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
	ShaderWarmupScript.want(LIT_SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(ON_FLOOR_SHADER, ShaderWarmupScript.RECT)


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


## Begin the bake of `root`'s floor (a layout as `room_built` hands it over, its ground drawn): its
## tiles, laid by `step`. `pictures` is the art of the layers that wear none (2x art drawn nearest), by
## the layer's path from `root`: they wear it here if the picture shows the floor now. Null when there
## is nothing to bake (no plain `Floor` sprite with a texture, baked already, or `enabled` off).
func bake(root: Node, pictures: Dictionary = {}) -> FloorTilesScript:
	if not enabled or root == null or root.has_node(NodePath(BAKE)):
		return null
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D
	if ground == null or not bakeable(root):
		return null
	var rect: Rect2 = ground.get_rect()
	var tree := Engine.get_main_loop() as SceneTree
	var by: int = picture_scale if picture_scale > 0 else PictureGrid.scale_in(tree.root if tree != null else null)
	# The floor's own pixels at the bake's (0, 0), `by` bake pixels each.
	var base := Transform2D(0.0, Vector2(by, by), 0.0, -rect.position * float(by))
	var to_floor: Transform2D = _in(ground, root).affine_inverse()
	var tiles := FloorTilesScript.new()
	tiles.name = BAKE
	tiles.cut(Vector2i(rect.size * float(by)), by)
	tiles.add(ground, base)
	for layer: Sprite2D in layers(root, pictures):
		var picture: Image = pictures.get(root.get_path_to(layer), null) if layer.texture == null else null
		tiles.add(layer, base * to_floor * _in(layer, root), glow_material() if layer.name == GLOW else null, picture)
	var kept_on: ShaderMaterial = null
	for thing: Sprite2D in lying(root):
		var stays: bool = thing.is_in_group(ON_FLOOR)
		if stays and kept_on == null:
			kept_on = _on_floor_material(ground.texture, Vector2(tiles.size))
		tiles.add(thing, base * to_floor * _in(thing, root), kept_on if stays else null)
	for shade: Polygon2D in shades(root):
		tiles.add(shade, base * to_floor * _in(shade, root))
	var piece := root as Node2D
	tiles.box = (piece.transform if piece != null else Transform2D.IDENTITY) * _in(ground, root) * rect
	root.add_child(tiles)
	_pending.append(tiles)
	_dress_if_seen(tiles)
	return tiles


## The world shown is `picture`: every bare floor in it wears its art (the class doc). Every frame, once
## the camera is placed and before anything draws.
func see(picture: Rect2) -> void:
	_picture = picture
	for i in _pending.size():
		if is_instance_valid(_pending[i]):
			_dress_if_seen(_pending[i])


func _dress_if_seen(tiles: FloorTilesScript) -> void:
	if tiles.is_bare() and (not _picture.has_area() or tiles.box.intersects(_picture, true)):
		tiles.wear(LET_GO_META)


## Show each bake whose last tile was drawn since it was laid (its floor shows the bake and the
## layers in it are hidden), then lay the next `tiles_a_frame` tiles, of the floors nearest the
## picture's middle first. Every frame; nothing is made with no bake pending.
## `drawn` is the frames drawn so far (the engine's; a test hands its own).
func step(drawn: int = Engine.get_frames_drawn()) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		if not is_instance_valid(_pending[i]):
			_pending.remove_at(i)
			continue
		var tiles: FloorTilesScript = _pending[i]
		if tiles.is_all_laid() and drawn > tiles.last_laid_at and tiles.is_inside_tree():
			show_bake(tiles)
			_pending.remove_at(i)
	for k in tiles_a_frame:
		var next: FloorTilesScript = _nearest_unlaid()
		if next == null:
			return
		if next.viewport == null:
			next.take(_kept_viewport(next.size))
		next.lay_next(drawn)


## The bake in the tree with tiles left to lay whose floor is nearest the picture's middle (null: none).
func _nearest_unlaid() -> FloorTilesScript:
	var middle: Vector2 = _picture.get_center()
	var best: FloorTilesScript = null
	var best_distance: float = INF
	for tiles in _pending:
		if tiles.is_all_laid() or not tiles.is_inside_tree():
			continue
		var distance: float = (middle.clamp(tiles.box.position, tiles.box.end) - middle).length_squared()
		if distance < best_distance:
			best = tiles
			best_distance = distance
	return best


## How many bakes are not shown yet (for tests and the benchmarks).
func pending_count() -> int:
	return _pending.size()


## Show the bake `tiles` (`bake`'s, every tile laid) on its layout's floor in place of the layers.
func show_bake(tiles: FloorTilesScript) -> void:
	var root: Node = tiles.get_parent()
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D if root != null else null
	if ground == null:
		return
	if keep_layers:
		tiles.wear(LET_GO_META)
	for layer: Sprite2D in _stack(root):
		if not layer.visible:
			continue
		layer.visible = false
		layer.set_meta(HIDDEN_META, true)
		if not keep_layers and (not _from_file(layer.texture) or layer.has_meta(LET_GO_META)):
			layer.texture = null
	if keep_layers or _from_file(ground.texture):
		ground.set_meta(KEPT_META, ground.texture)
	_show_holders(root, false)
	# On a node of its own, the floor's first child: the floor itself keeps its transform (its children
	# are the room's holes, mote lines and wall art) and draws nothing more.
	var shows: Sprite2D = tiles.shown(ground, shown_material())
	shows.name = SHOWN
	ground.add_child(shows)
	ground.move_child(shows, 0)
	ground.texture = null
	tiles.rest()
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
## is freed and its viewport taken out of the tree and kept for a later floor (`_keep`), and its floor is
## as it was laid, the layers and the shades shown again.
## A layer whose art came from a file has it back; one drawn at run time (a mirrored piece's) or put on
## for the bake (`LET_GO_META`, an unmirrored piece's) was let go when the bake showed, so it draws
## nothing until it is drawn or put on again (off the picture: `GroundLayout.keep_near`). True when the floor has its art back, so a `bake` alone shows it
## again; false when it must be drawn or put on again first (one let go before its bake showed too, its layers
## still bare); and false with nothing to let go.
func release(root: Node) -> bool:
	var tiles := root.get_node_or_null(NodePath(BAKE)) as FloorTilesScript if root != null else null
	if tiles == null:
		return false
	_pending.erase(tiles)
	var bare: bool = tiles.is_bare()
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D
	# The sprite showing it goes first (`_restore`), then the viewport out of the tree, kept.
	if ground != null:
		_restore(root, ground)
	root.remove_child(tiles)
	var target: SubViewport = tiles.let_go()
	if target != null:
		_keep(target)
	tiles.queue_free()
	if ground == null:
		return false
	released += 1
	return ground.texture != null and not bare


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
	for layer: Sprite2D in _stack(root):
		if layer.has_meta(HIDDEN_META):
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
	return root != null and root.has_node(_shown_path)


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
			if thing == null or not thing.visible or not _plain(thing, true) or thing.material != null or thing.get_child_count() > 0 or thing.top_level:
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


## The floor's layers baked with it, in the order drawn (`_stack`): the shown ones that wear a texture
## or whose art is among `pictures` (`bake`'s).
static func layers(root: Node, pictures: Dictionary = {}) -> Array[Sprite2D]:
	var found: Array[Sprite2D] = []
	for layer: Sprite2D in _stack(root):
		if layer.visible and (layer.texture != null or pictures.has(root.get_path_to(layer))) and _plain(layer):
			found.append(layer)
	return found


## `root`'s floor's layers there are, in the order drawn: its 2x art, its rock face, then its glow.
static func _stack(root: Node) -> Array[Sprite2D]:
	var found: Array[Sprite2D] = []
	var ground := root.get_node_or_null(NodePath(FLOOR)) as Sprite2D
	if ground == null:
		return found
	for layer: Node in [ground.get_node_or_null(NodePath(DETAIL)), ground.find_child(String(UNDERSIDE), true, false), ground.get_node_or_null(NodePath(GLOW))]:
		if layer is Sprite2D:
			found.append(layer as Sprite2D)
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


## The material of a copy drawn only where the floor `ground` is, in a bake `size` pixels big.
static func _on_floor_material(ground: Texture2D, size: Vector2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ON_FLOOR_SHADER
	material.set_shader_parameter(&"ground", ground)
	material.set_shader_parameter(&"size", size)
	return material


static func shown_material() -> ShaderMaterial:
	if _shown_material == null:
		_shown_material = ShaderMaterial.new()
		_shown_material.shader = LIT_SHADER
	return _shown_material


## Whether the spells' light lies on the baked floors (`SpellGlow`; off costs a floor nothing).
static func light_floors(on: bool) -> void:
	shown_material().set_shader_parameter(&"floor_lit", on)


static func glow_material() -> ShaderMaterial:
	if _glow_material == null:
		_glow_material = ShaderMaterial.new()
		_glow_material.shader = SHADER
		_glow_material.set_shader_parameter(&"glow", true)
	return _glow_material


## A viewport of `size` for a bake: one kept of that size (the newest), else a new one.
func _kept_viewport(size: Vector2i) -> SubViewport:
	for at in range(_pool.size() - 1, -1, -1):
		var kept: SubViewport = _pool[at]
		if not is_instance_valid(kept):
			_pool.remove_at(at)
		elif kept.size == size:
			_pool.remove_at(at)
			reused += 1
			return kept
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	return viewport


## `viewport`, let go and out of the tree, kept for a later bake (its copies freed: one not yet shown
## still holds them), the oldest kept freed past POOL_BYTES. One larger than that alone is freed at once,
## and puts none of the others out.
func _keep(viewport: SubViewport) -> void:
	FloorTilesScript.empty(viewport)
	if FloorTilesScript.bytes_of(viewport) > POOL_BYTES:
		viewport.queue_free()
		return
	_pool.append(viewport)
	while kept_bytes() > POOL_BYTES:
		var oldest: SubViewport = _pool.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


## The bytes of the targets kept.
func kept_bytes() -> int:
	var total: int = 0
	for viewport in _pool:
		if is_instance_valid(viewport):
			total += FloorTilesScript.bytes_of(viewport)
	return total


## A sprite drawn as a plain texture: no frames, region, flip or skew (its material is `bakeable`'s
## to judge; its children are drawn on their own).
## `may_be_cut`: it may show a part of its picture, no more than there is of it (past it the picture would repeat).
static func _plain(sprite: Sprite2D, may_be_cut: bool = false) -> bool:
	var whole: bool = not sprite.region_enabled
	if not whole and may_be_cut and sprite.texture != null:
		whole = Rect2(Vector2.ZERO, sprite.texture.get_size()).encloses(sprite.region_rect)
	return whole and sprite.hframes == 1 and sprite.vframes == 1 \
		and not sprite.flip_h and not sprite.flip_v and sprite.skew == 0.0


## `node`'s transform from `root` (its layout root; not in the tree yet when it is baked).
static func _in(node: Node, root: Node) -> Transform2D:
	var xf := Transform2D.IDENTITY
	var at: Node = node
	while at != null and at != root:
		if at is Node2D:
			xf = (at as Node2D).transform * xf
		at = at.get_parent()
	return xf

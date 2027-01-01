extends Node
## The ground drawn when a room is laid out (connected biomes CB4, docs/milestones/connected-biomes.md,
## decision 6): Feel's part that hears each `room_built` (Flow, whenever it lays a room out) and, for a
## room whose `RoomBase.ground_shape` names its shape, draws its ground again from that shape as the
## room is placed (mirrored or not: the layout's `GroundShape.MIRROR_META`) and puts it on the
## layout's `Floor` before it is shown (`GroundShape.apply`). A room with no shape named (the hub)
## keeps its baked art. View only: it changes no node the simulation reads (the walls' and holes'
## bodies stay the layout's).
##
## Only a mirrored piece is drawn: an unmirrored one keeps its baked art, which is what the drawing
## would put on screen (tests/gameplay/feel/test_ground_drawing.gd holds every room's drawing to its
## baked art, pixel for pixel, and its imported textures to the drawn ones as shown, rims and drips
## alike), so drawing it again was a whole room's work at the run's start for nothing (#972: about
## a third of a biome's pieces: 1.95 s of its ground became 1.20 s on the web, one seed).
##
## No load stall: the native module draws a crypt room in a few tens of milliseconds on the module's
## threads (`GroundKernel.draw`); `last_usec` holds how long the last `lay` took, drawing and
## textures together (a test's, tests/gameplay/feel/test_ground_layout.gd reports it). And a biome's pieces are
## not all drawn as they are laid (open world OW10, "No hitch"): a piece's drawing is handed to
## `later` (`laid_looks.gd`), which draws the pieces in or near the picture before the frame is shown
## and the others nearest first over the frames after (a run's start: 4.2 s at 20 to 28 rooms, the
## ground 1.4 s of it). Its other art is put at once (`mirrored_art.gd`: cheap, and its layout's
## editor nodes are stripped right after `room_built`).
##
## **Drawn once a template and mirroring:** the drawing is a function of the template and its
## mirroring alone (`GroundShape`), so it is kept (`drawings`, `ground_drawings.gd`: up to its
## `KEEP_BYTES`, the least used let go) and a piece laid again the same way puts the kept drawing on,
## drawing nothing (OW10: "laying a template again draws nothing"; the walkways, laid many times a
## biome, and every piece of a run played again).
##
## **Drawn ahead** (the crossing task of 2026-12-11): each mirrored piece a world announces is named
## to `later`'s look-ahead (`LaidLooks.ahead`), which starts its drawing on a worker thread once a
## wizard comes within a little more than the laying distance (`prepare`), and a waiting piece's job
## is done in `later`'s second pass only once its drawing is ready (`_drawing_ready`: started there if
## not yet). So the game's thread mostly only begins the bake of a kept drawing (`floor_bake.gd`) and a
## crossing no longer draws a whole piece in one frame. A piece the picture reaches is still drawn at
## once, waiting for the rest of its drawing if it is under way (`GroundDrawings.take`).

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const GlareScript := preload("res://gameplay/feel/ground/ground_glare.gd")
const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const FloorTilesScript := preload("res://gameplay/feel/ground/floor_tiles.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const DrawingsScript := preload("res://gameplay/feel/ground/ground_drawings.gd")
const ArtScript := preload("res://gameplay/feel/ground/ground_art.gd")

const ROOM_FOLDER: StringName = &"rooms"
const FLOOR: StringName = &"Floor"
## How far past the picture (world px, each way) a piece's bake is baked again, and how far past it
## (farther, so a piece on the edge does not come and go) it is let go (`keep_near`). Flow lays the
## pieces within `LaidLooks.LAY_REACH` (1344) of a wizard, so a margin near that would let nothing go.
## 512 px is over five seconds of a wizard's walk (90 px/s) and half a second of a dash (about
## `LaidLooks.AHEAD` a second), against a few hundred ms at most for a piece's drawing on a worker
## thread and a frame a tile for its bake (three on the middle, twelve the largest piece); a floor the
## picture reaches sooner shows its layers (`FloorBake.see`).
const RETURN_MARGIN: float = 512.0
## As near is what a piece shows past its floor (a wall's light) when it brings it back by itself: less than what keeps
## the piece (RETURN_MARGIN), so one on that edge does not come and go either.
const SHOWN_MARGIN: float = 384.0
const RELEASE_MARGIN: float = 768.0
## The pieces are asked in this many frames' turns while the picture moves less than PICTURE_STEP px from where all
## were asked: far less than the margins, so each is asked long before it could show.
const PIECE_TURNS: int = 8
const PICTURE_STEP: float = 64.0
## A piece's bake: kept (laid or shown), let go, or coming back (its job handed to `later`).
const PIECE_KEPT: int = 0
const PIECE_LET_GO: int = 1
const PIECE_COMING: int = 2

## The bus and the registry (Feel's; null in a test that lays a layout itself).
var events: EventsScript = null
var registry: RegistryScript = null
## Whether the native module draws when it is loaded (off: the GDScript, for tests).
var native: bool = true
## How many rooms' grounds were drawn, and how long the last `lay` took (drawing and textures), in µs.
var drawn: int = 0
var last_usec: int = 0
## Each laid floor baked into one texture once drawn (`floor_bake.gd`).
var bake: FloorBakeScript = FloorBakeScript.new()
## Where a piece's drawing waits for its frame (Feel's; null: drawn as it is laid).
var later: LaidLooksScript = null
## How many drawings were put on from the kept ones, drawing nothing.
var reused: int = 0
## The drawings kept and drawn ahead, by template and mirroring (`_key`).
var drawings: DrawingsScript = DrawingsScript.new()
## An unmirrored piece's ground art, loaded only near a view (`ground_art.gd`).
var art: ArtScript = ArtScript.new()
## How bright the ground is by place, for the marks on it (`ground_glare.gd`; null: no registry).
var glare: GlareScript = null
## The baked pieces kept near the picture (`keep_near`): each layout root, its room (null: none in the
## registry), the box in the world of all it shows (`shown_box`), its floor's (`box_of`) and its state (`PIECE_*`), by the
## same index.
var _pieces: Array[Node] = []
var _piece_rooms: Array[RoomBase] = []
var _piece_boxes: Array[Rect2] = []
var _piece_floors: Array[Rect2] = []
var _piece_state: PackedByteArray = PackedByteArray()
## The picture every piece was last asked for, and whose turn it is (`PIECE_TURNS`).
var _asked_for: Rect2 = Rect2()
var _turn: int = 0
## This world's mirrored pieces by drawing (`_key`): each piece's box in the world by its number, so a
## drawing is ranked by its nearest piece (`_rank_of`).
var _pieces_of: Dictionary = {}
## This world's pieces by their ground art's key (`GroundArt.key_of`): each piece's box by its number,
## so the art of the nearest piece loads first (`_art_rank_of`).
var _art_pieces_of: Dictionary = {}


func _ready() -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		# A piece laid again round the players is a new layout, drawn again from the drawings kept
		# by template and mirroring (open-world OW10a).
		ViewLater.hear(events.piece_laid, _on_piece_laid)
	drawings.rank_of = _rank_of
	art.registry = registry
	art.rank_of = _art_rank_of
	if registry != null:
		glare = GlareScript.new(registry)


## The bakes drawn since they were laid are shown, and the drawings drawn ahead that are done kept
## (view only; nothing is made a frame).
func _process(_delta: float) -> void:
	# Behind a new world's loading screen the looks spend more a frame (`world_settle.gd`), the bakes too.
	var settling: bool = later != null and later.budget_usec > LaidLooksScript.BUDGET_USEC
	bake.tiles_a_frame = FloorBakeScript.TILES_SETTLING if settling else FloorBakeScript.TILES_A_FRAME
	bake.step()
	drawings.step()
	art.step()
	art.let_go_of_gone()
	if glare != null:
		glare.step()


## A room built (a new world's first: the last world's pieces forgotten), laid as a piece is.
func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		_pieces_of.clear()
		_art_pieces_of.clear()
		LaidPlaces.forget()
		if glare != null:
			glare.forget()
	_on_piece_laid(room_id, number, layout_root)


## Every piece of a biome too (connected biomes CB3), each drawn on its own layout; a mirrored
## piece's other art is put where its mirror image stands first (`mirrored_art.gd`), so it lies
## over its mirrored walls and floor. Then its floor is baked, drawn or not (`floor_bake.gd`).
## A piece that is drawn is drawn and baked as `later` reaches it (`_lay_later`).
func _on_piece_laid(room_id: StringName, number: int, layout_root: Node) -> void:
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	LaidPlaces.lay(number, room, layout_root)
	if glare != null:
		glare.lay(number, room, layout_root as Node2D)
	MirroredArtScript.place(layout_root)
	share_decals(layout_root, LaidPlaces.of_piece(number))
	if room == null or not drawn_again(room, layout_root):
		_lay_art(room, number, layout_root)
	elif later == null:
		var shown: Dictionary = ArtScript.paths_of(layout_root, true, true)
		_lay_later(room, layout_root, _art_key(shown, number, shown_box(layout_root)), shown)
	else:
		var mirror: Vector2i = layout_root.get_meta(ShapeScript.MIRROR_META, Vector2i.ZERO)
		var key: String = _key(room, mirror)
		var box: Rect2 = shown_box(layout_root)
		if not _pieces_of.has(key):
			_pieces_of[key] = {}
		(_pieces_of[key] as Dictionary)[number] = box
		var near: Dictionary = ArtScript.paths_of(layout_root, true, true)
		var near_key: String = _art_key(near, number, box)
		later.ahead(number, box, _prepare_mirrored.bind(room, mirror, key, near_key, near))
		later.want(box, _lay_later.bind(room, layout_root, near_key, near), _mirrored_ready.bind(room, mirror, key, near_key, near))


## The key of art `paths` ("": none), piece `number` in `box` counted among those that show it.
func _art_key(paths: Dictionary, number: int, box: Rect2) -> String:
	if paths.is_empty():
		return ""
	art.registry = registry
	var key: String = ArtScript.key_of(paths)
	if not _art_pieces_of.has(key):
		_art_pieces_of[key] = {}
	(_art_pieces_of[key] as Dictionary)[number] = box
	return key


## `prepare`, and the near pictures it shows.
func _prepare_mirrored(room: RoomBase, mirror: Vector2i, key: String, near_key: String, near: Dictionary) -> void:
	art.prepare(near_key, near)
	prepare(room, mirror, key)


func _mirrored_ready(room: RoomBase, mirror: Vector2i, key: String, near_key: String, near: Dictionary) -> bool:
	var pictures: bool = art.is_ready(near_key, near)
	return _drawing_ready(room, mirror, key) and pictures


## The near pictures of a mirrored piece put on, loaded now if they are not here yet.
func _wear_near(root: Node, near_key: String, near: Dictionary) -> void:
	if not near.is_empty():
		art.put_on_near(root, art.take(near_key, near), near)


## An unmirrored piece (its art is its template's): its layers' art put on and its floor baked. Art
## named by path (`GroundArt`) is loaded ahead as the look-ahead reaches the piece and baked by a job
## once loaded (`_art_later`); with no `later` (a test), at once.
func _lay_art(room: RoomBase, number: int, root: Node) -> void:
	var paths: Dictionary = ArtScript.paths_of(root)
	if paths.is_empty():
		_baked(room, root, bake.bake(root))
		return
	art.registry = registry
	if later == null:
		_art_later(room, root, ArtScript.key_of(paths), paths)
		return
	var box: Rect2 = shown_box(root)
	var key: String = _art_key(paths, number, box)
	later.ahead(number, box, art.prepare.bind(key, paths))
	later.want(box, _art_later.bind(room, root, key, paths), art.is_ready.bind(key, paths))


## A piece's floor baked of its art as `later` reaches it (loaded, or the picture reaches it; gone by
## then: nothing).
func _art_later(room: RoomBase, root: Variant, key: String, paths: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_baked(room, root as Node, _bake_art(root as Node, key, paths))


## `root`'s floor baked of the art its layers name, which they do not wear till the picture shows them
## (`FloorBake.bake`); not baked, they wear it. The bake (null: none).
func _bake_art(root: Node, key: String, paths: Dictionary) -> FloorTilesScript:
	var tiles: FloorTilesScript = bake.bake(root, art.put_on_bare(root, key, paths, FloorBakeScript.LET_GO_META))
	if tiles == null:
		art.put_on(root, key, paths, FloorBakeScript.LET_GO_META)
	return tiles


## Ground art `key`'s rank (`GroundArt.rank_of`): its nearest piece's distance squared from the nearest
## wizard as the look-ahead last saw them (INF: no piece).
func _art_rank_of(key: String) -> float:
	if later == null or not _art_pieces_of.has(key):
		return INF
	var nearest: float = INF
	var pieces: Dictionary = _art_pieces_of[key]
	for number: int in pieces:
		nearest = minf(nearest, later.distance_squared(pieces[number] as Rect2))
	return nearest


## A laid piece's decals (rubble, skulls, a sarcophagus: plain sprites of its layout drawn among the
## bodies) drawn from the shared page of `place`, where it is laid (core/base/texture_page.gd, "The
## shared pages"; the drawing audit's follow-up, 2026-12-14), so they batch with the bodies and props beside them. The same pixels
## in the same rect. Left as they are: the `Floor` (baked), a sprite with a material (a shader may read
## its UVs), a region of its picture or its picture repeated, and art on no shared page. Returns how
## many were changed.
static func share_decals(layout_root: Node, place: StringName = TexturePage.ANYWHERE) -> int:
	var changed: int = 0
	var stack: Array[Node] = [layout_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child: Node in node.get_children():
			if child.name != &"Floor" or node != layout_root:
				stack.append(child)
		var sprite := node as Sprite2D
		if sprite == null or sprite.material != null or sprite.use_parent_material or sprite.region_enabled or not TexturePage.is_shared(sprite.texture):
			continue
		# Drawn nearest (the project's default) and not repeated, its own or its parent's: a region of
		# a page drawn so reads only its own pixels.
		if sprite.texture_repeat != CanvasItem.TEXTURE_REPEAT_DISABLED and sprite.texture_repeat != CanvasItem.TEXTURE_REPEAT_PARENT_NODE:
			continue
		if sprite.texture_repeat == CanvasItem.TEXTURE_REPEAT_PARENT_NODE and _repeats(sprite):
			continue
		if not _nearest(sprite):
			continue
		var region: Texture2D = TexturePage.shared_of(sprite.texture, place)
		if region != sprite.texture:
			sprite.texture = region
			changed += 1
	return changed


## Whether `item` is drawn with nearest filtering, its own or inherited (the project's default).
static func _nearest(item: CanvasItem) -> bool:
	var at: Node = item
	while at is CanvasItem:
		var filter: CanvasItem.TextureFilter = (at as CanvasItem).texture_filter
		if filter != CanvasItem.TEXTURE_FILTER_PARENT_NODE:
			return filter == CanvasItem.TEXTURE_FILTER_NEAREST
		at = at.get_parent()
	return true


## Whether `item` inherits a repeated texture from a canvas item above it.
static func _repeats(item: CanvasItem) -> bool:
	var at: Node = item.get_parent()
	while at is CanvasItem:
		var repeat: CanvasItem.TextureRepeat = (at as CanvasItem).texture_repeat
		if repeat != CanvasItem.TEXTURE_REPEAT_PARENT_NODE:
			return repeat != CanvasItem.TEXTURE_REPEAT_DISABLED
		at = at.get_parent()
	return false


## Start drawing `room`'s ground mirrored by `mirror` (its `_key` `key`) on a worker thread, unless it
## is kept or under way (the look-ahead's, `LaidLooks.ahead`). True when it was started.
func prepare(room: RoomBase, mirror: Vector2i, key: String) -> bool:
	if drawings.is_known(key):
		drawings.touch(key)
		return false
	if drawings.was_dropped(key) or not drawings.can_prepare():
		return false
	return drawings.prepare(key, _spec(room, mirror))


## Drawing `key`'s rank (`GroundDrawings.rank_of`): its nearest piece's distance squared from the
## nearest wizard as the look-ahead last saw them (`LaidLooks.distance_squared`; INF: no piece).
func _rank_of(key: String) -> float:
	if later == null:
		return 0.0
	var nearest: float = INF
	if not _pieces_of.has(key):
		return nearest
	var pieces: Dictionary = _pieces_of[key]
	for number: int in pieces:
		nearest = minf(nearest, later.distance_squared(pieces[number] as Rect2))
	return nearest


## True when a waiting piece's drawing is kept or cannot be drawn ahead (no module or threads, or drawn
## ahead once and let go: it is then drawn as it is laid); false while it is drawn ahead, which this
## starts when it is not under way.
func _drawing_ready(room: RoomBase, mirror: Vector2i, key: String) -> bool:
	if drawings.is_kept(key):
		return true
	if drawings.is_known(key):
		return false
	return not prepare(room, mirror, key)


## Draw `layout_root` as `later` reaches it and bake its floor (gone by then: nothing).
func _lay_later(room: RoomBase, layout_root: Variant, near_key: String = "", near: Dictionary = {}) -> void:
	if not is_instance_valid(layout_root):
		return
	_wear_near(layout_root as Node, near_key, near)
	_baked(room, layout_root as Node, _bake_drawn(room, layout_root as Node))


## `root`'s ground drawn (`lay`; `floor_only`) and its floor baked of the drawing, whose big layers its
## floor does not wear till the picture shows them (`FloorBake.bake`); not baked, it wears them. The
## bake (null: none).
func _bake_drawn(room: RoomBase, root: Node, floor_only: bool = false) -> FloorTilesScript:
	var spec: Dictionary = _spec_on(room, root)
	if spec.is_empty():
		# Not drawn (its shape spec empty): its template's art, as an unmirrored piece wears it.
		if not floor_only:
			ArtScript.wear_now(root, registry)
		return bake.bake(root)
	var drawing: Dictionary = _drawing(room, root, spec)
	_put_on(root, drawing, spec, floor_only, true)
	var tiles: FloorTilesScript = bake.bake(root, ShapeScript.pictures(root, _floor_of(root), drawing))
	if tiles == null:
		_put_on(root, drawing, spec, true)
	return tiles


## Keep the bakes of the pieces near `picture` (the world shown, every view's box round; Feel's, once a
## drawn frame, before `later` steps) and let the far ones go (`FloorBake.release`; the owner's choice
## of 2026-12-13, "cut it": a bake is a render target with its depth buffer, and the open world keeps
## some fifty pieces laid round a wizard, about 240 MB of video memory, two or three of them seen):
##
## - a piece whose floor is beyond `RELEASE_MARGIN` of the picture, and all it shows beyond `RETURN_MARGIN` (`is_far`), lets its bake go, and a mirrored piece its drawn
##   floor with it (an unmirrored one keeps its art, loaded from a file: its floor is as it was laid);
## - one let go whose floor comes within `RETURN_MARGIN`, or what it shows within `SHOWN_MARGIN` (`is_near`; nearer, so a piece on the edge does not come and go)
##   is baked again as a job handed to `later`, of its art or of its drawing (loaded, or drawn on a
##   worker thread, meanwhile), as when it was first laid: a tile a frame, the nearest floors first
##   (`FloorBake.step`), a margin ahead of any view.
##
## So a bake is made again exactly as it was first made, from the same drawing (the same pixels; its
## key's), and a view never sees the floor without it (`FloorBake.see`). No picture (none yet, or a
## test's): all kept.
## Nothing is made a frame. Every piece is asked as the picture has moved PICTURE_STEP (a jump among it), a share of
## them a frame between (`PIECE_TURNS`: one just baked far off, one freed).
func keep_near(picture: Rect2) -> void:
	if not picture.has_area():
		return
	bake.see(picture)
	_turn = (_turn + 1) % PIECE_TURNS
	var all: bool = not _asked_for.has_area() or not _asked_for.grow(PICTURE_STEP).encloses(picture) or not picture.grow(PICTURE_STEP).encloses(_asked_for)
	if all:
		_asked_for = picture
	for at in range(_pieces.size() - 1, -1, -1):
		if not all and at % PIECE_TURNS != _turn:
			continue
		var root: Node = _pieces[at]
		if not is_instance_valid(root):
			_forget_piece(at)
			continue
		if not root.is_inside_tree():
			# Out of the tree for now (it draws nothing): kept as it is until it is back.
			continue
		var box: Rect2 = _piece_boxes[at]
		match _piece_state[at]:
			PIECE_KEPT:
				# Only a bake shown: one still waiting to be drawn holds the floor's drawn layers too.
				if is_far(_piece_floors[at], box, picture) and FloorBakeScript.is_baked(root) and _can_lay_again(at):
					bake.release(root)
					# The art loaded for it goes too, the walls' (drawn live, never baked) among it; put on
					# again as the piece comes back (`_art_again`).
					art.let_go(root, FloorBakeScript.LET_GO_META)
					_piece_state[at] = PIECE_LET_GO
			PIECE_LET_GO:
				if is_near(_piece_floors[at], box, picture):
					_bake_again(at)


## Whether a piece whose floor's box is `floor_box`, and that of all it shows (`shown_box`) `shown`, lets its bake go
## with `picture` on screen: the floor past RELEASE_MARGIN of it, for the bake is the floor's memory (2026-12-28: by all
## it shows, a crypt held 7 MB more, 47 at the worst), and nothing it shows within RETURN_MARGIN.
static func is_far(floor_box: Rect2, shown: Rect2, picture: Rect2) -> bool:
	return not floor_box.intersects(picture.grow(RELEASE_MARGIN)) and not shown.intersects(picture.grow(RETURN_MARGIN))


## Whether a piece let go is brought back with `picture` on screen (`is_far`'s boxes): never one `is_far` would let go
## within 128 px of it.
static func is_near(floor_box: Rect2, shown: Rect2, picture: Rect2) -> bool:
	return floor_box.intersects(picture.grow(RETURN_MARGIN)) or shown.intersects(picture.grow(SHOWN_MARGIN))


## The layout roots of the baked pieces kept near the picture (the developer's view's `ground` and
## `bakes` parts, `feel_dev_parts.gd`), each still in the tree.
func laid_roots() -> Array[Node]:
	var out: Array[Node] = []
	for root in _pieces:
		if is_instance_valid(root) and root.is_inside_tree():
			out.append(root)
	return out


## How many pieces' bakes are let go now (for tests and the benchmarks).
func let_go() -> int:
	var count: int = 0
	for state: int in _piece_state:
		if state != PIECE_KEPT:
			count += 1
	return count


## A piece's bake begun (`tiles`; null: none, nothing to keep): it is kept near the picture from now
## on (`keep_near`).
func _baked(room: RoomBase, root: Node, tiles: FloorTilesScript) -> void:
	if tiles == null or _pieces.has(root):
		return
	_pieces.append(root)
	_piece_rooms.append(room)
	_piece_boxes.append(shown_box(root))
	_piece_floors.append(box_of(root))
	_piece_state.append(PIECE_KEPT)


## Whether piece `at`'s floor can be put back once its bake is let go: its art kept (loaded from a
## file) or drawn again from its room's shape.
func _can_lay_again(at: int) -> bool:
	var root: Node = _pieces[at]
	var room: RoomBase = _piece_rooms[at]
	return FloorBakeScript.keeps_art(root) or (room != null and drawn_again(room, root))


## Piece `at` baked again: with its art kept, at once; drawn again first, as a job for `later` (its
## drawing started now on a worker thread) or at once without one.
func _bake_again(at: int) -> void:
	var root: Node = _pieces[at]
	var room: RoomBase = _piece_rooms[at]
	if room == null or not drawn_again(room, root):
		var paths: Dictionary = ArtScript.paths_of(root)
		if paths.is_empty():
			bake.bake(root)
			_piece_state[at] = PIECE_KEPT
			return
		# Its art let go with its bake: loaded again (kept here mostly) and put on first, as when laid.
		_piece_state[at] = PIECE_COMING
		var key: String = ArtScript.key_of(paths)
		if later == null:
			_art_again(root, key, paths)
			return
		art.prepare(key, paths)
		later.want(_piece_boxes[at], _art_again.bind(root, key, paths), art.is_ready.bind(key, paths))
		return
	_piece_state[at] = PIECE_COMING
	var near: Dictionary = ArtScript.paths_of(root, true, true)
	var near_key: String = ArtScript.key_of(near)
	if later == null:
		_lay_again(root, near_key, near)
		return
	var mirror: Vector2i = root.get_meta(ShapeScript.MIRROR_META, Vector2i.ZERO)
	var key: String = _key(room, mirror)
	_prepare_mirrored(room, mirror, key, near_key, near)
	later.want(_piece_boxes[at], _lay_again.bind(root, near_key, near), _mirrored_ready.bind(room, mirror, key, near_key, near))


## A let-go unmirrored piece's floor baked again of its art (as `later` reaches it; gone or kept again by
## then: nothing).
func _art_again(root: Variant, key: String, paths: Dictionary) -> void:
	var at: int = _coming(root)
	if at >= 0:
		_kept_again(at, _bake_art(root as Node, key, paths))


## A let-go mirrored piece's floor drawn and baked again (as `later` reaches it; gone or kept again by
## then: nothing).
func _lay_again(root: Variant, near_key: String, near: Dictionary) -> void:
	var at: int = _coming(root)
	if at >= 0:
		_wear_near(root as Node, near_key, near)
		_kept_again(at, _bake_drawn(_piece_rooms[at], root as Node, true))


## The index of the piece `root` whose bake is on its way back; -1 for none, or one gone.
func _coming(root: Variant) -> int:
	var at: int = _pieces.find(root) if is_instance_valid(root) else -1
	return at if at >= 0 and _piece_state[at] == PIECE_COMING else -1


## Piece `at`'s bake begun again (`tiles`; null: not bakeable now, so its layers draw it, as an unbaked
## floor does, and it is no longer kept near).
func _kept_again(at: int, tiles: FloorTilesScript) -> void:
	if tiles == null:
		_forget_piece(at)
	else:
		_piece_state[at] = PIECE_KEPT


func _forget_piece(at: int) -> void:
	_pieces.remove_at(at)
	_piece_rooms.remove_at(at)
	_piece_boxes.remove_at(at)
	_piece_floors.remove_at(at)
	_piece_state.remove_at(at)


## The world box of a piece's floor (its layout's place and its `Floor`'s rect; the place alone
## without one).
static func box_of(layout_root: Node) -> Rect2:
	var piece := layout_root as Node2D
	var at: Vector2 = piece.position if piece != null else Vector2.ZERO
	var ground := layout_root.get_node_or_null(NodePath(FLOOR)) as Sprite2D
	if ground == null or ground.texture == null:
		return Rect2(at, Vector2.ZERO)
	var rect: Rect2 = ground.get_rect()
	return Rect2(at + ground.position + rect.position, rect.size)


## The world box of all a piece's looks are drawn in by a job: its floor (`box_of`) and its near pictures,
## which reach past it (a wall's light, the wood behind a graveyard). A picture that shows only one of
## those shows the piece.
static func shown_box(layout_root: Node) -> Rect2:
	var box: Rect2 = box_of(layout_root)
	var piece := layout_root as Node2D
	var at: Transform2D = piece.transform if piece != null else Transform2D.IDENTITY
	return _with_near(layout_root, at, box)


static func _with_near(node: Node, at: Transform2D, box: Rect2) -> Rect2:
	for child: Node in node.get_children():
		var item := child as Node2D
		if item == null:
			continue
		var place: Transform2D = at * item.transform
		var sprite := item as Sprite2D
		if sprite != null and sprite.texture is NearPicture:
			box = box.merge(place * sprite.get_rect())
		box = _with_near(item, place, box)
	return box


## True when `lay` would draw `room`'s ground on `layout_root` (a shape named, a `Floor`, mirrored).
func drawn_again(room: RoomBase, layout_root: Node) -> bool:
	if room.ground_shape == null or layout_root == null or registry == null:
		return false
	if not (room.ground_shape.data is Dictionary) or not (layout_root.get_node_or_null(NodePath(FLOOR)) is Sprite2D):
		return false
	return layout_root.get_meta(ShapeScript.MIRROR_META, Vector2i.ZERO) != Vector2i.ZERO


## Draw `room`'s ground onto `layout_root`, its layout as built (nothing when the room names no shape,
## the layout has no `Floor` sprite, or it is not mirrored: its baked art is the drawing). True when it
## was drawn. `floor_only`: only the floor's layers, which a let-go bake took with it (`keep_near`).
func lay(room: RoomBase, layout_root: Node, floor_only: bool = false) -> bool:
	var began: int = Time.get_ticks_usec()
	var spec: Dictionary = _spec_on(room, layout_root)
	if spec.is_empty():
		return false
	_put_on(layout_root, _drawing(room, layout_root, spec), spec, floor_only)
	last_usec = Time.get_ticks_usec() - began
	return true


## The spec of `room`'s ground as `layout_root` shows it (empty: nothing to draw, `lay`).
func _spec_on(room: RoomBase, layout_root: Node) -> Dictionary:
	# An unmirrored room's baked art is what it would draw, so it stays (a mirrored one is drawn, by the
	# GDScript too without the native module, slowly: it has no other art).
	if not drawn_again(room, layout_root):
		return {}
	return _spec(room, layout_root.get_meta(ShapeScript.MIRROR_META, Vector2i.ZERO))


## The drawing of `spec` (`_spec_on`'s), kept or drawn now.
func _drawing(room: RoomBase, layout_root: Node, spec: Dictionary) -> Dictionary:
	var key: String = _key(room, layout_root.get_meta(ShapeScript.MIRROR_META, Vector2i.ZERO))
	if drawings.is_kept(key):
		reused += 1
	else:
		drawn += 1
	return drawings.take(key, spec, native)


## `drawing` (of `spec`) put on `layout_root`'s floor; `floor_only` is `lay`'s, `bare` is
## `GroundShape.apply_floor`'s.
func _put_on(layout_root: Node, drawing: Dictionary, spec: Dictionary, floor_only: bool, bare: bool = false) -> void:
	if floor_only:
		ShapeScript.apply_floor(_floor_of(layout_root), drawing, bare)
	else:
		ShapeScript.apply(_floor_of(layout_root), drawing, spec, bare)


static func _floor_of(layout_root: Node) -> Sprite2D:
	return layout_root.get_node(NodePath(FLOOR)) as Sprite2D


## Every kept drawing let go.
func forget_drawn() -> void:
	drawings.forget()


## `room`'s drawing's spec mirrored by `mirror` (empty: none).
func _spec(room: RoomBase, mirror: Vector2i) -> Dictionary:
	return ShapeScript.spec(room.ground_shape.data, room.scene, registry, mirror)


## The drawings' key: the template (its scene, which the drawing reads), its shape and the mirroring.
static func _key(room: RoomBase, mirror: Vector2i) -> String:
	return "%s|%s|%d,%d" % [room.id, room.scene.resource_path if room.scene != null else "", mirror.x, mirror.y]


## True when the drawing of `room` mirrored by `mirror` is kept (for tests).
func is_kept(room: RoomBase, mirror: Vector2i) -> bool:
	return drawings.is_kept(_key(room, mirror))

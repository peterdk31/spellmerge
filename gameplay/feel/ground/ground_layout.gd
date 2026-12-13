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
## threads (`GroundKernel.draw`); `last_usec` holds how long the last room took, drawing and
## textures together (tests/gameplay/feel/test_ground_layout.gd reports it). And a biome's pieces are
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
## not yet). So the game's thread mostly only puts a kept drawing on (its textures, a few ms) and a
## crossing no longer draws a whole piece in one frame. A piece the picture reaches is still drawn at
## once, waiting for the rest of its drawing if it is under way (`GroundDrawings.take`).

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const DrawingsScript := preload("res://gameplay/feel/ground/ground_drawings.gd")

const ROOM_FOLDER: StringName = &"rooms"
const FLOOR: StringName = &"Floor"

## The bus and the registry (Feel's; null in a test that lays a layout itself).
var events: EventsScript = null
var registry: RegistryScript = null
## Whether the native module draws when it is loaded (off: the GDScript, for tests).
var native: bool = true
## How many rooms' grounds were drawn, and how long the last took (drawing and textures), in µs.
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
## This world's mirrored pieces by drawing (`_key`): each piece's box in the world by its number, so a
## drawing is ranked by its nearest piece (`_rank_of`).
var _pieces_of: Dictionary = {}


func _ready() -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		# A piece laid again round the players is a new layout, drawn again from the drawings kept
		# by template and mirroring (open-world OW10a).
		ViewLater.hear(events.piece_laid, _on_piece_laid)
	drawings.rank_of = _rank_of


## The bakes drawn since they were laid are shown, and the drawings drawn ahead that are done kept
## (view only; nothing is made a frame).
func _process(_delta: float) -> void:
	bake.step()
	drawings.step()


## A room built (a new world's first: the last world's pieces forgotten), laid as a piece is.
func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		_pieces_of.clear()
	_on_piece_laid(room_id, number, layout_root)


## Every piece of a biome too (connected biomes CB3), each drawn on its own layout; a mirrored
## piece's other art is put where its mirror image stands first (`mirrored_art.gd`), so it lies
## over its mirrored walls and floor. Then its floor is baked, drawn or not (`floor_bake.gd`).
## A piece that is drawn is drawn and baked as `later` reaches it (`_lay_later`).
func _on_piece_laid(room_id: StringName, number: int, layout_root: Node) -> void:
	MirroredArtScript.place(layout_root)
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	if room == null or not drawn_again(room, layout_root):
		bake.bake(layout_root)
	elif later == null:
		_lay_later(room, layout_root)
	else:
		var mirror: Vector2i = layout_root.get_meta(ShapeScript.MIRROR_META, Vector2i.ZERO)
		var key: String = _key(room, mirror)
		var box: Rect2 = box_of(layout_root)
		if not _pieces_of.has(key):
			_pieces_of[key] = {}
		(_pieces_of[key] as Dictionary)[number] = box
		later.ahead(number, box, prepare.bind(room, mirror, key))
		later.want(box, _lay_later.bind(room, layout_root), _drawing_ready.bind(room, mirror, key))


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


## Draw and bake `layout_root` as `later` reaches it (gone by then: nothing).
func _lay_later(room: RoomBase, layout_root: Variant) -> void:
	if not is_instance_valid(layout_root):
		return
	lay(room, layout_root as Node)
	bake.bake(layout_root as Node)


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


## True when `lay` would draw `room`'s ground on `layout_root` (a shape named, a `Floor`, mirrored).
func drawn_again(room: RoomBase, layout_root: Node) -> bool:
	if room.ground_shape == null or layout_root == null or registry == null:
		return false
	if not (room.ground_shape.data is Dictionary) or not (layout_root.get_node_or_null(NodePath(FLOOR)) is Sprite2D):
		return false
	return layout_root.get_meta(ShapeScript.MIRROR_META, Vector2i.ZERO) != Vector2i.ZERO


## Draw `room`'s ground onto `layout_root`, its layout as built (nothing when the room names no shape,
## the layout has no `Floor` sprite, or it is not mirrored: its baked art is the drawing). True when it
## was drawn.
func lay(room: RoomBase, layout_root: Node) -> bool:
	# An unmirrored room's baked art is what it would draw, so it stays (a mirrored one is drawn, by the
	# GDScript too without the native module, slowly: it has no other art).
	if not drawn_again(room, layout_root):
		return false
	var ground := layout_root.get_node(NodePath(FLOOR)) as Sprite2D
	var began: int = Time.get_ticks_usec()
	var mirror: Vector2i = layout_root.get_meta(ShapeScript.MIRROR_META, Vector2i.ZERO)
	var spec: Dictionary = _spec(room, mirror)
	if spec.is_empty():
		return false
	var key: String = _key(room, mirror)
	if drawings.is_kept(key):
		reused += 1
	else:
		drawn += 1
	var art: Dictionary = drawings.take(key, spec, native)
	ShapeScript.apply(ground, art, spec)
	last_usec = Time.get_ticks_usec() - began
	return true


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

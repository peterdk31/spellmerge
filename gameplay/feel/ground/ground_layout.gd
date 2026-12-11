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
## mirroring alone (`GroundShape`), so it is kept (`_drawn`, up to `KEEP_BYTES`) and a piece laid again
## the same way puts the kept drawing on, drawing nothing (OW10: "laying a template again draws
## nothing"; the walkways, laid many times a biome, and every piece of a run played again).

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")

const ROOM_FOLDER: StringName = &"rooms"
const FLOOR: StringName = &"Floor"
## The most bytes of drawings kept (`_drawn`; a fight room's at 2x is about 17 MB, a walkway's a
## few hundred KB); a drawing bigger than half of it is not kept.
const KEEP_BYTES: int = 64 * 1024 * 1024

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
## How many drawings were put on from the kept ones (`_drawn`), drawing nothing.
var reused: int = 0
## The drawings kept, by template and mirroring (`_key`), the oldest first, and their bytes.
var _drawn: Dictionary = {}
var _drawn_bytes: int = 0


func _ready() -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		# A piece laid again round the players is a new layout, drawn again from the drawings kept
		# by template and mirroring (open-world OW10a).
		ViewLater.hear(events.piece_laid, _on_room_built)


## The bakes drawn since they were laid are shown (view only; nothing is made a frame).
func _process(_delta: float) -> void:
	bake.step()


## Every piece of a biome too (connected biomes CB3), each drawn on its own layout; a mirrored
## piece's other art is put where its mirror image stands first (`mirrored_art.gd`), so it lies
## over its mirrored walls and floor. Then its floor is baked, drawn or not (`floor_bake.gd`).
## A piece that is drawn is drawn and baked as `later` reaches it (`_lay_later`).
func _on_room_built(room_id: StringName, _room: int, layout_root: Node) -> void:
	MirroredArtScript.place(layout_root)
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	if room == null or not drawn_again(room, layout_root):
		bake.bake(layout_root)
	elif later == null:
		_lay_later(room, layout_root)
	else:
		later.want(box_of(layout_root), _lay_later.bind(room, layout_root))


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
	var spec: Dictionary = ShapeScript.spec(room.ground_shape.data, room.scene, registry, mirror)
	if spec.is_empty():
		return false
	var key: String = _key(room, mirror)
	var art: Dictionary = _drawn.get(key, {})
	if art.is_empty():
		art = ShapeScript.draw(spec, native)
		_keep(key, art)
		drawn += 1
	else:
		reused += 1
	ShapeScript.apply(ground, art, spec)
	last_usec = Time.get_ticks_usec() - began
	return true


## Every kept drawing let go.
func forget_drawn() -> void:
	_drawn.clear()
	_drawn_bytes = 0


## The drawings' key: the template (its scene, which the drawing reads), its shape and the mirroring.
static func _key(room: RoomBase, mirror: Vector2i) -> String:
	return "%s|%s|%d,%d" % [room.id, room.scene.resource_path if room.scene != null else "", mirror.x, mirror.y]


## True when the drawing of `room` mirrored by `mirror` is kept (for tests).
func is_kept(room: RoomBase, mirror: Vector2i) -> bool:
	return _drawn.has(_key(room, mirror))


## Keep `art` under `key`, the oldest let go past KEEP_BYTES (one bigger than half of it: not kept).
func _keep(key: String, art: Dictionary) -> void:
	var bytes: int = _bytes_of(art)
	if bytes > KEEP_BYTES / 2:
		return
	while _drawn_bytes + bytes > KEEP_BYTES and not _drawn.is_empty():
		var oldest: String = _drawn.keys()[0]
		_drawn_bytes -= _bytes_of(_drawn[oldest])
		_drawn.erase(oldest)
	_drawn[key] = art
	_drawn_bytes += bytes


## The bytes of a drawing's pictures (what keeping it holds).
static func _bytes_of(art: Dictionary) -> int:
	var bytes: int = 0
	for value: Variant in art.values():
		if value is PackedByteArray:
			bytes += (value as PackedByteArray).size()
	return bytes

extends RefCounted
## The rooms that name a low light (`RoomBase.shade_light`), as they are laid: each one's light, where its point
## lights burn, its box in the world, and its floor: a small picture of its cells, clear where there is none
## (its edge walls and its pits), on one page of all the rooms' (`page`), by which a shade ends where the floor
## does (lit_shades.gdshader). It also puts a `CastShade` at the foot of each sprite of a laid scene that says it
## casts one (`CastShade.GROUP`, `CastShade.CASTS`). View only; worked out as a room is laid, never a frame.

const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
## A cell of a floor's picture (px): the room grid's. The clear cells round each, so no two run into each other.
const CELL: float = 8.0
const EDGE: int = 1
const PAGE_WIDE: int = 1024
const PAGE_LEAST: int = 128


## A room's light as laid.
class LitRoom:
	extends RefCounted
	var number: int = 0
	var light: ShadeLight = null
	var box: Rect2 = Rect2()
	## Whether it is laid mirrored left and right.
	var across: bool = false
	## Its point lights in the world (none: its sky's).
	var points: PackedVector2Array = PackedVector2Array()
	## Its floor's place on the page (cells), its clear edge aside.
	var floor_at: Vector2i = Vector2i.ZERO
	var floor_size: Vector2i = Vector2i.ZERO
	## The rows of the shades thrown in it (lit_shades.gd's).
	var rows: PackedInt32Array = PackedInt32Array()

	## Where its lights stand for a thing at `foot`.
	func lights_for(foot: Vector2) -> PackedVector2Array:
		return points if not points.is_empty() else PackedVector2Array([light.sky_at(foot, box, across)])


## The rooms with a light, by number.
var rooms: Dictionary[int, LitRoom] = {}
## The floors' page, handed to the GPU as a room is laid (null: no room has a light).
var page: Image = null
var upload: TextureUpload = TextureUpload.new()
var _packer: PagePacker = PagePacker.new(PAGE_WIDE, 0)


## A new world: the last one's rooms forgotten.
func clear() -> void:
	rooms.clear()
	page = null
	_packer = PagePacker.new(PAGE_WIDE, 0)


## Piece `number`, a laying of `room` (`layout`, before it is shown). True when it has a light and was not laid before.
func lay(number: int, room: RoomBase, layout: Node2D) -> bool:
	if room == null or room.shade_light == null or layout == null:
		return false
	# Its scene's sprites and markers where its mirroring puts them (once, whoever asks first).
	MirroredArtScript.place(layout)
	_stand_shades(layout)
	if rooms.has(number):
		return false
	var lit := LitRoom.new()
	lit.number = number
	lit.light = room.shade_light
	lit.box = Rect2(layout.position, PieceShape.extent_of(layout))
	lit.across = PieceShape.mirror_of(layout) & PieceShape.MIRROR_X != 0
	for node: Node in _marked(layout, ShadeLight.GROUP):
		if lit.points.size() < ShadeLight.MOST:
			lit.points.append(layout.position + _place_in(layout, node as Node2D))
	_lay_floor(lit, layout)
	rooms[number] = lit
	return true


## The room with a light that `at` is in (null: none).
func room_at(at: Vector2) -> LitRoom:
	for number: int in rooms:
		if rooms[number].box.has_point(at):
			return rooms[number]
	return null


## The room's floor drawn on the page.
func _lay_floor(lit: LitRoom, layout: Node2D) -> void:
	lit.floor_size = Vector2i((lit.box.size / CELL).ceil())
	var spot: Vector3i = _packer.place(lit.floor_size + Vector2i.ONE * EDGE * 2)
	if spot.x != 0:
		# No room left on the page: its shades end at its box alone.
		push_warning("shade_rooms: no room left for the floor of piece %d" % lit.number)
		lit.floor_size = Vector2i.ZERO
		return
	lit.floor_at = Vector2i(spot.y, spot.z) + Vector2i.ONE * EDGE
	page = grown(page, Vector2i(PAGE_WIDE, _packer.height_of(0)), PAGE_LEAST, Image.FORMAT_R8)
	page.fill_rect(Rect2i(lit.floor_at, lit.floor_size), Color.WHITE)
	var whole := Rect2i(lit.floor_at, lit.floor_size)
	for gaps: Array[Rect2] in [PieceShape.laid_ground_walls(layout), PieceShape.laid_holes(layout)]:
		for gap: Rect2 in gaps:
			var from := Vector2i(((gap.position - lit.box.position) / CELL).round())
			var to := Vector2i(((gap.end - lit.box.position) / CELL).round())
			page.fill_rect(Rect2i(lit.floor_at + from, to - from).intersection(whole), Color.BLACK)
	upload.hand(page)


## `image` (null: a new one of `format`), at least as tall as `size`: its height doubled from `least` until it is.
static func grown(image: Image, size: Vector2i, least: int, format: Image.Format) -> Image:
	var tall: int = least if image == null else image.get_height()
	while tall < size.y:
		tall *= 2
	if image != null and tall == image.get_height():
		return image
	var taller := Image.create_empty(size.x, tall, false, format)
	if image != null:
		taller.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	return taller


## A `CastShade` at the foot of each sprite of `layout` that says it casts one, its shape its own.
static func _stand_shades(layout: Node2D) -> void:
	for node: Node in _marked(layout, CastShade.GROUP):
		var sprite := node as Sprite2D
		if sprite == null or sprite.texture == null or sprite.has_node(^"CastShade"):
			continue
		var shade := CastShade.new()
		shade.name = "CastShade"
		shade.laid = true
		shade.art = sprite.texture
		if sprite.hframes * sprite.vframes > 1:
			shade.region = ArtPixels.frame_of(sprite)
		var drawn: Rect2 = sprite.get_rect()
		shade.position = Vector2(drawn.get_center().x, drawn.end.y)
		shade.height = float(sprite.get_meta(CastShade.CASTS, 0.0))
		sprite.add_child(shade)


## The nodes of `layout` in `group`, whether it is in the tree or not.
static func _marked(layout: Node, group: StringName) -> Array[Node]:
	return layout.find_children("*", "Node2D", true, false).filter(func(node: Node) -> bool: return node.is_in_group(group) and not (node is CastShade))


## Where `node` is in `layout`, which may not be in the tree yet.
static func _place_in(layout: Node, node: Node2D) -> Vector2:
	var at := Vector2.ZERO
	var up: Node = node
	while up != null and up != layout:
		if up is Node2D:
			at = (up as Node2D).transform * at
		up = up.get_parent()
	return at

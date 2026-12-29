extends RefCounted
## The rooms that name a low light (`RoomBase.shade_light`), as they are laid: each one's light, where its point
## lights burn, its box in the world, and its floor: a small picture of its cells, clear where there is none
## (its edge walls and its pits), on one page of all the rooms' (`page`), by which a shade ends where the floor
## does (core/display/room_shade.gdshaderinc). It also puts a `CastShade` at the foot of each sprite of a laid scene that says it
## casts one (`CastShade.GROUP`, `CastShade.CASTS`). View only; worked out as a room is laid, never a frame.

const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
## A cell of a floor's picture (px): the room grid's. The clear cells round each, so no two run into each other.
const CELL: float = 8.0
const EDGE: int = 1
const PAGE_WIDE: int = 1024
const PAGE_LEAST: int = 128
## A room's row of numbers (`rows`), as the shades are worked out from it (shade_rows.gd): its box's corners, the
## light's length, fade and colour, its floor's place and size on the page, how many point lights, the way back to an
## endless sky's light, how much of its shades its floor shows (0 to 1), how dark a body's shade is and how much of it
## is gone at its end; then POINT numbers a point light: where it stands, how strong it is (0 to 1) and how far it
## reaches (px; 0: everywhere).
const ROW: int = 84
const R_LONG: int = 4
const R_FADE: int = 5
const R_COLOUR: int = 6
const R_FLOOR_AT: int = 10
const R_LIGHTS: int = 14
const R_BACK: int = 15
const R_SHOWN: int = 17
const R_BODY_DARK: int = 18
const R_BODY_FADE: int = 19
const R_POINTS: int = 20
const POINT: int = 4
## A flame's light is whole to this share of its reach, and gone at its reach: past it there is no light to stand in.
const WHOLE_TO: float = 0.5
## A body's shade beside a thing's: how dark, and how much gone at its end at least (`ShadeLight.bodies_alike`: as a thing's).
const BODY_DARK: float = 0.85
const BODY_FADE: float = 0.4


## A room's light as laid.
class LitRoom:
	extends RefCounted
	var number: int = 0
	## Its row in `rows`.
	var index: int = 0
	## What it is laid as (null once gone).
	var layout: WeakRef = null
	var light: ShadeLight = null
	var box: Rect2 = Rect2()
	## Whether it is laid mirrored left and right.
	## A way with walls and a light of its own (`RoomBase.own_way`).
	var own_way: bool = false
	var across: bool = false
	## Its point lights in the world (none: its sky's), how strong each is and how far it reaches (0: everywhere).
	var points: PackedVector2Array = PackedVector2Array()
	var strengths: PackedFloat32Array = PackedFloat32Array()
	var reaches: PackedFloat32Array = PackedFloat32Array()
	## Its flames' strengths to come (`ShadeLight.flames`, shade_flames.gd), as long as `strengths`.
	var burns: PackedFloat32Array = PackedFloat32Array()
	## Whether one reaches farther or less far than its row says.
	var reach_changed: bool = false
	## Its floor's place on the page (cells), its clear edge aside.
	var floor_at: Vector2i = Vector2i.ZERO
	var floor_size: Vector2i = Vector2i.ZERO

	## The way every shade falls in it (its light endlessly far), or none: each falls away from where its lights stand.
	func way() -> Vector2:
		var foot: Vector2 = box.get_center()
		return light.sky_at(foot, box, across).direction_to(foot) if points.is_empty() and light.away <= 0.0 and not light.flames else Vector2.ZERO

	## Where its lights stand for a thing at `foot`.
	func lights_for(foot: Vector2) -> PackedVector2Array:
		return points if light.flames or not points.is_empty() else PackedVector2Array([light.sky_at(foot, box, across)])

	func add_point(at: Vector2, strength: float, reach: float) -> void:
		points.append(at)
		strengths.append(strength)
		reaches.append(reach)
		burns.append(strength)

	## Something burns `strength` strong over `foot`, reaching `reach` px: the light of the place within `same` px, or a new one.
	func burn(foot: Vector2, strength: float, reach: float, same: float) -> void:
		var at: int = 0
		while at < points.size() and points[at].distance_to(foot) > same:
			at += 1
		if at == points.size():
			if at < ShadeLight.MOST:
				add_point(foot, 0.0, reach)
			else:
				# The place of one that is out, if any is.
				at = 0
				while at < points.size() and (strengths[at] > 0.0 or burns[at] > 0.0):
					at += 1
				if at == points.size():
					return
				points[at] = foot
		if strength >= burns[at]:
			burns[at] = strength
			reach_changed = reach_changed or not is_equal_approx(reaches[at], reach)
			reaches[at] = reach

	## Its flames `by` nearer to what they burn at: whether any was on its way, or reaches another way.
	func ease_flames(by: float) -> bool:
		var moved: bool = reach_changed
		reach_changed = false
		for at in strengths.size():
			if strengths[at] != burns[at]:
				strengths[at] = move_toward(strengths[at], burns[at], by)
				moved = true
		return moved

	## How strong its light `at` is at a place `off` px from it. (`ShadeRows` and its native twin have the same.)
	func strength_at(at: int, off: float) -> float:
		if points.is_empty() or reaches[at] <= 0.0:
			return 1.0 if points.is_empty() else strengths[at]
		return strengths[at] * smoothstep(0.0, 1.0, (1.0 - off / reaches[at]) / (1.0 - WHOLE_TO))

	## How much that counts beside its other lights: the nearer the more, and of flames, which are many, the nearest nearly alone.
	func weight_at(at: int, off: float) -> float:
		var far: float = maxf(off * off, 1.0)
		return strength_at(at, off) / (far * far if not points.is_empty() and reaches[at] > 0.0 else far)


## The rooms with a light, by number.
var rooms: Dictionary[int, LitRoom] = {}
## Their rows (ROW), in the order laid.
var rows: PackedFloat32Array = PackedFloat32Array()
## The floors' page, handed to the GPU as a room is laid (null: no room has a light).
var page: Image = null
var upload: TextureUpload = TextureUpload.new()
## Counted on as the rooms are forgotten.
var worlds: int = 0
## Whether a light here has bodies told apart by number on the web too (`ShadeLight.numbers_on_web`).
var _numbers_on_web: bool = false
## Whether a room here has its flames for a light, and whether one was laid since they were looked at (shade_flames.gd).
var any_flames: bool = false
var flames_stale: bool = false
var _packer: PagePacker = PagePacker.new(PAGE_WIDE, 0)


## A new world: the last one's rooms forgotten.
func clear() -> void:
	worlds += 1
	_numbers_on_web = false
	any_flames = false
	rooms.clear()
	rows = PackedFloat32Array()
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
		# Laid again (freed as it was far off): the same light and floor, another node.
		rooms[number].layout = weakref(layout)
		return false
	var lit := LitRoom.new()
	lit.number = number
	lit.index = rooms.size()
	lit.layout = weakref(layout)
	lit.light = room.shade_light
	lit.own_way = room.own_way
	lit.box = Rect2(layout.position, PieceShape.extent_of(layout))
	lit.across = PieceShape.mirror_of(layout) & PieceShape.MIRROR_X != 0
	if lit.light.flames:
		any_flames = true
		flames_stale = true
	else:
		for node: Node in _marked(layout, ShadeLight.GROUP):
			if lit.points.size() < ShadeLight.MOST:
				lit.add_point(layout.position + _place_in(layout, node as Node2D), 1.0, 0.0)
	_lay_floor(lit, layout)
	rooms[number] = lit
	_numbers_on_web = _numbers_on_web or lit.light.numbers_on_web
	_write(lit)
	for other: int in rooms:
		if lit.own_way:
			_leave_to(rooms[other], lit)
		elif rooms[other].own_way:
			_leave_to(lit, rooms[other])
	return true


## The way `way` goes in under the north wall of the room `lit` (`RoomBase.own_way`): what of that room lies beside it is
## wall, so it is the way's, and who walks there stands in the way's light. Whichever is laid first.
func _leave_to(lit: LitRoom, way: LitRoom) -> void:
	if lit.own_way or not lit.box.intersects(way.box) or way.box.position.y >= lit.box.position.y:
		return
	var cells: int = floori((way.box.end.y - lit.box.position.y) / CELL)
	lit.box = lit.box.grow_side(SIDE_TOP, -cells * CELL)
	var at: int = lit.index * ROW
	rows[at + 1] = lit.box.position.y
	if lit.floor_size != Vector2i.ZERO:
		lit.floor_at.y += cells
		lit.floor_size.y -= cells
		rows[at + R_FLOOR_AT + 1] = lit.floor_at.y
		rows[at + R_FLOOR_AT + 3] = lit.floor_size.y


## Whether bodies are told apart by number here, `on_web` (where that costs draw calls) or not.
func wants_numbers(on_web: bool) -> bool:
	return _numbers_on_web if on_web else not rooms.is_empty()


## The room with a light that `at` is in (null: none).
func room_at(at: Vector2) -> LitRoom:
	for number: int in rooms:
		if rooms[number].box.has_point(at):
			return rooms[number]
	return null


func _write(lit: LitRoom) -> void:
	var row := PackedFloat32Array([lit.box.position.x, lit.box.position.y, lit.box.end.x, lit.box.end.y, lit.light.long, lit.light.fade])
	row.append_array([lit.light.colour.r, lit.light.colour.g, lit.light.colour.b, lit.light.colour.a])
	row.append_array([lit.floor_at.x, lit.floor_at.y, lit.floor_size.x, lit.floor_size.y])
	if lit.points.is_empty() and lit.light.away > 0.0 and not lit.light.flames:
		# A sky's light that stands somewhere is a point as any other.
		lit.add_point(lit.lights_for(lit.box.get_center())[0], 1.0, 0.0)
	row.append(0.0)
	var back: Vector2 = lit.box.get_center().direction_to(lit.light.sky_at(lit.box.get_center(), lit.box, lit.across))
	row.append_array([back.x, back.y, 0.0])
	row.append_array([1.0, lit.light.fade] if lit.light.bodies_alike else [BODY_DARK, maxf(lit.light.fade, BODY_FADE)])
	row.resize(ROW)
	rows.append_array(row)
	write_lights(lit)


## The point lights of `lit` as they are now, in its row. (Flames that all are out are lights still, not its sky's.)
func write_lights(lit: LitRoom) -> void:
	var at: int = lit.index * ROW
	rows[at + R_LIGHTS] = maxi(lit.points.size(), 1 if lit.light.flames else 0)
	at += R_POINTS
	for k in lit.points.size():
		rows[at] = lit.points[k].x
		rows[at + 1] = lit.points[k].y
		rows[at + 2] = lit.strengths[k]
		rows[at + 3] = lit.reaches[k]
		at += POINT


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
		shade.art = sprite.get_meta(CastShade.CASTS_ART, sprite.texture) as Texture2D
		if shade.art == sprite.texture and sprite.hframes * sprite.vframes > 1:
			shade.region = ArtPixels.frame_of(sprite)
		var drawn: Rect2 = sprite.get_rect()
		shade.position = Vector2(drawn.get_center().x, drawn.end.y)
		shade.height = float(sprite.get_meta(CastShade.CASTS, 0.0))
		shade.below = float(sprite.get_meta(CastShade.CASTS_BELOW, 0.0)) / maxf(shade.height, 0.01)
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

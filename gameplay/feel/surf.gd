extends RefCounted
## The sea at rest along a room's shore (`RoomBase.sea`, `RoomSea`; docs/milestones/third-place.md, "White noon,
## green cave"): as `room_built` or `piece_laid` hands a layout over, one sprite over its floor draws the damp sand,
## the swash and the shallows (`surf.gdshader`) from how far each place is from the coast.
##
## **Worked out, never painted:** the coast is the edge of the shape's areas of the sea's ground
## (`RoomSea.ground`), and the floor's end is the ground's edge walls (as `rim_ruins.gd` reads its lip), both
## mirrored as the room is laid. So a new room with water has its surf without anyone drawing it. A template's map
## is worked out once and turned over for its mirrorings (`_maps`).
##
## Drawn at the floor's depth, over the floor's bake and under every body, cover and mark, so nothing that fights is
## ever behind it. Its clock is the view's (`step`), and stands still at the effects' low row. View only: nothing in
## the game reads it.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const GeometryScript := preload("res://gameplay/feel/ground/ground_geometry.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/surf.gdshader")

const ROOM_FOLDER: StringName = &"rooms"
## The node that draws a layout's sea.
const NODE: StringName = &"Surf"
const Z: int = RoomBase.FLOOR_Z
## A cell of the coast's map, and of the floor's (px).
const COAST_CELL: float = 16.0
const LAND_CELL: float = PieceShape.CELL
## How far from the coast it is still told (px each way).
const RANGE: float = 128.0

## One template's maps, unmirrored.
class Map:
	extends RefCounted
	## How far out to sea each cell's middle is (0.5: on the coast; RANGE px each way), in the box `over` of the room.
	var coast: Image = null
	## Where the room has floor, in the same box.
	var land: Image = null
	var over: Rect2 = Rect2()

static var _maps: Dictionary[StringName, Map] = {}

var registry: RegistryScript = null
## Whether the water moves (the effects' row, `floor_shimmer`).
var moving: bool = true
var _materials: Array[WeakRef] = []
var _clock: float = 0.0


func _init() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.RECT)


## Hear the layouts laid on `events`; the rooms are `from`'s.
func bind(events: EventsScript, from: RegistryScript) -> void:
	registry = from
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)


## A drawn frame `delta` seconds on.
func step(delta: float) -> void:
	if _materials.is_empty() or not moving:
		return
	_clock += delta
	for i in range(_materials.size() - 1, -1, -1):
		var made := _materials[i].get_ref() as ShaderMaterial
		if made == null:
			_materials.remove_at(i)
		else:
			made.set_shader_parameter(&"clock", _clock)


## How many seas are laid (for tests).
func count() -> int:
	return _materials.size()


func _on_room_built(room_id: StringName, _number: int, layout_root: Node) -> void:
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	if room != null and room.sea != null:
		lay(layout_root as Node2D, room)


## Lays the sea of `room` on its `layout`; the sprite (null: it has no water, or has its sea already).
func lay(layout: Node2D, room: RoomBase) -> Sprite2D:
	if layout == null or layout.has_node(NodePath(NODE)) or room.ground_shape == null:
		return null
	if not _maps.has(room.id):
		_maps[room.id] = map_of(room.ground_shape.data as Dictionary, PieceShape.ground_wall_rects(layout), room.sea)
	var map: Map = _maps[room.id]
	if map == null:
		return null
	var mirror: int = PieceShape.mirror_of(layout)
	var size := Vector2(room.ground_shape.data["size"][0], room.ground_shape.data["size"][1])
	var over: Rect2 = map.over
	if mirror & PieceShape.MIRROR_X:
		over.position.x = size.x - over.end.x
	if mirror & PieceShape.MIRROR_Y:
		over.position.y = size.y - over.end.y
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter(&"land", _turned(map.land, mirror))
	made.set_shader_parameter(&"size", over.size)
	made.set_shader_parameter(&"range", RANGE)
	made.set_shader_parameter(&"damp_reach", room.sea.damp_reach)
	made.set_shader_parameter(&"clock", _clock)
	for named: StringName in [&"thin", &"shallow", &"deep", &"foam", &"rim", &"damp", &"sky"]:
		made.set_shader_parameter(named, room.sea.get(named))
	var sprite := Sprite2D.new()
	sprite.name = NODE
	sprite.texture = _turned(map.coast, mirror)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.centered = false
	sprite.position = over.position
	sprite.scale = over.size / sprite.texture.get_size()
	sprite.z_index = Z
	sprite.material = made
	layout.add_child(sprite)
	_materials.append(weakref(made))
	return sprite


static func _turned(image: Image, mirror: int) -> ImageTexture:
	var turned: Image = image if mirror == 0 else image.duplicate() as Image
	if mirror & PieceShape.MIRROR_X:
		turned.flip_x()
	if mirror & PieceShape.MIRROR_Y:
		turned.flip_y()
	return ImageTexture.create_from_image(turned)


## The maps of the shape file `shape` whose floor ends at `edge` (its ground's edge walls), for `sea`; null when no
## area of it is the sea's ground.
static func map_of(shape: Dictionary, edge: Array[Rect2], sea: RoomSea) -> Map:
	var seas: Array[PackedVector2Array] = []
	var box := Rect2()
	for area: Dictionary in shape.get("areas", []):
		if StringName(String(area.get("ground", ""))) != sea.ground:
			continue
		var flat: PackedFloat64Array = GeometryScript.outline_points(area, COAST_CELL)
		var points := PackedVector2Array()
		for k in range(0, flat.size(), 2):
			points.append(Vector2(flat[k], flat[k + 1]))
		var held := Rect2(points[0], Vector2.ZERO)
		for point in points:
			held = held.expand(point)
		box = held if seas.is_empty() else box.merge(held)
		seas.append(points)
	if seas.is_empty():
		return null
	var room := Rect2(Vector2.ZERO, Vector2(shape["size"][0], shape["size"][1]))
	# Whole cells of the room that the damp sand can reach.
	box = box.grow(sea.damp_reach + COAST_CELL).intersection(room)
	var from: Vector2 = (box.position / COAST_CELL).floor() * COAST_CELL
	var cells := Vector2i(((box.end - from) / COAST_CELL).ceil())
	var map := Map.new()
	map.over = Rect2(from, Vector2(cells) * COAST_CELL)
	map.coast = Image.create_empty(cells.x, cells.y, false, Image.FORMAT_RH)
	# Its coast: every side of its areas but those along the room's own edge, where the sea goes on.
	var ends := PackedVector2Array()
	var floor_box: Rect2 = room.grow(-float(shape.get("frame", {}).get("inset", 0)))
	for points in seas:
		for k in points.size():
			var a: Vector2 = points[k]
			var b: Vector2 = points[(k + 1) % points.size()]
			if floor_box.has_point(a) or floor_box.has_point(b):
				ends.append(a)
				ends.append(b)
	for y in cells.y:
		for x in cells.x:
			var place: Vector2 = from + Vector2(x + 0.5, y + 0.5) * COAST_CELL
			var near: float = RANGE * RANGE
			for k in range(0, ends.size(), 2):
				near = minf(near, Geometry2D.get_closest_point_to_segment(place, ends[k], ends[k + 1]).distance_squared_to(place))
			var wet: bool = false
			for points in seas:
				wet = wet or Geometry2D.is_point_in_polygon(place, points)
			var out: float = sqrt(near) if wet else -sqrt(near)
			map.coast.set_pixel(x, y, Color(0.5 + 0.5 * out / RANGE, 0.0, 0.0))
	var by: int = int(COAST_CELL / LAND_CELL)
	map.land = Image.create_empty(cells.x * by, cells.y * by, false, Image.FORMAT_L8)
	map.land.fill(Color.WHITE)
	for wall in edge:
		var cut := Rect2i(Vector2i(((wall.position - from) / LAND_CELL).floor()), Vector2i((wall.size / LAND_CELL).ceil()))
		map.land.fill_rect(cut.intersection(Rect2i(Vector2i.ZERO, map.land.get_size())), Color.BLACK)
	return map

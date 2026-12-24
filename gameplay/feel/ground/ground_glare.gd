class_name GroundGlare
extends RefCounted
## How bright the ground is, by place, for the shots' looks (docs/milestones/third-place.md, "Bright
## sand"): light added to pale sand is not seen, so where the ground glares the shot shaders and the
## motes lay their light down as a deep colour instead (`shed_light`,
## core/projectiles/ground_glare.gdshaderinc).
##
## - **Worked out, never written down:** from each laid piece's own shape (`RoomBase.ground_shape`) and
##   the colours of the materials it names (content/grounds), mirrored as it is laid. A new bright
##   material needs no number of its own, and a room of sand and moss is bright on its sand alone.
## - **Nothing to do in the dark:** a world with no material over GLARE_FROM (every one but the beach's)
##   has no map, and its shots are drawn as they always were (the global `ground_glare_at` is 0).
## - A piece's picture is made once a template and mirroring, by cells of CELL px, and the world's map
##   again only when a piece is laid.
##
## View only: nothing in the game reads it. `GroundLayout` owns it, tells it each piece laid and steps
## it once a frame.

const NoiseScript := preload("res://gameplay/feel/ground/ground_noise.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")

## The global uniforms (project.godot, `[shader_globals]`): the map, and its first corner in the world (xy)
## with one over its size (zw; 0: no map).
const MAP: StringName = &"ground_glare"
const MAP_AT: StringName = &"ground_glare_at"
## The luminance (0-1) of a material's base from which it glares, and from which it glares whole.
const GLARE_FROM: float = 0.42
const GLARE_WHOLE: float = 0.6
## A cell's side (world px; doubled for a world wider than MOST cells).
const CELL: float = 16.0
const MOST: int = 1024

## The map as last made (null: none, nothing in the world glares) and the world it covers. Read only.
var map: ImageTexture = null
var map_rect: Rect2 = Rect2()

var _registry: RegistryScript = null
## Each piece's picture by its number (null: it does not glare) and its box in the world.
var _pictures: Dictionary[int, Image] = {}
var _boxes: Dictionary[int, Rect2] = {}
## The pictures made, by template and mirroring (null: that room does not glare).
var _made: Dictionary[String, Image] = {}
var _stale: bool = false


func _init(registry: RegistryScript) -> void:
	_registry = registry


## The last world's pieces forgotten (a new world's first is about to be told).
func forget() -> void:
	_pictures.clear()
	_boxes.clear()
	_stale = true


## Piece `number` is laid as `root` from the template `room` (null: none known).
func lay(number: int, room: RoomBase, root: Node2D) -> void:
	var picture: Image = null
	if room != null and room.ground_shape != null and room.ground_shape.data is Dictionary:
		var mirror: Vector2i = root.get_meta(ShapeScript.MIRROR_META, Vector2i.ZERO)
		var key: String = "%s:%d:%d" % [room.id, mirror.x, mirror.y]
		if not _made.has(key):
			_made[key] = picture_of(room.ground_shape.data as Dictionary, mirror)
		picture = _made[key]
	if picture == null and not _pictures.has(number):
		return
	if picture == null:
		_pictures.erase(number)
		_boxes.erase(number)
	else:
		_pictures[number] = picture
		_boxes[number] = Rect2(root.global_position, Vector2(picture.get_size()) * CELL)
	_stale = true


## Once a frame: the map made again and handed to the shaders, only when a piece changed it.
func step() -> void:
	if not _stale:
		return
	_stale = false
	map = null
	map_rect = Rect2()
	if not _boxes.is_empty():
		_paint()
	RenderingServer.global_shader_parameter_set(MAP, map)
	RenderingServer.global_shader_parameter_set(MAP_AT, map_at())


## What `ground_glare_at` is for the map there is.
func map_at() -> Vector4:
	return Vector4(map_rect.position.x, map_rect.position.y, 1.0 / map_rect.size.x, 1.0 / map_rect.size.y) if map != null else Vector4.ZERO


## How much a ground of the colour `colour` glares: 0 (light shows on it) to 1.
static func glare_of(colour: Color) -> float:
	return smoothstep(GLARE_FROM, GLARE_WHOLE, colour.r * 0.299 + colour.g * 0.587 + colour.b * 0.114)


## A room's glare from its shape file's data, a pixel (red) a cell, mirrored; null when none of its
## materials glares.
func picture_of(shape: Dictionary, mirror: Vector2i) -> Image:
	var areas: Array = shape.get("areas", [])
	var glares := PackedFloat32Array([_glare_of_material(shape.get("ground", ""))])
	for area: Dictionary in areas:
		glares.append(_glare_of_material(area.get("ground", "")))
	if Array(glares).max() <= 0.0:
		return null
	var size: Array = shape["size"]
	var columns: int = ceili(float(size[0]) / CELL)
	var rows: int = ceili(float(size[1]) / CELL)
	var image: Image = Image.create_empty(columns, rows, false, Image.FORMAT_R8)
	image.fill(Color(glares[0], 0.0, 0.0))
	for k in areas.size():
		var points := PackedVector2Array()
		for point: Array in (areas[k] as Dictionary)["points"]:
			points.append(Vector2(point[0], point[1]))
		var box := Rect2(points[0], Vector2.ZERO)
		for point: Vector2 in points:
			box = box.expand(point)
		var from := Vector2i((box.position / CELL).floor()).maxi(0)
		var to := Vector2i((box.end / CELL).ceil()).min(Vector2i(columns, rows))
		for y in range(from.y, to.y):
			for x in range(from.x, to.x):
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5) * CELL, points):
					image.set_pixel(x, y, Color(glares[k + 1], 0.0, 0.0))
	if mirror.x != 0:
		image.flip_x()
	if mirror.y != 0:
		image.flip_y()
	return image


func _glare_of_material(id: String) -> float:
	var spec: Dictionary = _registry.get_data(ShapeScript.GROUNDS, StringName(id), ShapeScript.GROUND_FILE)
	if not spec.has("base"):
		return 0.0
	return glare_of(Color.hex((NoiseScript.colour(spec["base"], NoiseScript.palette()) << 8) | 0xff))


## The world's map: every glaring piece's picture at its place, a cell of nothing round them all.
func _paint() -> void:
	var all := Rect2()
	for box: Rect2 in _boxes.values():
		all = box if not all.has_area() else all.merge(box)
	all = all.grow(CELL)
	var cell: float = CELL
	while maxf(all.size.x, all.size.y) / cell > float(MOST):
		cell *= 2.0
	var corner: Vector2 = (all.position / cell).floor() * cell
	var cells := Vector2i(((all.end - corner) / cell).ceil())
	var image: Image = Image.create_empty(cells.x, cells.y, false, Image.FORMAT_R8)
	for number: int in _boxes:
		var picture: Image = _pictures[number]
		if cell > CELL:
			picture = picture.duplicate() as Image
			picture.resize(maxi(1, roundi(float(picture.get_width()) * CELL / cell)), maxi(1, roundi(float(picture.get_height()) * CELL / cell)), Image.INTERPOLATE_BILINEAR)
		image.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(((_boxes[number].position - corner) / cell).round()))
	map = ImageTexture.create_from_image(image)
	map_rect = Rect2(corner, Vector2(cells) * cell)

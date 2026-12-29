class_name GroundGlare
extends RefCounted
## How bright the ground is, by place, for what lies on the floor and must be read there
## (docs/milestones/third-place.md, "Bright sand"): light added to pale sand is not seen, so where the
## ground glares the warnings and the pocket watch's face are drawn in dark shades
## (`glare_at`: core/projectiles/ground_glare.gdshaderinc) and the damage numbers are lightened
## (`letters`). The shots do not ask: they look the same on every ground (the owner, 2026-12-29).
##
## - **Worked out, never written down:** from each laid piece's own shape (`RoomBase.ground_shape`) and
##   the colours of the materials it names (content/grounds), mirrored as it is laid. A new bright
##   material needs no number of its own, and a room of sand and moss is bright on its sand alone.
## - **Nothing to do in the dark:** a world with no material over GLARE_FROM (every one but the beach's and the
##   gardens')
##   has no map, and its warnings are drawn in light (the global `ground_glare_at` is 0).
## - A piece's picture is made once a template and mirroring, by cells of CELL px, and the world's map
##   again only when a piece is laid.
##
## View only: nothing in the game reads it. `GroundLayout` owns it, tells it each piece laid and steps
## it once a frame.

const GeometryScript := preload("res://gameplay/feel/ground/ground_geometry.gd")
const NoiseScript := preload("res://gameplay/feel/ground/ground_noise.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")

## The global uniforms (project.godot, `[shader_globals]`): the map, and its first corner in the world (xy)
## with one over its size (zw; 0: no map).
const MAP: StringName = &"ground_glare"
const MAP_AT: StringName = &"ground_glare_at"
## The luminance (0-1) of a material's base from which it glares, and from which it glares whole.
const GLARE_FROM: float = 0.4
const GLARE_WHOLE: float = 0.46
## The luminance letters have at least on ground that glares.
const LETTERS_LIGHT: float = 0.72
## A cell's side (world px; doubled for a world wider than MOST cells).
const CELL: float = 16.0
const MOST: int = 1024

## The map as last made (null: none, nothing in the world glares) and the world it covers. Read only.
var map: ImageTexture = null
var map_rect: Rect2 = Rect2()
## The map's pixels, for `at`.
var _image: Image = null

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
	_image = null
	map_rect = Rect2()
	if not _boxes.is_empty():
		_paint()
	RenderingServer.global_shader_parameter_set(MAP, map)
	RenderingServer.global_shader_parameter_set(MAP_AT, map_at())


## How much the ground at the world point `point` glares, 0 to 1 (the shaders' `glare_at`, unsmoothed).
func at(point: Vector2) -> float:
	if _image == null or not map_rect.has_point(point):
		return 0.0
	var cell := Vector2i((point - map_rect.position) / map_rect.size * Vector2(_image.get_size()))
	return _image.get_pixelv(cell.min(_image.get_size() - Vector2i.ONE)).r


## `colour` for letters over the ground at `point`: as light as LETTERS_LIGHT at least where it glares
## (their rim is dark, so dark letters would run into it), itself anywhere else.
func letters(colour: Color, point: Vector2) -> Color:
	var short: float = LETTERS_LIGHT - colour.get_luminance()
	return colour.lerp(Color.WHITE, short / (1.0 - colour.get_luminance()) * at(point)) if short > 0.0 else colour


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
	var size := Vector2(shape["size"][0], shape["size"][1])
	var cells := Vector2i((size / CELL).ceil())
	var land: Array[PackedVector2Array] = _polygons(shape.get("outlines", []))
	if shape.has("frame"):
		var inside: Rect2 = Rect2(Vector2.ZERO, size).grow(-float(shape["frame"].get("inset", 0)))
		land.append(PackedVector2Array([inside.position, Vector2(inside.end.x, inside.position.y), inside.end, Vector2(inside.position.x, inside.end.y)]))
	var pits: Array[PackedVector2Array] = _polygons(shape.get("pits", []))
	var painted: Array[PackedVector2Array] = _polygons(areas)
	var image: Image = Image.create_empty(cells.x, cells.y, false, Image.FORMAT_R8)
	for y in cells.y:
		for x in cells.x:
			var at: Vector2 = Vector2(x + 0.5, y + 0.5) * CELL
			# Its rock and its pits are dark, whatever its ground.
			if (land.is_empty() or _last_with(land, at) >= 0) and _last_with(pits, at) < 0:
				image.set_pixel(x, y, Color(glares[_last_with(painted, at) + 1], 0.0, 0.0))
	if mirror.x != 0:
		image.flip_x()
	if mirror.y != 0:
		image.flip_y()
	return image


## The outlines `specs` (a shape's `outlines`, `areas` or `pits`) as polygons.
static func _polygons(specs: Array) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for spec: Dictionary in specs:
		var flat: PackedFloat64Array = GeometryScript.outline_points(spec, CELL * 0.5)
		var points := PackedVector2Array()
		for k in range(0, flat.size(), 2):
			points.append(Vector2(flat[k], flat[k + 1]))
		found.append(points)
	return found


## The last of `polygons` that holds `at` (the one drawn on top); -1: none.
static func _last_with(polygons: Array[PackedVector2Array], at: Vector2) -> int:
	for k in range(polygons.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(at, polygons[k]):
			return k
	return -1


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
	_image = image
	map = ImageTexture.create_from_image(image)
	map_rect = Rect2(corner, Vector2(cells) * cell)

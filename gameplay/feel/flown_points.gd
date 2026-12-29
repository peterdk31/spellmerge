class_name FlownPoints
extends RefCounted
## The materials of things in the air drawn by plain canvas calls (the lobs' balls, the thunderbolts), so
## each goes behind the tall props it passes behind (`prop_tops.gd`; flown_points.gdshaderinc): the look
## says once a frame where its things are and the line each flies on.

const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const PLAIN: Shader = preload("res://gameplay/feel/flown_points.gdshader")
const ADDED: Shader = preload("res://gameplay/feel/flown_points_added.gdshader")
const SHAPES: Shader = preload("res://gameplay/feel/flown_shapes.gdshader")

const VIEW_ONLY: bool = true

## The most things told apart (flown_points.gdshaderinc's POINTS_MOST); one past it is drawn as the
## nearest told is.
const MOST: int = 32
## How high over its ground point the line of a thing in the air runs, as a shot's does (a body's hand,
## `Actor.hand_offset`): what is hidden by a prop is what passes behind it on the ground.
const LINE_UP: float = 12.0

## Over what is below (`plain`; `shapes` for a batch of them, `FlownShapes`), or as light added to it (`added`).
var plain: ShaderMaterial = ShaderMaterial.new()
var added: ShaderMaterial = ShaderMaterial.new()
var shapes: ShaderMaterial = ShaderMaterial.new()
var _points: PackedVector3Array = PackedVector3Array()
var _count: int = 0


## `near_by`: how much a vertex's way from a point counts along x and y as it finds its own.
func _init(near_by: Vector2 = Vector2.ONE) -> void:
	_points.resize(MOST)
	plain.shader = PLAIN
	added.shader = ADDED
	shapes.shader = SHAPES
	plain.set_shader_parameter(&"near_by", near_by)
	added.set_shader_parameter(&"near_by", near_by)
	shapes.set_shader_parameter(&"near_by", near_by)
	ShaderWarmupScript.want(PLAIN, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(ADDED, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(SHAPES, ShaderWarmupScript.BATCH)


## The material of lines drawn from one thing in the air to another (the Reel card's): each point of one is
## behind what it passes behind itself.
static func between() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = PLAIN
	made.set_shader_parameter(&"each_its_own", true)
	ShaderWarmupScript.want(PLAIN, ShaderWarmupScript.RECT)
	return made


## This frame's things from here on: none.
func clear() -> void:
	_count = 0


## A thing drawn at `at`, over the ground point whose height on the picture is `ground`.
func add(at: Vector2, ground: float) -> void:
	if _count < MOST:
		_points[_count] = Vector3(at.x, at.y, ground - LINE_UP)
		_count += 1


## Handed to the shaders, once all are added.
func hand() -> void:
	for material: ShaderMaterial in [plain, added, shapes]:
		material.set_shader_parameter(&"points", _points)
		material.set_shader_parameter(&"point_count", _count)

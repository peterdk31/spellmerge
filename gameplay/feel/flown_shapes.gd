class_name FlownShapes
extends RefCounted
## Plain rounds and lines of things in the air, drawn as one batch in the order they are put in, each as
## `CanvasItem.draw_circle` and `draw_line` draw it. By those each was a draw call of its own, for Godot joins only
## rects: three clods in the air were thirty (2026-12-28). `begin`, the shapes, then `draw` on an item inside its
## `_draw`, which wears `FlownPoints.shapes`. The batch grows to the most shapes it was given.

const BatchesScript := preload("res://core/projectiles/batches.gd")

const VIEW_ONLY: bool = true

## A round's corners, as the renderer's own circle has.
const CORNERS: int = 64
## An instance's numbers: a transform (8), a colour (4), and which shape it is (4, the first is read).
const STRIDE: int = 16
const ROUND: float = 0.0
const LINE: float = 1.0
## The batch grows by so many shapes.
const STEP: int = 32

var _shapes: MultiMesh = BatchesScript.multimesh()
var _rows: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0


func _init() -> void:
	_shapes.use_colors = true
	_shapes.use_custom_data = true
	_shapes.mesh = _mesh()


func begin() -> void:
	_count = 0


## A filled round of `radius` at `at`.
func round_at(at: Vector2, radius: float, colour: Color) -> void:
	_put(Vector2(radius, 0.0), Vector2(0.0, radius), at, colour, ROUND)


## A line `width` wide.
func line(from: Vector2, to: Vector2, colour: Color, width: float) -> void:
	_put(to - from, (to - from).orthogonal().normalized() * width, from, colour, LINE)


## All of it on `item`: one draw call (none when nothing was put in).
func draw(item: CanvasItem) -> void:
	if _count == 0:
		return
	_shapes.buffer = _rows
	_shapes.visible_instance_count = _count
	item.draw_multimesh(_shapes, null)


## How many shapes it holds (tests).
func count() -> int:
	return _count


func _put(x: Vector2, y: Vector2, origin: Vector2, colour: Color, shape: float) -> void:
	var at: int = _count * STRIDE
	if at + STRIDE > _rows.size():
		_rows.resize(_rows.size() + STEP * STRIDE)
		_shapes.instance_count = _count + STEP
	_rows[at] = x.x
	_rows[at + 1] = y.x
	_rows[at + 3] = origin.x
	_rows[at + 4] = x.y
	_rows[at + 5] = y.y
	_rows[at + 7] = origin.y
	_rows[at + 8] = colour.r
	_rows[at + 9] = colour.g
	_rows[at + 10] = colour.b
	_rows[at + 11] = colour.a
	_rows[at + 12] = shape
	_count += 1


## A round of radius 1 and a line of length and width 1 along x, each corner's UV naming its shape.
static func _mesh() -> ArrayMesh:
	var points := PackedVector2Array()
	var which := PackedVector2Array()
	var corners := PackedInt32Array()
	for corner in CORNERS:
		points.append(Vector2.from_angle(TAU * corner / CORNERS))
		which.append(Vector2(ROUND, 0.0))
	for third in CORNERS - 2:
		corners.append_array([0, third + 1, third + 2])
	points.append_array([Vector2(0.0, -0.5), Vector2(0.0, 0.5), Vector2(1.0, 0.5), Vector2(1.0, -0.5)])
	for corner in 4:
		which.append(Vector2(LINE, 0.0))
	corners.append_array([CORNERS, CORNERS + 1, CORNERS + 2, CORNERS + 2, CORNERS + 3, CORNERS])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = which
	arrays[Mesh.ARRAY_INDEX] = corners
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made

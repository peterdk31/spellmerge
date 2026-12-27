extends RefCounted
## Quads and ovals, one after another, drawn as one: a polygon drawn by itself (`draw_polygon`, `draw_line`) is a draw
## call each, for Godot joins only rects, so a small figure made of fifty pieces was fifty calls (2026-12-27, a lodger's).
## `begin`, then the shapes in the order they lie over each other, then `draw` on an item, inside its `_draw` and under
## the transform set there. One picture a batch, or none.
##
## The room is made once, for the most shapes it is ever given; what a frame does not use is drawn as nothing, so
## a frame makes no array. View only.

## The corners of an oval.
const OVAL: int = 28
## A quad's two halves, as Godot cuts one whose corners go round clockwise on the screen, and one that goes the other way.
const CUT: PackedInt32Array = [3, 0, 1, 1, 2, 3]
const OTHER_WAY: PackedInt32Array = [0, 3, 2, 2, 1, 0]

var _points: PackedVector2Array = PackedVector2Array()
var _shades: PackedColorArray = PackedColorArray()
## Where on the picture each corner is (0 to 1; empty: no picture).
var _places: PackedVector2Array = PackedVector2Array()
var _corners: PackedInt32Array = PackedInt32Array()
var _texture: Texture2D = null
var _round: PackedVector2Array = PackedVector2Array()
var _no_bones: PackedInt32Array = PackedInt32Array()
var _no_weights: PackedFloat32Array = PackedFloat32Array()
var _point: int = 0
var _corner: int = 0
## How much of the room the last drawing used.
var _was_point: int = 0
var _was_corner: int = 0


## Room for `quads` and `ovals`, cut from `texture` (null: plain).
func _init(quads: int, ovals: int, texture: Texture2D = null) -> void:
	_texture = texture
	_points.resize(quads * 4 + ovals * OVAL)
	_shades.resize(_points.size())
	if texture != null:
		_places.resize(_points.size())
	_corners.resize(quads * 6 + ovals * (OVAL - 2) * 3)
	if ovals > 0:
		for corner in OVAL:
			_round.append(Vector2.from_angle(TAU * corner / OVAL))


func begin() -> void:
	_point = 0
	_corner = 0


## A quad round by `a`, `b`, `c` and `d`, `from` its shade at `a` and `b` and `to` at `c` and `d`; `other_way`: its
## corners go round against the clock.
func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, from: Color, to: Color, other_way: bool = false) -> void:
	var at: int = _point
	if at + 4 > _points.size() or _corner + 6 > _corners.size():
		return
	_points[at] = a
	_points[at + 1] = b
	_points[at + 2] = c
	_points[at + 3] = d
	_shades[at] = from
	_shades[at + 1] = from
	_shades[at + 2] = to
	_shades[at + 3] = to
	var cut: PackedInt32Array = OTHER_WAY if other_way else CUT
	for n in 6:
		_corners[_corner + n] = at + cut[n]
	_point += 4
	_corner += 6


## Where on the picture the last quad's corners are (0 to 1).
func quad_shows(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	if _point < 4 or _places.is_empty():
		return
	_places[_point - 4] = a
	_places[_point - 3] = b
	_places[_point - 2] = c
	_places[_point - 1] = d


## A line as `CanvasItem.draw_line` draws one.
func line(from: Vector2, to: Vector2, shade: Color, width: float) -> void:
	var side: Vector2 = (from - to).orthogonal().normalized() * width * 0.5
	quad(from + side, from - side, to - side, to + side, shade, shade)


## An oval round `at`.
func oval(at: Vector2, radii: Vector2, shade: Color) -> void:
	var first: int = _point
	if first + OVAL > _points.size() or _corner + (OVAL - 2) * 3 > _corners.size():
		return
	for corner in OVAL:
		_points[first + corner] = at + _round[corner] * radii
		_shades[first + corner] = shade
	for third in OVAL - 2:
		_corners[_corner] = first
		_corners[_corner + 1] = first + third + 1
		_corners[_corner + 2] = first + third + 2
		_corner += 3
	_point += OVAL


## All of it on `item`, one draw call (none when nothing was put in it).
func draw(item: CanvasItem) -> void:
	if _corner == 0:
		return
	# What was used last time and is not now lies in one point.
	for at in range(_point, _was_point):
		_points[at] = _points[0]
	for at in range(_corner, _was_corner):
		_corners[at] = 0
	_was_point = _point
	_was_corner = _corner
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), _corners, _points, _shades, _places, _no_bones, _no_weights, _texture.get_rid() if _texture != null else RID())

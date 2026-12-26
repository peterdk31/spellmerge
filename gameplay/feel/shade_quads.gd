extends Node2D
## The long shades thrown in one room, drawn: a quad each, one draw call, in the material of the look it is a
## child of (lit_shades.gd). An item a room, so a view that does not see the room leaves them out: nothing of a
## shade is drawn past its room's floor, so the room's box is all of the item (`hold_to`), however far its quads
## reach. View only.

## How often it was drawn anew (for tests).
var redrawn: int = 0
## The quads: four corners each, and each corner's row. A free one is a point.
var _points: PackedVector2Array = PackedVector2Array()
var _uvs: PackedVector2Array = PackedVector2Array()
var _indices: PackedInt32Array = PackedInt32Array()
## By row: its quad's place among them; and the free places.
var _place_of: Dictionary[int, int] = {}
var _free: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	use_parent_material = true


## Nothing of its shades is seen outside `box`: a view that does not see that leaves the item out.
func hold_to(box: Rect2) -> void:
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, box)


## The shade of `row` lies in `quad` from here on.
func put(row: int, quad: PackedVector2Array) -> void:
	var at: int = _place_of.get(row, -1)
	if at < 0:
		at = _take_place()
		_place_of[row] = at
		for i in 4:
			_uvs[at * 4 + i] = Vector2(float(row) + 0.5, 0.0)
	for i in 4:
		_points[at * 4 + i] = quad[i]
	queue_redraw()


## The shade of `row` lies here no more (nothing when it did not).
func take(row: int) -> void:
	var at: int = _place_of.get(row, -1)
	if at < 0:
		return
	for i in 4:
		_points[at * 4 + i] = Vector2.ZERO
	_place_of.erase(row)
	_free.append(at)
	queue_redraw()


func _take_place() -> int:
	if not _free.is_empty():
		var free: int = _free[_free.size() - 1]
		_free.remove_at(_free.size() - 1)
		return free
	var at: int = _points.size() / 4
	_points.resize((at + 1) * 4)
	_uvs.resize((at + 1) * 4)
	_indices.append_array([at * 4, at * 4 + 1, at * 4 + 2, at * 4, at * 4 + 2, at * 4 + 3])
	return at


func _draw() -> void:
	redrawn += 1
	if not _place_of.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, _points, PackedColorArray([Color.WHITE]), _uvs)

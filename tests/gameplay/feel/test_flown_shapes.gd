extends "res://tests/support/suite.gd"
## Rounds and lines in the air drawn as one batch (gameplay/feel/flown_shapes.gd): each lies where the canvas's own
## calls would draw it, in the order given, and a frame shows no more than it was given.

const FlownShapesScript := preload("res://gameplay/feel/flown_shapes.gd")


## Where the corner `corner` of shape `at` lies, by the row handed to the renderer (which keeps none without a window).
func _corner(shapes: FlownShapesScript, at: int, corner: Vector2) -> Vector2:
	var row: PackedFloat32Array = shapes._rows.slice(at * FlownShapesScript.STRIDE)
	return Transform2D(Vector2(row[0], row[4]), Vector2(row[1], row[5]), Vector2(row[3], row[7])) * corner


func test_a_round_and_a_line_lie_where_they_are_put() -> void:
	var shapes := FlownShapesScript.new()
	shapes.begin()
	shapes.round_at(Vector2(10.0, 20.0), 3.0, Color.RED)
	shapes.line(Vector2(1.0, 1.0), Vector2(5.0, 1.0), Color.BLUE, 2.0)
	check(_corner(shapes, 0, Vector2.DOWN).is_equal_approx(Vector2(10.0, 23.0)), "the round's edge")
	check(_corner(shapes, 1, Vector2(1.0, 0.0)).is_equal_approx(Vector2(5.0, 1.0)), "the line's end")
	check(absf(_corner(shapes, 1, Vector2(0.0, 0.5)).y - 1.0) == 1.0, "half its width to a side")
	check_equal(Array(shapes._rows.slice(FlownShapesScript.STRIDE + 8, FlownShapesScript.STRIDE + 13)), [0.0, 0.0, 1.0, 1.0, FlownShapesScript.LINE], "in its colour, named a line")


func test_the_batch_grows_and_shows_only_this_frames() -> void:
	var shapes := FlownShapesScript.new()
	shapes.begin()
	for n in FlownShapesScript.STEP + 1:
		shapes.round_at(Vector2(n, 0.0), 1.0, Color.WHITE)
	check_equal(shapes._shapes.instance_count * FlownShapesScript.STRIDE, shapes._rows.size(), "a row for each it has room for")
	shapes.begin()
	check_equal(shapes.count(), 0, "none of last frame's")


func test_the_mesh_is_a_round_and_a_line_and_each_corner_names_its_own() -> void:
	var arrays: Array = FlownShapesScript._mesh().surface_get_arrays(0)
	var which: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for at: int in arrays[Mesh.ARRAY_INDEX].size() / 3:
		var third: PackedInt32Array = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(at * 3, at * 3 + 3)
		check(which[third[0]] == which[third[1]] and which[third[1]] == which[third[2]], "no triangle is of both")

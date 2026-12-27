extends "res://tests/support/suite.gd"
## Many small shapes drawn as one (gameplay/feel/shape_batch.gd): what goes in is what is drawn, and what a frame does
## not use is drawn as nothing.

const ShapeBatchScript := preload("res://gameplay/feel/shape_batch.gd")


## The area the batch's triangles cover, in all.
func _area(batch: ShapeBatchScript) -> float:
	var found: float = 0.0
	for third in batch._corners.size() / 3:
		var a: Vector2 = batch._points[batch._corners[third * 3]]
		found += absf((batch._points[batch._corners[third * 3 + 1]] - a).cross(batch._points[batch._corners[third * 3 + 2]] - a)) * 0.5
	return found


func test_what_goes_in_is_drawn_and_what_is_left_over_is_nothing() -> void:
	var item := Node2D.new()
	own(item)
	var batch := ShapeBatchScript.new(2, 1)
	batch.begin()
	batch.quad(Vector2.ZERO, Vector2(10.0, 0.0), Vector2(10.0, 4.0), Vector2(0.0, 4.0), Color.RED, Color.BLUE)
	batch.line(Vector2(20.0, 0.0), Vector2(30.0, 0.0), Color.WHITE, 2.0)
	batch.oval(Vector2(50.0, 0.0), Vector2(5.0, 3.0), Color.GREEN)
	batch.draw(item)
	check(absf(_area(batch) - (40.0 + 20.0 + PI * 15.0)) < 0.6, "a quad, a line and an oval (%.2f)" % _area(batch))
	check(batch._shades[1] == Color.RED and batch._shades[2] == Color.BLUE, "from one shade to the other")
	batch.begin()
	batch.quad(Vector2.ZERO, Vector2(10.0, 0.0), Vector2(10.0, 4.0), Vector2(0.0, 4.0), Color.RED, Color.BLUE, true)
	batch.draw(item)
	check(is_equal_approx(_area(batch), 40.0), "only the quad (%.2f)" % _area(batch))


func test_past_its_room_nothing_is_put_in() -> void:
	var batch := ShapeBatchScript.new(1, 0)
	batch.begin()
	for n in 3:
		batch.line(Vector2.ZERO, Vector2(10.0, 0.0), Color.WHITE, 1.0)
		batch.oval(Vector2.ZERO, Vector2.ONE, Color.WHITE)
	check_equal(batch._corner, 6, "one quad")

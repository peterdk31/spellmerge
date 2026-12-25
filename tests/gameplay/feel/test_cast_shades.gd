extends "res://tests/support/suite.gd"
## The long live shades (gameplay/feel/cast_shades.gd, `CastShade`): one shape that covers what every thing
## shades and nothing twice, worked out again only when one changed. How a prop's
## look shortens its own is test_prop_look.gd's.

const VoidEdgesScript := preload("res://gameplay/feel/void_edges.gd")
const CastShadesScript := preload("res://gameplay/feel/cast_shades.gd")


## Whether `point` is in the shade of a thing `height` high on `ground`: some part of it, up its height,
## throws its shade there.
func _shaded(point: Vector2, ground: Rect2, height: float, end: Vector2) -> bool:
	if point.x > end.x or point.y > end.y:
		return false
	for step in 401:
		if ground.has_point(point - CastShadesScript.SUN * height * step / 400.0):
			return true
	return false


## Every spot near the things is in one piece when a thing shades it, and in none when none does.
func _check_covers(grounds: Array[Rect2], heights: PackedFloat32Array, what: String, ends: PackedVector2Array = PackedVector2Array()) -> void:
	var pieces: PackedVector2Array = CastShadesScript.pieces(grounds, heights, ends)
	var box: Rect2 = grounds[0]
	for i in grounds.size():
		box = box.merge(CastShadesScript.reach(grounds[i], heights[i]))
	box = box.grow(6.0)
	var wrong: int = 0
	var shaded: int = 0
	for y in range(int(box.position.y), int(box.end.y), 3):
		for x in range(int(box.position.x), int(box.end.x), 3):
			# Off every edge: whole pixels and the sun's slope never meet it.
			var point := Vector2(x + 0.371, y + 0.283)
			var wanted: bool = false
			for i in grounds.size():
				wanted = wanted or _shaded(point, grounds[i], heights[i], ends[i] if not ends.is_empty() else Vector2.INF)
			var found: int = 0
			for at in range(0, pieces.size(), 4):
				found += 1 if Geometry2D.is_point_in_polygon(point, pieces.slice(at, at + 4)) else 0
			shaded += 1 if wanted else 0
			wrong += 1 if found != (1 if wanted else 0) else 0
	check(shaded > 0, "%s: something is shaded" % what)
	check_equal(wrong, 0, "%s: each shaded spot is in one piece, the others in none" % what)


func test_the_pieces_cover_every_shade_once() -> void:
	_check_covers([Rect2(0, 0, 32, 32)] as Array[Rect2], PackedFloat32Array([26.0]), "one hedge")
	_check_covers([Rect2(0, 0, 128, 32), Rect2(128, 0, 128, 32), Rect2(256, 0, 128, 32)] as Array[Rect2], PackedFloat32Array([26.0, 26.0, 26.0]), "a row")
	_check_covers([Rect2(0, 0, 128, 32), Rect2(128, 0, 128, 32), Rect2(256, 0, 128, 32)] as Array[Rect2], PackedFloat32Array([26.0, 9.0, 17.3]), "a row, one cut and one on its way")
	_check_covers([Rect2(0, 0, 128, 32), Rect2(0, 32, 32, 128), Rect2(96, 32, 32, 128), Rect2(0, 160, 128, 32)] as Array[Rect2], PackedFloat32Array([26.0, 26.0, 26.0, 26.0]), "a court with a hole in it")
	_check_covers([Rect2(0, 0, 32, 32), Rect2(50, 12, 32, 32), Rect2(20, 50, 64, 32)] as Array[Rect2], PackedFloat32Array([26.0, 26.0, 9.0]), "one over another's shade")
	_check_covers([Rect2(0, 0, 32, 32), Rect2(32, 0, 32, 32), Rect2(10, 40, 32, 32)] as Array[Rect2], PackedFloat32Array([26.0, 26.0, 26.0]), "a floor that ends near", PackedVector2Array([Vector2(84, 80), Vector2(84, 80), Vector2(84, 80)]))
	_check_covers([Rect2(0, 0, 32, 32)] as Array[Rect2], PackedFloat32Array([40.0]), "a floor that ends before the shade's left side does", PackedVector2Array([Vector2(40, 200)]))


## A hedge by the edge shades nothing past it, and the floor's edges laid after it are heard.
func test_a_shade_ends_with_the_floor() -> void:
	var layout := Node2D.new()
	own(layout)
	var ground := Node2D.new()
	ground.name = String(PieceShape.GROUND_NODE)
	layout.add_child(ground)
	var body := StaticBody2D.new()
	ground.add_child(body)
	for wall: Rect2 in [Rect2(140, 0, 60, 300), Rect2(0, 110, 200, 90)]:
		var side := CollisionShape2D.new()
		side.shape = RectangleShape2D.new()
		(side.shape as RectangleShape2D).size = wall.size
		side.position = wall.get_center()
		body.add_child(side)
	var shades := CastShadesScript.new()
	root.add_child(shades)
	own(shades)
	shades.edges = VoidEdgesScript.new()
	var shade := CastShade.new()
	shade.ground = Rect2(-16, -32, 32, 32)
	shade.height = 26.0
	root.add_child(shade)
	own(shade)
	shade.global_position = Vector2(100, 100)
	shades.step()
	check(_end_of(shades.drawn).is_equal_approx(Vector2(155, 113)), "no edges known: all of it (%s)" % _end_of(shades.drawn))
	shades.edges.lay_piece(0, layout, true)
	shades.step()
	check_equal(_end_of(shades.drawn), Vector2(140, 110), "it ends at the floor's edges")


func _end_of(pieces: PackedVector2Array) -> Vector2:
	var end := -Vector2.INF
	for point in pieces:
		end = end.max(point)
	return end


func test_far_things_are_cut_apart() -> void:
	var one: PackedVector2Array = CastShadesScript.pieces([Rect2(0, 0, 32, 32)] as Array[Rect2], PackedFloat32Array([26.0]))
	var two: PackedVector2Array = CastShadesScript.pieces([Rect2(0, 0, 32, 32), Rect2(500, 7, 32, 32)] as Array[Rect2], PackedFloat32Array([26.0, 26.0]))
	check_equal(two.size(), one.size() * 2, "as many pieces each as alone")


func test_it_is_worked_out_only_when_a_shade_changed() -> void:
	var shades := CastShadesScript.new()
	root.add_child(shades)
	own(shades)
	var shade := CastShade.new()
	shade.ground = Rect2(-16, -32, 32, 32)
	shade.height = 26.0
	root.add_child(shade)
	own(shade)
	shade.global_position = Vector2(100, 100)
	shades.step()
	var tall: PackedVector2Array = shades.drawn.duplicate()
	check(tall.size() >= 4, "its shade is drawn")
	check_equal(tall[0], Vector2(84, 68), "from the corner of its ground")
	shades.drawn = PackedVector2Array()
	shades.step()
	check_equal(shades.drawn.size(), 0, "nothing changed: not worked out again")
	shade.height = 9.0
	shades.step()
	check(shades.drawn.size() >= 4 and shades.drawn != tall, "cut lower: a shorter one")
	shade.visible = false
	shades.step()
	check_equal(shades.drawn.size(), 0, "hidden: none")

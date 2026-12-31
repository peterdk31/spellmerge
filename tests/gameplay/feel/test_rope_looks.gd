extends "res://tests/support/suite.gd"
## The ropes a weaving whip has out as Feel draws them (rope_looks.gd, Spiral on a Whip): from the staff's drawn tip onto
## the very points they strike at, and nothing left once they are in.
const RopeLooksScript := preload("res://gameplay/feel/rope_looks.gd")
const FRAME: float = 1.0 / 60.0


func _view(ropes: int, long: float) -> RopeView:
	var view := RopeView.new()
	view.hold(ropes)
	view.ropes = ropes
	for r in ropes:
		view.id[r] = 10 + r
		view.caster[r] = 0
		view.held[r] = 1
		view.radius[r] = 3.0
		view.core[r] = Color.WHITE
		view.way[r] = Vector2.RIGHT
		view.length[r] = long
		for n in RopeView.POINTS:
			var x: float = long * n / (RopeView.POINTS - 1)
			view.points[r * RopeView.POINTS + n] = Vector2(x, 50.0 * r + 20.0 * sin(x * 0.04))
	return view


func _look(tip: Vector2) -> RopeLooksScript:
	var look: RopeLooksScript = own(RopeLooksScript.new()) as RopeLooksScript
	look.staff_tip = func(_caster: int, _at: Vector2) -> Vector2: return tip
	return look


func _ramp(_actor: int) -> int:
	return 0


func test_a_rope_leaves_the_drawn_tip_and_lies_where_it_strikes() -> void:
	var look: RopeLooksScript = _look(Vector2(12.0, -9.0))
	look.step(_view(1, 160.0), _ramp, null, FRAME)
	check_equal(look.drawn(), 1, "drawn")
	var drawn: PackedVector2Array = look.drawn_points(0)
	check(drawn[0].distance_to(Vector2(12.0, -9.0)) < 0.01, "from the staff's tip: %s" % drawn[0])
	for point in drawn:
		if point.x > 12.0 + RopeLooksScript.EASE_ON + 4.0:
			check(absf(point.y - 20.0 * sin(point.x * 0.04)) < 0.5, "on the points that strike: %s" % point)
	check(drawn[RopeView.POINTS - 1].distance_to(Vector2(160.0, 20.0 * sin(6.4))) < 0.01, "to its very end")


func test_a_rope_shorter_than_its_staff_stays_at_the_tip() -> void:
	var look: RopeLooksScript = _look(Vector2(14.0, 0.0))
	look.step(_view(1, 6.0), _ramp, null, FRAME)
	for point in look.drawn_points(0):
		check(point.is_finite() and point.distance_to(Vector2(14.0, 0.0)) < 2.0, "still at the tip: %s" % point)


func test_ropes_come_and_go_and_none_vanishes_at_once() -> void:
	var look: RopeLooksScript = _look(Vector2(14.0, 0.0))
	look.step(_view(3, 160.0), _ramp, null, FRAME)
	look.step(_view(9, 160.0), _ramp, null, FRAME)
	check_equal(look.drawn(), 9, "nine out")
	for n in 20:
		look.step(_view(1, 160.0), _ramp, null, FRAME)
		if n == 0:
			check_equal(look.drawn(), 9, "those that ended still fade")
	check_equal(look.drawn(), 1, "then only the one that is out")
	for n in 20:
		look.step(null, _ramp, null, FRAME)
	check_equal(look.drawn(), 0, "none")

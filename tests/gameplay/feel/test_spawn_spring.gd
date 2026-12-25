extends "res://tests/support/suite.gd"
## The spawn motion `spring`: a piece leaps out of the body that burst to its own place, and lands in its way.
const Spring := preload("res://gameplay/feel/spawn_motions/spring.gd")
const FROM := Vector2(60.0, -20.0)
const MIDDLE := Vector2(0.0, -40.0)


func _style(leaps: float, turns: float, pressed: float) -> SpawnStyle:
	var style := SpawnStyle.new()
	style.leaps = leaps
	style.turns = turns
	style.pressed = pressed
	return style


func test_it_starts_where_it_was_called_from_and_ends_as_it_stands() -> void:
	var style: SpawnStyle = _style(64.0, 1.0, 0.24)
	check(Spring.leap(style, 0.0, FROM, MIDDLE).origin.is_equal_approx(FROM), "out of the body that burst")
	check_equal(Spring.leap(style, 1.0, FROM, MIDDLE), Transform2D.IDENTITY, "and it stands")


func test_nothing_jumps() -> void:
	for style: SpawnStyle in [_style(70.0, 2.0, 0.16), _style(44.0, 1.0, 0.1), _style(96.0, 0.0, 0.34)]:
		var was: Transform2D = Spring.leap(style, 0.0, FROM, MIDDLE)
		for i in range(1, 1001):
			var now: Transform2D = Spring.leap(style, i / 1000.0, FROM, MIDDLE)
			check(now.origin.distance_to(was.origin) < 3.0 and absf(now.y.length() - was.y.length()) < 0.02, "smooth at %s" % (i / 1000.0))
			was = now


func test_each_style_leaps_as_high_as_it_says() -> void:
	var low: float = Spring.leap(_style(20.0, 0.0, 0.0), Spring.LANDS * 0.5, Vector2.ZERO, MIDDLE).origin.y
	var high: float = Spring.leap(_style(90.0, 0.0, 0.0), Spring.LANDS * 0.5, Vector2.ZERO, MIDDLE).origin.y
	_near(low, -20.0, 0.01, "a low hop")
	_near(high, -90.0, 0.01, "a high leap")


func _near(actual: float, expected: float, by: float, message: String) -> void:
	check(absf(actual - expected) <= by, "%s: %s, not %s" % [message, actual, expected])

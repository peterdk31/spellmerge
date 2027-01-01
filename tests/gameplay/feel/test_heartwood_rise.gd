extends "res://tests/support/suite.gd"
## The Heartwood a boss leaves (gameplay/feel/heartwood_rise.gd, kept staffs KS5) comes, hangs and goes without a jump.

const FRAME: float = 1.0 / 60.0


func test_it_comes_hangs_and_goes_without_a_jump() -> void:
	var rise := own(HeartwoodRise.new()) as HeartwoodRise
	root.add_child(rise)
	rise.leave(Vector2(50.0, 60.0))
	rise.leave(Vector2(90.0, 60.0))
	var high: float = HeartwoodRise.height_at(0.0)
	var strength: float = HeartwoodRise.strength_at(0.0)
	check_equal([high, strength], [0.0, 0.0], "nothing at first")
	var seconds: float = 0.0
	while seconds < HeartwoodRise.OVER:
		seconds += FRAME
		rise.step(FRAME)
		check(absf(HeartwoodRise.height_at(seconds) - high) < 2.0, "%.2f s: its height" % seconds)
		check(absf(HeartwoodRise.strength_at(seconds) - strength) < 0.1, "%.2f s: its strength" % seconds)
		high = HeartwoodRise.height_at(seconds)
		strength = HeartwoodRise.strength_at(seconds)
	rise.step(FRAME)
	check(strength < 0.01 and rise.count() == 0, "gone")

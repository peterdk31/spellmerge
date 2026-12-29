extends "res://tests/support/suite.gd"
## The furrows a rake scratches into the lawn (gameplay/ai/furrows.gd): flower beds break them off, a wave of turf runs
## along them, a blow leaves a dent.

var furrows: Furrows


func before_each() -> void:
	furrows = own(Furrows.new()) as Furrows
	furrows.beds = [Rect2(100.0, -20.0, 50.0, 40.0)] as Array[Rect2]


func test_a_flower_bed_breaks_a_furrow_off() -> void:
	var row: int = furrows.begin(Vector2.ZERO)
	furrows.grow(row, Vector2(300.0, 0.0))
	furrows.surge(row)
	var seen: PackedFloat32Array = PackedFloat32Array()
	while furrows.is_surging(row):
		var at: Vector2 = furrows.crest_of(row)
		check_equal(furrows.is_over_bed(row), furrows.front_of(row).x >= 100.0 and furrows.front_of(row).x <= 150.0, "it tells when its shot is over the bed")
		if at != Vector2.INF:
			seen.append(at.x)
		furrows.run_on(row, 5.0)
	for x in seen:
		check(x < 100.0 or x > 150.0, "nothing of it in the bed (%.0f)" % x)
	check(seen.has(95.0) and seen.has(155.0), "up to its border, and on behind it")
	check_equal(furrows.surging(), 0, "the wave is over")
	var past: int = furrows.begin(Vector2(0.0, 40.0))
	furrows.grow(past, Vector2(300.0, 40.0))
	furrows.surge(past)
	furrows.run_on(past, 125.0)
	check_equal(furrows.crest_of(past), Vector2(125.0, 40.0), "one beside the bed runs on")


## Once its wave has run along a furrow it is spent and fades at once: what lies there bright is still to come.
func test_a_furrow_fades_once_its_wave_has_run() -> void:
	var spent: int = furrows.begin(Vector2.ZERO)
	furrows.grow(spent, Vector2(0.0, 90.0))
	furrows.grow(furrows.begin(Vector2(60.0, 0.0)), Vector2(60.0, 90.0))
	furrows.surge(spent)
	for i in 60:
		furrows.run_on(spent, 5.0)
	check_equal(furrows.lying(), 2, "both lie there")
	furrows.step(Furrows.SPENT + Furrows.FADES + 0.05)
	check_equal(furrows.lying(), 1, "one is gone")


func test_it_tells_where_the_floor_is_free() -> void:
	check(not furrows.is_free(Vector2.ZERO, Vector2(200.0, 0.0)), "through the bed")
	check(furrows.is_free(Vector2.ZERO, Vector2(90.0, 0.0)), "short of it")
	check(furrows.is_free(Vector2.ZERO, Vector2(-200.0, 0.0)), "away from it")
	check(furrows.is_free(Vector2(0.0, 30.0), Vector2(200.0, 30.0)), "past it")
	check(not furrows.is_free(Vector2(120.0, 0.0), Vector2(300.0, 0.0)), "out of it")


func test_a_blow_dents_the_lawn_and_no_flower_bed() -> void:
	furrows.dent(Vector2(120.0, 0.0), 40.0)
	check_equal(furrows.dents(), 0, "none among the flowers")
	furrows.dent(Vector2(20.0, 0.0), 40.0)
	check_equal(furrows.dents(), 1, "one in the lawn")
	furrows.step(Furrows.LIES + Furrows.FADES + 0.1)
	check_equal(furrows.dents(), 0, "gone after a while")
	furrows.dent(Vector2(20.0, 0.0), 40.0)
	check(Furrows.sunk(0.0) < 0.3 and Furrows.sunk(0.05) < 1.0 and Furrows.sunk(Furrows.SINKS) == 1.0, "it sinks in, and is not there at once")


func test_stars_come_and_go_and_stay_when_told_again() -> void:
	var stars := own(DizzyStars.new()) as DizzyStars
	var body := own(Actor.new()) as Actor
	stars.over(body, 1.0)
	var was: float = 0.0
	for i in 150:
		if i in [20, 25, 40]:
			stars.over(body, 1.0)
		stars.step(1.0 / 60.0)
		var now: float = stars.shown_over(body)
		check(absf(now - was) < 0.1, "never in one jump")
		if i > 15 and i < 95:
			check_equal(now, 1.0, "all there")
		was = now
	check_equal(stars.count(), 0, "gone")

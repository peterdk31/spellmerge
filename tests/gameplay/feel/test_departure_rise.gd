extends "res://tests/support/suite.gd"
## The departure's rise (hub awakening HA3; gameplay/feel/departure_rise.gd): as the party departs
## from the lit rune circle each seat's wizard is drawn stretched up and thinned a whole pixel step at
## a time, with motes off it at each step, inside the departure's ticks; a departure with no circle
## lit (to the hub) draws nothing; the end of the departure gives each body its own scale back.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")

const FRAME: float = 1.0 / 60.0

var _world: Fixture
var _rise: DepartureRise
var _thrown: int = 0


func before_each() -> void:
	_world = Fixture.new(root)
	_rise = DepartureRise.new()
	_thrown = 0


func after_each() -> void:
	_world.free_all()


func _wizard(at: Vector2, seat: int) -> Actor:
	var body: Actor = _world.add(Actor.new(), at)
	_world.table.set_home(body.id, seat)
	return body


func _throw(_at: Vector2, count: int) -> void:
	_thrown += count


func _frames(count: int) -> void:
	for i in count:
		_rise.step(_world.table, FRAME, _throw)


func test_each_step_is_whole_pixels_and_inside_the_departure() -> void:
	var before := Vector2(DepartureRise.WIDTH, DepartureRise.HEIGHT)
	for step in range(1, DepartureRise.STEPS + 1):
		var drawn := Vector2(DepartureRise.WIDTH, DepartureRise.HEIGHT) * DepartureRise.scale_at(1.0, step)
		check(drawn.is_equal_approx(drawn.round()), "step %d: whole pixels (%s)" % [step, drawn])
		check(drawn.x < before.x and drawn.y > before.y, "step %d: thinner and taller than the one before" % step)
		before = drawn
	check(DepartureRise.STEPS >= 3, "at least three steps (Smooth)")
	check(DepartureRise.STEPS * DepartureRise.STEP_SECONDS <= float(Departure.TICKS) / 60.0, "all of it inside the departure")


func test_a_departure_from_the_lit_circle_draws_every_seat_rising() -> void:
	var wizards: Array[Actor] = [_wizard(Vector2(100, 100), 0), _wizard(Vector2(140, 100), 2)]
	_rise.on_stone(2, 2, true)
	_rise.on_departure(true)
	_frames(1)
	check_equal(_rise.drawn(), 2, "both wizards")
	check(wizards[0].scale.x < 1.0 and wizards[0].scale.y > 1.0, "thinned and stretched up: %s" % wizards[0].scale)
	var first: Vector2 = wizards[0].scale
	_frames(12)
	check(wizards[0].scale.x < first.x, "further each step")
	check_equal(wizards[0].scale, DepartureRise.scale_at(wizards[0].seen.size, DepartureRise.STEPS), "held at its last step")
	check_equal(_thrown, DepartureRise.MOTES_A_STEP * DepartureRise.STEPS * 2, "motes off each wizard at each step")
	_rise.on_departure(false)
	_frames(1)
	check_equal(_rise.drawn(), 0, "over")
	check_equal(wizards[0].scale, Vector2.ONE, "its own scale back")
	check_equal(wizards[1].scale, Vector2.ONE, "both")


## The count's lit is spent by the departure: the run's end (a departure for the hub, with no count
## in the run to say the circle is dark) draws nothing.
func test_the_return_after_a_run_draws_nothing() -> void:
	var wizard: Actor = _wizard(Vector2(100, 100), 0)
	_rise.on_stone(1, 1, true)
	_rise.on_departure(true)
	_frames(2)
	_rise.on_departure(false)
	_frames(1)
	_rise.on_departure(true)
	_frames(10)
	check(not _rise.is_rising(), "no rise on the return")
	check_equal(wizard.scale, Vector2.ONE, "drawn as it is")


func test_a_departure_with_no_circle_lit_draws_nothing() -> void:
	var wizard: Actor = _wizard(Vector2(100, 100), 0)
	_rise.on_stone(0, 1, false)
	_rise.on_departure(true)
	_frames(10)
	check(not _rise.is_rising(), "a run's end departs for the hub: no rise")
	check_equal(wizard.scale, Vector2.ONE, "drawn as it is")
	check_equal(_thrown, 0, "no motes")

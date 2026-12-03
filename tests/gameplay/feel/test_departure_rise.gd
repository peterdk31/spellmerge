extends "res://tests/support/suite.gd"
## The departure's rise (hub awakening HA3; gameplay/feel/departure_rise.gd): while the party rises
## (`party_rising`, a run's departure in its Departure.RISE_TICKS), each seat's wizard is drawn lifted,
## stretched up and thinned a whole pixel step at a time, with motes off it at each step, its steps
## filling the rise; it holds its last step under the loading screen and gives each body its own look
## back as the departure ends; a rise called off before the cover ends at once; a departure with no
## rise (to the hub) draws nothing.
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


func test_each_step_is_whole_pixels_and_the_steps_fill_the_rise() -> void:
	var before := Vector2(DepartureRise.WIDTH, DepartureRise.HEIGHT)
	for step in range(1, DepartureRise.STEPS + 1):
		var drawn := Vector2(DepartureRise.WIDTH, DepartureRise.HEIGHT) * DepartureRise.scale_at(1.0, step)
		check(drawn.is_equal_approx(drawn.round()), "step %d: whole pixels (%s)" % [step, drawn])
		check(drawn.x < before.x and drawn.y > before.y, "step %d: thinner and taller than the one before" % step)
		check(DepartureRise.lift_at(step) > DepartureRise.lift_at(step - 1), "step %d: higher" % step)
		before = drawn
	check(DepartureRise.STEPS >= 3, "at least three steps (Smooth)")
	var rise: float = float(Departure.RISE_TICKS) / 60.0
	check(is_equal_approx(DepartureRise.STEPS * DepartureRise.STEP_SECONDS, rise), "its steps fill the departure's rise")
	check(rise >= 0.75, "the rise is seen clearly (the owner: about 1 s), %.2f s" % rise)


func test_a_rise_draws_every_seat_then_holds_under_the_cover() -> void:
	var wizards: Array[Actor] = [_wizard(Vector2(100, 100), 0), _wizard(Vector2(140, 100), 2)]
	_rise.on_rising(true)
	_frames(1)
	check_equal(_rise.drawn(), 2, "both wizards")
	check(wizards[0].scale.x < 1.0 and wizards[0].scale.y > 1.0, "thinned and stretched up: %s" % wizards[0].scale)
	var first: Vector2 = wizards[0].scale
	_frames(Departure.RISE_TICKS)
	check(wizards[0].scale.x < first.x, "further each step")
	check_equal(wizards[0].scale, DepartureRise.scale_at(wizards[0].seen.size, DepartureRise.STEPS), "at its last step as the rise ends")
	check_equal(_thrown, DepartureRise.MOTES_A_STEP * DepartureRise.STEPS * 2, "motes off each wizard at each step")
	# In Flow's order (`_tell_departure`): the cover, then the rise's end.
	_rise.on_departure(true)
	_rise.on_rising(false)
	_frames(Departure.TICKS)
	check(_rise.is_rising(), "held under the loading screen")
	check_equal(wizards[0].scale, DepartureRise.scale_at(wizards[0].seen.size, DepartureRise.STEPS), "at its last step")
	_rise.on_departure(false)
	_frames(1)
	check_equal(_rise.drawn(), 0, "over")
	check_equal(wizards[0].scale, Vector2.ONE, "its own scale back")
	check_equal(wizards[1].scale, Vector2.ONE, "both")


func test_a_rise_called_off_before_the_cover_ends_at_once() -> void:
	var wizard: Actor = _wizard(Vector2(100, 100), 0)
	_rise.on_rising(true)
	_frames(6)
	check(wizard.scale != Vector2.ONE, "rising")
	_rise.on_rising(false)
	_frames(1)
	check(not _rise.is_rising(), "called off")
	check_equal(wizard.scale, Vector2.ONE, "drawn as it is")


func test_a_departure_with_no_rise_draws_nothing() -> void:
	var wizard: Actor = _wizard(Vector2(100, 100), 0)
	_rise.on_departure(true)
	_frames(10)
	_rise.on_departure(false)
	_frames(1)
	check(not _rise.is_rising(), "a run's end departs for the hub: no rise")
	check_equal(wizard.scale, Vector2.ONE, "drawn as it is")
	check_equal(_thrown, 0, "no motes")

extends "res://tests/support/suite.gd"
## The departure's beams of light (the owner, 2026-12-04; gameplay/feel/departure_rise.gd): while the
## party departs for a run (`party_rising`, Departure.RISE_TICKS), each seat's wizard turns into a
## narrow shaft of light in Smooth looks (at least 3 frames each, by whole art pixels, the shaft
## growing over the body until it covers it), then shoots up off the top of the view with the body
## behind it, leaving motes; it goes on under the HUD's cover and gives each body its own look back as
## the departure ends; a rise called off before the cover ends at once; a departure with no rise (to
## the hub) draws nothing.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")

const FRAME: float = 1.0 / 60.0
## The view's height in world pixels (the 1280 x 720 picture at 2x detail).
const VIEW_TALL: float = 360.0

var _world: Fixture
var _rise: DepartureRise
var _thrown: int = 0


func before_each() -> void:
	_world = Fixture.new(root)
	_rise = DepartureRise.new()
	root.add_child(own(_rise))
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


func _whole_art(v: float) -> bool:
	return is_equal_approx(v / DepartureRise.ART, roundf(v / DepartureRise.ART))


## Each look is held at least 3 frames (Smooth), by whole art pixels; the body thins and stretches
## up, the shaft grows from a line over it until it covers it, then narrows and stretches up.
func test_its_looks_are_smooth_and_the_shaft_covers_the_body() -> void:
	check(DepartureRise.LOOK_FRAMES >= 3, "each look at least three frames")
	check(DepartureRise.LOOKS.size() >= 3, "at least three looks between the wizard and the beam")
	var first: Vector4i = DepartureRise.LOOKS[0]
	check_equal(Vector2(first.x, first.y) * DepartureRise.ART, Vector2(DepartureRise.WIDTH, DepartureRise.HEIGHT), "it starts as the wizard is drawn")
	for i in DepartureRise.LOOKS.size():
		var look: Vector4i = DepartureRise.LOOKS[i]
		var drawn := Vector2(DepartureRise.WIDTH, DepartureRise.HEIGHT) * DepartureRise.scale_of(1.0, look)
		check(_whole_art(drawn.x) and _whole_art(drawn.y), "look %d: the body by whole art pixels (%s)" % [i, drawn])
		if i > 0:
			var before: Vector4i = DepartureRise.LOOKS[i - 1]
			check(look.x < before.x and look.y > before.y, "look %d: the body thinner and taller" % i)
			check(look.w >= before.w, "look %d: the shaft no shorter" % i)
		if i >= DepartureRise.COVERED_LOOK:
			check(look.z >= look.x and look.w >= look.y, "look %d: the shaft covers the body" % i)
		else:
			check(look.z < look.x, "look %d: the body still shows round the shaft" % i)
	for frame in DepartureRise.shoot_from():
		check_equal(DepartureRise.look_of(frame), DepartureRise.LOOKS[frame / DepartureRise.LOOK_FRAMES], "frame %d: its look" % frame)


## Then it shoots up: higher every frame, by whole pixels, the lift growing, until it is past the top
## of the view; all inside the departure, about a second of beams.
func test_it_shoots_up_off_the_view_inside_the_departure() -> void:
	check_equal(DepartureRise.lift_at(DepartureRise.shoot_from()), 0.0, "no lift before it shoots")
	var last: float = 0.0
	var gain: float = 0.0
	for frame in range(DepartureRise.shoot_from() + 1, DepartureRise.frames_to_leave() + 1):
		var lift: float = DepartureRise.lift_at(frame)
		check(lift > last, "frame %d: higher (%s after %s)" % [frame, lift, last])
		check_equal(lift, roundf(lift), "frame %d: by whole pixels" % frame)
		if lift < DepartureRise.MAX_LIFT:
			check(lift - last >= gain, "frame %d: faster" % frame)
		gain = lift - last
		last = lift
	var tall: Vector4i = DepartureRise.LOOKS.back()
	check(DepartureRise.MAX_LIFT >= VIEW_TALL + float(tall.w) * DepartureRise.ART, "past the top of the view from its bottom")
	var leaves: int = DepartureRise.frames_to_leave()
	check(leaves <= Departure.RISE_TICKS, "gone in %d frames, inside the rise's %d ticks" % [leaves, Departure.RISE_TICKS])
	check(Departure.RISE_TICKS >= 54 and Departure.RISE_TICKS <= 66, "about a second of beams (the owner), %d ticks" % Departure.RISE_TICKS)


func test_beams_draw_every_seat_and_go_on_under_the_cover() -> void:
	var wizards: Array[Actor] = [_wizard(Vector2(100, 100), 0), _wizard(Vector2(140, 100), 2)]
	_rise.on_rising(true)
	_frames(1)
	check_equal(_rise.drawn(), 2, "both wizards")
	check_equal(_rise.shafts(), 2, "a shaft each")
	check_equal(wizards[0].scale, Vector2.ONE, "drawn as it is at first, a line of light over it")
	_frames(DepartureRise.LOOK_FRAMES)
	check(wizards[0].scale.x < 1.0 and wizards[0].scale.y > 1.0, "then thinned and stretched up: %s" % wizards[0].scale)
	_frames(Departure.RISE_TICKS - 1 - DepartureRise.LOOK_FRAMES)
	var last: Vector4i = DepartureRise.LOOKS.back()
	check_equal(wizards[0].scale, DepartureRise.scale_of(wizards[0].seen.size, last), "its last look as the rise ends")
	check(_thrown >= DepartureRise.MOTES_A_STEP * DepartureRise.LOOKS.size() * 2, "motes off each wizard at each look and along its trail (%d)" % _thrown)
	# In Flow's order (`_tell_departure`): the cover, then the rise's end.
	_rise.on_departure(true)
	_rise.on_rising(false)
	_frames(Departure.TICKS)
	check(_rise.is_rising(), "on under the cover")
	check_equal(_rise.shafts(), 2, "still drawn, off the top of the view")
	_rise.on_departure(false)
	_frames(1)
	check_equal(_rise.drawn(), 0, "over")
	check_equal(_rise.shafts(), 0, "the shafts gone")
	check_equal(wizards[0].scale, Vector2.ONE, "its own scale back")
	check_equal(wizards[1].scale, Vector2.ONE, "both")


func test_a_rise_called_off_before_the_cover_ends_at_once() -> void:
	var wizard: Actor = _wizard(Vector2(100, 100), 0)
	_rise.on_rising(true)
	_frames(6)
	check(wizard.scale != Vector2.ONE, "a beam")
	_rise.on_rising(false)
	_frames(1)
	check(not _rise.is_rising(), "called off")
	check_equal(_rise.shafts(), 0, "no shaft")
	check_equal(wizard.scale, Vector2.ONE, "drawn as it is")


func test_a_departure_with_no_rise_draws_nothing() -> void:
	var wizard: Actor = _wizard(Vector2(100, 100), 0)
	_rise.on_departure(true)
	_frames(10)
	_rise.on_departure(false)
	_frames(1)
	check(not _rise.is_rising(), "a run's end departs for the hub: no beams")
	check_equal(wizard.scale, Vector2.ONE, "drawn as it is")
	check_equal(_thrown, 0, "no motes")

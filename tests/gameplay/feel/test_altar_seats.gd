extends "res://tests/support/suite.gd"
## The seats' lamps on the hub's altar (hub awakening HA6; gameplay/feel/altar_seats.gd): four on
## the altar's rug, one a seat, lit in its player colour while it is taken (from any machine: the
## bus's `seat_joined` and `seat_left`), out in Stone's dim shades while it is not; each lights and
## goes out through its stages a few frames apart (Smooth), never in one frame; nothing drawn with no
## altar standing.

const AltarSeatsScript := preload("res://gameplay/feel/altar_seats.gd")
const EventsScript := preload("res://core/events/events.gd")

const AT: Vector2 = Vector2(1000.0, 600.0)

var _bus: EventsScript = null
var _seats: AltarSeatsScript = null


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_seats = AltarSeatsScript.new()
	root.add_child(own(_seats))
	_seats.set_process(false)
	_seats.bind(_bus)


func _frames(count: int) -> void:
	for i in count:
		_seats.step_frame()


func test_a_taken_seats_lamp_lights_in_its_colour_through_its_stages() -> void:
	_bus.altar_placed.emit(true, AT)
	_bus.seat_joined.emit(2)
	var seen: Array[int] = [_seats.stages[2]]
	for i in 30:
		_frames(1)
		if _seats.stages[2] != seen[-1]:
			seen.append(_seats.stages[2])
	check_equal(seen, [0, 1, 2, 3] as Array[int], "out, the seat's shadow, its base, its light: each stage played")
	check_equal(_seats.stages[0], 0, "a seat not taken stays out")
	var light: Color = AltarSeatsScript.colour_of(2, 3, "L")
	check_equal(light, Palette.shades_of(&"player_3")[2], "lit in the seat's own colour (seat 3: green)")
	check_equal(AltarSeatsScript.colour_of(2, 0, "L"), AltarSeatsScript.DIM[2], "out: Stone's dim shades")
	for stage in AltarSeatsScript.STAGES:
		for part: String in ["L", "B", "S"]:
			check(Palette.hex_colours().has("#" + AltarSeatsScript.colour_of(0, stage, part).to_html(false)), "a palette colour at stage %d" % stage)


func test_never_in_one_frame() -> void:
	_bus.altar_placed.emit(true, AT)
	_bus.seat_joined.emit(0)
	_frames(AltarSeatsScript.STAGE_FRAMES - 1)
	check_equal(_seats.stages[0], 0, "each stage held its frames: still out")
	_frames(1)
	check_equal(_seats.stages[0], 1, "then one stage up, not more")
	_frames(AltarSeatsScript.STAGE_FRAMES * AltarSeatsScript.STAGES)
	check_equal(_seats.stages[0], AltarSeatsScript.STAGES - 1, "lit after its stages")
	_bus.seat_left.emit(0)
	_frames(1)
	check(_seats.stages[0] > 0, "nor out in one frame")
	_frames(AltarSeatsScript.STAGE_FRAMES * AltarSeatsScript.STAGES)
	check_equal(_seats.stages[0], 0, "out after its stages")


func test_four_lamps_on_the_altar_from_any_machine() -> void:
	_bus.altar_placed.emit(true, AT)
	for seat in 4:
		_bus.seat_joined.emit(seat)
	_frames(30)
	check_equal(Array(_seats.stages), [3, 3, 3, 3], "every seat taken: four lit")
	var feet: Array[Vector2] = []
	for seat in 4:
		var foot: Vector2 = _seats.foot_of(seat)
		feet.append(foot)
		check(foot.distance_to(AT) < 96.0 and foot.y > AT.y, "seat %d's lamp on the altar's rug, below its top" % (seat + 1))
		check(is_equal_approx(fposmod(foot.x, AltarSeatsScript.ART_PIXEL), 0.0) and is_equal_approx(fposmod(foot.y, AltarSeatsScript.ART_PIXEL), 0.0), "at whole art pixels")
	check(feet[0].x < feet[1].x and feet[2].x < feet[3].x and feet[0].x == feet[2].x, "a cushion each: seats 1 and 2, 3 and 4 beside one another")
	check(feet[0].y == feet[1].y and feet[2].y == feet[3].y and feet[0].y < feet[2].y, "seats 1 and 2 above, 3 and 4 below")
	check_equal(_seats.z_index, RoomBase.FLOOR_Z + 2, "on the floor under the bodies and the light, so the dark hides them")
	_bus.seat_left.emit(1)
	_bus.seat_joined.emit(7)
	_frames(30)
	check_equal(Array(_seats.stages), [3, 0, 3, 3], "a seat that leaves goes out; no seat past four")


func test_the_lamps_wait_for_an_altar() -> void:
	_bus.seat_joined.emit(0)
	_bus.altar_placed.emit(false, Vector2.ZERO)
	check_equal(_seats.stages[0], AltarSeatsScript.STAGES - 1, "the hub left: a taken seat's lamp waits lit for the next altar")
	_bus.altar_placed.emit(true, AT)
	check_equal(_seats.foot_of(0), AT + AltarSeatsScript.PLACES[0], "drawn at the altar where it stands")

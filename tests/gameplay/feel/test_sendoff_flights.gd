extends "res://tests/support/suite.gd"
## A staff sent home, as it is drawn (kept staffs KS3; gameplay/feel/sendoff_flights.gd): it goes from its player to the
## pouch, is drawn down, and flies up until it is gone, without a jump; four fly at once, apart.

const FRAME: float = 1.0 / 60.0
const SLING: Vector2 = Vector2(100, 200)
const FROM: Vector2 = Vector2(60, 230)
## The farthest a staff moves in a frame, at the fastest it flies (world pixels).
const A_FRAME: float = 16.0

var _flights: SendoffFlights
var _cues: Array = []
var _thrown: int = 0


func before_each() -> void:
	_flights = SendoffFlights.new()
	_cues.clear()
	_thrown = 0
	_flights.play_cue = func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: _cues.append(cue)
	_flights.throw = func(_at: Vector2, count: int, _colour: Color) -> void: _thrown += count
	root.add_child(own(_flights))


func _flight(seat: int) -> SendoffFlights.Flight:
	var one := SendoffFlights.Flight.new()
	one.seat = seat
	one.from = FROM
	one.sling = SLING
	return one


func test_it_moves_and_shrinks_without_a_jump() -> void:
	var one: SendoffFlights.Flight = _flight(3)
	check_equal(SendoffFlights.place_at(one, 0.0), FROM, "from its player")
	var drawn: Vector2 = SendoffFlights.place_at(one, SendoffFlights.DRAWN)
	check(absf(drawn.y - (SLING + SendoffFlights.POUCH).y - SendoffFlights.PULL) < 0.1 and absf(drawn.x - SLING.x) < 8.0, "drawn down in the pouch")
	check(SendoffFlights.place_at(one, SendoffFlights.OVER).y <= SLING.y + SendoffFlights.HIGH + 0.1, "and up")
	var at: Vector2 = FROM
	var size: float = 0.0
	var bands: float = 0.0
	var seconds: float = 0.0
	while seconds < SendoffFlights.OVER:
		seconds += FRAME
		var next: Vector2 = SendoffFlights.place_at(one, seconds)
		check(next.distance_to(at) <= A_FRAME, "%.2f s: moved %s" % [seconds, next - at])
		check(absf(SendoffFlights.size_at(seconds) - size) < 0.1, "%.2f s: its size" % seconds)
		check(absf(SendoffFlights.bands_at(seconds) - bands) < 0.2, "%.2f s: its bands" % seconds)
		at = next
		size = SendoffFlights.size_at(seconds)
		bands = SendoffFlights.bands_at(seconds)
	check_equal([size, bands], [0.0, 0.0], "nothing left at the end")


func test_four_fly_at_once_each_on_its_own_lane() -> void:
	var staff := KeptStaff.new()
	for seat in 4:
		_flights.send(seat, seat, staff, FROM, SLING)
	check_equal(_flights.count(), 4, "nobody's waits")
	var ends: Dictionary = {}
	for seat in 4:
		ends[SendoffFlights.place_at(_flight(seat), SendoffFlights.GONE).x] = true
	check_equal(ends.size(), 4, "apart as they go")
	for frame in ceili(SendoffFlights.OVER / FRAME) + 1:
		_flights.step(FRAME)
	check_equal([_flights.count(), _cues.size()], [0, 4], "over, let go once each")
	check_equal(_thrown, 4 * (SendoffFlights.MOTES + SendoffFlights.STAR_MOTES), "its motes")

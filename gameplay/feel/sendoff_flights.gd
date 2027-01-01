class_name SendoffFlights
extends Node2D
## A staff sent home as the view draws it (`staff_sent_home`; kept staffs KS3, docs/milestones/kept-staffs.md, "The
## Sendoff, the room"): it floats from its player into the slingshot's pouch, two bands of light from the glass balls
## take hold of it and draw it down, and they let go: it shoots up as a comet in its player's colour, smaller and smaller,
## until a last small star blinks where it went.
##
## Smooth (docs/STYLE.md): one clock a flight, each part beginning where the one before ends. Any number fly at once, each
## player's on a lane of its own. A child of Feel, top level, over the bodies; view only, on the view's clock.

const VIEW_ONLY: bool = true
## Over the bodies, as `DepartureRise`.
const Z: int = 19
## When each part ends (seconds from the send).
const IN_POUCH: float = 0.5
## And how long it takes to come up out of its player's hands.
const COMES: float = 0.3
const DRAWN: float = 1.05
const GONE: float = 1.7
const OVER: float = 2.4
## The slingshot's glass balls and its pouch, from where it stands (tools/slingshot_art.py), how far the pouch is
## drawn down, and how high over its foot a staff is gone.
const BALL: Vector2 = Vector2(24.0, -79.0)
const POUCH: Vector2 = Vector2(0.0, -27.0)
const PULL: float = 13.0
const HIGH: float = -158.0
## How high the staff hops on its way to the pouch, and how far two players' lanes are apart as they go up.
const HOP: float = 22.0
const LANE: float = 20.0
## And how far apart they lie in the pouch.
const POUCH_LANE: float = 4.0
const TREMBLE: float = 0.7
## The comet's tail: how long it grows (world pixels) and how wide it is at the staff.
const TAIL: float = 62.0
const TAIL_WIDE: float = 9.0
const STAR: float = 6.0
const BAND_WIDE: float = 1.5
## The staff's frame pointing up, in world units (content/wizard/README.md), and its grip there.
const FRAME: float = 48.0
const UP_COLUMN: int = 12
const GRIP: Vector2 = Vector2(24.0, 27.0)
## The cue as the bands let go, and the motes then and at the star.
const LET_GO: StringName = &"leap_start"
const MOTES: int = 6
const STAR_MOTES: int = 3


class Flight:
	extends RefCounted
	var seat: int = 0
	var head: Texture2D = null
	var ramp: int = 0
	## Where it left its player and where its slingshot stands (world pixels), and its clock.
	var from: Vector2 = Vector2.ZERO
	var sling: Vector2 = Vector2.ZERO
	var clock: float = 0.0


## A head's colour and its light by player ramp, the staff of an id (its look), and what plays a cue and throws motes
## (`play_cue` as `Feel._play_look_cue`; `throw`: at, count, colour; invalid: none). Feel's.
var colour_of: Callable = Callable()
var staff_of: Callable = Callable()
var play_cue: Callable = Callable()
var throw: Callable = Callable()
var _flights: Array[Flight] = []


func _ready() -> void:
	top_level = true
	z_index = Z


## Seat `seat`'s staff `staff`, of a wizard of ramp `ramp` at `from`, is sent from the slingshot standing at `sling`.
func send(seat: int, ramp: int, staff: KeptStaff, from: Vector2, sling: Vector2) -> void:
	var look: StaffBase = staff_of.call(staff.id) as StaffBase if staff_of.is_valid() else null
	var one := Flight.new()
	one.seat = seat
	one.ramp = ramp
	one.head = look.head if look != null else null
	one.from = from
	one.sling = sling
	_flights.append(one)


## How many are in the air (tests).
func count() -> int:
	return _flights.size()


func clear() -> void:
	_flights.clear()
	queue_redraw()


func step(delta: float) -> void:
	if _flights.is_empty():
		return
	for at in range(_flights.size() - 1, -1, -1):
		var one: Flight = _flights[at]
		var was: float = one.clock
		one.clock += maxf(delta, 0.0)
		if was < DRAWN and one.clock >= DRAWN:
			if play_cue.is_valid():
				play_cue.call(LET_GO, 0, one.sling + POUCH, Vector2.UP, 1.0)
			_throw(one, place_at(one, DRAWN), MOTES)
		if was < GONE and one.clock >= GONE:
			_throw(one, place_at(one, GONE), STAR_MOTES)
		if one.clock >= OVER:
			_flights.remove_at(at)
	queue_redraw()


func _throw(one: Flight, at: Vector2, motes: int) -> void:
	if throw.is_valid():
		throw.call(at, motes, _light(one))


func _light(one: Flight) -> Color:
	return colour_of.call(one.ramp) as Color if colour_of.is_valid() else Color.WHITE


## Where the grip of `one`'s staff is `seconds` into its flight (world pixels).
static func place_at(one: Flight, seconds: float) -> Vector2:
	var side: float = float(one.seat) - 1.5
	var pouch: Vector2 = one.sling + POUCH + Vector2(side * POUCH_LANE, 0.0)
	if seconds < IN_POUCH:
		var t: float = smoothstep(0.0, IN_POUCH, seconds)
		return one.from.lerp(pouch, t) - Vector2(0.0, sin(t * PI) * HOP)
	if seconds < DRAWN:
		# Drawn down slower and slower, trembling more the tighter the bands are.
		var t: float = (seconds - IN_POUCH) / (DRAWN - IN_POUCH)
		var tight: float = 1.0 - (1.0 - t) * (1.0 - t)
		return pouch + Vector2(sin(seconds * 70.0) * TREMBLE * tight * (1.0 - t), PULL * tight)
	var gone: float = clampf((seconds - DRAWN) / (GONE - DRAWN), 0.0, 1.0)
	# Fastest as it is let go, slowing into the distance.
	var far: float = 1.0 - pow(1.0 - gone, 2.5)
	return pouch + Vector2(side * LANE * gone * gone, lerpf(PULL, HIGH - POUCH.y, far))


## How large the staff is drawn then (0 to 1): it grows out of its player's hands, is whole until it is let go, none as it is
## gone.
static func size_at(seconds: float) -> float:
	return smoothstep(0.0, COMES, seconds) * (1.0 - smoothstep(DRAWN + 0.1, GONE, seconds))


## How strong the bands are then: they take hold as it is drawn, and go as they have snapped up.
static func bands_at(seconds: float) -> float:
	return smoothstep(IN_POUCH - 0.1, IN_POUCH + 0.15, seconds) * (1.0 - smoothstep(DRAWN + 0.05, DRAWN + 0.25, seconds))


func _draw() -> void:
	for one: Flight in _flights:
		_draw_flight(one)


func _draw_flight(one: Flight) -> void:
	var at: Vector2 = place_at(one, one.clock)
	var light: Color = _light(one)
	_draw_bands(one, at, light)
	if one.clock > DRAWN:
		_draw_tail(one, at, light)
	var size: float = size_at(one.clock)
	if one.head != null and size > 0.0:
		var detail: float = float(ArtDetail.of(one.head))
		draw_set_transform(at, 0.0, Vector2.ONE * size)
		draw_texture_rect_region(one.head, Rect2(-GRIP, Vector2(FRAME, FRAME)), Rect2(Vector2(UP_COLUMN, one.ramp) * FRAME * detail, Vector2(FRAME, FRAME) * detail))
		draw_set_transform(Vector2.ZERO)
	_draw_star(place_at(one, GONE), one.clock, light)


## The two bands of light from the balls to the staff; let go, they spring up to the line between the balls.
func _draw_bands(one: Flight, at: Vector2, light: Color) -> void:
	var strength: float = bands_at(one.clock)
	if strength <= 0.0:
		return
	var hold: Vector2 = at
	if one.clock > DRAWN:
		hold = place_at(one, DRAWN).lerp(one.sling + Vector2(0.0, BALL.y), smoothstep(DRAWN, DRAWN + 0.15, one.clock))
	for side: float in [-1.0, 1.0]:
		var ball: Vector2 = one.sling + Vector2(BALL.x * side, BALL.y)
		draw_line(ball, hold, Color(light, 0.35 * strength), BAND_WIDE * 2.5, true)
		draw_line(ball, hold, Color(Palette.WHITE_HOT, 0.85 * strength), BAND_WIDE * 0.6, true)


func _draw_tail(one: Flight, at: Vector2, light: Color) -> void:
	var since: float = one.clock - DRAWN
	var strength: float = smoothstep(0.0, 0.08, since) * (1.0 - smoothstep(GONE, GONE + 0.2, one.clock))
	if strength <= 0.0:
		return
	var size: float = lerpf(0.15, 1.0, size_at(one.clock))
	var back: Vector2 = place_at(one, maxf(one.clock - 0.12, DRAWN))
	var length: float = minf(at.distance_to(back), TAIL)
	if length < 1.0:
		return
	var way: Vector2 = at.direction_to(back)
	var side: Vector2 = way.orthogonal() * TAIL_WIDE * 0.5 * size
	var end: Vector2 = at + way * length
	draw_polygon(PackedVector2Array([at - side, at + side, end]), PackedColorArray([Color(light, 0.8 * strength), Color(light, 0.8 * strength), Color(light, 0.0)]))
	draw_polygon(PackedVector2Array([at - side * 0.4, at + side * 0.4, at + way * length * 0.6]), PackedColorArray([Color(Palette.WHITE_HOT, strength), Color(Palette.WHITE_HOT, strength), Color(light, 0.0)]))


## The last star: it opens as the staff is gone, and closes.
func _draw_star(at: Vector2, seconds: float, light: Color) -> void:
	var t: float = clampf((seconds - GONE + 0.1) / (OVER - GONE + 0.1), 0.0, 1.0)
	var arm: float = sin(t * PI) * STAR
	if arm <= 0.05:
		return
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		var side: Vector2 = way.orthogonal() * arm * 0.16
		draw_colored_polygon(PackedVector2Array([at - side, at + way * arm, at + side]), light)
	draw_circle(at, arm * 0.22, Palette.WHITE_HOT)

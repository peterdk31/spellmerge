extends "res://gameplay/feel/trick_show.gd"
## The endless scarf in the Magician's show (docs/milestones/magician.md, "The endless scarf";
## `ScarfTrickBase`): his hat stands beside him, his gloves pull hand over hand, and the cloth runs out of it
## along the knots' places (`scarf_shown`), a silk of its own from each knot to the next. The knots stand
## where the simulation has them and are drawn here (their bodies only take the hits); the cloth sways between
## them, the more where they are open. At the end it is all pulled back into the hat, the rabbit at its end.
##
## **The curve** is made once, as the knots' places are first told, a point every STEP; a frame only moves
## its points along their normals and cuts it at `_out`, so nothing is made a frame.

const RABBIT: Texture2D = preload("res://art/magician/rabbit@2x.png")
const KNOTS: Texture2D = preload("res://art/magician/knots@2x.png")
const KNOT_SIZE: Vector2 = Vector2(14.0, 11.0)
## The silks along the cloth, in the order of the knots' strip (tools/magician_art.py, `SILKS`); a knot is
## `KNOT_SHIFT` on, so it stands out from both silks it ties.
const SILKS: Array[StringName] = [&"spark", &"void", &"ice", &"bone"]
const KNOT_SHIFT: int = 2

## The hat's mouth over where it stands, and the cloth's way from it over the stage's side to the first knot.
const MOUTH: Vector2 = Vector2(0.0, -7.0)
const OVER_STAGE: Array[Vector2] = [Vector2(36.0, -62.0), Vector2(58.0, -64.0), Vector2(94.0, -50.0)]
## The curve's points, how far it goes on past the last knot out, and the most points it has.
const STEP: float = 8.0
const TAIL: float = 24.0
## How wide the cloth is, its outline and the light along it.
const WIDTH: float = 7.0
const OUTLINE_WIDTH: float = 9.0
const GLEAM_WIDTH: float = 1.5
const GLEAM: Vector2 = Vector2(0.0, -1.75)
## How far it sways, how fast, and how near a tied knot it is held still.
const SWAY: float = 3.0
const SWAY_SPEED: float = 1.7
const HELD: float = 28.0
## How long a knot takes to come and to open.
const COME_SECONDS: float = 0.3
const OPEN_SECONDS: float = 0.45
## How near the cloth's end a knot begins to go as it is all pulled back.
const GOES_WITHIN: float = 16.0
## His hat leaves his glove this long before the drum roll is over.
const HAT_DOWN: float = 0.9
const HAT_SECONDS: float = 0.45
## The end: the rabbit is seen, then all of it goes back into the hat.
const BACK_FROM: float = 0.45
const BACK_SECONDS: float = 1.0
## He says he is nearly out of it this long before he is.
const NEARLY: float = 6.0
const STAR_FLIES: float = 0.6

var _scarf: ScarfTrickBase = null
## As told: the knots' places from the zone's middle, what each is and who opened it.
var _places: PackedVector2Array = PackedVector2Array()
var _knots: PackedByteArray = PackedByteArray()
var _openers: PackedInt32Array = PackedInt32Array()
## The curve: its points, the way each sways, how far along each is; each knot's distance along it.
var _curve: PackedVector2Array = PackedVector2Array()
var _normals: PackedVector2Array = PackedVector2Array()
var _along: PackedFloat32Array = PackedFloat32Array()
var _knot_along: PackedFloat32Array = PackedFloat32Array()
## How much of it is out, how fast it runs, and how much was out as the end began.
var _out: float = 0.0
var _speed: float = 0.0
var _out_at_end: float = 0.0
## By knot: how far it has come and opened (0 to 1).
var _come: PackedFloat32Array = PackedFloat32Array()
var _opened: PackedFloat32Array = PackedFloat32Array()
## By silk (a knot's number, the last past the last knot): its points this frame. Kept.
var _bands: Array[PackedVector2Array] = []
## Where it ends, and in which silk.
var _tip: Vector2 = Vector2.ZERO
var _tip_silk: int = 0
var _stroke: float = 0.0
var _stroke_speed: float = 0.0
var _shades: Array[PackedColorArray] = []


func setup(rules: TrickBase, room: int, middle: Vector2) -> void:
	_scarf = rules as ScarfTrickBase
	super(rules, room, middle)
	for silk: StringName in SILKS:
		_shades.append(Palette.shades_of(silk))


## The knots as the simulation has them now (`scarf_shown`).
func tell_scarf(places: PackedVector2Array, knots: PackedByteArray, openers: PackedInt32Array) -> void:
	_still = false
	var fresh: bool = _places.is_empty()
	var out: float = _goal()
	if fresh:
		for at in places.size():
			_places.append(places[at] - position)
		_make_curve()
		_come.resize(places.size())
		_opened.resize(places.size())
	for at in knots.size():
		if not fresh and knots[at] == TrickLook.Knot.OPEN and _knots[at] != TrickLook.Knot.OPEN:
			_knot_opens(at, knots.count(TrickLook.Knot.OPEN))
	_knots = knots
	_openers = openers
	if fresh and (_is_ending() or _round > 1 or knots.count(TrickLook.Knot.OPEN) > 0 or _time >= _scarf.slide_seconds):
		# A show that begins in the middle: all of it as it stands.
		_out = _goal()
		_hat_free = 1.0
		_hat_shown = 1.0
		for at in knots.size():
			_come[at] = 1.0 if knots[at] != TrickLook.Knot.TO_COME else 0.0
			_opened[at] = 1.0 if knots[at] == TrickLook.Knot.OPEN else 0.0
		if _is_ending():
			_out_at_end = _out
			_console()
	if _goal() > out:
		# A pull's, never slower for a knot opened as it runs.
		_speed = maxf(_goal() - _out, 0.0) / _scarf.slide_seconds


func _knot_opens(at: int, open: int) -> void:
	_sound(SOUND_TAP, _places[at], 0.0, 0.9 + 0.05 * open)
	if _open > 0.0 and confetti.is_valid():
		confetti.call(position + _places[at], Vector2.UP, 14, 0.5)


## How much of the cloth is out once the last pull has run: to its last knot, and a tail.
func _goal() -> float:
	var out: int = _knots.size() - _knots.count(TrickLook.Knot.TO_COME)
	return _knot_along[out - 1] + TAIL if out > 0 else 0.0


## How much of the cloth is out (pixels along it), and whether it reaches knot `at` (tests).
func cloth_out() -> float:
	return _out


func is_reached(at: int) -> bool:
	return _out >= _knot_along[at]


# --- The curve ------------------------------------------------------------------------------------


## A smooth line from the hat over the stage's side through every knot, and past the last.
func _make_curve() -> void:
	var through := PackedVector2Array([_hat_rest + MOUTH])
	for at: Vector2 in OVER_STAGE:
		through.append(at)
	var first: int = through.size()
	through.append_array(_places)
	var last: Vector2 = through[-1]
	through.append(last + (last - through[-2]).normalized() * TAIL * 1.5)
	_knot_along.resize(_places.size())
	_curve.append(through[0])
	_along.append(0.0)
	for at in through.size() - 1:
		var before: Vector2 = through[maxi(at - 1, 0)]
		var after: Vector2 = through[mini(at + 2, through.size() - 1)]
		var steps: int = maxi(ceili(through[at].distance_to(through[at + 1]) / STEP), 1)
		for step in range(1, steps + 1):
			var point: Vector2 = through[at].cubic_interpolate(through[at + 1], before, after, float(step) / steps)
			_along.append(_along[-1] + point.distance_to(_curve[-1]))
			_curve.append(point)
		if at + 1 >= first and at + 1 - first < _knot_along.size():
			_knot_along[at + 1 - first] = _along[-1]
	for at in _curve.size():
		_normals.append((_curve[mini(at + 1, _curve.size() - 1)] - _curve[maxi(at - 1, 0)]).orthogonal().normalized())
	for at in _places.size() + 1:
		_bands.append(PackedVector2Array())


## How far point `at`, of the silk before knot `knot`, may sway (0 to 1): not at the hat, nor at a tied knot.
func _loose(at: int, knot: int) -> float:
	var held: float = clampf(_along[at] / HELD, 0.0, 1.0)
	if knot > 0:
		held = minf(held, maxf(_opened[knot - 1], (_along[at] - _knot_along[knot - 1]) / HELD))
	if knot < _knot_along.size():
		held = minf(held, maxf(_opened[knot], (_knot_along[knot] - _along[at]) / HELD))
	return held


## The silks' points as the cloth lies now, cut where it ends.
func _lay_cloth() -> void:
	for band in _bands:
		band.clear()
	var knot: int = 0
	var was := Vector2.ZERO
	for at in _curve.size():
		var point: Vector2 = _curve[at] + _normals[at] * sin(_clock * SWAY_SPEED - _along[at] * 0.045) * SWAY * _loose(at, knot)
		if _along[at] >= _out:
			if at > 0:
				point = was.lerp(point, (_out - _along[at - 1]) / maxf(_along[at] - _along[at - 1], 0.001))
			_bands[knot].append(point)
			_tip = point
			_tip_silk = knot
			return
		_bands[knot].append(point)
		_tip = point
		_tip_silk = knot
		was = point
		if knot < _knot_along.size() and _along[at] >= _knot_along[knot]:
			# The next silk begins at the knot itself.
			knot += 1
			_bands[knot].append(point)


# --- What the show gives --------------------------------------------------------------------------


## One lamp a player: lit once they opened a knot.
func _trick_won(seat: int, _at_once: bool) -> int:
	return 1 if _right[seat] > 0 else 0


func _trick_success() -> int:
	var open: int = _knots.count(TrickLook.Knot.OPEN)
	if open == 0:
		return 0
	if open == _knots.size():
		return 3
	return 2 if open >= _knots.size() * _scarf.good_share else 1


## A coin for who opened some, when it was not enough.
func _trick_consoles(_seat: int) -> bool:
	return _trick_success() == 1


## To the last knot they opened.
func _trick_coin_to(seat: int) -> Vector2:
	var at: int = _openers.rfind(seat)
	return _places[at] if at >= 0 else super(seat)


func _trick_phase_begun() -> void:
	if _phase == TrickLook.Phase.FINALE:
		_out_at_end = _out


func _trick_footlights() -> float:
	return FOOTLIGHTS * (1.0 - _time / _scarf.scarf_seconds) if _phase == TrickLook.Phase.SCARF else float(FOOTLIGHTS)


## The limelights lie on the last pull's knots.
func _trick_lamp(lamp: int) -> Vector3:
	var out: int = _knots.size() - _knots.count(TrickLook.Knot.TO_COME)
	var at: Vector2 = _places[clampi(out - LAMPS.size() + lamp, 0, _places.size() - 1)] if out > 0 else TrickLook.PLACES[lamp]
	return Vector3(at.x, at.y, 0.45)


## The star goes into the hat, and the scarf comes out.
func _trick_star() -> Vector3:
	var t: float = _smooth(clampf(_time / STAR_FLIES, 0.0, 1.0)) if _phase == TrickLook.Phase.SCARF else 1.0
	var at: Vector2 = _star_from.lerp(_hat_rest + MOUTH, t)
	return Vector3(at.x, at.y, STAR_UP * (1.0 - t) + sin(t * PI) * 24.0)


func _trick_star_shown() -> float:
	return clampf((STAR_FLIES - _time) / STAR_FADE, 0.0, 1.0) if _phase == TrickLook.Phase.SCARF else 0.0


func _trick_moments(_near: bool) -> void:
	if _passes(_scarf.scarf_seconds - NEARLY):
		_say(_rules.wrong, 0)


func _trick_act(_sway: float) -> void:
	_to_hat = true
	# Hand over hand at the hat's mouth.
	var mouth: Vector2 = _hat_rest + MOUTH - _him
	var up: float = 0.5 + 0.5 * sin(_stroke)
	_to_left = mouth + Vector2(-5.0, -3.0 - 15.0 * up)
	_to_right = mouth + Vector2(6.0, -3.0 - 15.0 * (1.0 - up))
	_to_shapes = Vector2i(Glove.GRIP, Glove.GRIP)
	_to_lean += 0.05 + (up - 0.5) * 0.05
	_look = Vector2(1.0, 1.0)
	_mood = Face.Mood.RAISED if _stroke_speed < 5.0 else Face.Mood.NEUTRAL


func _trick_follow(delta: float, _follow: float) -> void:
	var stands: bool = _phase == TrickLook.Phase.SCARF or (_phase == TrickLook.Phase.ROLL and _time > _scarf.roll_seconds - HAT_DOWN) or (_is_ending() and _time < BACK_FROM + BACK_SECONDS)
	_hat_free = move_toward(_hat_free, 1.0 if stands else 0.0, delta / HAT_SECONDS)
	if _places.is_empty():
		return
	if _is_ending():
		_out = _out_at_end * (1.0 - _smooth(clampf((_time - BACK_FROM) / BACK_SECONDS, 0.0, 1.0)))
	else:
		_out = move_toward(_out, _goal(), _speed * delta)
	_stroke_speed = move_toward(_stroke_speed, 16.0 if _out < _goal() else 2.5, delta * 60.0)
	_stroke += _stroke_speed * delta
	for at in _places.size():
		_come[at] = move_toward(_come[at], 1.0 if _out >= _knot_along[at] else 0.0, delta / COME_SECONDS)
		if _is_ending():
			# It goes with the cloth.
			_come[at] = minf(_come[at], clampf((_out - _knot_along[at]) / GOES_WITHIN, 0.0, 1.0))
		_opened[at] = move_toward(_opened[at], 1.0 if _knots[at] == TrickLook.Knot.OPEN else 0.0, delta / OPEN_SECONDS)


# --- Drawing --------------------------------------------------------------------------------------


func _trick_draw_floor(on: Node2D) -> void:
	if _out <= 0.0:
		return
	_lay_cloth()
	on.draw_set_transform(Vector2(0.0, 3.0))
	for at in range(1, _bands.size()):
		if _bands[at].size() > 1:
			on.draw_polyline(_bands[at], Color(Palette.OUTLINE, 0.35), WIDTH)
	on.draw_set_transform(Vector2.ZERO)
	for band in _bands:
		if band.size() > 1:
			on.draw_polyline(band, Palette.OUTLINE, OUTLINE_WIDTH)
	on.draw_circle(_tip, OUTLINE_WIDTH * 0.5, Palette.OUTLINE)
	for at in _bands.size():
		if _bands[at].size() > 1:
			var shades: PackedColorArray = _shades[at % SILKS.size()]
			on.draw_polyline(_bands[at], shades[1], WIDTH)
			on.draw_set_transform(GLEAM)
			on.draw_polyline(_bands[at], shades[2], GLEAM_WIDTH)
			on.draw_set_transform(-GLEAM)
			on.draw_polyline(_bands[at], shades[0], GLEAM_WIDTH)
			on.draw_set_transform(Vector2.ZERO)
	on.draw_circle(_tip, WIDTH * 0.5, _shades[_tip_silk % SILKS.size()][1])
	for at in _places.size():
		_draw_knot(on, at)


## A knot: it comes with a bounce as the cloth reaches it, and as it opens it grows and is gone.
func _draw_knot(on: Node2D, at: int) -> void:
	var open: float = _opened[at]
	if _come[at] <= 0.0 or open >= 1.0:
		return
	var size: float = _come[at] + sin(_come[at] * PI) * 0.35
	on.draw_set_transform(_places[at], sin(_clock * 2.3 + at) * 0.08 + open * 0.9, Vector2.ONE * size * (1.0 + open * 0.8))
	var from := Rect2(Vector2(((at + KNOT_SHIFT) % SILKS.size()) * KNOT_SIZE.x * 2.0, 0.0), KNOT_SIZE * 2.0)
	on.draw_texture_rect_region(KNOTS, Rect2(-KNOT_SIZE * 0.5, KNOT_SIZE), from, Color(1.0, 1.0, 1.0, 1.0 - open))
	on.draw_set_transform(Vector2.ZERO)


## The rabbit, tied to the scarf's end all along: up out of it, and home with it.
func _trick_draw_over(on: Node2D) -> void:
	if not _is_ending() or _out <= 0.0 or _places.is_empty():
		return
	var up: float = _smooth(clampf(_time / 0.3, 0.0, 1.0)) * clampf(_out / 40.0, 0.0, 1.0)
	var size: Vector2 = RABBIT.get_size() * 0.5
	on.draw_set_transform(_tip - Vector2(0.0, absf(sin(_time * 9.0)) * 4.0 - 4.0), 0.0, Vector2.ONE * up)
	on.draw_texture_rect(RABBIT, Rect2(Vector2(-size.x * 0.5, -size.y), size), false)
	on.draw_set_transform(Vector2.ZERO)


## Each knot still tied glows a little in its silk; one that opens flashes in its player's colour.
func _trick_draw_light(on: Node2D) -> void:
	for at in _places.size():
		if _come[at] <= 0.0:
			continue
		var tied: float = _come[at] * (1.0 - _opened[at])
		_glow(on, _places[at], 30.0, _shades[(at + KNOT_SHIFT) % SILKS.size()][2], tied * (0.3 + sin(_clock * 3.0 + at) * 0.08))
		if _opened[at] > 0.0 and _opened[at] < 1.0 and _openers[at] >= 0:
			_glow(on, _places[at], 40.0 + 60.0 * _opened[at], _seat_shades(_openers[at])[2], sin(_opened[at] * PI) * 0.9)

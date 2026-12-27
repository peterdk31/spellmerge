extends "res://gameplay/feel/ending/ending_place.gd"
## The farewell as it is seen in his room (docs/milestones/wizard-boss.md, "Afterwards"): he is dead, and the party goes
## home by itself, one after another down the hole they once fell through. Whoever was down goes too. What he left lying
## (his hat, the Favourite) stays, and is not this one's to draw.

const DoubleScript := preload("res://gameplay/feel/ending/staff_double.gd")

## Seconds into the beat the first leaps, the next after each, and how much longer the last one waits.
const FIRST_LEAPS: float = 0.7
const EACH_LEAPS: float = 0.42
const LAST_WAITS: float = 0.3
## Seconds a leap takes by how far it is (world units a second), at the least and the most; how high it goes.
const PACE: float = 420.0
const LEAP_LEAST: float = 0.5
const LEAP_MOST: float = 0.85
const HIGH: float = 64.0
## How long it is seen falling past the lip, and how fast (units a second²).
const FALLS_FOR: float = 0.5
const FALLS: float = 900.0
## It crouches before it leaps (seconds), its eyes shut a moment.
const GATHERS: float = 0.25
## What it goes off into as it falls.
const DEEP := Color(0.10, 0.08, 0.16)
## Over everything of the room.
const LEAPER_Z: int = 23
## Where the camera looks, from the hole.
const LOOKS: Vector2 = Vector2(0.0, -50.0)

## The seats in the order they go.
var order: PackedInt32Array = PackedInt32Array()

var _mouth: Polygon2D = Polygon2D.new()
## By their place in `order`: the body, its double (null: it had none to go from), where its grip was and which way its head pointed.
var _bodies: Array[Actor] = []
var _doubles: Array[DoubleScript] = []
var _from: PackedVector2Array = PackedVector2Array()
var _columns: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	top_level = true
	_mouth.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_mouth.z_as_relative = false
	_mouth.z_index = LEAPER_Z
	add_child(_mouth)


## The seats `seats` go, in their order, from where their bodies in `table` stand.
func cast(seats: PackedInt32Array, table: ActorsScript) -> void:
	clear(table)
	order = seats
	lay_mouth(_mouth)
	for seat in order:
		var body: Actor = body_of(table, seat)
		var double: DoubleScript = null
		if body != null:
			double = DoubleScript.new()
			double.copy(body)
			double.z_as_relative = false
			double.z_index = LEAPER_Z
			double.visible = false
			add_child(double)
		_bodies.append(body)
		_doubles.append(double)
		_from.append(hole)
		_columns.append(DoubleScript.UP)
		if body != null:
			_take_stand(_from.size() - 1)


func step(clock: EndingClock, table: ActorsScript, delta: float) -> void:
	sees = Vector2(640.0, 360.0)
	looks_at = hole + LOOKS
	var on: float = clock.since(EndingBeats.FAREWELL)
	for i in order.size():
		var into: float = on - leaps_at(i, order.size())
		if into < -GATHERS:
			_step_waiting(i, table, delta)
		else:
			_step_leaper(i, into, delta)


## Every body is seen again, and nobody leaps.
func clear(table: ActorsScript) -> void:
	rest_eyes(table)
	for body: Variant in _bodies:
		if is_instance_valid(body):
			show_body(body as Actor, true)
	for double in _doubles:
		if double != null:
			double.queue_free()
	_bodies.clear()
	_doubles.clear()
	_from.clear()
	_columns.clear()
	order = PackedInt32Array()


## When the `i`th of `count` leaves the ground (seconds into the beat): the last one after a moment more.
static func leaps_at(i: int, count: int) -> float:
	return FIRST_LEAPS + EACH_LEAPS * float(i) + (LAST_WAITS if i == count - 1 and count > 1 else 0.0)


## Leaper `i` stands yet and watches the hole. One that leaves the game now goes with its body.
func _step_waiting(i: int, table: ActorsScript, delta: float) -> void:
	if _doubles[i] == null:
		return
	if not is_instance_valid(_bodies[i]) or body_of(table, order[i]) != _bodies[i]:
		_doubles[i].queue_free()
		_doubles[i] = null
		return
	watch(order[i], _bodies[i], hole, -1, delta)
	_take_stand(i)


## Leaper `i` sets off from where its body is drawn now, as it points.
func _take_stand(i: int) -> void:
	_from[i] = eyes_of(_bodies[i])
	var sprite := _bodies[i].get_node_or_null(^"Sprite") as Sprite2D
	if sprite != null:
		_columns[i] = sprite.frame_coords.x


## Leaper `i`, `into` seconds after it left the ground (below 0: it gathers itself).
func _step_leaper(i: int, into: float, delta: float) -> void:
	var double: DoubleScript = _doubles[i]
	if double == null:
		return
	# (Whoever leaves the game in the air is still seen to go.)
	if is_instance_valid(_bodies[i]):
		show_body(_bodies[i], false)
	var over: Vector2 = hole + Vector2(0.0, -8.0)
	var takes: float = clampf(_from[i].distance_to(over) / PACE, LEAP_LEAST, LEAP_MOST)
	var gone: float = into - takes
	double.visible = gone < FALLS_FOR
	if not double.visible:
		return
	# It turns upright, a direction at a time and the short way, as a staff turns.
	var way: int = posmod(DoubleScript.UP - _columns[i] + StaffLook.DIRECTIONS / 2, StaffLook.DIRECTIONS) - StaffLook.DIRECTIONS / 2
	double.column = _columns[i] + roundi(float(way) * smoothstep(-GATHERS, 0.15, into))
	double.shut = into > -0.1 and into < 0.06
	double.mood = Face.Mood.NEUTRAL if into < 0.1 else Face.Mood.RAISED
	if gone > 0.0:
		if double.get_parent() != _mouth:
			double.reparent(_mouth, true)
			double.settle()
			double.z_as_relative = true
			double.z_index = 0
		double.look = Vector2i(0, 1)
		double.modulate = Color.WHITE.lerp(DEEP, smoothstep(0.1, 0.42, gone))
		double.lay(_mouth.to_local(over + Vector2(0.0, _falls_from(takes) * gone + 0.5 * FALLS * gone * gone)), 0.0, delta)
		return
	var share: float = clampf(into / takes, 0.0, 1.0)
	var down: float = 5.0 * smoothstep(-GATHERS, -0.05, into) * (1.0 - smoothstep(-0.05, 0.05, into))
	double.look = Vector2i(signi(roundi((over.x - _from[i].x) / 40.0)), 1)
	double.lay(_from[i].lerp(over, share) + Vector2(0.0, down - HIGH * 4.0 * share * (1.0 - share)), 0.12 * sin(share * PI) * signf(over.x - _from[i].x), delta)


## How fast it comes down as its leap of `takes` seconds ends (units a second), so its fall goes on from there.
static func _falls_from(takes: float) -> float:
	return HIGH * 4.0 / takes

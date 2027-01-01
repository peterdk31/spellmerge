extends Node2D
## The floor under a heavy landing (a cue's `slabs` part) and the smear its head's fall leaves in the air (its `smear` part),
## drawn by Feel: the slabs round the point crack apart, jump, clack down, lie tilted a while and sink back into the floor.
## Drawn only: nobody is hit by a slab.
##
## Every slab is triangles in one call, every smear in another, from arrays made once (a slab not out is folded away); with
## nothing out nothing is drawn.

const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

const VIEW_ONLY: bool = true

## The most landings at once (the oldest gives way), the slabs of each (INNER of them round the point), a slab's corners.
const MOST: int = 16
## A landing with fewer than this many free before its turn comes round sinks at once, so none is cut short where it lies.
const SPARE: int = 6
## Blows within a head's width and this many seconds land together.
const TOGETHER: float = 0.03
const INNER: int = 5
const SLABS: int = 13
const CORNERS: int = 5
## How flat the floor lies to the eye, how thick a slab is (px) and the gap between two (px).
const FLAT: float = 0.72
const THICK: float = 3.0
const GAP: float = 0.9
## Seconds a slab is up (the inner the longer), its second hop's share of them and of its height, the seconds it lies and sinks.
const UP: float = 0.3
const HOP: float = 0.45
const HOP_HIGH: float = 0.16
const LIES: float = 1.5
const SINKS: float = 0.7
## A smear: its steps along the fall, its seconds.
const STEPS: int = 12
const SMEAR: float = 0.13

## The floor's shades (light, base, shadow; Feel's view hands each room's).
var shades: PackedColorArray = [Color(0.55, 0.55, 0.6), Color(0.35, 0.35, 0.4), Color(0.2, 0.2, 0.24)]
## The room's floor: no slab breaks out of a pit or a wall (null: floor everywhere).
var grid: RoomGrid = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next: int = 0
var _age: PackedFloat32Array = PackedFloat32Array()
## Which are over and folded away already.
var _folded: PackedByteArray = PackedByteArray()
var _at: PackedVector2Array = PackedVector2Array()
var _wide: PackedFloat32Array = PackedFloat32Array()
var _colours: PackedColorArray = PackedColorArray()
## A slab's corners from its landing's point, its middle, how high it jumps, its tilt and how far out it is thrown.
var _corner: PackedVector2Array = PackedVector2Array()
var _middle: PackedVector2Array = PackedVector2Array()
var _high: PackedFloat32Array = PackedFloat32Array()
var _tilt: PackedFloat32Array = PackedFloat32Array()
var _out: PackedByteArray = PackedByteArray()
var _points: PackedVector2Array = PackedVector2Array()
var _paint: PackedColorArray = PackedColorArray()
var _index: PackedInt32Array = PackedInt32Array()
var _drawn: bool = false
## The smears: from, over and to, how old, how wide and in what colour.
var _air: Node2D = null
var _next_smear: int = 0
var _smear_age: PackedFloat32Array = PackedFloat32Array()
var _smear_seconds: PackedFloat32Array = PackedFloat32Array()
var _smear_line: PackedVector2Array = PackedVector2Array()
var _smear_wide: PackedFloat32Array = PackedFloat32Array()
var _smear_colour: PackedColorArray = PackedColorArray()
var _strip: PackedVector2Array = PackedVector2Array()
var _strip_paint: PackedColorArray = PackedColorArray()
var _strip_index: PackedInt32Array = PackedInt32Array()
var _smeared: bool = false
## A slab is drawn as four of itself: its hole, its side, its lit edge and its top.
const LAYERS: int = 4


func _init() -> void:
	name = "SlamSlabs"
	z_index = ProjectilesScript.FLOOR_DRAW_Z
	z_as_relative = false
	_rng.seed = 0x51ab
	_age.resize(MOST)
	_age.fill(INF)
	_folded.resize(MOST)
	_at.resize(MOST)
	_wide.resize(MOST)
	_colours.resize(MOST * 3)
	_corner.resize(MOST * SLABS * CORNERS)
	_middle.resize(MOST * SLABS)
	_high.resize(MOST * SLABS)
	_out.resize(MOST * SLABS)
	_tilt.resize(MOST * SLABS)
	_points.resize(MOST * SLABS * LAYERS * CORNERS)
	_paint.resize(_points.size())
	for shape in MOST * SLABS * LAYERS:
		for n in CORNERS - 2:
			_index.append_array([shape * CORNERS, shape * CORNERS + n + 1, shape * CORNERS + n + 2])
	_smear_age.resize(MOST)
	_smear_age.fill(INF)
	_smear_seconds.resize(MOST)
	_smear_line.resize(MOST * 3)
	_smear_wide.resize(MOST)
	_smear_colour.resize(MOST)
	_strip.resize(MOST * STEPS * 2)
	_strip_paint.resize(_strip.size())
	for of in MOST:
		for n in STEPS - 1:
			var a: int = (of * STEPS + n) * 2
			_strip_index.append_array([a, a + 1, a + 2, a + 1, a + 2, a + 3])
	_air = Node2D.new()
	_air.name = "Smears"
	# Under the bodies, so the head and whoever it lies on stand before it.
	_air.z_index = ProjectilesScript.FLOOR_DRAW_Z
	_air.z_as_relative = false
	_air.draw.connect(_draw_smears)
	add_child(_air)


## A cue's `slabs` part: the floor breaks where it plays.
func play_slabs(part: Dictionary, context: CueContextScript) -> void:
	# Blows that land together (a Penta's five) break one floor.
	for now in MOST:
		if _age[now] < TOGETHER and _at[now].distance_to(context.at) < context.size:
			return
	var of: int = _next
	_next = (_next + 1) % MOST
	var soon: int = (of + SPARE) % MOST
	# (One that lies still looks the same all the while it lies.)
	if _age[soon] >= UP * (1.0 + HOP) and _age[soon] < UP + LIES:
		_age[soon] = UP + LIES
	_age[of] = 0.0
	_folded[of] = 0
	_at[of] = context.at
	_wide[of] = context.size * float(part.get("reach", 2.0)) * context.power
	for n in 3:
		_colours[of * 3 + n] = shades[n]
	var high: float = float(part.get("high", 8.0)) * context.power
	var turn: float = _rng.randf() * TAU
	# Two rings of slabs: wedges of the same jagged rounds, so they lie edge to edge until they jump.
	var outer: int = SLABS - INNER
	for n in SLABS:
		var inner: bool = n < INNER
		var many: int = INNER if inner else outer
		var place: int = n if inner else n - INNER
		var from: float = turn + TAU * (float(place) + 0.12 * sin(float(place) * 5.1 + turn)) / float(many)
		var to: float = turn + TAU * (float(place + 1) + 0.12 * sin(float((place + 1) % many) * 5.1 + turn)) / float(many)
		var near: float = _wide[of] * (0.12 if inner else 0.52)
		var far: float = _wide[of] * (0.5 if inner else _rng.randf_range(0.78, 1.0))
		var row: int = (of * SLABS + n) * CORNERS
		_corner[row] = Vector2.from_angle(from) * near
		_corner[row + 1] = Vector2.from_angle(from) * far * (1.0 if inner else 0.86)
		_corner[row + 2] = Vector2.from_angle(lerpf(from, to, 0.5)) * far * (1.06 if inner else 1.0)
		_corner[row + 3] = Vector2.from_angle(to) * far * (1.0 if inner else 0.86)
		_corner[row + 4] = Vector2.from_angle(to) * near
		var middle: Vector2 = Vector2.ZERO
		for c in CORNERS:
			middle += _corner[row + c]
		middle /= float(CORNERS)
		for c in CORNERS:
			_corner[row + c] = (_corner[row + c].move_toward(middle, GAP) - middle) * Vector2(1.0, FLAT)
		_middle[of * SLABS + n] = middle * Vector2(1.0, FLAT)
		_out[of * SLABS + n] = 1 if _floored(context.at + _middle[of * SLABS + n]) else 0
		# The inner ones are driven down under the head, those round it are thrown up, the more the nearer.
		_high[of * SLABS + n] = high * (0.35 if inner else _rng.randf_range(0.55, 1.0))
		_tilt[of * SLABS + n] = _rng.randf_range(0.08, 0.3) * (1.0 if _rng.randf() > 0.5 else -1.0)


func _floored(at: Vector2) -> bool:
	return grid == null or not (grid.is_hole(at) or grid.is_outside(at) or grid.view.is_void_wall(at))


## A cue's `smear` part: the fall of the head that landed there.
func play_smear(part: Dictionary, context: CueContextScript) -> void:
	var of: int = _next_smear
	_next_smear = (_next_smear + 1) % MOST
	var side: float = float(StaffPoses.up_side(context.aim))
	var hand: Vector2 = context.at - context.aim * context.size * 2.6
	# Its caster's own hand, when that is what swung it (not a Penta's copy or a payload's, elsewhere).
	var swung: Vector2 = context.at - context.anchor if context.anchor.is_finite() else Vector2.ZERO
	var out: float = swung.dot(context.aim)
	if out > context.size * 1.5 and out < context.size * 12.0 and absf(swung.cross(context.aim)) < context.size:
		hand = context.anchor
	# The head's middle: over its hand as it was raised, and above its striking end where it lies now.
	var raised: Vector2 = hand + context.aim.rotated(-side * deg_to_rad(80.0)) * context.size * 2.3 + Vector2(0.0, -15.0)
	var lies: Vector2 = context.at + context.aim.rotated(-side * PI * 0.5) * context.size * 1.3
	_smear_age[of] = 0.0
	_smear_seconds[of] = float(part.get("seconds", SMEAR))
	_smear_line[of * 3] = raised
	_smear_line[of * 3 + 2] = lies
	_smear_line[of * 3 + 1] = (raised + lies) * 0.5 + (lies - raised).orthogonal().normalized() * context.size * 1.2 * _bows(raised, lies, hand)
	_smear_wide[of] = context.size * 1.5 * float(part.get("wide", 1.0)) * context.power
	_smear_colour[of] = Palette.WHITE_HOT.lerp(context.tint, 0.3)


## 1 or -1: the way a fall from `from` to `to` bows, away from the hand.
static func _bows(from: Vector2, to: Vector2, hand: Vector2) -> float:
	return 1.0 if (to - from).orthogonal().dot((from + to) * 0.5 - hand) >= 0.0 else -1.0


## Nothing out any more (a new world).
func clear() -> void:
	_age.fill(INF)
	_smear_age.fill(INF)


func step(delta: float) -> void:
	var live: bool = false
	for of in MOST:
		if _age[of] < UP + LIES + SINKS:
			_age[of] += delta
			live = true
	if live or _drawn:
		_drawn = live
		queue_redraw()
	var smears: bool = false
	for of in MOST:
		if _smear_age[of] < _smear_seconds[of]:
			_smear_age[of] += delta
			smears = true
	if smears or _smeared:
		_smeared = smears
		_air.queue_redraw()


func _draw() -> void:
	if not _drawn:
		return
	for of in MOST:
		if _folded[of] != 0:
			continue
		for n in SLABS:
			_put_slab(of, n)
		_folded[of] = 1 if _age[of] >= UP + LIES + SINKS else 0
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _index, _points, _paint)


## How high slab `n` is `age` seconds in: one throw, then a little hop.
static func lift(age: float) -> float:
	var x: float = age / UP
	if x < 1.0:
		return 4.0 * x * (1.0 - x)
	x = (x - 1.0) / HOP
	return 4.0 * x * (1.0 - x) * HOP_HIGH if x < 1.0 else 0.0


func _put_slab(of: int, n: int) -> void:
	var row: int = of * SLABS + n
	var first: int = row * LAYERS * CORNERS
	var age: float = _age[of]
	if age >= UP + LIES + SINKS or _out[row] == 0:
		for c in LAYERS * CORNERS:
			_points[first + c] = Vector2.ZERO
			_paint[first + c] = Color.TRANSPARENT
		return
	# (It sinks back to the floor's own shade as it goes.)
	var left: float = (1.0 - smoothstep(0.0, 1.0, clampf((age - UP - LIES) / SINKS, 0.0, 1.0))) * smoothstep(0.0, 0.03, age)
	var up: float = lift(age) * _high[row]
	var settled: float = smoothstep(0.0, UP, age)
	var at: Vector2 = _at[of] + _middle[row] * (1.0 + 0.12 * settled)
	var tilt: float = _tilt[row] * (lift(age) * 1.4 + settled * 0.5)
	var thick: float = THICK * settled * left + (up * 0.15)
	var top: Color = _colours[of * 3 + 1].lerp(_colours[of * 3], 0.55 + absf(_tilt[row]) + 0.2 * lift(age))
	for c in CORNERS:
		var from: Vector2 = _corner[row * CORNERS + c]
		var turned: Vector2 = from.rotated(tilt)
		_points[first + c] = _at[of] + _middle[row] + from * 1.05
		_paint[first + c] = Color(Palette.OUTLINE, 0.85 * left)
		_points[first + CORNERS + c] = at + turned + Vector2(0.0, -up)
		_paint[first + CORNERS + c] = Color(_colours[of * 3 + 2], left)
		_points[first + CORNERS * 2 + c] = at + turned + Vector2(0.0, -up - thick)
		_paint[first + CORNERS * 2 + c] = Color(top.lerp(Color.WHITE, 0.22), left)
		_points[first + CORNERS * 3 + c] = at + turned * 0.94 + Vector2(0.15, 0.35 - up - thick)
		_paint[first + CORNERS * 3 + c] = Color(top, left)


func _draw_smears() -> void:
	if not _smeared:
		return
	for of in MOST:
		var x: float = _smear_age[of] / maxf(_smear_seconds[of], 0.001)
		var first: int = of * STEPS * 2
		for n in STEPS:
			var along: float = float(n) / float(STEPS - 1)
			# Its tail runs up to the head as it goes.
			var t: float = lerpf(minf(x, 1.0), 1.0, along)
			var a: Vector2 = _smear_line[of * 3]
			var b: Vector2 = _smear_line[of * 3 + 1]
			var c: Vector2 = _smear_line[of * 3 + 2]
			var here: Vector2 = a.lerp(b, t).lerp(b.lerp(c, t), t)
			var way: Vector2 = a.lerp(b, minf(t + 0.01, 1.0)).lerp(b.lerp(c, minf(t + 0.01, 1.0)), minf(t + 0.01, 1.0)) - a.lerp(b, t - 0.01).lerp(b.lerp(c, t - 0.01), t - 0.01)
			var aside: Vector2 = way.orthogonal().normalized() * _smear_wide[of] * sqrt(along)
			_strip[first + n * 2] = here + aside
			_strip[first + n * 2 + 1] = here - aside
			var colour := Color(_smear_colour[of], 0.8 * along * (1.0 - x) if x < 1.0 else 0.0)
			_strip_paint[first + n * 2] = colour
			_strip_paint[first + n * 2 + 1] = colour
	RenderingServer.canvas_item_add_triangle_array(_air.get_canvas_item(), _strip_index, _strip, _strip_paint)

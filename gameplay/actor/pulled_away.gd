class_name PulledAway
extends PartLeaving
## How a body that throws a line goes when it dies (`LoadedPart.pulled_off`): it gets a bite. Its line goes tight, far
## out to the `sea`, its tip bends double and its eyes go wide; it is tugged once, and again, and then something very
## large takes it off the beach, foot last, sand and then water flying from it.
##
## It holds copies of its body's parts, each hung as it was, so its tip still bends. Drawn only; it allocates nothing
## once made.

## When the line goes tight, each tug starts, it is taken, and it is gone (s); its last ones it fades over.
const BITES: float = 0.45
const TUGS: PackedFloat32Array = [0.8, 1.25]
const TAKEN: float = 1.75
const SECONDS: float = 4.8
const FADES: float = 0.6
## How far each tug drags it (px) and in what time (s).
const TUG: float = 13.0
const TUG_TIME: float = 0.22
## How fast it goes at last (px a second), and comes to that (a second).
const GOES: float = 460.0
const COMES_TO: float = 420.0
## How long it takes to turn to the sea (s).
const TURNS: float = 0.3
## How far over it leans as it waits, is tugged and is taken (radians), and how high it skips.
const BRACES: float = -0.16
const LEANS: float = 0.24
const LIES: float = 1.12
const SKIPS: float = 9.0
const SKIP_RATE: float = 2.6
## Where its line goes under, from its foot (px), and how fast it runs out there (px a second).
const FAR_OUT: Vector2 = Vector2(560.0, -8.0)
const RUNS_OUT: float = 2600.0
## How fast its other hook swings to its place under the tip (its share a second), and how fast its reel spins
## (radians a second).
const SWINGS: float = 8.0
const SPINS: float = 16.0
## The drops that fly from its foot, and how long each does (s).
const SPRAY: int = 22
const SPRAY_LIFE: float = 0.55

var sea: float = -1.0
var _age: float = 0.0
var _start: Vector2 = Vector2.INF
var _shift: float = 0.0
var _speed: float = 0.0
var _lean: float = 0.0
var _bent: float = 0.0
var _bent_speed: float = 0.0
var _tip: Node2D = null
var _tip_end: Vector2 = Vector2.ZERO
var _faces: float = 1.0
var _rod: Node2D = null
var _bends: Array[Node2D] = []
var _rests: PackedFloat32Array = PackedFloat32Array()
var _by: PackedFloat32Array = PackedFloat32Array()
var _lifted: Array[Node2D] = []
var _lift_rests: PackedVector2Array = PackedVector2Array()
var _lifts: PackedFloat32Array = PackedFloat32Array()
## How far up each was as its body died.
var _lifted_by: PackedFloat32Array = PackedFloat32Array()
var _spun: Array[Node2D] = []
## What shows as it is startled, and what shows till then.
var _stunned: Array[Node2D] = []
var _calm: Array[Node2D] = []
var _lines: Node2D = null
var _line_color: Color = Color("fff3a6")
var _line_shade: Color = Color("4a3520")
var _points: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
## How far a hook hangs from its tip (px).
var _hangs: float = 22.0
## Its look's hooks and marks, taken over (`take_line`): the first hook is bitten and goes out, the other hangs.
var _hooks: Array[Sprite2D] = []
var _hook_at: PackedVector2Array = PackedVector2Array()
var _marks: LineMarks = null


## The leaving of the whole body `part` holds, out to the side `to_sea` (-1 left, 1 right); its line from `tip_end`
## (art pixels) of the part named `tip_name`.
static func of(part: LoadedPart, to_sea: float, tip_name: StringName, tip_end: Vector2) -> PulledAway:
	var going := PulledAway.new()
	going.sea = signf(to_sea)
	going._tip_end = tip_end
	going._faces = 1.0 if part.faces >= 0.0 else -1.0
	going._rod = going._copy(part, tip_name)
	# (Where it stood and as big as it was drawn is the whole's; the way it faced is its own.)
	going._rod.position = Vector2.ZERO
	going._rod.rotation = 0.0
	going._rod.scale = Vector2(going._faces, 1.0)
	going.add_child(going._rod)
	going._lines = Node2D.new()
	going._lines.draw.connect(going._draw_lines)
	going.add_child(going._lines)
	return going


## `part` and all that hangs from it, each at its place.
func _copy(part: Sprite2D, tip_name: StringName) -> Sprite2D:
	var copy := Sprite2D.new()
	copy.texture = part.texture
	copy.offset = part.offset
	copy.transform = part.transform
	copy.self_modulate = part.self_modulate
	copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var loaded := part as LoadedPart
	if loaded != null:
		if loaded.bends != 0.0:
			_bends.append(copy)
			_rests.append(part.rotation - deg_to_rad(loaded.bends * loaded.pulled))
			_by.append(deg_to_rad(loaded.bends))
		if loaded.lifts != 0.0:
			_lifted.append(copy)
			_lift_rests.append(loaded.rest_position)
			_lifts.append(loaded.lifts)
			_lifted_by.append(loaded.rest_position.y - loaded.position.y)
		if loaded.spins < -0.5 or loaded.spins > 0.5:
			_spun.append(copy)
		if loaded.stuns != 0:
			(_stunned if loaded.stuns > 0 else _calm).append(copy)
		_bent = maxf(_bent, loaded.pulled)
	if StringName(part.name) == tip_name:
		_tip = copy
	for child in part.get_children():
		if child is Sprite2D:
			copy.add_child(_copy(child as Sprite2D, tip_name))
	return copy


func step(delta: float) -> bool:
	if _start == Vector2.INF:
		_start = global_position
		# (As it stood, however its art was mirrored: up is up.)
		var up: Vector2 = -global_transform.y
		_lean = up.angle() + PI * 0.5
		global_transform = Transform2D(0.0, Vector2.ONE * up.length(), 0.0, _start)
	_age += delta
	if _age >= SECONDS:
		return false
	if _age >= BITES:
		_faces = move_toward(_faces, sea, delta * 2.0 / TURNS)
	var tugged: float = 0.0
	var pulled: float = 0.25
	var leans: float = 0.0
	if _age >= BITES:
		pulled = 0.85
		leans = BRACES
	for at in TUGS:
		tugged += TUG * smoothstep(at, at + TUG_TIME, _age)
		if _age >= at and _age < at + TUG_TIME * 1.6:
			leans = LEANS
			pulled = 1.1
	if _age >= TAKEN:
		_speed = move_toward(_speed, GOES, COMES_TO * delta)
		_shift += _speed * delta
		leans = LIES
		pulled = 0.7
	_lean = lerp_angle(_lean, sea * leans, 1.0 - exp(-9.0 * delta))
	_bent_speed += ((pulled - _bent) * 210.0 - _bent_speed * 9.0) * minf(delta, 1.0 / 28.0)
	_bent += _bent_speed * minf(delta, 1.0 / 28.0)
	var skip: float = absf(sin((_age - TAKEN) * SKIP_RATE * PI)) * SKIPS if _age >= TAKEN else 0.0
	global_position = _start + Vector2(sea * (tugged + _shift), -skip)
	_rod.rotation = _lean
	_rod.scale.x = _faces if absf(_faces) > LoadedPart.EDGE_ON else LoadedPart.EDGE_ON * sea
	for n in _bends.size():
		_bends[n].rotation = _rests[n] + _by[n] * _bent
	var wide: float = smoothstep(BITES, BITES + 0.12, _age)
	for n in _lifted.size():
		_lifted[n].position = _lift_rests[n] - Vector2(0.0, lerpf(_lifted_by[n], _lifts[n], wide))
	for one in _spun:
		one.rotation -= (SPINS if _age >= BITES else 0.0) * delta
	for one in _stunned:
		one.self_modulate.a = maxf(one.self_modulate.a, wide)
	for one in _calm:
		one.self_modulate.a = minf(one.self_modulate.a, 1.0 - wide)
	modulate.a = 1.0 - smoothstep(SECONDS - FADES, SECONDS, _age)
	_step_hooks(delta)
	if _marks != null:
		_marks.step(delta)
	_lines.queue_redraw()
	return true


## Its look's marks and hooks are its own from here on, the hooks from `places` (the world), hanging `hangs` px from the
## tip, the line in `color`, edged with `shade`.
func take_line(marks: LineMarks, hooks: Array[Sprite2D], places: PackedVector2Array, hangs: float, color: Color, shade: Color) -> void:
	_hangs = hangs
	_marks = marks
	add_child(marks)
	_hook_at = places.duplicate()
	_line_color = color
	_line_shade = shade
	for row in hooks.size():
		var shown: Sprite2D = hooks[row]
		_hooks.append(shown)
		shown.top_level = true
		shown.position = places[row]
		add_child(shown)


func _step_hooks(delta: float) -> void:
	if _tip == null:
		return
	var tip: Vector2 = _tip.global_transform * _tip_end
	for row in _hook_at.size():
		if row == 0 and _age >= BITES:
			_hook_at[row] = _hook_at[row].move_toward(_under(), RUNS_OUT * delta)
			if row < _hooks.size() and _hook_at[row].is_equal_approx(_under()):
				# It is under the water.
				_hooks[row].visible = false
		elif row > 0 or _age < BITES:
			_hook_at[row] = _hook_at[row].lerp(tip + Vector2(0.0, _hangs), 1.0 - exp(-SWINGS * delta))
		if row < _hooks.size():
			_hooks[row].position = _hook_at[row]
			# (They stand in the world, so its tint is not theirs by itself.)
			_hooks[row].modulate = modulate
			_hooks[row].rotation = lerp_angle(_hooks[row].rotation, (_hook_at[row] - tip).angle() - PI * 0.5, minf(delta * 25.0, 1.0))


## Where its line goes under: far out, and further as it is taken.
func _under() -> Vector2:
	return _start + Vector2(sea * (FAR_OUT.x + _shift), FAR_OUT.y)


func _draw_lines() -> void:
	var one: float = 1.0 / maxf(absf(global_scale.x), 0.001)
	if _tip != null:
		var from: Vector2 = to_local(_tip.global_transform * _tip_end)
		for row in _hook_at.size():
			if row < _hooks.size() and row > 0 and not _hooks[row].visible:
				continue
			var way: Vector2 = to_local(_hook_at[row]) - from
			var sings: float = sin(_age * 60.0) * 1.2 if row == 0 and _age >= BITES else 0.0
			_points[0] = from
			_points[1] = from + way * 0.5 + way.orthogonal().normalized() * sings
			_points[2] = from + way
			_lines.draw_polyline(_points, Color(_line_shade, 0.8), one * 3.0)
			_lines.draw_polyline(_points, _line_color, one)
	_draw_spray(one)


## What flies from its foot as it is dragged: sand, then water.
func _draw_spray(one: float) -> void:
	var strength: float = clampf(_speed / 160.0, 0.0, 1.0)
	for at in TUGS:
		strength = maxf(strength, 1.0 - clampf((_age - at) / 0.4, 0.0, 1.0) if _age >= at else 0.0)
	if strength <= 0.0:
		return
	var foot: Vector2 = to_local(Vector2(global_position.x, _start.y))
	var wet: float = smoothstep(60.0, 150.0, _shift)
	for n in SPRAY:
		var clock: float = _age + n * SPRAY_LIFE / SPRAY
		var age: float = fmod(clock, SPRAY_LIFE)
		var turn: float = fmod((floorf(clock / SPRAY_LIFE) * 7.0 + n) * 0.618, 1.0)
		var away := Vector2(-sea * lerpf(30.0, 150.0, turn), -lerpf(150.0, 60.0, turn))
		var at: Vector2 = foot + (away * age + Vector2(0.0, 420.0 * age * age)) * one
		var side: float = one * (3.0 if n % 3 == 0 else 2.0)
		var colour: Color = (Color("6fdcc0") if n % 2 == 0 else Color("f4f1ea")) if turn < wet else (Color("d4ba82") if n % 2 == 0 else Color("a68b5e"))
		_lines.draw_rect(Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), Color(colour, strength * (1.0 - age / SPRAY_LIFE)))

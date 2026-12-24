class_name LineLook
extends ActorLook
## The line and the hooks of a body that throws them (`Hooks`; docs/milestones/mini-bosses.md, the Fishing Rod), and
## what they do to it: its `LoadedPart`s bend, its reel spins, its eyes go wide.
##
## - **At rest** a hook hangs from the end of its `tip` on a short line, swinging late after it.
## - **Winding up a lash** the tip is drawn back and the hook behind it; as the lash leaves, the hook flies out to
##   where it struck, the reel paying out.
## - **Towing**: the line is taut and trembles (it sings), the tip bends to it, the reel winds in and sparks.
## - **Stuck**: the tip is bent double and tugs, and tugs.
## - **Whirling** (a flail's cast): the hook goes round on its line where the strike is.
## - **Coming back**: it is wound in, in a low arc.
##
## Its casts wind up at the end of its tip (`cast_rise`). It stands after its body's `CreatureLook` in the scene, so
## its line is tied to the tip as it is drawn; the parts bend by it at the next step. Drawn only: it reads the body's view
## row and its staff animation, and nothing in the game reads it.

## The part its line comes from (its art's end, `tip_end` in that part's art pixels) and the hook's picture, hung
## `hangs` px under it.
@export var tip: BodyPart = null
@export var tip_end: Vector2 = Vector2.ZERO
@export var hook: Texture2D = null
## Where in the hook's picture the line is tied, from its middle (art pixels).
@export var tied: Vector2 = Vector2.ZERO
@export var hangs: float = 22.0
## Where the line leaves the reel, in the part `reel`.
@export var reel: BodyPart = null
## From this phase on its second hook hangs there too (-1: from the start).
@export var second_from: int = 0
@export var line_color: Color = Color("f4f1ea")
@export var line_shade: Color = Color("a39fb8")
@export var spark: Color = Color("fff3a6")

## Over the bodies and the beams, as what it pulls is.
const Z: int = BodyPart.OVER_BEAMS_Z
## Seconds a hook flies out, and turns about in.
const FLIES: float = 0.09
const TURNS: float = 0.24
## The aim is this far to a side before it turns to it.
const SIDE: float = 0.2
## The load as it tows, is stuck and is drawn back, and its spring.
const TOWING: float = 1.0
const STUCK: float = 1.5
const DRAWN: float = -0.55
const STIFF: float = 260.0
const DAMP: float = 11.0
## How it tugs while it is stuck: so often a second, by this share.
const TUG_RATE: float = 1.6
const TUG: float = 0.4
## How fast the reel turns as the line runs out, comes in, and comes in empty (degrees a second), and winding up.
const RUNS_OUT: float = 2600.0
const WINDS_IN: float = 1500.0
const COMES_BACK: float = 900.0
const CLICKS: float = 200.0
## The hook's own spring at rest, and how far behind it is drawn as a lash winds up (px).
const HOOK_STIFF: float = 60.0
const HOOK_DAMP: float = 3.2
const BEHIND: Vector2 = Vector2(30.0, 16.0)
## The taut line's tremble (px), and how often a second.
const SINGS: float = 1.1
const SING_RATE: float = 34.0
const POINTS: int = 13
## The reel's sparks: how many, how long each lasts (s) and how fast it flies (px a second).
const SPARKS: int = 10
const SPARK_LIFE: float = 0.22
const SPARK_SPEED: float = 90.0
## The longest step its springs take at once.
const LONGEST: float = 1.0 / 28.0

var _loaded: Array[LoadedPart] = []
var _hooks: Array[Sprite2D] = []
var _hook_at: PackedVector2Array = PackedVector2Array()
var _hook_speed: PackedVector2Array = PackedVector2Array()
## How much each hook is there (the second comes in with its phase).
var _there: PackedFloat32Array = PackedFloat32Array()
## Where each was as it left or came loose.
var _from: PackedVector2Array = PackedVector2Array()
var _was: PackedByteArray = PackedByteArray()
## How taut each line is (0 slack, 1 taut).
var _taut: PackedFloat32Array = PackedFloat32Array()
var _load: float = 0.0
var _load_speed: float = 0.0
var _reeled: float = 0.0
var _startled: float = 0.0
var _faces: float = 1.0
var _wants_side: float = 1.0
var _clock: float = 0.0
var _winding_in: float = 0.0
var _points: PackedVector2Array = PackedVector2Array()


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_points.resize(POINTS)
	for column: Variant in [_hook_at, _hook_speed, _there, _from, _was, _taut]:
		column.resize(Hooks.MOST)
	_there[0] = 1.0
	if _hooks.is_empty():
		for part: Node in actor.find_children("*", "Sprite2D", true, false):
			if part is LoadedPart:
				_loaded.append(part as LoadedPart)
		for row in Hooks.MOST:
			var shown := Sprite2D.new()
			shown.name = "Hook%d" % (row + 1)
			shown.texture = hook
			shown.offset = -tied
			shown.visible = row == 0
			ArtDetail.fit(shown)
			add_child(shown)
			_hooks.append(shown)
	# (Its other look has told how tall it is.)
	actor.take_drawn(seen.drawn_tall, self)
	_place_all()


## From its hand to the end of its tip.
func cast_rise() -> Vector2:
	return _end() - BodyView.drawn_of(actor) - actor.hand_offset


## Its hooks hang still from its tip.
func sync() -> void:
	_load = 0.0
	_load_speed = 0.0
	_place_all()


func _place_all() -> void:
	for row in Hooks.MOST:
		_hook_at[row] = _end() + Vector2(0.0, hangs)
		_hook_speed[row] = Vector2.ZERO
		_was[row] = Hooks.State.NONE
		_there[row] = 1.0 if row == 0 or seen.phase >= second_from else 0.0


## The end of its tip, in the world.
func _end() -> Vector2:
	return tip.global_transform * tip_end if tip != null else global_position


## The bend its parts are under now, for tests.
func bent() -> float:
	return _load


func hook_place(row: int) -> Vector2:
	return _hook_at[row]


func step(delta: float) -> void:
	_clock += delta
	var wanted: float = 0.0
	var turning: float = 0.0
	var startled: float = 0.0
	_winding_in = move_toward(_winding_in, 0.0, delta * 8.0)
	var winds: float = seen.telegraph_progress() if seen.is_telegraphing() else -1.0
	var whirled: Vector2 = _whirled()
	if winds >= 0.0:
		wanted = DRAWN * smoothstep(0.0, 0.8, winds)
		turning = -CLICKS * winds
	for row in Hooks.MOST:
		var state: int = seen.hook_state(row)
		if state != _was[row]:
			_from[row] = _hook_at[row]
			_was[row] = state
		match state:
			Hooks.State.TOWS:
				var flown: bool = seen.hook_age(row) > FLIES
				wanted = maxf(wanted, TOWING if flown else 0.0)
				turning = WINDS_IN if flown else -RUNS_OUT
				_winding_in = 1.0 if flown else 0.0
			Hooks.State.STUCK:
				var tug: float = maxf(sin(_clock * TUG_RATE * TAU), 0.0)
				wanted = STUCK + TUG * tug
				turning = WINDS_IN * 0.5 * tug - CLICKS
				_winding_in = maxf(_winding_in, tug)
				startled = 1.0
			Hooks.State.BACK:
				turning = COMES_BACK
	if whirled != Vector2.INF:
		wanted = 0.45
		turning = -CLICKS
	if seen.is_dying():
		wanted = STUCK
		startled = 1.0
	_spring(delta, wanted)
	_reeled = fmod(_reeled + turning * delta, 360.0)
	_startled = move_toward(_startled, startled, delta * 7.0)
	_turn(delta)
	for part in _loaded:
		part.pulled = _load
		part.reeled = _reeled
		part.startled = _startled
		part.faces = _faces
	for row in Hooks.MOST:
		_move(row, delta, winds, whirled)
	queue_redraw()


func _spring(delta: float, wanted: float) -> void:
	var left: float = delta
	while left > 0.0:
		var by: float = minf(left, LONGEST)
		_load_speed += ((wanted - _load) * STIFF - _load_speed * DAMP) * by
		_load += _load_speed * by
		left -= by


## It turns to the side it aims at, but never while something hangs on its line.
func _turn(delta: float) -> void:
	if absf(seen.aim.x) > SIDE and seen.hook_state(0) != Hooks.State.STUCK and seen.hook_state(1) != Hooks.State.STUCK:
		_wants_side = signf(seen.aim.x)
	_faces = move_toward(_faces, _wants_side, delta * 2.0 / TURNS)


## Where its hook whirls (a flail's cast) in the world; INF: it does not.
func _whirled() -> Vector2:
	if pose_dir().is_zero_approx() or shown_poses().staff_form_id(actor.id) != &"flail":
		return Vector2.INF
	var point: Vector2 = shown_poses().staff_land_point(actor.id)
	return BodyView.drawn_of(actor) + actor.hand_offset + point if point.is_finite() else Vector2.INF


func _move(row: int, delta: float, winds: float, whirled: Vector2) -> void:
	var shown: Sprite2D = _hooks[row]
	_there[row] = move_toward(_there[row], 1.0 if row == 0 or seen.phase >= second_from or _was[row] != Hooks.State.NONE else 0.0, delta * 4.0)
	shown.visible = _there[row] > 0.0
	if not shown.visible:
		return
	var end: Vector2 = _end()
	var rest: Vector2 = end + Vector2(-9.0 * _faces * row, hangs + 7.0 * row)
	var taut: float = 0.0
	var age: float = seen.hook_age(row)
	match _was[row]:
		Hooks.State.TOWS, Hooks.State.STUCK:
			_hook_at[row] = _from[row].lerp(seen.hook_at(row), minf(age / FLIES, 1.0))
			_hook_speed[row] = Vector2.ZERO
			taut = 1.0
		Hooks.State.BACK:
			var out: float = minf(age / FLIES, 1.0) if _from[row].distance_squared_to(seen.hook_at(row)) > 1.0 else 1.0
			var home: float = smoothstep(FLIES * 1.5, Hooks.BACK_SECONDS, age)
			_hook_at[row] = _from[row].lerp(seen.hook_at(row), out).lerp(rest, home) - Vector2(0.0, 14.0 * sin(home * PI))
			taut = 1.0 - home
		_:
			if whirled != Vector2.INF and row == 0:
				_hook_at[row] = _hook_at[row].lerp(whirled, minf(delta * 40.0, 1.0))
				_hook_speed[row] = Vector2.ZERO
				taut = 1.0
			else:
				if winds >= 0.0:
					# Drawn back behind it.
					rest += Vector2(-seen.aim.x * BEHIND.x, -BEHIND.y) * smoothstep(0.1, 0.8, winds)
				_hang(row, delta, rest)
	_taut[row] = move_toward(_taut[row], taut, delta * 14.0)
	shown.global_position = _hook_at[row]
	# It hangs plumb from its line, and points the way it flies.
	var way: Vector2 = _hook_at[row] - end
	var turn: float = way.angle() - PI * 0.5 if way.length_squared() > 4.0 else 0.0
	shown.rotation = lerp_angle(shown.rotation, turn, minf(delta * 25.0, 1.0))
	shown.scale = Vector2(absf(shown.scale.x) * (1.0 if _faces >= 0.0 else -1.0), shown.scale.y)
	shown.modulate.a = _there[row]


func _hang(row: int, delta: float, rest: Vector2) -> void:
	var left: float = delta
	while left > 0.0:
		var by: float = minf(left, LONGEST)
		_hook_speed[row] += ((rest - _hook_at[row]) * HOOK_STIFF - _hook_speed[row] * HOOK_DAMP) * by
		_hook_at[row] += _hook_speed[row] * by
		left -= by
	# (Its line is only so long.)
	var from: Vector2 = _end()
	var most: float = hangs * 2.0
	if _hook_at[row].distance_squared_to(from) > most * most:
		_hook_at[row] = from + (_hook_at[row] - from).limit_length(most)


func _draw() -> void:
	var end: Vector2 = to_local(_end())
	for row in Hooks.MOST:
		if _there[row] > 0.0:
			_draw_line(row, end, to_local(_hook_at[row]))
	if reel != null and _winding_in > 0.0:
		_draw_sparks(to_local(reel.global_position))


## A line: slack it hangs in a bow, taut it trembles, bright along its middle.
func _draw_line(row: int, from: Vector2, to: Vector2) -> void:
	var way: Vector2 = to - from
	var across: Vector2 = way.orthogonal().normalized()
	var slack: float = (1.0 - _taut[row]) * minf(way.length() * 0.12, 7.0)
	var sings: float = _taut[row] * SINGS * clampf(absf(_load) + 0.2, 0.0, 1.5)
	for n in POINTS:
		var along: float = float(n) / (POINTS - 1)
		var belly: float = sin(along * PI)
		_points[n] = from + way * along + Vector2(0.0, slack * belly) + across * sings * belly * sin(_clock * SING_RATE)
	var alpha: float = _there[row]
	draw_polyline(_points, Color(line_shade, alpha * 0.55), 2.0)
	draw_polyline(_points, Color(line_color.lerp(spark, 0.5 * _taut[row]), alpha), 1.0)


func _draw_sparks(at: Vector2) -> void:
	for n in SPARKS:
		var age: float = fmod(_clock + n * SPARK_LIFE / SPARKS, SPARK_LIFE)
		var born: float = floorf((_clock + n * SPARK_LIFE / SPARKS) / SPARK_LIFE)
		var turn: float = fmod((born * 7.0 + n) * 2.399, TAU)
		var way: Vector2 = Vector2.from_angle(turn)
		var place: Vector2 = at + way * (5.0 + SPARK_SPEED * age) + Vector2(0.0, 160.0 * age * age)
		var side: float = lerpf(2.0, 0.5, age / SPARK_LIFE)
		draw_rect(Rect2((place - Vector2(side, side) * 0.5).snappedf(0.5), Vector2(side, side)), Color(spark, _winding_in * (1.0 - age / SPARK_LIFE)))

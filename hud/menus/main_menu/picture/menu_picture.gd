extends Node2D
## The main menu's picture, "The drop": the shaft seen from below, the wizard at the hole who has just let
## go, four staffs falling through the light round a merged spell, and those who fell before them watching
## from the wall (hud/menus/main_menu/README.md). Placed in the picture's own pixels: FRAME is what a
## 16:9 window shows, WHOLE what is placed round it for a window of another shape, and the wall goes on as
## far as the window does (`cover`). Drawing only: it knows no save, no run and no network;
## `menu_backdrop.gd` tells it where to look (`look_at_point`) and to let go (`drop`).

signal dropped()

const PartsScript := preload("res://hud/menus/main_menu/picture/menu_parts.gd")
const FaceScript := preload("res://hud/menus/main_menu/picture/menu_face.gd")
const BoltsScript := preload("res://hud/menus/main_menu/picture/menu_bolts.gd")
const WarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const WALL: Shader = preload("res://hud/menus/main_menu/picture/menu_wall.gdshader")
const SPELL_LOOK: Shader = preload("res://hud/menus/main_menu/picture/menu_spell.gdshader")
const DUST: Shader = preload("res://hud/menus/main_menu/picture/menu_dust.gdshader")
const STONES: Texture2D = preload("res://art/menu/stones.png")
const NOISE: Texture2D = preload("res://art/menu/noise.png")

const FRAME: Vector2 = Vector2(1280.0, 720.0)
const WHOLE: Rect2 = Rect2(-200.0, -120.0, 1680.0, 960.0)
const HOLE: Vector2 = Vector2(896.0, 174.0)
const HOLE_RADIUS: float = 132.0
const SPELL: Vector2 = Vector2(850.0, 532.0)
const SPELL_SIZE: float = 500.0
## The wall's courses from the hole down to where a point is one hole's radius out (the shader's COURSES).
const COURSES: float = 13.0
## Courses fallen past a second at rest, and as they drop.
const PACE: float = 0.55
const DROP_PACE: float = 9.0
## The drop's length (seconds).
const DROP_TIME: float = 1.15
## How many times as fast the rest of the drop goes after a second press (`hurry`).
const HURRY: float = 8.0
## How long the eyes stay on a button just focused.
const GLANCE: float = 2.4
## How fast a watcher's eyes shut and open (of their height a second) and how fast they turn.
const WATCH_BLINK_SPEED: float = 15.0
const WATCH_LOOK_SPEED: float = 9.0
const DUST_MOTES: int = 150

## The four, far to near: where, which way (from upright), how much and how fast they turn, how far they
## drift, their look at rest, their lids and brows, and where their face is along the staff.
const STAFFS: Array[Dictionary] = [
	{tag = "far", at = Vector2(634, 322), turn = 1.25, swing = 0.22, pace = 0.9, drift = 5.0, look = Vector2(0.5, 0.8), lids = 0.0, slope = -0.1, lift = 1.5},
	{tag = "back", at = Vector2(1134, 308), turn = 0.72, swing = 0.12, pace = 0.63, drift = 7.0, look = Vector2(-0.8, -0.6), lids = 0.34, slope = -0.55, lift = -0.7},
	{tag = "mid", at = Vector2(618, 648), turn = 0.28, swing = 0.12, pace = 0.41, drift = 8.0, look = Vector2(0.6, 0.3), lids = 0.56, slope = 0.0, lift = 0.0},
	{tag = "near", at = Vector2(1066, 646), turn = 0.66, swing = 0.07, pace = 0.52, drift = 8.0, look = Vector2(-0.75, -0.65), lids = 0.0, slope = 0.38, lift = 0.9},
]
## What fell with them: which part, where, its size, its turn and how fast it turns (radians a second).
const LOOSE: Array[Dictionary] = [
	{part = "card_0", at = Vector2(562, 452), size = 0.8, turn = -0.5, spin = 0.34},
	{part = "card_1", at = Vector2(1022, 470), size = 0.8, turn = 0.4, spin = -0.27},
	{part = "card_2", at = Vector2(740, 668), size = 1.3, turn = 0.3, spin = 0.22},
	{part = "card_3", at = Vector2(772, 338), size = 0.55, turn = 0.35, spin = -0.4},
	{part = "card_4", at = Vector2(934, 690), size = 1.1, turn = -0.6, spin = 0.3},
	{part = "book", at = Vector2(1090, 196), size = 0.6, turn = 0.35, spin = 0.16},
	{part = "slipper", at = Vector2(566, 224), size = 0.7, turn = -0.55, spin = -0.24},
	{part = "cup", at = Vector2(1236, 646), size = 0.85, turn = 0.7, spin = 0.45},
]
## Those in the wall: which, how far round (radians, 0 right, down positive), how far up at first
## (courses), their eyes' colour and how many, and how they lean out.
const WATCHERS: Array[Dictionary] = [
	{part = "foe_bone_husk", round = -0.42, up = 5.2, gap = 12.0, eyes = 2, colour = Color("c4f6f2"), eye = Vector2(0, -76), lean = -0.35},
	{part = "foe_storm_fork", round = -2.5, up = 9.1, gap = 9.0, eyes = 2, colour = Color("b4e82a"), eye = Vector2(0, -44), lean = 0.25},
	{part = "foe_spitter", round = -2.95, up = 5.6, gap = 0.0, eyes = 1, colour = Color("fff3a6"), eye = Vector2(-10, -82), lean = 0.3},
	{part = "foe_ember_imp", round = -2.5, up = 4.6, gap = 9.0, eyes = 2, colour = Color("ffa23c"), eye = Vector2(0, -44), lean = 0.35},
	{part = "foe_bone_scepter", round = -0.42, up = 8.2, gap = 9.0, eyes = 2, colour = Color("e08ad8"), eye = Vector2(0, -62), lean = -0.3},
	{part = "foe_crypt_mite", round = -0.42, up = 11.0, gap = 0.0, eyes = 1, colour = Color("fff3a6"), eye = Vector2(0, 0), lean = -0.2},
	{part = "foe_splinter", round = -2.95, up = 8.6, gap = 0.0, eyes = 1, colour = Color("ffa23c"), eye = Vector2(0, -42), lean = 0.2},
	{part = "foe_tomb_cudgel", round = -2.95, up = 2.6, gap = 9.0, eyes = 2, colour = Color("fff3a6"), eye = Vector2(0, -54), lean = -0.2},
]
## A step darker than the four: the eye finds the players first.
const WATCHER_SHADE: Color = Color(0.6, 0.6, 0.76)
## The courses a watcher goes through before it is back at the bottom, from UP_FIRST.
const UP_FIRST: float = 2.0
const UP_SPAN: float = 9.0
## How wide the menu's strip at the window's left is, and over how much beside it a watcher goes dark: no
## face looks out from behind a button.
const MENU_STRIP: float = 500.0
const MENU_FADE: float = 80.0
## The distance from the hole at which a watcher is as big as it is drawn.
const WATCH_SIZE_AT: float = 370.0

var _parts: PartsScript = null
var _wall: ColorRect = null
var _spell: ColorRect = null
var _dust: MultiMeshInstance2D = null
var _hole: Node2D = null
var _wizard_face: FaceScript = null
var _hat: Sprite2D = null
var _arm: Sprite2D = null
var _shards: Node2D = null
var _bolts: BoltsScript = null
var _staffs: Array[Node2D] = []
var _bodies: Array[Sprite2D] = []
var _faces: Array[FaceScript] = []
var _loose: Array[Sprite2D] = []
var _watchers: Array[Node2D] = []
## Each watcher's eyes, their pupils, and where those look now (they ease there, as the staffs' do).
var _watch_eyes: Array[Array] = []
var _watch_pupils: Array[Array] = []
var _watch_looks: PackedVector2Array = PackedVector2Array()
## The materials the two lights fall on (the wall's, the parts').
var _lit: Array[ShaderMaterial] = []
## Real time since it opened, courses fallen, and the drop's time (below 0: not dropping).
var _time: float = 0.0
var _fallen: float = 0.0
var _dropping: float = -1.0
var _drop_speed: float = 1.0
var _glance_at: Vector2 = Vector2.ZERO
var _glance: float = 0.0


func _init() -> void:
	# Drawn here before the warm-up runs; wanted so that it knows every shader there is.
	WarmupScript.want(WALL, WarmupScript.RECT)
	WarmupScript.want(SPELL_LOOK, WarmupScript.RECT)
	WarmupScript.want(PartsScript.SHADER, WarmupScript.RECT)
	WarmupScript.want(DUST, WarmupScript.BATCH)


func _ready() -> void:
	_parts = PartsScript.new()
	_wall = _rect(WALL, WHOLE)
	_lit = [_wall.material as ShaderMaterial, _parts.material]
	_wall.material.set_shader_parameter(&"stones", STONES)
	_wall.material.set_shader_parameter(&"noise", NOISE)
	cover(WHOLE)
	_make_watchers()
	_make_wizard()
	_make_dust()
	_spell = _rect(SPELL_LOOK, Rect2(SPELL - Vector2.ONE * SPELL_SIZE * 0.5, Vector2.ONE * SPELL_SIZE))
	_spell.material.set_shader_parameter(&"noise", NOISE)
	_spell.material.set_shader_parameter(&"size", SPELL_SIZE)
	_bolts = BoltsScript.new()
	_bolts.start = SPELL
	_bolts.ends.resize(STAFFS.size())
	add_child(_bolts)
	_make_shards()
	for one: Dictionary in LOOSE:
		var thing: Sprite2D = _parts.sprite(one.part)
		add_child(thing)
		_loose.append(thing)
	_make_staffs()
	_tell_shaders()
	step(0.0)


func _process(delta: float) -> void:
	step(minf(delta, 0.1))


## The spell's light steady and its lightning slow (`on`): "Flashes" is off.
func set_calm(on: bool) -> void:
	_bolts.calm = on
	for material: ShaderMaterial in _lit:
		material.set_shader_parameter(&"flickers", 0.0 if on else 1.0)


## Everything `delta` seconds on.
func step(delta: float) -> void:
	_time += delta
	var gone: float = 0.0
	if _dropping >= 0.0:
		_dropping += delta * _drop_speed
		gone = clampf(_dropping / DROP_TIME, 0.0, 1.0)
	_fallen += delta * lerpf(PACE, DROP_PACE, gone)
	_glance = maxf(_glance - delta, 0.0)
	_wall.material.set_shader_parameter(&"fallen", _fallen)
	_step_wizard(delta)
	_step_watchers(delta, gone)
	_step_loose(gone)
	_step_staffs(delta, gone)
	_shards.rotation = _time * -0.35
	_bolts.step(delta)
	if _dropping >= 0.0:
		_dim(gone)
		if gone >= 1.0:
			_dropping = -1.0
			set_process(false)
			dropped.emit()


## Every eye goes to `point` (the picture's pixels; a button just focused) for a moment.
func look_at_point(point: Vector2) -> void:
	_glance_at = point
	_glance = GLANCE


## Where the eyes were told to look, while they do; else `Vector2.INF` (tests).
func looks_at() -> Vector2:
	return _glance_at if _glance > 0.0 else Vector2.INF


## Where the four staffs' sprites lie now, in the picture's pixels: a polygon each (tests).
func staff_outlines() -> Array[PackedVector2Array]:
	var outlines: Array[PackedVector2Array] = []
	for i in _bodies.size():
		var box: Rect2 = _bodies[i].get_rect()
		var corners := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		outlines.append(_staffs[i].transform * _bodies[i].transform * corners)
	return outlines


## The wall's material (tests).
func wall_material() -> ShaderMaterial:
	return _wall.material as ShaderMaterial


## What the wall covers, in the picture's pixels (tests).
func covered() -> Rect2:
	return Rect2(_wall.position, _wall.size)


## They fall out of the picture, the hole shrinks to a dot and goes dark; then `dropped`.
func drop() -> void:
	if _dropping < 0.0:
		_dropping = 0.0


## The rest of the drop, fast.
func hurry() -> void:
	_drop_speed = HURRY


## The wall over `area` (the picture's pixels): all the window shows. Told again whenever the picture is
## placed, as the parts' light needs to know where they lie on the canvas.
func cover(area: Rect2) -> void:
	_wall.position = area.position
	_wall.size = area.size
	_wall.material.set_shader_parameter(&"size", area.size)
	_wall.material.set_shader_parameter(&"corner", area.position)
	_place_light()


func _rect(shader: Shader, at: Rect2) -> ColorRect:
	var made: ColorRect = ColorRect.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.position = at.position
	made.size = at.size
	made.material = ShaderMaterial.new()
	(made.material as ShaderMaterial).shader = shader
	add_child(made)
	return made


func _make_wizard() -> void:
	_hole = Node2D.new()
	_hole.position = HOLE
	add_child(_hole)
	_hole.add_child(_parts.sprite("room"))
	_hole.add_child(_parts.sprite("rim"))
	_hole.add_child(_parts.sprite("wizard"))
	_wizard_face = FaceScript.new()
	_wizard_face.position = Vector2(-6.0, -13.0)
	_wizard_face.brow_lift = 1.3
	_wizard_face.brow_slope = 0.3
	_wizard_face.look = Vector2(0.45, 0.85)
	_hole.add_child(_wizard_face)
	_wizard_face.build(_parts, "wizard", _parts.face_scale("wizard") * 0.84)
	_hat = _parts.sprite("hat")
	_hole.add_child(_hat)
	_arm = _parts.sprite("arm")
	_arm.position = Vector2(72.0, 66.0)
	_hole.add_child(_arm)


func _step_wizard(delta: float) -> void:
	_wizard_face.step(delta)
	_hat.position = Vector2(-4.0, -40.0 + 2.0 * sin(_time * 1.3))
	_hat.rotation = -0.06 + 0.035 * sin(_time * 1.3 + 0.6)
	_arm.rotation = 0.05 * sin(_time * 1.7)


func _make_watchers() -> void:
	for i in WATCHERS.size():
		var one: Dictionary = WATCHERS[i]
		var watcher: Node2D = Node2D.new()
		watcher.add_child(_parts.sprite("niche_%d" % (i % 2)))
		var body: Sprite2D = _parts.sprite(one.part)
		body.modulate = WATCHER_SHADE
		# Its head is in the hole's middle.
		body.position = Vector2(0.0, 34.0) if one.part != "foe_crypt_mite" else Vector2(0.0, 8.0)
		watcher.add_child(body)
		var eyes: Array[Node2D] = []
		var pupils: Array[Node2D] = []
		var pair: int = one.eyes
		for k in pair:
			var eye: Sprite2D = _parts.sprite("glow_eye")
			eye.modulate = one.colour
			eye.position = (one.eye as Vector2) + Vector2((k * 2 - 1) * float(one.gap), 0.0)
			var pupil: Sprite2D = _parts.sprite("slit")
			eye.add_child(pupil)
			body.add_child(eye)
			eyes.append(eye)
			pupils.append(pupil)
		body.rotation = one.lean
		add_child(watcher)
		_watchers.append(watcher)
		_watch_eyes.append(eyes)
		_watch_pupils.append(pupils)
		_watch_looks.append(Vector2.ZERO)


func _step_watchers(delta: float, gone: float) -> void:
	var turned: float = 1.0 - exp(-WATCH_LOOK_SPEED * delta)
	for i in _watchers.size():
		var one: Dictionary = WATCHERS[i]
		var watcher: Node2D = _watchers[i]
		var up: float = UP_FIRST + fposmod(float(one.up) + _fallen - UP_FIRST, UP_SPAN)
		var round_way: float = one.round
		var wobble: float = 1.0 + 0.045 * sin(round_way * 3.0 + 1.0) + 0.025 * sin(round_way * 7.0)
		var far: float = COURSES * HOLE_RADIUS * wobble / up * (1.0 - gone)
		watcher.position = HOLE + Vector2.from_angle(round_way) * far
		watcher.scale = Vector2.ONE * far / WATCH_SIZE_AT
		watcher.modulate.a = smoothstep(UP_FIRST, UP_FIRST + 0.4, up) * smoothstep(UP_FIRST + UP_SPAN, UP_FIRST + UP_SPAN - 2.5, up) * smoothstep(0.0, MENU_FADE, watcher.position.x - 45.0 * watcher.scale.x - _wall.position.x - MENU_STRIP)
		var to: Vector2 = _glance_at if _glance > 0.0 else SPELL
		var way: Vector2 = (to - watcher.position).normalized().rotated(-float(one.lean))
		var shut: bool = fposmod(_time * 0.31 + i * 0.37, 1.0) > 0.965
		_watch_looks[i] = _watch_looks[i].lerp(way * Vector2(3.0, 1.5), turned)
		for eye: Node2D in _watch_eyes[i]:
			eye.scale.y = move_toward(eye.scale.y, 0.12 if shut else 1.0, WATCH_BLINK_SPEED * delta)
		for pupil: Node2D in _watch_pupils[i]:
			pupil.position = _watch_looks[i]


func _make_dust() -> void:
	var batch: MultiMesh = BatchesScript.multimesh()
	batch.use_custom_data = true
	var mote: QuadMesh = QuadMesh.new()
	mote.size = Vector2.ONE
	batch.mesh = mote
	batch.instance_count = DUST_MOTES
	for i in DUST_MOTES:
		batch.set_instance_transform_2d(i, Transform2D.IDENTITY)
		batch.set_instance_custom_data(i, Color(fposmod(i * 0.618034, 1.0), fposmod(i * 0.754877, 1.0), 0.03 + 0.06 * fposmod(i * 0.569840, 1.0), 0.25 + 0.65 * fposmod(i * 0.381966, 1.0)))
	_dust = MultiMeshInstance2D.new()
	_dust.multimesh = batch
	_dust.material = ShaderMaterial.new()
	(_dust.material as ShaderMaterial).shader = DUST
	add_child(_dust)


func _make_shards() -> void:
	_shards = Node2D.new()
	_shards.position = SPELL
	add_child(_shards)
	for i in 10:
		var turn: float = TAU * i / 10.0
		var shard: Sprite2D = _parts.sprite("shard_%d" % (i % 2))
		shard.position = Vector2.from_angle(turn) * (112.0 + 24.0 * sin(i * 2.6))
		shard.rotation = turn + 1.9
		_shards.add_child(shard)


func _step_loose(gone: float) -> void:
	for i in _loose.size():
		var one: Dictionary = LOOSE[i]
		var at: Vector2 = one.at
		var drift: Vector2 = Vector2(sin(_time * 0.7 + i * 1.9), cos(_time * 0.53 + i * 2.7)) * 8.0
		_loose[i].position = _past(at + drift, gone, 0.7 + 0.1 * (i % 4))
		_loose[i].rotation = float(one.turn) + sin(_time * float(one.spin) * 2.0) * 0.5
		_loose[i].scale = Vector2.ONE * float(one.size) * (1.0 + gone * gone * 2.0)


func _make_staffs() -> void:
	for one: Dictionary in STAFFS:
		var staff: Node2D = Node2D.new()
		staff.name = String(one.tag).to_pascal_case()
		add_child(staff)
		var body: Sprite2D = _parts.sprite("staff_" + String(one.tag))
		staff.add_child(body)
		var face: FaceScript = FaceScript.new()
		staff.add_child(face)
		face.lids = one.lids
		face.brow_slope = one.slope
		face.brow_lift = one.lift
		face.look = one.look
		face.build(_parts, one.tag, _parts.face_scale(one.tag) * 0.84)
		_staffs.append(staff)
		_bodies.append(body)
		_faces.append(face)


func _step_staffs(delta: float, gone: float) -> void:
	for i in _staffs.size():
		var one: Dictionary = STAFFS[i]
		var pace: float = one.pace
		var drift: Vector2 = Vector2(sin(_time * pace + i * 2.0), sin(_time * pace * 1.31 + i)) * float(one.drift)
		# The nearest go first and fastest.
		_staffs[i].position = _past(one.at + drift, gone, 0.6 + 0.35 * i)
		_staffs[i].scale = Vector2.ONE * (1.0 + gone * gone * (0.8 + 0.5 * i))
		var turn: float = float(one.turn) + float(one.swing) * sin(_time * pace * 1.17 + i * 1.3) + gone * gone * (1.4 if i % 2 == 0 else -1.4)
		_bodies[i].rotation = turn
		var face: FaceScript = _faces[i]
		face.position = Vector2(0.0, -3.4 * _parts.face_scale(one.tag)).rotated(turn)
		face.rotation = 0.16 * sin(_time * pace + i * 0.8) + 0.1 * sin(turn)
		face.look = ((_glance_at - _staffs[i].position).limit_length(1.0)).rotated(-face.rotation) if _glance > 0.0 else Vector2(one.look)
		face.step(delta)
		_bolts.ends[i] = _staffs[i].position + Vector2(0.0, -12.0 * _parts.face_scale(one.tag)).rotated(turn)


## Where something at `at` is, `gone` of the way through the drop: past the viewer, away from the hole.
func _past(at: Vector2, gone: float, speed: float) -> Vector2:
	return HOLE + (at - HOLE) * (1.0 + gone * gone * 5.0 * speed)


## The drop's light: the spell out first, the hole a shrinking dot, then nothing.
func _dim(gone: float) -> void:
	var left: float = 1.0 - smoothstep(0.1, 1.0, gone)
	_hole.scale = Vector2.ONE * maxf(left, 0.001)
	var spell_on: float = 1.0 - smoothstep(0.0, 0.45, gone)
	var hole_on: float = 1.0 - smoothstep(0.65, 1.0, gone)
	for material: ShaderMaterial in _lit:
		material.set_shader_parameter(&"spell_on", spell_on)
		material.set_shader_parameter(&"hole_on", hole_on)
	_wall.material.set_shader_parameter(&"hole_radius", HOLE_RADIUS * maxf(left, 0.02))
	(_spell.material as ShaderMaterial).set_shader_parameter(&"on", spell_on)
	(_dust.material as ShaderMaterial).set_shader_parameter(&"on", hole_on)
	_shards.modulate.a = spell_on
	_bolts.modulate.a = spell_on
	modulate = Color.WHITE.lerp(Color.BLACK, smoothstep(0.8, 1.0, gone))


## Tells the shaders where the lights are.
func _tell_shaders() -> void:
	for material: ShaderMaterial in _lit:
		material.set_shader_parameter(&"hole", HOLE)
		material.set_shader_parameter(&"spell", SPELL)
	(_dust.material as ShaderMaterial).set_shader_parameter(&"hole", HOLE)


## Where the picture lies on the canvas.
func _place_light() -> void:
	var on_canvas: Transform2D = get_global_transform()
	_parts.material.set_shader_parameter(&"frame_origin", on_canvas.origin)
	_parts.material.set_shader_parameter(&"frame_scale", on_canvas.get_scale().x)

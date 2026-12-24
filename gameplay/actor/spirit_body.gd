class_name SpiritBody
extends BodyPart
## A part of a layered body that is made of light (docs/milestones/graveyard.md, "The body"): its
## shape is drawn by a shader of its body's own (its `material`, in its body's folder), and this
## tells the shader what the body does, eased, so no look ever changes in one jump. Any body may have
## one; which shape it is, a robe or a flame, is only its shader's to know.
##
## What it hands the shader, each only when it changed:
##
## | Uniform | What |
## | --- | --- |
## | `clock` | seconds of the look's own clock |
## | `hurry` | seconds a beam of its own has been out, all told: what moves faster under one adds these to its clock, never multiplies it (a rate that changes would jump) |
## | `trail` | how far its lower part hangs behind the way it goes (world px) |
## | `gaze` | the way it looks (its aim, at most one long) |
## | `casting` | x how far its wind-up is, y how much a beam of its own is out |
## | `state` | x ghost form, y dazed, z hurt, w faded away |
## | `forming` | its entrance: x how much of it is still to come, y how shut its eyes are, z how far its first tear has fallen |
## | `sinks` | 1 while it is buried: the light that leaves its cloth falls into the ground |
## | `parting` | how far it is on its way out, for good (`SpiritLeaving`) |
## | `layer` | which of it this one draws: 0 all of it, 1 its glow only, 2 only what it is made of |
## | `lets_through` | how much of the light under what it is made of shines through while a beam of its own is out |
## | `echo` | above 0: an afterimage, this far gone |
##
## - **Ghost form** is the body standing through a phase change (`BodyPose.Pose.TRANSITION`).
## - **Faded away** is its fade's (`BodyPose.faded`), to the tick: its shader comes apart by it, as every other
##   body does in Feel's (`fade_look.gd`), which draws its staff's pieces so too and its glimmers.
## - **Its pieces** are the `BodyPart`s under it (`show_behind_parent`: seen through its light). They
##   go grey with ghost form (`ghost_tint`).
## - **Afterimages:** `echoes` copies of it stand where it was `echo_every` seconds apart, clearer the
##   closer they are to it, so a body that stands still has none. A jump (a teleport) leaves none.
## - **Over beams** (`over_beams`): what it is made of is drawn over them by a second sprite, the same
##   shader's other half, and they shine through it (`lets_through`); its glow stays under them. So do its
##   pieces, but for those that say `over_beams` too.
## - **Its light** on the world round it is a `BodyLamp` (`lamp`), dimmed with it.
##
## It is light itself, so the room's dark does not lie on it: it is drawn over the spell light's rect
## (LIT_Z), and so over the bodies too, which are seen through it.
##
## Its texture is a still of it in plain palette pixels: what is read of a body's art (the motes it
## breaks into, their colours). The shader draws over the same rectangle, so the texture's size is the
## room the shader has.
##
## Drawn only. Nothing here allocates once it is set up.

## Where it is drawn: on the spell light's height (Feel's `Spectacle.LIGHT_Z`; a test holds the two
## together), where the world, after Feel in the tree, is drawn over the light.
const LIT_Z: int = RoomBase.LIT_Z

## How fast each look comes and goes (shares a second): a ghost form in about 0.6 s, a flinch at once.
const BEAM_RATE: float = 2.5
const GHOST_RATE: float = 1.7
const HURT_IN: float = 14.0
const HURT_OUT: float = 5.0
## A wind-up's glow gathers with it and lets go in about 0.3 s.
const WIND_OUT: float = 3.5
## How far its lower part hangs behind (px for each px a second), at most, and how fast it follows.
const TRAIL: float = 0.3
const TRAIL_MOST: float = 16.0
const TRAIL_RATE: float = 5.0
const GAZE_RATE: float = 6.0
## A step longer than this (px) is a jump, not a way gone.
const JUMP: float = 48.0
## An afterimage this far from the body (px) shows whole.
const ECHO_WHOLE: float = 14.0
## The shader's halves (`layer`).
const LAYER_BEHIND: int = 1
const LAYER_FRONT: int = 2
## How much of its light on the world is left in ghost form, and how much a beam adds.
const GHOST_LIGHT: float = 0.08
const BEAM_LIGHT: float = 0.35
## How much of it is there before its body has come, in the ground.
const BURIED_LIGHT: float = 0.3

## Its afterimages, and the seconds between two.
@export_range(0, 6) var echoes: int = 3
@export_range(0.02, 1.0) var echo_every: float = 0.16
## What its pieces' colours are in ghost form.
@export var ghost_tint: Color = Color(0.5, 0.55, 0.65)
## How much of its own beams' light it lets through where it lies over them (0 to 1).
@export_range(0.0, 1.0, 0.05) var lets_through: float = 0.35
## The stages of its body's entrance its eyes open in and its first tear falls in (`BossEntrance`; what
## it is made of comes in its `comes`).
@export var eyes_open: StringName = &""
@export var tear_falls: StringName = &""
## The light it carries (null: none).
@export var lamp: BodyLamp = null

## The looks as shown now, eased.
var _wind: float = 0.0
var _beam: float = 0.0
var _ghost: float = 0.0
var _hurt: float = 0.0
## Seconds a beam of its own has been out, all told.
var _hurry: float = 0.0
var _trail: Vector2 = Vector2.ZERO
var _gaze: Vector2 = Vector2.ZERO
## The shaders told (its own, then an echo's each), its front's (null: none) and the echoes.
var _lit: Array[ShaderMaterial] = []
var _front_lit: ShaderMaterial = null
var _echo: Array[Sprite2D] = []
## Whether each of them shows (kept here: a step never reads a node's `visible`).
var _echo_on: Array[bool] = []
var _pieces: Array[BodyPart] = []
## Where it was, a place each `echo_every` seconds, the last first; the seconds since the last.
var _been: PackedVector2Array = PackedVector2Array()
var _since: float = 0.0
var _last_at: Vector2 = Vector2.INF
var _last_time: float = 0.0
## What the shaders and the pieces were last told.
var _told_state: Vector4 = Vector4(NAN, NAN, NAN, NAN)
var _told_casting: Vector2 = Vector2(NAN, NAN)
var _told_forming: Vector3 = Vector3(NAN, NAN, NAN)
var _told_tint: Color = Color.WHITE


func shows_windup() -> bool:
	return true


func depart() -> PartLeaving:
	return SpiritLeaving.of(self)


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	if _lit.is_empty():
		_set_up(body.time)
	var delta: float = clampf(body.time - _last_time, 0.0, 0.25)
	_last_time = body.time
	var here: Vector2 = global_position
	if here.distance_to(_last_at) > JUMP:
		_been.fill(here)
		_trail = Vector2.ZERO
	elif delta > 0.0:
		var hang: Vector2 = ((_last_at - here) / delta * TRAIL).limit_length(TRAIL_MOST)
		_trail = _trail.lerp(hang, 1.0 - exp(-delta * TRAIL_RATE))
	_last_at = here
	_ease(body, delta)
	_tell(body)
	_show_echoes(here, delta)


## Its shader's own copy, its afterimages' and its pieces, once, the first time it is drawn.
func _set_up(time: float) -> void:
	z_index = LIT_Z
	_last_time = time
	_last_at = global_position
	_been.resize(echoes + 2)
	_been.fill(_last_at)
	BodyPart.parts_of(self, _pieces)
	var shading := material as ShaderMaterial
	if shading == null:
		push_warning("%s: a body of light with no shader is its still." % name)
		shading = ShaderMaterial.new()
	material = shading.duplicate()
	_lit.append(material as ShaderMaterial)
	if over_beams:
		_front_lit = add_front(self, lets_through)
	for i in echoes:
		var echo := Sprite2D.new()
		echo.name = "Echo%d" % i
		echo.texture = texture
		echo.offset = offset
		echo.show_behind_parent = true
		echo.visible = false
		var shade := shading.duplicate() as ShaderMaterial
		echo.material = shade
		_lit.append(shade)
		add_child(echo)
		# Under its pieces: the oldest at the back.
		move_child(echo, 0)
		_echo.append(echo)
		_echo_on.append(false)


## Only what it is made of goes there, not its glow (`add_front`).
func _go_over_beams() -> void:
	pass


## Give `spirit` (its material its own) a sprite that draws what it is made of over beams, letting
## `through` of their light through, and leave that out of its own. Returns that sprite's shader.
static func add_front(spirit: Sprite2D, through: float) -> ShaderMaterial:
	var behind := spirit.material as ShaderMaterial
	var shade := behind.duplicate() as ShaderMaterial
	behind.set_shader_parameter(&"layer", LAYER_BEHIND)
	shade.set_shader_parameter(&"layer", LAYER_FRONT)
	shade.set_shader_parameter(&"lets_through", through)
	var sprite := Sprite2D.new()
	sprite.name = "Front"
	sprite.texture = spirit.texture
	sprite.offset = spirit.offset
	sprite.material = shade
	BodyPart.draw_over_beams(sprite)
	spirit.add_child(sprite)
	return shade


func _ease(body: BodyPose, delta: float) -> void:
	_wind = maxf(body.progress, move_toward(_wind, 0.0, WIND_OUT * delta))
	_beam = move_toward(_beam, 1.0 if body.beaming else 0.0, BEAM_RATE * delta)
	_hurry += _beam * delta
	_ghost = move_toward(_ghost, 1.0 if body.pose == BodyPose.Pose.TRANSITION else 0.0, GHOST_RATE * delta)
	var hurting: bool = body.pose == BodyPose.Pose.HURT
	_hurt = move_toward(_hurt, 1.0 if hurting else 0.0, (HURT_IN if hurting else HURT_OUT) * delta)
	_gaze = _gaze.lerp(body.aim.limit_length(1.0), 1.0 - exp(-delta * GAZE_RATE))


func _tell(body: BodyPose) -> void:
	var state := Vector4(_ghost, body.daze, _hurt, body.faded)
	var casting := Vector2(_wind, _beam)
	var state_new: bool = state != _told_state
	var casting_new: bool = casting != _told_casting
	for at in _lit.size():
		var shade: ShaderMaterial = _lit[at]
		if at > 0 and not _echo_on[at - 1]:
			continue
		# An echo is told all of its shape whenever it shows: it may have been hidden when it changed.
		_tell_one(shade, body.time, at > 0 or state_new, state, at > 0 or casting_new, casting)
		if at == 0:
			shade.set_shader_parameter(&"gaze", _gaze)
	if _front_lit != null:
		_tell_one(_front_lit, body.time, state_new, state, casting_new, casting)
		_front_lit.set_shader_parameter(&"gaze", _gaze)
	var forming := Vector3(1.0 - body.came(comes), 1.0 - body.came(eyes_open), body.came(tear_falls))
	if forming != _told_forming:
		_told_forming = forming
		var sinks: float = 1.0 if body.passage != null and body.passage.goes_down() else 0.0
		for shade in _lit:
			shade.set_shader_parameter(&"forming", forming)
			shade.set_shader_parameter(&"sinks", sinks)
		if _front_lit != null:
			_front_lit.set_shader_parameter(&"forming", forming)
			_front_lit.set_shader_parameter(&"sinks", sinks)
	_told_state = state
	_told_casting = casting
	var tint: Color = Color.WHITE.lerp(ghost_tint, _ghost)
	if tint != _told_tint:
		_told_tint = tint
		for piece in _pieces:
			piece.modulate = tint
	if lamp != null:
		lamp.level = lerpf(1.0 + BEAM_LIGHT * _beam, GHOST_LIGHT, _ghost) * lerpf(1.0, BURIED_LIGHT, forming.x)


func _tell_one(shade: ShaderMaterial, clock: float, state_too: bool, state: Vector4, casting_too: bool, casting: Vector2) -> void:
	shade.set_shader_parameter(&"clock", clock)
	shade.set_shader_parameter(&"trail", _trail)
	if state_too:
		shade.set_shader_parameter(&"state", state)
	if casting_too:
		shade.set_shader_parameter(&"casting", casting)
	if casting_too or _beam > 0.0:
		shade.set_shader_parameter(&"hurry", _hurry)


## Each afterimage where the body was `echo_every` times its number ago, between the two places kept
## round that moment, and as clear as it is far from the body.
func _show_echoes(here: Vector2, delta: float) -> void:
	_since += delta
	while _since >= echo_every:
		_since -= echo_every
		for at in range(_been.size() - 1, 0, -1):
			_been[at] = _been[at - 1]
		_been[0] = here
	var into: float = _since / echo_every
	for i in _echo.size():
		var echo: Sprite2D = _echo[i]
		var at: Vector2 = _been[i].lerp(_been[i + 1], 1.0 - into)
		var shown: float = clampf(at.distance_to(here) / ECHO_WHOLE, 0.0, 1.0) * (1.0 - _ghost)
		var on: bool = shown > 0.02
		if on != _echo_on[i]:
			_echo_on[i] = on
			echo.visible = on
		if on:
			echo.global_position = at
			_lit[i + 1].set_shader_parameter(&"echo", 1.0 - shown * (1.0 - float(i + 1) / float(_echo.size() + 1)))


## The looks as shown now: how far its wind-up is, a beam out, ghost form, hurt (for tests).
func looks() -> Vector4:
	return Vector4(_wind, _beam, _ghost, _hurt)


## Whether its afterimage `at` shows.
func echo_shows(at: int) -> bool:
	return _echo_on[at]


## Its afterimages, shown or not (`echo_shows`).
func echo_sprites() -> Array[Sprite2D]:
	return _echo

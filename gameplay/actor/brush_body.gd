class_name BrushBody
extends BodyPart
## A part of a layered body made of many strands (a broom's bristles, a mop, a beard): a shader of its
## body's own draws them (its `material`, in its body's folder), and this tells the shader what the
## strands do, on springs, so they trail behind the way the body goes, splay as it presses down and
## spring back, and no look ever changes in one jump. Which strands they are is only the shader's to
## know (docs/milestones/boss-old-broom-2.md, "How it looks").
##
## What it hands the shader, each time its look is stepped:
##
## | Uniform | What |
## | --- | --- |
## | `clock` | seconds of the look's own clock |
## | `bend` | how far the strands' tips hang from their rest (world px): xy the front ones', zw the back ones', which are slower |
## | `press` | how hard it is pressed on the floor: 0 hanging loose, 1 splayed wide, below 0 lifted |
## | `state` | x how far its wind-up is, y how fast it goes, z dazed, w hurt |
## | `shiver` | how far its strands shake (world px) |
## | `alight` | how far the fire has taken it (0 to 1: strand by strand) |
## | `floor_y` | the floor's line (the world's y) its strands are drawn over while the ground still holds them |
## | `wide_end` | `half_width` |
## | `layer` | which of it this one draws: 0 the strands, 1 only their flames |
##
## - **Alight** from the phase whose look says so (`PhaseLook.sets_alight`), over `CATCH_SECONDS`; after a
##   snapshot it burns whole at once. Its flames are light itself: a second sprite over the room's dark
##   (`SpiritBody.LIT_Z`), under the shots. `lamp` lights the room as it burns.
## - Its texture is a still of it in plain palette pixels, as a `SpiritBody`'s: what is read of a body's
##   art (its shadow, the motes it breaks into, what flies off as it dies); its size is the room the
##   shader has.
##
## Drawn only. Nothing here allocates once it is set up.

## The front strands' spring, the back ones' and the press's: how hard each pulls, how much it is damped
## (all below critical: they swing past their rest and settle).
const FRONT: Vector2 = Vector2(150.0, 9.0)
const BACK: Vector2 = Vector2(80.0, 7.0)
const PRESS: Vector2 = Vector2(190.0, 14.0)
## How far the tips trail (px for each px a second) and at most.
const TRAIL: float = 0.085
const TRAIL_MOST: float = 24.0
## A step longer than this (px) is a jump, not a way gone.
const JUMP: float = 60.0
## The longest step a spring takes at once (s).
const SPRING_STEP: float = 1.0 / 120.0
## Winding up, the tips lean this far to the way it will go (px), and as the cast leaves they are whipped
## this fast after it (px/s).
const COCKED: float = 9.0
const WHIP: float = 260.0
## How hard it presses: standing, at a wind-up's end, on its way, against a wall, dazed.
const PRESS_IDLE: float = 0.18
const PRESS_WOUND: float = 0.95
const PRESS_GOING: float = 0.75
const PRESS_WALL: float = 1.2
const PRESS_DAZED: float = 0.55
## The share of a wind-up it is lifted in before it comes down, and how high.
const LIFT_SHARE: float = 0.35
const LIFTED: float = -0.5
## Through a phase change it beats the floor this often (a second).
const BEATS: float = 2.2
## Its breath, standing: how much of a press, and how often (a second).
const BREATH: float = 0.1
const BREATH_RATE: float = 0.32
## How far its strands shake (px): winding up at the end, in a phase change, struck.
const SHIVER_WOUND: float = 1.1
const SHIVER_CHANGE: float = 1.8
const SHIVER_HURT: float = 2.4
## A hit's flash goes in about 0.1 s, and hits in quick succession flash it once: a body under steady fire
## keeps its colours.
const HURT_OUT: float = 10.0
const WIND_OUT: float = 5.0
## Seconds the fire takes from its first strand to its last.
const CATCH_SECONDS: float = 1.7
## No floor's line: all of it is drawn.
const NO_FLOOR: float = 1e9
## Pressed past DOWN it came down on the floor (its dust puffs), and may again once it was lifted under UP.
const DOWN: float = 0.7
const UP: float = 0.35
const LAYER_STRANDS: int = 0
const LAYER_FLAMES: int = 1

## Half how wide its strands lie on the floor, splayed (world px; the shader's `wide_end`): a sweep of
## theirs strikes no wider.
@export var half_width: float = 41.0
## The light it gives while it burns (null: none).
@export var lamp: BodyLamp = null
## The dust and strokes its strands leave on the floor (null: none): told how they burn and when they
## come down.
@export var sweep: BodySweep = null

var _shades: Array[ShaderMaterial] = []
var _flames: Sprite2D = null
var _front: Vector2 = Vector2.ZERO
var _front_speed: Vector2 = Vector2.ZERO
var _back: Vector2 = Vector2.ZERO
var _back_speed: Vector2 = Vector2.ZERO
var _press: float = PRESS_IDLE
var _press_speed: float = 0.0
var _wind: float = 0.0
var _hurt: float = 0.0
var _shiver: float = 0.0
var _burns: bool = false
var _alight: float = 0.0
var _floor: float = NO_FLOOR
var _is_down: bool = false
var _was_winding: bool = false
var _was_hurt: bool = false
var _last_at: Vector2 = Vector2.ZERO
var _last_time: float = 0.0


func _ready() -> void:
	# It does not burn yet; its look, which says so, is stepped only once it is near the picture.
	if lamp != null:
		lamp.level = _alight


func take_phase(look: PhaseLook, at_once: bool = false) -> void:
	super.take_phase(look, at_once)
	_burns = look.sets_alight
	if at_once:
		_alight = 1.0 if _burns else 0.0


func forget_phases() -> void:
	super.forget_phases()
	_burns = false
	_alight = 0.0


## It comes apart, strand by strand.
func depart() -> PartLeaving:
	return BrushLeaving.of(half_width, ArtPixels.colours_of(texture), _alight, _front_speed)


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	if _shades.is_empty():
		_set_up(body.time)
	var delta: float = clampf(body.time - _last_time, 0.0, 0.25)
	_last_time = body.time
	var here: Vector2 = global_position
	var gone: Vector2 = here - _last_at
	_last_at = here
	if delta > 0.0:
		_swing(body, Vector2.ZERO if gone.length() > JUMP else gone / delta, delta)
	_tell(body)


## Its shader's own copy and its flames' sprite, once, the first time it is drawn.
func _set_up(time: float) -> void:
	_last_time = time
	_last_at = global_position
	var shading := material as ShaderMaterial
	if shading == null:
		push_warning("%s: a body of strands with no shader is its still." % name)
		shading = ShaderMaterial.new()
	material = shading.duplicate()
	(material as ShaderMaterial).set_shader_parameter(&"wide_end", half_width)
	_shades.append(material as ShaderMaterial)
	var over := shading.duplicate() as ShaderMaterial
	over.set_shader_parameter(&"layer", LAYER_FLAMES)
	over.set_shader_parameter(&"wide_end", half_width)
	_flames = Sprite2D.new()
	_flames.name = "Flames"
	_flames.texture = texture
	_flames.offset = offset
	_flames.material = over
	_flames.z_as_relative = false
	_flames.z_index = SpiritBody.LIT_Z
	_flames.visible = false
	add_child(_flames)
	_shades.append(over)


func _cut_at_floor(on: bool, floor_line: float, _body: BodyPose = null) -> void:
	_floor = floor_line + FLOOR_UNDER if on else NO_FLOOR


func _swing(body: BodyPose, velocity: Vector2, delta: float) -> void:
	var winding: bool = body.pose == BodyPose.Pose.WINDUP
	_wind = maxf(body.progress, move_toward(_wind, 0.0, WIND_OUT * delta))
	var hurting: bool = body.hurting or body.pose == BodyPose.Pose.HURT
	_hurt = 1.0 if hurting and not _was_hurt else move_toward(_hurt, 0.0, HURT_OUT * delta)
	_was_hurt = hurting
	var flinching: bool = body.pose == BodyPose.Pose.HURT
	if _was_winding and not winding and not flinching:
		_front_speed += body.aim * WHIP
		_back_speed += body.aim * WHIP * 0.6
	# A hit in a wind-up only shows for a moment: it still winds up.
	_was_winding = winding or (flinching and body.progress > 0.0)
	var hang: Vector2 = (-velocity * TRAIL).limit_length(TRAIL_MOST)
	if body.progress > 0.0:
		hang += body.aim * COCKED * body.progress
	var down: float = _press_asked(body)
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, SPRING_STEP)
		_front_speed += ((hang - _front) * FRONT.x - _front_speed * FRONT.y) * dt
		_front += _front_speed * dt
		_back_speed += ((hang - _back) * BACK.x - _back_speed * BACK.y) * dt
		_back += _back_speed * dt
		_press_speed += ((down - _press) * PRESS.x - _press_speed * PRESS.y) * dt
		_press += _press_speed * dt
		left -= dt
	if sweep != null:
		sweep.since += delta
		sweep.pounding = body.pose == BodyPose.Pose.TRANSITION
	if _press > DOWN and not _is_down:
		_is_down = true
		if sweep != null:
			sweep.came_down()
	elif _press < UP:
		_is_down = false
	var shaking: float = SHIVER_WOUND * smoothstep(0.5, 1.0, body.progress) + SHIVER_HURT * _hurt
	if body.pose == BodyPose.Pose.TRANSITION:
		shaking += SHIVER_CHANGE
	_shiver = lerpf(_shiver, shaking, 1.0 - exp(-delta * 14.0))
	_alight = move_toward(_alight, 1.0 if _burns else 0.0, delta / CATCH_SECONDS)


## How hard what the body does presses it on the floor.
func _press_asked(body: BodyPose) -> float:
	if body.progress > 0.0:
		if body.progress < LIFT_SHARE:
			return LIFTED * sin(body.progress / LIFT_SHARE * PI)
		return PRESS_WOUND * smoothstep(LIFT_SHARE, 0.75, body.progress)
	match body.pose:
		BodyPose.Pose.TRANSITION:
			return -0.55 if fmod(body.time * BEATS, 1.0) < 0.5 else 1.15
		BodyPose.Pose.WALL:
			return PRESS_WALL
	var rest: float = PRESS_IDLE + BREATH * sin(body.time * BREATH_RATE * TAU)
	return lerpf(lerpf(rest, PRESS_GOING, body.going), PRESS_DAZED, body.daze)


func _tell(body: BodyPose) -> void:
	var burning: bool = _alight > 0.0
	if _flames.visible != burning:
		_flames.visible = burning
	var bend := Vector4(_front.x, _front.y, _back.x, _back.y)
	var state := Vector4(_wind, body.going, body.daze, _hurt)
	for at in _shades.size():
		if at > 0 and not burning:
			break
		var shade: ShaderMaterial = _shades[at]
		shade.set_shader_parameter(&"clock", body.time)
		shade.set_shader_parameter(&"bend", bend)
		shade.set_shader_parameter(&"press", _press)
		shade.set_shader_parameter(&"state", state)
		shade.set_shader_parameter(&"shiver", _shiver)
		shade.set_shader_parameter(&"alight", _alight)
		shade.set_shader_parameter(&"floor_y", _floor)
	if lamp != null:
		lamp.level = _alight
	if sweep != null:
		sweep.heat = _alight


## The strands as drawn now: the front ones' tips from their rest (px), how hard they are pressed, and
## how far the fire has taken them (for tests).
func tips() -> Vector2:
	return _front


func pressed() -> float:
	return _press


func alight() -> float:
	return _alight

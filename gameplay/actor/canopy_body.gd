class_name CanopyBody
extends BodyPart
## A part of a layered body that is a canopy on ribs round a pole (a parasol, an umbrella, a mushroom's
## cap): `canopy.gdshader` draws it as a real surface, and this tells the shader what it does, on springs, so
## it pops open, shuts, spins, tips and blows inside out and no look ever changes in one jump. It hangs from
## the part above it in the tree, its pole, at the pole's top, and its inside is seen behind that part.
##
## What it hands the shader, each only when it changed:
##
## | Uniform | What |
## | --- | --- |
## | `shape` | xy its ribs (`CanopyLook.ribs`), z how far it is seen from above (radians), w how far it is furled round its pole |
## | `sway` | xy how far its creepers' tips hang from their rest (world px), z how far it is turned round its pole, w how far it is tipped off it |
## | `look` | x how far it is grown over, y torn, z soaked (`CanopyLook`), w what lies in it |
## | `state` | x hurt |
## | `floor_y` | the floor's line (the world's y) it is drawn over while the ground holds it |
## | `top`, `pole_art`, `pole_top` | its own top in its picture, and its pole's picture and top in that |
##
## - **How it is at rest** is its `look`, and from a phase on the phase's (`PhaseLook.canopy`), eased over
##   `CHANGE_SECONDS`; after a snapshot it is worn so at once (its ribs still spring there).
## - **Its side:** it is tipped to the way its body aims, so far as its guard is up (`BodyPose.guard`): what it
##   covers is seen by how it leans.
## - **Shut by its body's front guard** (`BodyPose.shut`) it is shut for as long as that is, so what stops shots is
##   what is seen open.
## - **A cast's** is its gesture's (`CanopyGesture`).
## - **Its entrance:** shut until the stage `opens`.
## - **Its end:** with `floats_off` the whole body floats away in it (`FloatingOff`); without, it flies off as
##   any part does.
## - Its texture is a still of it in plain palette pixels, as a `BrushBody`'s: what is read of a body's art; its
##   size is the room the shader has.
##
## Drawn only. Nothing here allocates once it is set up.

const SHADER: Shader = preload("res://gameplay/actor/canopy.gdshader")
## Shut round its pole, and how far it is furled then (radians).
const SHUT: Vector2 = Vector2(0.42, -0.1)
const SHUT_FURL: float = 1.6
## The springs of its ribs (they pop past their rest and settle), of how it is tipped and furled, and of its
## creepers: how hard each pulls, how much it is damped.
const RIBS: Vector2 = Vector2(260.0, 15.0)
const TIPPED: Vector2 = Vector2(70.0, 11.0)
const HANGING: Vector2 = Vector2(60.0, 5.0)
const SPRING_STEP: float = 1.0 / 120.0
## How far it is seen from above, how much more or less as its body aims down or up the screen, and how far it is
## tipped to the side it aims (radians).
const HIGH: float = 0.42
const HIGH_AIMED: float = 0.24
const AWAY_AIMED: float = 0.34
## How far it rolls round its pole as its body turns (radians).
const ROLLS: float = 0.9
const TURNED: float = 0.35
## Its breath, standing: how much of its ribs' ends, and how often (a second).
const BREATH: float = 0.05
const BREATH_RATE: float = 0.28
## Going, how far it is blown back; as a sail, how it bellies and how far it is laid over.
const BLOWN: float = 0.22
const SAIL: Vector2 = Vector2(1.5, 0.2)
const SAIL_AWAY: float = 0.85
## Dazed it droops, half shut, to one side.
const DROOPS: Vector2 = Vector2(1.0, -0.15)
const DROOPS_AWAY: float = 0.42
## Struck, its ribs are knocked shut this fast (radians a second), and it goes pale and back in about 0.1 s.
const KNOCKED: Vector2 = Vector2(-8.0, -10.0)
const HURT_OUT: float = 10.0
## How far its creepers trail (px for each px a second) and at most, and a step that is a jump (px).
const TRAIL: float = 0.07
const TRAIL_MOST: float = 16.0
const JUMP: float = 60.0
## How fast a spin comes and goes (turns a second, a second).
const SPIN_RATE: float = 9.0
const CHANGE_SECONDS: float = 1.6
const LOAD_RATE: float = 6.0
const NO_FLOOR: float = 1e9
## What is handed on is rounded to this, so a canopy at rest is told nothing: no change of a pixel is lost.
const GRAIN: Vector4 = Vector4(0.004, 0.004, 0.004, 0.004)
const SWAY_GRAIN: Vector4 = Vector4(0.5, 0.5, 0.004, 0.004)

## How it is until a phase says otherwise.
@export var look: CanopyLook = null
## How long a rib is (world px).
@export var rib_long: float = 70.0
## The stage of its body's entrance it opens in (empty: it is open from the start).
@export var opens: StringName = &""
@export_group("Its end")
## Its body floats away in it as it dies, its parts that say so with it (`goes_along`), and the face it then
## wears: its art, the row of it, and where on the pole it is (px from the pole's top).
@export var floats_off: bool = false
@export var last_face: FaceArt = null
@export var last_row: int = 0
@export var face_at: Vector2 = Vector2.ZERO
@export_group("")

var _shade: ShaderMaterial = null
var _scene_look: CanopyLook = null
## Its ribs (xy), how far it is seen from above (z) and furled (w), and how fast each changes; so far it is tipped
## off its pole, and what lies in it.
var _ribs: Vector2 = Vector2.ZERO
var _ribs_speed: Vector2 = Vector2.ZERO
## x how far it is seen from above, y furled, z tipped off its pole, w rolled.
var _tip: Vector4 = Vector4.ZERO
var _tip_speed: Vector4 = Vector4.ZERO
var _hang: Vector2 = Vector2.ZERO
var _hang_speed: Vector2 = Vector2.ZERO
var _spin: float = 0.0
var _spun: float = 0.0
var _grown: float = 0.0
var _torn: float = 0.0
var _soaked: float = 0.0
var _load: float = 0.0
var _hurt: float = 0.0
var _was_hurt: bool = false
var _floor: float = NO_FLOOR
var _last_at: Vector2 = Vector2.ZERO
var _last_time: float = 0.0
## What it asks its springs for, worked out each step.
var _to_ribs: Vector2 = Vector2.ZERO
var _to_tip: Vector4 = Vector4.ZERO
var _to_spin: float = 0.0
var _to_load: float = 0.0
## What the shader was told last.
var _told_shape: Vector4 = Vector4.INF
var _told_sway: Vector4 = Vector4.INF
var _told_look: Vector4 = Vector4.INF
var _told_state: Vector4 = Vector4.INF
var _told_floor: float = INF


func _init() -> void:
	look = CanopyLook.new()


func take_phase(phase: PhaseLook, at_once: bool = false) -> void:
	super.take_phase(phase, at_once)
	if phase.canopy == null:
		return
	if _scene_look == null:
		_scene_look = look
	look = phase.canopy
	if at_once:
		_wear(look)


func forget_phases() -> void:
	super.forget_phases()
	if _scene_look != null:
		look = _scene_look
	_wear(look)


func depart() -> PartLeaving:
	return FloatingOff.of(self) if floats_off else super.depart()


func show_pose(body: BodyPose) -> void:
	if _shade == null:
		_set_up(body)
	var delta: float = clampf(body.time - _last_time, 0.0, 0.25)
	_last_time = body.time
	if delta > 0.0:
		_ask(body)
		_swing(body, delta)
	super.show_pose(body)
	_tell()


## It leans off its pole by its own springs.
func turned_by(_body: BodyPose) -> float:
	return rad_to_deg(_tip.z)


func _set_up(body: BodyPose) -> void:
	_last_time = body.time
	_last_at = global_position
	take_rest()
	var shading := material as ShaderMaterial
	if shading == null:
		push_warning("%s: a canopy with no shader is its still." % name)
		shading = ShaderMaterial.new()
	_shade = shading.duplicate() as ShaderMaterial
	material = _shade
	var pole := get_parent() as Sprite2D
	_shade.set_shader_parameter(&"rib_long", rib_long)
	if texture != null:
		_shade.set_shader_parameter(&"top", (texture.get_size() * 0.5 - offset) / float(ArtDetail.of(texture)))
	if pole != null and pole.texture != null:
		_shade.set_shader_parameter(&"pole_art", pole.texture)
		_shade.set_shader_parameter(&"pole_top", pole.texture.get_size() * 0.5 - pole.offset + rest_position)
	else:
		_shade.set_shader_parameter(&"pole_top", -Vector2.ONE * NO_FLOOR)
	if _grown == 0.0 and _torn == 0.0 and _soaked == 0.0:
		_wear(look)
	_ask(body)
	_ribs = _to_ribs
	_tip = _to_tip


func _wear(one: CanopyLook) -> void:
	_grown = one.grown
	_torn = one.torn
	_soaked = one.soaked


func _cut_at_floor(on: bool, floor_line: float) -> void:
	_floor = floor_line + FLOOR_UNDER if on else NO_FLOOR


## What its body does asks of it.
func _ask(body: BodyPose) -> void:
	var up: float = body.guard * (1.0 - body.daze)
	_to_ribs = look.ribs + Vector2(0.0, BREATH * sin(body.time * BREATH_RATE * TAU) * (1.0 - body.going))
	_to_tip = Vector4(HIGH + HIGH_AIMED * body.aim.y * up, 0.0, AWAY_AIMED * body.aim.x * up - BLOWN * body.drive.x, TURNED + ROLLS * body.aim.x)
	_to_spin = 0.0
	_to_load = 0.0
	if look.sails and body.pose == BodyPose.Pose.MOVE:
		# A sail before the wind: it bellies out the way its body goes.
		var before: float = clampf(body.drive.x * 2.0, -1.0, 1.0)
		_to_ribs = SAIL
		_to_tip.x = HIGH + 0.4 * absf(before)
		_to_tip.z = SAIL_AWAY * before
	if body.daze > 0.0:
		_to_ribs = _to_ribs.lerp(DROOPS, body.daze)
		_to_tip.z = lerpf(_to_tip.z, DROOPS_AWAY + 0.1 * sin(body.time * 2.3), body.daze)
	var own := body.acting as CanopyGesture
	if own != null:
		_act(body, own)
	elif body.pose == BodyPose.Pose.WALL:
		_to_ribs = look.ribs + Vector2(0.2, 1.2) * body.wall_share()
	# A dazed one droops, whatever its guard does (above).
	var shut: float = body.shut * (1.0 - body.daze)
	if opens != &"":
		shut = maxf(shut, 1.0 - smoothstep(0.0, 0.35, body.came(opens)))
	if shut > 0.0:
		_to_ribs = _to_ribs.lerp(SHUT, shut)
		_to_tip = _to_tip.lerp(Vector4(HIGH, SHUT_FURL, 0.0, TURNED), shut)


func _act(body: BodyPose, own: CanopyGesture) -> void:
	if body.struck > 0.0:
		if own.strike_ribs != Vector2.ZERO:
			_to_ribs = own.strike_ribs
		_to_tip.y = own.furl if own.strike_ribs == own.ribs else 0.0
		_to_spin = own.strike_spin
		return
	var far: float = smoothstep(0.0, 0.6, body.acted)
	if own.ribs != Vector2.ZERO:
		var share: float = far if own.pumps <= 0.0 else 0.5 - 0.5 * cos(body.acted * own.pumps * TAU)
		_to_ribs = _to_ribs.lerp(own.ribs, share)
	_to_tip.x += own.nods * far
	_to_tip.y = own.furl * far
	_to_tip.z += own.tips * body.aim.x * far
	_to_spin = own.spin * far
	_to_load = 1.0 if own.loaded and body.acted > 0.4 else 0.0


func _swing(body: BodyPose, delta: float) -> void:
	var here: Vector2 = global_position
	var gone: Vector2 = here - _last_at
	_last_at = here
	var velocity: Vector2 = Vector2.ZERO if gone.length() > JUMP else gone / delta
	# What its body sways and bobs standing trails nothing.
	var hang: Vector2 = (-velocity * TRAIL).limit_length(TRAIL_MOST) * smoothstep(0.02, 0.15, body.going)
	var hurting: bool = body.hurting or body.pose == BodyPose.Pose.HURT
	if hurting and not _was_hurt:
		_hurt = 1.0
		_ribs_speed += KNOCKED
	else:
		_hurt = move_toward(_hurt, 0.0, HURT_OUT * delta)
	_was_hurt = hurting
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, SPRING_STEP)
		_ribs_speed += ((_to_ribs - _ribs) * RIBS.x - _ribs_speed * RIBS.y) * dt
		_ribs += _ribs_speed * dt
		_tip_speed += ((_to_tip - _tip) * TIPPED.x - _tip_speed * TIPPED.y) * dt
		_tip += _tip_speed * dt
		_hang_speed += ((hang - _hang) * HANGING.x - _hang_speed * HANGING.y) * dt
		_hang += _hang_speed * dt
		left -= dt
	_spin = move_toward(_spin, _to_spin, SPIN_RATE * delta)
	_spun = fposmod(_spun + _spin * delta, 1.0)
	_load = move_toward(_load, _to_load, LOAD_RATE * delta * (1.0 if _to_load > 0.0 else 4.0))
	var eased: float = delta / CHANGE_SECONDS
	_grown = move_toward(_grown, look.grown, eased)
	_torn = move_toward(_torn, look.torn, eased)
	_soaked = move_toward(_soaked, look.soaked, eased)


func _tell() -> void:
	# The eye stays where it is however the pole is laid: upside down, it looks into the canopy.
	var shape := Vector4(_ribs.x, _ribs.y, _tip.x * cos(global_rotation), _tip.y).snapped(GRAIN)
	if shape != _told_shape:
		_told_shape = shape
		_shade.set_shader_parameter(&"shape", shape)
	var sway_now := Vector4(_hang.x, _hang.y, _spun * TAU + _tip.w, rotation).snapped(SWAY_GRAIN)
	if sway_now != _told_sway:
		_told_sway = sway_now
		_shade.set_shader_parameter(&"sway", sway_now)
	var worn := Vector4(_grown, _torn, _soaked, _load).snapped(GRAIN)
	if worn != _told_look:
		_told_look = worn
		_shade.set_shader_parameter(&"look", worn)
	if _hurt != _told_state.x:
		_told_state = Vector4(_hurt, 0.0, 0.0, 0.0)
		_shade.set_shader_parameter(&"state", _told_state)
	if _floor != _told_floor:
		_told_floor = _floor
		_shade.set_shader_parameter(&"floor_y", _floor)


## Its ribs as drawn now, how far it is tipped off its pole (radians), its turn (radians), and how it is worn
## (`look`'s x to w), for tests.
func ribs() -> Vector2:
	return _ribs


func tipped() -> float:
	return _tip.z


func turned() -> float:
	return _spun * TAU + _tip.w


func worn_now() -> Vector4:
	return Vector4(_grown, _torn, _soaked, _load)

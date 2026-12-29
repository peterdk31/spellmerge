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
## | `state` | x hurt, y how far the shots have worn it, z the pale of a shot just stopped, w how far it is levelled |
## | `floor_y` | the floor's line (the world's y) it is drawn over while the ground holds it |
## | `top`, `pole_art`, `pole_top` | its own top in its picture, and its pole's picture and top in that |
##
## - **How it is at rest** is its `look`, and from a phase on the phase's (`PhaseLook.canopy`), eased over
##   `CHANGE_SECONDS`; after a snapshot it is worn so at once (its ribs still spring there).
## - **Its side:** it is tipped to the way its body aims, so far as its guard is up (`BodyPose.guard`): what it
##   covers is seen by how it leans.
## - **Shut by its body's front guard** (`BodyPose.shut`) it is shut for as long as that is, so what stops shots is
##   what is seen open.
## - **It wears and breaks as its body's front guard does** (`FrontWear`): torn more and more by the shots it stops, its
##   ribs laid bare, then gone, the pole alone; a new one is pushed up the pole out of the sand, shut, and opens on top.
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
## A shot stopped on it leaves a ripple that runs out over the cloth so fast (px a second) and dies away in so
## many seconds, at most as many at once as the shader has; and it knocks the canopy (its ribs, its tilt).
const DENTS: int = 3
const DENT_RUNS: float = 95.0
const DENT_SECONDS: float = 0.55
const DRUMS: Vector2 = Vector2(-4.2, 2.2)
## How pale a shot stopped turns it, and how fast that goes (a second).
const FLASHED: float = 0.7
const FLASH_OUT: float = 7.0
## How fast its wear is seen to go on (shares a second), and how fast a new one comes up at most.
const WEARS: float = 2.4
const RISES: float = 1.4
## The share of a new one's way up by which it is at the pole's top; it opens from there on.
const UP_BY: float = 0.72
## How far it is seen from its top levelled to a side, and how much more or less at the viewer or away (radians).
const LEVELLED: Vector2 = Vector2(0.2, 0.4)
## Seconds between two knocks at least.
const DRUM_EVERY: float = 0.09
## How open it is (its ribs' two angles together) past which it snapped open, and under which shut.
const SNAPS: Vector2 = Vector2(0.9, 1.6)
## Standing, it is turned a little every so many seconds, for this share of them, this fast (turns a second).
const IDLE_TURN: Vector3 = Vector3(9.0, 0.16, 0.7)
## What is handed on is rounded to this, so a canopy at rest is told nothing: no change of a pixel is lost.
const GRAIN: Vector4 = Vector4(0.004, 0.004, 0.004, 0.004)
const SWAY_GRAIN: Vector4 = Vector4(0.5, 0.5, 0.004, 0.004)

## How it is until a phase says otherwise.
@export var look: CanopyLook = null
## How long a rib is (world px).
@export var rib_long: float = 70.0
## The stage of its body's entrance it opens in (empty: it is open from the start).
@export var opens: StringName = &""
## What it throws up (cues; `LookCues`), as big as a rib is long: as it snaps open and shut, and from its hem each
## third of a turn it spins at more than a turn a second.
@export var open_cue: StringName = &""
@export var shut_cue: StringName = &""
@export var spin_cue: StringName = &""
## The cue of its droop as its body is dazed.
@export var daze_cue: StringName = &""
## How far under its place on the pole a new one starts (px of the pole's art): at the pole's foot.
@export var raised_from: float = 0.0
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
var _dazed: bool = false
var _worn: float = 0.0
var _flash: float = 0.0
## How far a new one has come up the pole since the last one broke (1: it is there), and how far it is levelled.
var _risen: float = 1.0
var _level: float = 0.0
var _seen: float = 0.0
var _hurt: float = 0.0
var _was_hurt: bool = false
var _floor: float = NO_FLOOR
var _was_open: bool = false
var _thrown: float = 0.0
## Its ripples: where (from the pole's top, world px), how far out (px), how strong; the next one's place.
var _dents: PackedVector4Array = PackedVector4Array()
var _next_dent: int = 0
var _denting: bool = false
var _drooping: bool = false
var _drum_rests: float = 0.0
var _drummed: int = 0
var _last_at: Vector2 = Vector2.ZERO
var _last_time: float = 0.0
## What it asks its springs for, worked out each step.
var _to_ribs: Vector2 = Vector2.ZERO
var _to_tip: Vector4 = Vector4.ZERO
var _to_spin: float = 0.0
var _to_load: float = 0.0
var _on: Actor = null
var _on_known: bool = false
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
		_ripple(body, delta)
		_throw_up(body, delta)
	super.show_pose(body)
	if _risen < 1.0:
		_climb(body)
	if visible != (_risen > 0.0):
		visible = _risen > 0.0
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
		# (Its own picture: a shader handed a region reads the whole page, `CreatureLook._put_parts_on_page`.)
		_shade.set_shader_parameter(&"pole_art", TexturePage.source_of(pole.texture))
		_shade.set_shader_parameter(&"pole_top", pole.texture.get_size() * 0.5 - pole.offset + rest_position)
	else:
		_shade.set_shader_parameter(&"pole_top", -Vector2.ONE * NO_FLOOR)
	if _grown == 0.0 and _torn == 0.0 and _soaked == 0.0:
		_wear(look)
	_dents.resize(DENTS)
	_drummed = body.drummed
	_risen = body.guard_risen
	_worn = 1.0 - body.guard_whole
	_ask(body)
	_ribs = _to_ribs
	_tip = _to_tip
	_was_open = _ribs.x + _ribs.y > SNAPS.y


func _wear(one: CanopyLook) -> void:
	_grown = one.grown
	_torn = one.torn
	_soaked = one.soaked


func _cut_at_floor(on: bool, floor_line: float, _body: BodyPose = null) -> void:
	_floor = floor_line + FLOOR_UNDER if on else NO_FLOOR


## What its body does asks of it.
func _ask(body: BodyPose) -> void:
	var up: float = body.guard * (1.0 - body.daze)
	_to_ribs = look.ribs + Vector2(0.0, BREATH * sin(body.time * BREATH_RATE * TAU) * (1.0 - body.going))
	_to_tip = Vector4(HIGH + HIGH_AIMED * body.aim.y * up, 0.0, AWAY_AIMED * body.aim.x * up - BLOWN * body.drive.x, TURNED + ROLLS * body.aim.x)
	_to_spin = 0.0
	_to_load = 0.0
	_level = 0.0
	if look.sails and body.pose == BodyPose.Pose.MOVE:
		# A sail before the wind: it bellies out the way its body goes.
		var before: float = clampf(body.drive.x * 2.0, -1.0, 1.0)
		_to_ribs = SAIL
		_to_tip.x = HIGH + 0.4 * absf(before)
		_to_tip.z = SAIL_AWAY * before
	if body.daze > 0.0:
		_to_ribs = _to_ribs.lerp(DROOPS, body.daze)
		_to_tip.z = lerpf(_to_tip.z, DROOPS_AWAY + 0.1 * sin(body.time * 2.3), body.daze)
	if body.pose == BodyPose.Pose.IDLE and body.daze <= 0.0:
		_to_spin = IDLE_TURN.z * sin(minf(fposmod(body.time / IDLE_TURN.x, 1.0) / IDLE_TURN.y, 1.0) * PI)
	var own := body.acting as CanopyGesture
	if own != null:
		_act(body, own)
	elif body.pose == BodyPose.Pose.WALL:
		_to_ribs = look.ribs + Vector2(0.2, 1.2) * body.wall_share()
	# A dazed one droops, whatever its guard does (above).
	var shut: float = body.shut * (1.0 - body.daze)
	if _risen < 1.0:
		shut = maxf(shut, 1.0 - smoothstep(UP_BY, 1.0, _risen))
	if opens != &"":
		shut = maxf(shut, 1.0 - smoothstep(0.0, 0.35, body.came(opens)))
	if shut > 0.0:
		_to_ribs = _to_ribs.lerp(SHUT, shut)
		_to_tip = _to_tip.lerp(Vector4(HIGH, SHUT_FURL, 0.0, TURNED), shut)


func _act(body: BodyPose, own: CanopyGesture) -> void:
	_level = 1.0 if own.levelled else 0.0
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
	if not own.levelled or own.spin != 0.0:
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
	if own_level(body):
		# The pole points for it: it sits straight on it.
		_to_tip.x = LEVELLED.x + LEVELLED.y * body.aim.y
		_to_tip.z = 0.0
	# Broken, it is gone at once: what flies off is the break's own. A new one comes up no faster than it can be seen.
	_risen = 0.0 if body.guard_risen <= 0.0 else move_toward(_risen, 1.0 if body.guard_risen >= 1.0 else body.guard_risen * UP_BY, RISES * delta)
	_worn = 0.0 if _risen <= 0.0 else move_toward(_worn, 1.0 - body.guard_whole if body.guard_risen >= 1.0 else 0.0, WEARS * delta)
	_flash = maxf(_flash - FLASH_OUT * delta, 0.0)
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


func own_level(body: BodyPose) -> bool:
	return _level > 0.0 and body.daze <= 0.0


## A new one on its way up the pole: from its foot, in two heaves, out of the sand.
func _climb(body: BodyPose) -> void:
	var up: float = clampf(_risen / UP_BY, 0.0, 1.0)
	up = clampf(up - 0.06 * sin(up * TAU * 2.0), 0.0, 1.0)
	position.y += raised_from * (1.0 - up)
	_floor = body.floor_y + FLOOR_UNDER if up < 1.0 else NO_FLOOR


## A shot stopped since the last step knocks it and leaves a ripple; the ripples run on.
func _ripple(body: BodyPose, delta: float) -> void:
	_drum_rests -= delta
	if body.drummed != _drummed and _drum_rests <= 0.0:
		# A beam held on it stops every step: it knocks it no faster than DRUM_EVERY.
		_drum_rests = DRUM_EVERY
		_drummed = body.drummed
		_flash = FLASHED
		var way: Vector2 = (body.drum_at - (global_position + Vector2(0.0, rib_long))).normalized()
		_ribs_speed.y += DRUMS.x
		_tip_speed.z -= DRUMS.y * way.x
		# On the cloth of that side: toward the viewer it is low on it, away from the viewer high.
		var hem := Vector2(rib_long * 0.62, rib_long * 0.42)
		if _level > 0.0:
			# Levelled, it is struck where the shot was: that spot in its own frame.
			var spot: Vector2 = (to_local(body.drum_at) / float(ArtDetail.of(texture))).limit_length(rib_long * 0.8)
			_dents[_next_dent] = Vector4(spot.x, maxf(spot.y, 2.0), 0.0, 1.0)
		else:
			_dents[_next_dent] = Vector4(way.x * hem.x, hem.y * (0.75 + 0.45 * way.y), 0.0, 1.0)
		_next_dent = (_next_dent + 1) % DENTS
		_denting = true
	if not _denting:
		return
	_denting = false
	for n in DENTS:
		var one: Vector4 = _dents[n]
		if one.w > 0.0:
			one.z += DENT_RUNS * delta
			one.w = maxf(one.w - delta / DENT_SECONDS, 0.0)
			_dents[n] = one
			_denting = _denting or one.w > 0.0
	_shade.set_shader_parameter(&"dents", _dents)


## What it throws up as it snaps open or shut and as it spins.
func _throw_up(body: BodyPose, delta: float) -> void:
	var on: Actor = get_parent_actor()
	if on == null:
		return
	var open: float = _ribs.x + _ribs.y
	var hem: Vector2 = global_position + Vector2(0.0, rib_long * 0.45)
	if body.daze > 0.3 and not _dazed:
		LookCues.ask(daze_cue, on.id, hem, body.aim, rib_long)
	_dazed = body.daze > 0.3
	# Dazed it droops: neither snaps shut nor, as it comes to, open.
	_drooping = _dazed or (_drooping and body.acting == null and open <= SNAPS.y)
	if _drooping:
		_was_open = true
		return
	if _was_open and open < SNAPS.x:
		_was_open = false
		LookCues.ask(shut_cue, on.id, hem, body.aim, rib_long)
	elif not _was_open and open > SNAPS.y:
		_was_open = true
		if body.passage == null:
			# As it comes in, its entrance's stage has a cue of its own.
			LookCues.ask(open_cue, on.id, hem, body.aim, rib_long)
	if absf(_spin) > 1.0 and _was_open:
		_thrown += absf(_spin) * delta * 3.0
		if _thrown >= 1.0:
			_thrown = fmod(_thrown, 1.0)
			LookCues.ask(spin_cue, on.id, hem, Vector2.RIGHT.rotated(_spun * TAU), rib_long)


## The body it is part of (null: none, a picture of its parts).
func get_parent_actor() -> Actor:
	if not _on_known:
		_on_known = true
		var above: Node = get_parent()
		while above != null and not above is Actor:
			above = above.get_parent()
		_on = above as Actor
	return _on


func _tell() -> void:
	# The eye stays where it is however the pole is laid: upside down, it looks into the canopy.
	_seen = move_toward(_seen, _level, 0.08)
	var shape := Vector4(_ribs.x, _ribs.y, _tip.x * lerpf(cos(global_rotation), 1.0, _seen), _tip.y).snapped(GRAIN)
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
	var how := Vector4(_hurt, _worn, _flash, _seen).snapped(GRAIN)
	if how != _told_state:
		_told_state = how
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


## How far the shots have worn it, and how far up the pole it is (0: there is none; 1: at its place), for tests.
func shot_worn() -> float:
	return _worn


func risen() -> float:
	return _risen


func worn_now() -> Vector4:
	return Vector4(_grown, _torn, _soaked, _load)

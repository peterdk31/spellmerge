class_name StaffBearer
extends SpiritBody
## A tall robed body with a staff as tall as itself in its hands (docs/milestones/wizard-boss.md, "Everything comes from
## the staff"): its shader draws the robe, its sleeves and its hands, and this tells it where they are, and lays the
## staff's own picture in them. What it does with the staff is its casts' gestures' (`BearerGesture`).
##
## - **At rest** the staff stands beside it, its foot on the floor.
## - **Winding up** it draws the staff back; in the gesture's `blow` the staff comes down, and what strikes (its head or
##   its foot) is `reach` px from its feet as the cast leaves: where the blow hurts. A blow that `swings` goes round with
##   its staff animation (`BodySwing`), so the head is where the blade is.
## - **Pointing away from who looks**, the staff is drawn shorter, and behind the robe.
## - **Its robe opens** and its eyes with it, by the phase (`opens`, `looks`), eased.
## - **Light** gathers in the staff's head as it winds up, and runs down the shaft of one it plants.
##
## - **Coming in** (`BossEntrance`) it rises to its height behind the staff that lies on the floor (`lies_at`), bends, and
##   takes it up: the stages `RISES`, `BENDS` and `TAKES`. The staff's eyes shut in its hand.
## - **Dying** (`BossBurial`) it stands still first; then light breaks out of its robe (`LEAKS`), its hands go up and the staff
##   slips out of them and falls (`SLIPS`); it bursts from the hem up (`BURSTS`); last the staff's eyes open, on the place
##   where it stood (`WAKES`), and then on whoever looks (`SEES`).
##
## Its shader takes, besides `SpiritBody`'s: `opened`, `looks`, `lean`, `hand_r`, `hand_l`, `grip_l`, `drape`, `staff`,
## `grip_r`, `risen`, `black`, `bursts` and, for the sprite over the staff that is only its hands, `fists`.
##
## Drawn only. Nothing here allocates once it is set up.

## From the first hand to the staff's head's rim and to its foot (px), and where the body's middle and its feet are.
const HEAD_FAR: float = 137.0
const CHEST: Vector2 = Vector2(0.0, 6.0)
const FEET: Vector2 = Vector2(0.0, 98.0)
## Where the staff is held at rest: the hand, and its turn (radians from upright).
const REST_HAND: Vector2 = Vector2(66.0, 24.0)
const REST_TURN: float = 0.05
## Its free hand at rest, and as it holds one up over a staff it planted.
const FREE_HAND: Vector2 = Vector2(-31.0, 24.0)
const RAISED_HAND: Vector2 = Vector2(-52.0, -44.0)
## How far from its middle a hand reaches, and between its two hands on the staff.
const ARM: float = 46.0
const BETWEEN: float = 19.0
## How far the staff is turned the way it strikes, besides at what it strikes (px), and the shortest it is drawn.
const AIMS_BY: float = 60.0
const SHORTEST: float = 0.6
## The share of a wind-up the staff is drawn back in, and how it comes down (a power).
const DRAWN_BACK: float = 0.6
const COMES_DOWN: float = 2.4
## How fast it goes back to rest, and its robe and eyes open (shares a second).
const HOME: float = 5.0
const OPENS: float = 1.1
## Pointing this far up, the staff is behind the robe.
const BEHIND: float = -0.45
## Pictures of the staff where it was in a blow, so many seconds apart, and how clear the first is.
const TRAILS: int = 4
## Scars at once, how far it leans back as it heaves (px at its top), and how much its staff shakes then (radians).
const SCARS: int = 3
const HEAVES_BACK: float = 16.0
const HEAVE_SHAKES: float = 0.035
## From its foot to the first of its head: only that sinks into the floor (`BearerGesture.sinks`), and not where it struck
## up the picture, where its shaft lies before it.
const SINKS_FROM: float = -0.35
const TRAIL_EVERY: float = 0.018
const TRAIL_CLEAR: float = 0.34
const TRAIL_TURN: float = 5.0
## The light on the floor: how far from its feet it can reach (px), and how quickly it goes after the blow (a second).
const FLOOR_FAR: float = 160.0
const FLOOR_GOES: float = 7.0
## Its edge is drawn over the spells' light and what that leaves dark, and under every flash (Feel's `MOTE_Z`).
const RIM_Z: int = 16
## The group they are in while in the tree (Feel's `PartyRings`).
const GROUP: StringName = &"staff_bearers"
## Whoever stands behind it is seen through its robe, and whoever is under the staff through that: how near one has to be to its middle (px), how quickly that comes (a second).
const HIDES: Vector2 = Vector2(130.0, 196.0)
const LETS_SEE: float = 5.0
## The middle of a wizard from its feet (px): what is seen lies round it (its shaders have the same).
const SEEN_AT: float = -12.0

## The stages of its way in, and of its end.
const RISES: StringName = &"rises"
const BENDS: StringName = &"bends"
const TAKES: StringName = &"takes"
const LEAKS: StringName = &"leaks"
const SLIPS: StringName = &"slips"
const BURSTS: StringName = &"bursts"
const WAKES: StringName = &"wakes"
const SEES: StringName = &"sees"
## The staff on the floor, its foot by the body's feet: where the hand's point of it is, and its turn.
const LIES: Vector2 = Vector2(80.0, 101.0)
const LIES_TURN: float = PI * 0.5
## Both hands thrown up as it dies, and how high the staff bounces as it lands (px).
const THROWN: Vector2 = Vector2(56.0, -46.0)
const BOUNCES: float = 9.0
## How far it leans over the staff it takes up (px at its head).
const STOOPS: float = 34.0
## The staff's faces, a frame each.
enum Eyes { SHUT, DOWN, OPEN }

## The staff's picture (a frame each of `Eyes`), and the point of it that lies in the first hand (its pixels in a frame).
@export var staff_art: Texture2D = null
@export var held_at: Vector2 = Vector2(107.0, 292.0)
@export var staff_shader: Shader = null
## The light on the floor where a blow will land (`BearerGesture.hurts`; null: none is shown).
@export var floor_shader: Shader = null
## The middle that light goes round, for whoever stands on the floor: its hand's height over that of a wizard's hurt circle
## (px from its body's middle).
@export var floor_at: Vector2 = FEET
## From its hand to the staff's foot (px).
@export var foot_far: float = 68.0
## What a heavy blow leaves in the floor (`StrikeScar`; null: nothing).
@export var scar_shader: Shader = null
## How far the robe stands open and the eyes with it, by the phase now (0: before the first).
@export var opens: PackedFloat32Array = PackedFloat32Array([0.0])
@export var eyes_from_phase: int = 2

## How the staff is held now: the first hand, its turn, how long it is drawn, how far the hand is up the shaft.
var hand: Vector2 = REST_HAND
var turn: float = REST_TURN
var long: float = 1.0
var slid: float = 0.0
var other: Vector2 = FREE_HAND
var grip: float = 0.0
var leaning: float = 0.0
var drape: float = 1.0
var light: float = 0.0
## Where on the staff its light is (0 its head, 1 its foot).
var light_at: float = 0.0
## Its way in and its end: how far it has risen, holds the staff, is a black outline, has burst; and how far the staff is
## from the hand on its way to where it lies (0: in the hand, 1: on the floor), and how high it bounces there (px).
var risen: float = 1.0
var grip_r: float = 1.0
var black: float = 0.0
var bursting: float = 0.0
var laid: float = 0.0
var lifted: float = 0.0
## Where the staff lies as it comes to take it: the hand's point of it and its turn (z), in its own px.
var lies_at: Vector3 = Vector3(LIES.x, LIES.y, LIES_TURN)
## How much of the staff's picture is there (another draws the one on the floor until his hand is on it).
var staff_there: float = 1.0
var opened: float = 0.0
var looking: float = 0.0

## How it was held as the wind-up, and as the blow, began.
var _from: Array[float] = _holds()
var _blow_from: Array[float] = _holds()
var _now_held: Array[float] = _holds()
var _blows: bool = false
var _winds: bool = false
var _strikes: bool = false
var _phase_now: int = 0
## How far its right hand has gone up after it lost the staff.
var _thrown: float = 0.0
var _staff: Sprite2D = null
var _staff_shade: ShaderMaterial = null
var _fists: Sprite2D = null
var _fists_shade: ShaderMaterial = null
var _trails: Array[Sprite2D] = []
var _was: Array[Transform2D] = []
var _trail_since: float = 0.0
var _trail_shown: float = 0.0
## The light on the floor, how clear and how full it is.
var _floor: Sprite2D = null
var _floor_shade: ShaderMaterial = null
## The same over the light, its edge above all, so no dark hides it (a boss's night).
var _rim: Sprite2D = null
var _rim_shade: ShaderMaterial = null
var _floor_shown: Vector2 = Vector2.ZERO
## Who is behind it, one a seat: where (its own px) and how far it lets them be seen; and who is now.
var _behind := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _behind_staff: PackedVector3Array = _behind.duplicate()
var _hidden: int = 0
var _under_staff: int = 0
var _clock_was: float = -1.0
## The smear of a fast swing; the scars of the last blows, taken by turns; how deep the staff's head is in the floor now
## (px) and at what height the floor is there (global); the seconds left to heave it up, of how many.
var _smear: StaffSmear = null
var _scars: Array[StrikeScar] = []
var _next_scar: int = 0
var _sunk: float = 0.0
var _sunk_at: float = 0.0
var _heave: float = 0.0
var _heaves: float = 0.0
var _last: BearerGesture = null


func _enter_tree() -> void:
	add_to_group(GROUP)


func take_phase(look: PhaseLook, at_once: bool = false) -> void:
	super.take_phase(look, at_once)
	_phase_now += 1
	if at_once:
		opened = _opens_now()
		looking = _looks_now()


func forget_phases() -> void:
	super.forget_phases()
	_phase_now = 0


func _opens_now() -> float:
	return opens[mini(_phase_now, opens.size() - 1)] if not opens.is_empty() else 0.0


func _looks_now() -> float:
	return 1.0 if _phase_now >= eyes_from_phase else 0.0


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	if _staff == null and staff_art != null:
		_make_staff()
	if _floor == null and floor_shader != null:
		_make_floor()
	var delta: float = clampf(body.time - _clock_was, 0.0, 0.1) if _clock_was >= 0.0 else 0.0
	_clock_was = body.time
	opened = move_toward(opened, _opens_now(), OPENS * delta)
	looking = move_toward(looking, _looks_now(), OPENS * delta)
	if body.passage == null:
		risen = 1.0
		grip_r = 1.0
		laid = 0.0
		lifted = 0.0
		_face(Eyes.SHUT)
		hold(body, delta)
	elif body.passage.goes_down():
		_die(body, delta)
	else:
		_come(body, delta)
	if _floor != null:
		_light_floor(body, delta)
	if body.passage != null and body.passage.goes_down():
		_hidden = 0
		_under_staff = 0
	_let_see(delta)
	_show(body, delta)


## Its way in, as far as it is.
func _come(body: BodyPose, delta: float) -> void:
	_go_home(body, delta)
	var into: float = body.into
	risen = smoothstep(0.0, 1.0, body.passage.share(RISES, into))
	var bends: float = smoothstep(0.0, 1.0, body.passage.share(BENDS, into))
	var takes: float = smoothstep(0.0, 1.0, body.passage.share(TAKES, into))
	laid = 1.0 - takes
	grip_r = smoothstep(0.75, 1.0, bends)
	# Down to it and up again with it.
	var stoop: float = bends * (1.0 - takes)
	hand = REST_HAND.lerp(CHEST + Vector2(58.0, 62.0), stoop)
	turn = REST_TURN
	drape = 1.0 - bends if takes <= 0.0 else takes
	leaning = STOOPS * stoop
	_face(Eyes.SHUT if takes > 0.35 else Eyes.OPEN)


## Its end, as far as it is.
func _die(body: BodyPose, delta: float) -> void:
	var into: float = body.into
	var leaks: float = body.passage.share(LEAKS, into)
	var slips: float = body.passage.share(SLIPS, into)
	if slips <= 0.0:
		_go_home(body, delta)
	var up: float = smoothstep(0.0, 1.0, leaks)
	other = other.lerp(RAISED_HAND, 1.0 - exp(-4.0 * delta * up)) if up > 0.0 else other
	opened = maxf(opened, up)
	looking = maxf(looking, up)
	grip_r = 1.0 - smoothstep(0.0, 0.25, slips)
	drape = minf(drape, 1.0 - smoothstep(0.0, 0.4, slips))
	# It falls as things fall, and bounces once.
	var falls: float = clampf(slips / 0.72, 0.0, 1.0)
	laid = falls * falls
	lifted = BOUNCES * sin(PI * clampf((slips - 0.72) / 0.28, 0.0, 1.0))
	if slips > 0.0:
		_thrown = lerpf(_thrown, 1.0, 1.0 - exp(-7.0 * delta))
	bursting = body.passage.share(BURSTS, into)
	black = smoothstep(0.0, 0.18, bursting)
	light = move_toward(light, 0.0, 1.5 * delta)
	_face(Eyes.OPEN if body.passage.share(SEES, into) > 0.0 else (Eyes.DOWN if body.passage.share(WAKES, into) > 0.0 else Eyes.SHUT))


func _face(one: Eyes) -> void:
	if _staff != null and _staff.frame != one:
		_staff.frame = one


## The staff, its trails and the hands over it, once.
func _make_staff() -> void:
	_smear = StaffSmear.new()
	_smear.name = "Smear"
	add_child(_smear)
	for i in TRAILS:
		var trail: Sprite2D = _staff_sprite("Trail%d" % i)
		trail.visible = false
		_trails.append(trail)
		_was.append(Transform2D.IDENTITY)
	_staff = _staff_sprite("Staff")
	if staff_shader != null:
		_staff_shade = ShaderMaterial.new()
		_staff_shade.shader = staff_shader
		_staff.material = _staff_shade
	_fists = Sprite2D.new()
	_fists.name = "Fists"
	_fists.texture = texture
	_fists.offset = offset
	_fists_shade = (material as ShaderMaterial).duplicate() as ShaderMaterial
	_fists_shade.set_shader_parameter(&"fists", true)
	_fists.material = _fists_shade
	add_child(_fists)


## The light on the floor, once.
func _make_floor() -> void:
	var wide: Vector2 = Vector2.ONE * FLOOR_FAR * 2.0
	var blank: Image = Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	blank.fill(Color.WHITE)
	var texture_of: ImageTexture = ImageTexture.create_from_image(blank)
	_floor = _floor_sprite("Floor", texture_of, wide, RoomBase.FLOOR_Z + 1)
	_floor_shade = _floor.material as ShaderMaterial
	_rim = _floor_sprite("Rim", texture_of, wide, RIM_Z)
	_rim_shade = _rim.material as ShaderMaterial
	_rim_shade.set_shader_parameter(&"rim", true)


func _floor_sprite(called: String, blank: ImageTexture, wide: Vector2, z: int) -> Sprite2D:
	var shade := ShaderMaterial.new()
	shade.shader = floor_shader
	shade.set_shader_parameter(&"size", wide)
	var sprite := Sprite2D.new()
	sprite.name = called
	sprite.texture = blank
	sprite.centered = false
	sprite.scale = wide * _detail()
	sprite.position = (floor_at - wide * 0.5) * _detail()
	sprite.material = shade
	sprite.z_as_relative = false
	sprite.z_index = z
	sprite.visible = false
	add_child(sprite)
	return sprite


## The light where the blow `body` winds up will land, `delta` seconds on: it fills until the blow, then goes.
func _light_floor(body: BodyPose, delta: float) -> void:
	var one := body.acting as BearerGesture
	# (One that dies winding up strikes nobody.)
	if one != null and body.passage == null and body.acted > 0.0 and one.hurts.y > 0.0:
		_floor_shown = Vector2(smoothstep(0.0, 0.2, body.acted), body.acted)
		for shade: ShaderMaterial in [_floor_shade, _rim_shade]:
			shade.set_shader_parameter(&"way", body.aim.angle())
			shade.set_shader_parameter(&"half_arc", deg_to_rad(one.hurts_arc) * 0.5)
			shade.set_shader_parameter(&"lane", one.hurts_wide)
			shade.set_shader_parameter(&"lands", one.hurts - Vector2.ONE * body.lands_short)
	else:
		_floor_shown.x = move_toward(_floor_shown.x, 0.0, FLOOR_GOES * delta)
	_floor.visible = _floor_shown.x > 0.0
	_rim.visible = _floor.visible
	_floor_shade.set_shader_parameter(&"shown", _floor_shown)
	_rim_shade.set_shader_parameter(&"shown", _floor_shown)


## `seat`'s body is drawn at `at` (global). One behind it is seen through its robe.
func lets_see(seat: int, at: Vector2) -> void:
	var off: Vector2 = to_local(at) / _detail() - FEET
	var near: bool = at.is_finite() and absf(off.x) <= HIDES.x and absf(off.y) <= HIDES.y
	# The staff comes down before it as well as behind it.
	_hidden = _hidden | 1 << seat if near and off.y <= -4.0 else _hidden & ~(1 << seat)
	_under_staff = _under_staff | 1 << seat if near else _under_staff & ~(1 << seat)
	if near:
		var its: Vector2 = off + FEET
		_behind[seat] = Vector3(its.x, its.y, _behind[seat].z)


func _let_see(delta: float) -> void:
	for seat in _behind.size():
		_behind[seat].z = move_toward(_behind[seat].z, float(_hidden >> seat & 1), LETS_SEE * delta)
	for shade in _lit:
		shade.set_shader_parameter(&"behind", _behind)
	_fists_shade.set_shader_parameter(&"behind", _behind)
	if _staff_shade == null:
		return
	# The same places in the staff's own picture.
	var into: Transform2D = _staff.transform.affine_inverse()
	for seat in _behind.size():
		var its: Vector2 = into * (Vector2(_behind[seat].x, _behind[seat].y + SEEN_AT) * _detail()) + held_at
		_behind_staff[seat] = Vector3(its.x, its.y, move_toward(_behind_staff[seat].z, float(_under_staff >> seat & 1), LETS_SEE * delta))
	_staff_shade.set_shader_parameter(&"behind", _behind_staff)


func _staff_sprite(called: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = called
	sprite.texture = staff_art
	sprite.hframes = Eyes.size()
	sprite.centered = false
	sprite.offset = -held_at
	add_child(sprite)
	return sprite


## How the staff that strikes `reach` px along `way` lies: x and y its first hand, z its turn, w how long it is drawn.
static func struck_at(way: Vector2, reach: float) -> Vector4:
	var at: Vector2 = FEET + way * reach
	var to: Vector2 = at - CHEST
	var along: Vector2 = (to + way * AIMS_BY).normalized()
	var length: float = clampf((to.length() + ARM * 0.6) / HEAD_FAR, SHORTEST, 1.0)
	var held: Vector2 = CHEST + (at - along * HEAD_FAR * length - CHEST).limit_length(ARM)
	return Vector4(held.x, held.y, Vector2.UP.angle_to(along), length)


## Hold the staff as `body` says it does now, `delta` seconds on.
func hold(body: BodyPose, delta: float) -> void:
	var one := body.acting as BearerGesture
	var winding: bool = one != null and body.acted > 0.0
	var striking: bool = one != null and body.struck > 0.0
	light = move_toward(light, 0.0, 2.5 * delta)
	if winding:
		if not _winds:
			_keep(_from)
		_draw_back(one, body)
	elif striking:
		_blow(one, body, 1.0)
		if not _strikes:
			_scar(one, body)
		_last = one
	else:
		if _strikes and _last != null:
			_heaves = _last.heaves
			_heave = _heaves
		_go_home(body, delta)
	_winds = winding
	_strikes = striking
	_sunk = one.sinks if striking and body.strikes_way.y > SINKS_FROM else move_toward(_sunk, 0.0, 30.0 * delta)


## The blow has struck the floor: what it leaves there.
func _scar(one: BearerGesture, body: BodyPose) -> void:
	var struck_by := owner as Actor
	if one.scars <= 0.0 or scar_shader == null or struck_by == null or struck_by.projectiles == null:
		return
	if _scars.is_empty():
		for n in SCARS:
			var scar := StrikeScar.new(scar_shader)
			scar.name = "Scar%d" % n
			add_child(scar)
			_scars.append(scar)
	var way: Vector2 = body.strikes_way if not body.strikes_way.is_zero_approx() else body.aim
	var at: Vector2 = to_global((floor_at + way * (one.strikes_at - body.lands_short)) * _detail())
	_scars[_next_scar].strike(at, one.scars, one.shocks, struck_by.projectiles.grid())
	_next_scar = (_next_scar + 1) % SCARS
	_sunk_at = at.y


## As it stands: beside it, a little behind the way it goes.
func _go_home(body: BodyPose, delta: float) -> void:
	var home: float = HOME
	var back: float = 0.0
	if _heave > 0.0:
		# Slowly out of the floor first, with all of its weight against it.
		_heave = maxf(_heave - delta, 0.0)
		var stuck: float = _heave / _heaves
		home *= (1.0 - stuck) * (1.0 - stuck)
		back = -HEAVES_BACK * signf(cos(turn - PI * 0.5)) * stuck
		turn += sin(body.time * 46.0) * HEAVE_SHAKES * stuck * (1.0 - stuck) * 4.0
	var share: float = 1.0 - exp(-delta * home)
	hand = hand.lerp(REST_HAND + Vector2(-3.0 * body.drive.x, -2.0 * body.going * absf(sin(body.time * 5.0))), share)
	turn = lerp_angle(turn, REST_TURN - 0.10 * body.drive.x, share)
	long = lerpf(long, 1.0, share)
	slid = lerpf(slid, 0.0, share)
	other = other.lerp(FREE_HAND, share)
	grip = lerpf(grip, 0.0, share)
	leaning = lerpf(leaning, 7.0 * body.drive.x + back, 1.0 - exp(-delta * HOME))
	drape = lerpf(drape, 1.0, share)


## The wind-up: drawn back first, then held, then its blow.
func _draw_back(one: BearerGesture, body: BodyPose) -> void:
	var share: float = body.acted
	var back: float = smoothstep(0.0, DRAWN_BACK, share)
	light = maxf(light, smoothstep(0.1, 0.8, share))
	light_at = 0.0
	if one.how == BearerGesture.How.PLANT:
		light_at = smoothstep(0.55, 1.0, share)
		_blend(_from, REST_HAND, REST_TURN, 1.0, 0.0, RAISED_HAND, 0.0, 0.0, 1.0, back)
		return
	if one.blow > 0.0 and share >= 1.0 - one.blow:
		if not _blows:
			_blows = true
			_keep(_blow_from)
		_blow(one, body, pow(clampf((share - 1.0 + one.blow) / (one.blow * BodyPose.BLOW_THERE), 0.0, 1.0), COMES_DOWN))
		return
	_blows = false
	var side: float = -1.0 if body.aim.x < 0.0 else 1.0
	var at := Vector2(one.wound_hand.x * side, one.wound_hand.y)
	var turned: float = deg_to_rad(one.wound_turn) * side
	if one.swings and body.swing.has_staff():
		# Wound back against the swing, along the floor.
		var drawn: Vector4 = struck_at(Vector2.UP.rotated(deg_to_rad(body.swing.staff)), one.reach)
		at = Vector2(drawn.x, drawn.y - one.held_high)
		turned = drawn.z
	_blend(_from, at, turned, 1.0, 0.0, _second_hand(at, turned) if one.both else FREE_HAND, 1.0 if one.both else 0.0, -one.leans_back * body.aim.x, 0.0, back)


## The blow, `into` of it: what strikes comes to where it hurts.
func _blow(one: BearerGesture, body: BodyPose, into: float) -> void:
	if one.how == BearerGesture.How.PLANT:
		light = maxf(light, body.struck)
		light_at = 1.0
		return
	var way: Vector2 = body.aim if body.acted > 0.0 else body.strikes_way
	var reach: float = one.reach - body.lands_short
	if way.is_zero_approx():
		way = body.aim
	var to: Vector4
	var slides: float = 0.0
	match one.how:
		BearerGesture.How.FOOT:
			# Its foot before it: the hand goes up the shaft, and the staff is turned over.
			to = struck_at(way, reach)
			var along: Vector2 = Vector2.UP.rotated(to.z)
			slides = 30.0
			var held: Vector2 = CHEST + (FEET + way * reach - along * (foot_far + slides) - CHEST).limit_length(ARM * 1.3)
			to = Vector4(held.x, held.y, to.z + PI, 1.0)
		_:
			if one.swings and body.swing.has_staff():
				way = Vector2.UP.rotated(deg_to_rad(body.swing.staff))
			to = struck_at(way, reach)
	var at := Vector2(to.x, to.y)
	if into >= 1.0 or not _blows:
		_keep(_now_held)
	_blend(_blow_from if into < 1.0 and _blows else _now_held, at, to.z, to.w, slides, _second_hand(at, to.z) if one.both else FREE_HAND, 1.0 if one.both else 0.0, one.leans_in * way.x, 0.0, into)


## Its other hand on the staff, a little up it from the first.
static func _second_hand(at: Vector2, turned: float) -> Vector2:
	return at + Vector2.UP.rotated(turned) * BETWEEN


static func _holds() -> Array[float]:
	var made: Array[float] = []
	made.resize(10)
	return made


## How it is held now, into `kept`.
func _keep(kept: Array[float]) -> void:
	kept[0] = hand.x
	kept[1] = hand.y
	kept[2] = turn
	kept[3] = long
	kept[4] = slid
	kept[5] = other.x
	kept[6] = other.y
	kept[7] = grip
	kept[8] = leaning
	kept[9] = drape


func _blend(from: Array[float], at: Vector2, turned: float, length: float, slides: float, second: Vector2, gripped: float, leans: float, falls: float, share: float) -> void:
	hand = Vector2(from[0], from[1]).lerp(at, share)
	turn = lerp_angle(from[2], turned, share)
	long = lerpf(from[3], length, share)
	slid = lerpf(from[4], slides, share)
	other = Vector2(from[5], from[6]).lerp(second, share)
	grip = lerpf(from[7], gripped, share)
	leaning = lerpf(from[8], leans, share)
	drape = lerpf(from[9], falls, share)


## The way the staff's head lies from its foot.
func staff_way() -> Vector2:
	return Vector2.UP.rotated(turn)


## The staff it takes up lies with its foot at `foot` (the world's pixels), turned by `turned`.
func finds_staff(foot: Vector2, turned: float) -> void:
	var detail: float = _detail()
	var at: Vector2 = to_local(foot) / detail + Vector2.UP.rotated(turned) * foot_far
	lies_at = Vector3(at.x, at.y, turned)


## Art pixels a px of its picture.
func _detail() -> float:
	return float(ArtDetail.of(texture)) if texture != null else 1.0


## The staff's place in this part's own art pixels.
func staff_place() -> Transform2D:
	var detail: float = _detail()
	var at: Vector2 = hand - staff_way() * slid * long
	if laid <= 0.0:
		return Transform2D(turn, Vector2(1.0, long), 0.0, at * detail)
	at = at.lerp(Vector2(lies_at.x, lies_at.y), laid) - Vector2(0.0, lifted)
	return Transform2D(lerp_angle(turn, lies_at.z, laid), Vector2(1.0, lerpf(long, 1.0, laid)), 0.0, at * detail)


func _show(_body: BodyPose, delta: float) -> void:
	for shade in _lit:
		_tell_hands(shade)
	if _staff == null:
		return
	_tell_hands(_fists_shade)
	_fists_shade.set_shader_parameter(&"clock", _clock_was)
	_fists_shade.set_shader_parameter(&"trail", _trail)
	var place: Transform2D = staff_place()
	var turned: float = absf(angle_difference(_staff.rotation, turn)) / delta if delta > 0.0 else 0.0
	_staff.transform = place
	_staff.self_modulate.a = staff_there
	var behind: bool = staff_way().y < BEHIND and long < 0.98 and laid <= 0.0
	if _staff.show_behind_parent != behind:
		_staff.show_behind_parent = behind
		_fists.show_behind_parent = behind
		for trail in _trails:
			trail.show_behind_parent = behind
	if _staff_shade != null:
		_staff_shade.set_shader_parameter(&"light", Vector2(light, light_at))
		_staff_shade.set_shader_parameter(&"sunk", Vector2(_sunk, _sunk_at))
	for scar in _scars:
		scar.step(delta)
	_trail_shown = move_toward(_trail_shown, clampf(turned / TRAIL_TURN - 0.4, 0.0, 1.0), 9.0 * delta)
	_smear.far = HEAD_FAR * _detail() * long
	_smear.step(place.origin, turn, _trail_shown, delta)
	_smear.show_behind_parent = behind
	_trail_since += delta
	while _trail_since >= TRAIL_EVERY:
		_trail_since -= TRAIL_EVERY
		for i in range(TRAILS - 1, 0, -1):
			_was[i] = _was[i - 1]
		_was[0] = place
	for i in TRAILS:
		var clear: float = _trail_shown * TRAIL_CLEAR * (1.0 - float(i) / float(TRAILS))
		_trails[i].visible = clear > 0.01
		_trails[i].transform = _was[i]
		_trails[i].modulate = Color(1.0, 0.86, 0.55, clear)


func _tell_hands(shade: ShaderMaterial) -> void:
	shade.set_shader_parameter(&"opened", opened)
	shade.set_shader_parameter(&"looks", looking)
	shade.set_shader_parameter(&"lean", leaning)
	shade.set_shader_parameter(&"hand_r", hand.lerp(THROWN, _thrown))
	shade.set_shader_parameter(&"grip_r", grip_r)
	shade.set_shader_parameter(&"risen", risen)
	shade.set_shader_parameter(&"black", black)
	shade.set_shader_parameter(&"bursts", bursting)
	shade.set_shader_parameter(&"hand_l", other)
	shade.set_shader_parameter(&"grip_l", grip)
	shade.set_shader_parameter(&"drape", drape)
	shade.set_shader_parameter(&"staff", turn)

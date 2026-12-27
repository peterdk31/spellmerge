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
## Its shader takes, besides `SpiritBody`'s: `opened`, `looks`, `lean`, `hand_r`, `hand_l`, `grip_l`, `drape`, `staff` and,
## for the sprite over the staff that is only its hands, `fists`.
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
const TRAIL_EVERY: float = 0.018
const TRAIL_CLEAR: float = 0.34
const TRAIL_TURN: float = 5.0

## The staff's picture, and the point of it that lies in the first hand (its pixels).
@export var staff_art: Texture2D = null
@export var held_at: Vector2 = Vector2(107.0, 292.0)
@export var staff_shader: Shader = null
## From its hand to the staff's foot (px).
@export var foot_far: float = 68.0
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
var opened: float = 0.0
var looking: float = 0.0

## How it was held as the wind-up, and as the blow, began.
var _from: Array[float] = []
var _blow_from: Array[float] = []
var _winds: bool = false
var _strikes: bool = false
var _phase_now: int = 0
var _staff: Sprite2D = null
var _staff_shade: ShaderMaterial = null
var _fists: Sprite2D = null
var _fists_shade: ShaderMaterial = null
var _trails: Array[Sprite2D] = []
var _was: Array[Transform2D] = []
var _trail_since: float = 0.0
var _trail_shown: float = 0.0
var _clock_was: float = -1.0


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
	var delta: float = clampf(body.time - _clock_was, 0.0, 0.1) if _clock_was >= 0.0 else 0.0
	_clock_was = body.time
	opened = move_toward(opened, _opens_now(), OPENS * delta)
	looking = move_toward(looking, _looks_now(), OPENS * delta)
	hold(body, delta)
	_show(body, delta)


## The staff, its trails and the hands over it, once.
func _make_staff() -> void:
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


func _staff_sprite(called: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = called
	sprite.texture = staff_art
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
			_from = _now()
		_draw_back(one, body)
	elif striking:
		_blow(one, body, 1.0)
	else:
		_go_home(body, delta)
	_winds = winding
	_strikes = striking


## As it stands: beside it, a little behind the way it goes.
func _go_home(body: BodyPose, delta: float) -> void:
	var share: float = 1.0 - exp(-delta * HOME)
	hand = hand.lerp(REST_HAND + Vector2(-3.0 * body.drive.x, -2.0 * body.going * absf(sin(body.time * 5.0))), share)
	turn = lerp_angle(turn, REST_TURN - 0.10 * body.drive.x, share)
	long = lerpf(long, 1.0, share)
	slid = lerpf(slid, 0.0, share)
	other = other.lerp(FREE_HAND, share)
	grip = lerpf(grip, 0.0, share)
	leaning = lerpf(leaning, 7.0 * body.drive.x, share)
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
		if _blow_from.is_empty():
			_blow_from = _now()
		_blow(one, body, pow(clampf((share - 1.0 + one.blow) / (one.blow * BodyPose.BLOW_THERE), 0.0, 1.0), COMES_DOWN))
		return
	_blow_from = []
	var side: float = -1.0 if body.aim.x < 0.0 else 1.0
	var at := Vector2(one.wound_hand.x * side, one.wound_hand.y)
	var turned: float = deg_to_rad(one.wound_turn) * side
	if one.swings and body.swing.has_staff():
		# Wound back against the swing, along the floor.
		var drawn: Vector4 = struck_at(Vector2.UP.rotated(deg_to_rad(body.swing.staff)), one.reach)
		at = Vector2(drawn.x, drawn.y)
		turned = drawn.z
	_blend(_from, at, turned, 1.0, 0.0, _second_hand(at, turned) if one.both else FREE_HAND, 1.0 if one.both else 0.0, -one.leans_back * body.aim.x, 0.0, back)


## The blow, `into` of it: what strikes comes to where it hurts.
func _blow(one: BearerGesture, body: BodyPose, into: float) -> void:
	if one.how == BearerGesture.How.PLANT:
		light = maxf(light, body.struck)
		light_at = 1.0
		return
	var way: Vector2 = body.aim if body.acted > 0.0 else body.strikes_way
	if way.is_zero_approx():
		way = body.aim
	var to: Vector4
	var slides: float = 0.0
	match one.how:
		BearerGesture.How.FOOT:
			# Its foot before it: the hand goes up the shaft, and the staff is turned over.
			to = struck_at(way, one.reach)
			var along: Vector2 = Vector2.UP.rotated(to.z)
			slides = 30.0
			var held: Vector2 = CHEST + (FEET + way * one.reach - along * (foot_far + slides) - CHEST).limit_length(ARM * 1.3)
			to = Vector4(held.x, held.y, to.z + PI, 1.0)
		BearerGesture.How.POINT:
			var along: Vector2 = (way + Vector2(0.0, -0.12)).normalized()
			var held: Vector2 = CHEST + along * 26.0
			to = Vector4(held.x, held.y, Vector2.UP.angle_to(along), clampf(one.reach / HEAD_FAR, SHORTEST, 1.0))
		_:
			if one.swings and body.swing.has_staff():
				way = Vector2.UP.rotated(deg_to_rad(body.swing.staff))
			to = struck_at(way, one.reach)
	var at := Vector2(to.x, to.y)
	_blend(_blow_from if into < 1.0 and not _blow_from.is_empty() else _now(), at, to.z, to.w, slides, _second_hand(at, to.z) if one.both else FREE_HAND, 1.0 if one.both else 0.0, one.leans_in * way.x, 0.0, into)


## Its other hand on the staff, a little up it from the first.
static func _second_hand(at: Vector2, turned: float) -> Vector2:
	return at + Vector2.UP.rotated(turned) * BETWEEN


func _now() -> Array[float]:
	return [hand.x, hand.y, turn, long, slid, other.x, other.y, grip, leaning, drape]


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


## The staff's place in this part's own art pixels.
func staff_place() -> Transform2D:
	var detail: float = float(ArtDetail.of(texture)) if texture != null else 1.0
	return Transform2D(turn, Vector2(1.0, long), 0.0, (hand - staff_way() * slid * long) * detail)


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
	var behind: bool = staff_way().y < BEHIND and long < 0.98
	if _staff.show_behind_parent != behind:
		_staff.show_behind_parent = behind
		_fists.show_behind_parent = behind
		for trail in _trails:
			trail.show_behind_parent = behind
	if _staff_shade != null:
		_staff_shade.set_shader_parameter(&"light", Vector2(light, light_at))
	_trail_shown = move_toward(_trail_shown, clampf(turned / TRAIL_TURN - 0.4, 0.0, 1.0), 9.0 * delta)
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
	shade.set_shader_parameter(&"hand_r", hand)
	shade.set_shader_parameter(&"hand_l", other)
	shade.set_shader_parameter(&"grip_l", grip)
	shade.set_shader_parameter(&"drape", drape)
	shade.set_shader_parameter(&"staff", turn)

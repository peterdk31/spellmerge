class_name GoingOut
extends PartLeaving
## How a bowed body with a cap goes when it dies (`BowedBody.goes_out`; the Snuffer): as a candle does. It looks up once,
## its cap sinks over its own head and its eyes shut, what burned under it is gone with a last curl of smoke, its shaft
## bows down to the floor, and its cap stays lying there, whole but for a dent, a while after the rest has faded.
##
## Struck down with its cap off its head, over a flame, that comes back to it in an arc as it sinks, the light under it
## grows whole again, and what stood up bare in its place (`BowedPart.bares`) shrinks away before it is there.
##
## It holds copies of its body's parts (`BodyPart.goes_along`) as they were drawn. Drawn only; it allocates nothing once
## made.

## The seconds between which its cap sinks, its eyes shut (each a share of `SINKS`' own), its head goes out, its shaft
## bows; how long its shaft then lies, its cap, and each fades.
const SINKS: Vector2 = Vector2(0.4, 0.85)
const SHUTS: Vector2 = Vector2(0.4, 0.7)
const DIES: Vector2 = Vector2(0.7, 1.1)
const BOWS: Vector2 = Vector2(0.95, 1.7)
const LIES: float = 1.5
const CAP_LIES: float = 4.5
const FADES: float = 0.8
## How late in its bow it falls (a power), and the most its shaft bows (degrees).
const FALLS_LATE: float = 2.4
const MOST_BOWED: float = 240.0
## Its foot's own share of that: it tips over.
const TIPS: float = 0.42
## How far its cap's middle is over the floor as it lies (px), how it lies (degrees from upright), and how it rocks.
const CAP_OVER: float = 13.0
const CAP_LEANS: float = 104.0
const ROCKS: float = 0.13
const ROCK_RATE: float = 17.0
const ROCK_DIES: float = 4.5
## A cap that was off: how high its way back goes (px), the share of that way by which what stood bare is gone, and how
## fast a light it covered is whole again (shares a second).
const ARC_BACK: float = 30.0
const BARE_FOR: float = 0.7
const UNCOVERS: float = 2.0
## How flat its cap is pressed as it lands.
const PRESSED: float = 0.3
## Lying it is on the floor, under the bodies.
const LIES_Z: int = RoomBase.FLOOR_Z + 2

var _age: float = 0.0
## The lengths of its shaft: each picture, how it was turned, and its share of the bow.
var _lengths: Array[Node2D] = []
## All that lies there but its cap and its head.
var _shaft: Array[Node2D] = []
var _turns: PackedFloat32Array = PackedFloat32Array()
var _shares: PackedFloat32Array = PackedFloat32Array()
## Degrees it bows till its cap is on the floor, by the side its art faces.
var _bows: float = 0.0
var _head: Node2D = null
var _eyes: Sprite2D = null
var _eyes_made: Vector2 = Vector2.ONE
var _eyes_middle: Vector2 = Vector2.ZERO
var _eyes_at: Vector2 = Vector2.ZERO
var _cap: Sprite2D = null
## Where its cap was, off its head (in that), and whether it was; what stood up bare, and how big.
var _off_at: Transform2D = Transform2D.IDENTITY
var _was_off: bool = false
var _bares: Array[Node2D] = []
var _bares_made: PackedVector2Array = PackedVector2Array()
var _light: Node2D = null
var _covered: float = 0.0
var _cap_from: Transform2D = Transform2D.IDENTITY
var _cap_turn: float = 0.0
var _cap_to: float = 0.0
var _cap_made: Vector2 = Vector2.ONE
var _dented: Texture2D = null
var _sinks: Vector2 = Vector2.ZERO
var _smokes: StringName = &""
var _lands: StringName = &""
var _set: bool = false
var _smoked: bool = false
var _landed: float = -1.0


## The leaving of the whole body whose foot is `foot`.
static func of(foot: BowedBody) -> GoingOut:
	var going := GoingOut.new()
	PartToppling.copy_onto(going, foot)
	going._smokes = foot.smokes_cue
	going._lands = foot.falls_cue
	going._lengths.append(going)
	going._turns.append(0.0)
	going._shares.append(TIPS)
	going._shaft.append(going)
	going._take(foot, going)
	going._put_eyes_on(foot)
	return going


## The copies of `part`'s parts under `copy`, by their names.
func _take(part: BodyPart, copy: Node2D) -> void:
	for child: Node in part.get_children():
		var one := child as BowedPart
		var its := copy.get_node_or_null(NodePath(String(child.name))) as Sprite2D
		if one == null or its == null:
			continue
		if one.bends > 0.0 and not one is CapPart:
			_lengths.append(its)
			_turns.append(its.rotation)
			_shares.append(one.bends)
		if one is CapPart:
			_cap = its
			_dented = (one as CapPart).dented
			_sinks = (one as CapPart).sinks
			_take_off(one as CapPart)
		elif one.carries_face:
			_head = its
		if one.bares:
			_bares.append(its)
			_bares_made.append(its.scale)
		elif its != _cap and its != _head:
			_shaft.append(its)
		_take(one, its)


## Takes from `cap` where it sits on its head, where it is now, and the light it covers.
func _take_off(cap: CapPart) -> void:
	_was_off = cap.is_off()
	_off_at = _cap.transform
	_cap_from = cap.seat()
	_light = cap.hand_over_light()
	_covered = float(_light.get_meta(LightSpot.COVERED, 0.0)) if _light != null else 0.0


func _put_eyes_on(foot: BowedBody) -> void:
	var at: Node = foot
	while at != null and not at is Actor:
		at = at.get_parent()
	var face: Face = (at as Actor).face() if at != null else null
	_eyes = face.last_eyes() if face != null else null
	if _eyes != null:
		_eyes_made = _eyes.scale
		_eyes_middle = _eyes.get_rect().get_center()
		_eyes_at = _eyes.position
		add_child(_eyes)


## Where it stands is known by its first step: how far it must bow for its cap to lie on the floor is worked out.
func _begin() -> void:
	_set = true
	_turns[0] = rotation
	if _cap == null:
		return
	_cap.transform = _cap_from
	_cap_made = _cap.scale
	_cap.position = _cap_from.origin + _sinks
	var side: float = -1.0 if global_transform.determinant() < 0.0 else 1.0
	var floor_at: float = (feet if is_finite(feet) else global_position.y) - CAP_OVER
	while _bows < MOST_BOWED:
		_bows += 2.0
		_bow(1.0)
		if _cap.global_position.y >= floor_at:
			break
	# It lies on its side, its peak away from its foot.
	_cap_turn = _cap_from.get_rotation()
	_cap_to = _cap_turn + angle_difference(_up_of(_cap), -PI * 0.5 - side * deg_to_rad(CAP_LEANS)) * side
	_bow(0.0)
	_cap.transform = _off_at if _was_off else _cap_from


## The way `one`'s top points in the world (radians).
static func _up_of(one: Node2D) -> float:
	return (-one.global_transform.y).angle()


func _bow(share: float) -> void:
	for n in _lengths.size():
		# (Its foot turns in the picture, what hangs from it in its mirrored one.)
		var side: float = signf(global_transform.determinant()) if n == 0 else 1.0
		_lengths[n].rotation = _turns[n] - deg_to_rad(_bows) * _shares[n] * share * side


func step(delta: float) -> bool:
	if not _set:
		_begin()
	_age += delta
	_uncover(_covered - delta * UNCOVERS)
	if _cap == null:
		modulate.a = 1.0 - smoothstep(LIES, LIES + FADES, _age)
		return _age < LIES + FADES
	if _landed < 0.0:
		_go_out()
	else:
		_landed += delta
		_lie()
	return _landed < CAP_LIES + FADES


func _go_out() -> void:
	var sunk: float = smoothstep(SINKS.x, SINKS.y, _age)
	_cap.position = _cap_from.origin + _sinks * sunk
	var back: float = smoothstep(0.0, SINKS.y, _age) if _was_off else 1.0
	if _eyes != null:
		# (They shut to their middle.)
		var open: float = 1.0 - smoothstep(SHUTS.x, SHUTS.y, _age)
		_eyes.scale = Vector2(_eyes_made.x, _eyes_made.y * open)
		_eyes.position = _eyes_at + Vector2(0.0, _eyes_middle.y * _eyes_made.y * (1.0 - open))
		_eyes.visible = open > 0.0
	if _head != null:
		_head.self_modulate.a = 1.0 - smoothstep(DIES.x, DIES.y, _age)
	if not _smoked and _age >= DIES.x:
		_smoked = true
		LookCues.ask(_smokes, -1, _cap.global_position, Vector2.UP)
	var fell: float = pow(clampf((_age - BOWS.x) / (BOWS.y - BOWS.x), 0.0, 1.0), FALLS_LATE)
	_bow(fell)
	_cap.rotation = lerpf(_cap_turn, _cap_to, fell)
	if _was_off:
		_come_back(back)
	if fell >= 1.0:
		_come_down()


## Its cap `back` (a share) of the way to its head from where it was off it.
func _come_back(back: float) -> void:
	for n in _bares.size():
		var left: float = 1.0 - smoothstep(0.0, BARE_FOR, back)
		_bares[n].scale = _bares_made[n] * left
		_bares[n].visible = left > 0.0
	if back >= 1.0:
		_cap.scale = _cap_made
		return
	_cap.position = _off_at.origin.lerp(_cap.position, back)
	_cap.global_position += Vector2.UP * ARC_BACK * sin(back * PI)
	_cap.rotation = lerp_angle(_off_at.get_rotation(), _cap_turn, back)
	_cap.scale = _off_at.get_scale().lerp(_cap_made, back)


## The light its cap covered, `share` of it gone still.
func _uncover(share: float) -> void:
	if _covered <= 0.0:
		return
	_covered = maxf(share, 0.0)
	if is_instance_valid(_light):
		LightSpot.cover(_light, _covered)


func _exit_tree() -> void:
	_uncover(0.0)


## Its cap hits the floor: it comes off its head and lies there by itself.
func _come_down() -> void:
	_landed = 0.0
	LookCues.ask(_lands, -1, _cap.global_position, Vector2.UP)
	var at: Transform2D = _cap.global_transform
	_cap.get_parent().remove_child(_cap)
	_cap.top_level = true
	add_child(_cap)
	_cap.global_transform = at
	_cap_from = at
	_cap.z_as_relative = false
	_cap.z_index = LIES_Z
	z_index = LIES_Z
	if _dented != null:
		_cap.texture = _dented


func _lie() -> void:
	var rocks: float = exp(-_landed * ROCK_DIES)
	var flat: float = PRESSED * rocks * absf(cos(_landed * ROCK_RATE))
	var turned: Transform2D = Transform2D(ROCKS * rocks * sin(_landed * ROCK_RATE), Vector2.ZERO)
	var pressed: Transform2D = Transform2D(0.0, Vector2(1.0 + flat * 0.5, 1.0 - flat), 0.0, Vector2.ZERO)
	var whole: Transform2D = pressed * turned * Transform2D(_cap_from.x, _cap_from.y, Vector2.ZERO)
	_cap.global_transform = Transform2D(whole.x, whole.y, _cap_from.origin + Vector2(0.0, CAP_OVER * flat * 0.5))
	var left: float = 1.0 - smoothstep(LIES, LIES + FADES, _landed)
	for part: Node2D in _shaft:
		part.self_modulate.a = left
	_cap.modulate.a = 1.0 - smoothstep(CAP_LIES, CAP_LIES + FADES, _landed)

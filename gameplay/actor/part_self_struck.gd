class_name PartSelfStruck
extends PartToppling
## How a rake goes when its body dies: the last one who treads on it is itself (`SelfStruckPart`). It staggers, one fan
## of its tines drops off beside its foot, it steps on that, and the fan flips up and hits it in the face. It stands a
## moment, its leaves shaken loose, and falls over to the side it was given (`PartToppling`); there the rest of its
## tines spring off one by one.
##
## Each stage begins with the look the last one ended in. Its cues are asked for by moment (`LookCues`).

## When each stage begins (s after the death): the fan drops, its foot comes down on it, it is struck, it tips.
const DROPS: float = 0.22
const TREADS: float = 1.08
const STRUCK: float = 1.25
const TIPS: float = 2.05
## It comes upright from how it stood in so long, staggers so far (radians, px) and so fast.
const RISES: float = 0.3
const REELS: float = 0.17
const STEPS: Vector2 = Vector2(9.0, 5.0)
const PACE: float = 8.5
## How far beside its foot the fan lies, and how far it goes over to it (px).
const BESIDE: float = 20.0
const GOES: float = 13.0
## Struck: how far its pieces and its foot are thrown back (radians), how fast they ring and die away.
const THROWN: Vector2 = Vector2(0.55, 0.3)
const RINGS: float = 13.0
const DIES: float = 4.0
## It tips from so far off upright (radians) and so fast; lying, a piece springs off each so many seconds.
const LEANS: float = 0.13
const PUSHED: float = 1.0
const SPRINGS: float = 0.24
const LEAF_FALLS: float = 46.0
const WEIGHT: float = 760.0

## What it says as it goes (cues; empty: nothing): struck, flat, and a piece springing off.
var struck_cue: StringName = &""
var falls_cue: StringName = &""
var springs_cue: StringName = &""

var _t: float = 0.0
var _began: Transform2D = Transform2D.IDENTITY
var _free: float = 1.0
## The pieces of its shaft over the foot, how each was turned as it died, and how it is at rest.
var _bends: Array[Sprite2D] = []
var _bent: PackedFloat32Array = PackedFloat32Array()
var _rests: PackedFloat32Array = PackedFloat32Array()
var _face: Vector2 = Vector2.ZERO
var _fan: Sprite2D = null
## What springs off as it lies, in order.
var _springy: Array[Sprite2D] = []
var _leaves: Array[Sprite2D] = []
var _loose: Array[Loose] = []
var _tipping: bool = false
var _flat_for: float = -1.0
var _pinged: int = 0
## What of its body lies about still and outlives it, each stepped by its own `step(delta)`.
var _outlives: Array[Callable] = []


## One piece on its own way: thrown, it falls to the floor, hops once and lies; a leaf drifts down.
class Loose:
	const VIEW_ONLY: bool = true

	var sprite: Sprite2D
	var at: Vector2
	var speed: Vector2
	var turn: float
	var spin: float
	var size: Vector2
	var floor_y: float
	var drifts: bool = false
	var hops: int = 1
	var age: float = 0.0

	func step(delta: float) -> void:
		age += delta
		if drifts:
			if at.y < floor_y:
				at += Vector2(cos(age * 3.2) * speed.x, LEAF_FALLS * (0.7 + 0.5 * absf(sin(age * 3.2)))) * delta
				turn = spin * sin(age * 3.2)
		elif hops >= 0:
			speed.y += WEIGHT * delta
			at += speed * delta
			turn += spin * delta
			if at.y >= floor_y and speed.y > 0.0:
				at.y = floor_y
				hops -= 1
				speed = Vector2(speed.x * 0.4, -speed.y * 0.28)
				spin *= 0.35
		put()

	func put() -> void:
		sprite.global_transform = Transform2D(turn, size, 0.0, at)


## The last of `part`, to fall to the side `free` (-1 left, 1 right). `bends`, `fan`, `springy` and `leaves` are the names
## of the parts hung from it that go along: its shaft's pieces, what it treads on, what springs off and what drifts down.
static func from(part: BodyPart, over_floor: float, free: float, bends: Array[StringName], fan: StringName, springy: Array[StringName], leaves: StringName) -> PartSelfStruck:
	var going := PartSelfStruck.new()
	going._leave(part, over_floor)
	going._free = free
	for one in bends:
		var piece: Sprite2D = going._copy_of(one)
		if piece != null:
			going._bends.append(piece)
			going._bent.append(piece.rotation)
			going._rests.append((part.find_child(String(one), true, false) as BodyPart).rest_rotation)
	going._fan = going._copy_of(fan)
	for one in springy:
		var piece: Sprite2D = going._copy_of(one)
		if piece != null:
			going._springy.append(piece)
	going._halve(going._copy_of(leaves))
	return going


func is_flat() -> bool:
	return _flat_for >= 0.0


## `node` (its look, taken from it) stays till this is over: `steps` is its step.
func outlive(node: Node2D, steps: Callable) -> void:
	add_child(node)
	_outlives.append(steps)


func side() -> float:
	return _free


## How many of its pieces have come off so far.
func come_off() -> int:
	return _loose.size()


func step(delta: float) -> bool:
	if _t == 0.0:
		_began = Transform2D(global_rotation, global_scale, 0.0, global_position)
		_placed = true
	var was: float = _t
	_t += delta
	var goes_on: bool = true
	if _t < TIPS:
		_stand()
	else:
		if not _tipping:
			_tipping = true
			_stand(TIPS)
			_age = STANDS
			_turn = rotation
			_side = _free
			_speed = PUSHED
		goes_on = super.step(delta)
		if _flat_for < 0.0 and (_speed < 0.0 or _lies >= 0.0):
			_flat_for = 0.0
			LookCues.ask(falls_cue, -1, global_position + Vector2(_free * 80.0, 0.0), Vector2(_free, 0.0))
		elif _flat_for >= 0.0:
			_flat_for += delta
			_spring_off()
	if was < DROPS and _t >= DROPS and _fan != null:
		_fan_drops()
	if was < STRUCK and _t >= STRUCK:
		_is_struck()
	for one in _loose:
		one.step(delta)
	for steps in _outlives:
		steps.call(delta)
	if _t >= TREADS and _t < STRUCK and not _loose.is_empty():
		_fan_flips()
	return goes_on


## Where it stands and how it leans at `at` seconds, up to the moment it tips.
func _stand(at: float = _t) -> void:
	var up: float = smoothstep(0.0, RISES, at)
	var reels: float = up * (1.0 - smoothstep(0.75, TREADS, at))
	var off := Vector2(sin(at * PACE * 0.5) * STEPS.x, -absf(sin(at * PACE)) * STEPS.y) * reels
	# Its last step, onto the fan.
	var last: float = smoothstep(0.75, TREADS, at)
	off += Vector2(-_free * GOES * last, -sin(last * PI) * 7.0)
	global_position = _began.get_origin() + off
	var turn: float = lerp_angle(_began.get_rotation(), 0.0, up) + REELS * reels * sin(at * PACE)
	var bend: float = 0.12 * reels * sin(at * PACE - 0.9) - _free * 0.1 * last * (1.0 - smoothstep(STRUCK, STRUCK + 0.05, at))
	var after: float = at - STRUCK
	if after > 0.0:
		var left: float = exp(-DIES * after)
		turn += _free * THROWN.y * left * sin(RINGS * 0.8 * after)
		bend += _free * THROWN.x * left * sin(RINGS * after)
	turn += _free * LEANS * smoothstep(TIPS - 0.3, TIPS, at)
	rotation = turn
	scale = _began.get_scale().lerp(Vector2.ONE * absf(_began.get_scale().x), up)
	for n in _bends.size():
		_bends[n].rotation = lerp_angle(_bent[n], _rests[n], up) + bend


func _fan_drops() -> void:
	var floor_y: float = _floor()
	var one: Loose = _let_go(_fan, floor_y)
	# It comes down beside its foot just as it is thrown to, its points away from it.
	var falls: float = sqrt(maxf(floor_y - one.at.y, 1.0) * 2.0 / WEIGHT)
	one.speed = Vector2((_began.get_origin().x - _free * BESIDE - one.at.x) / falls, 0.0)
	one.spin = wrapf(-_free * 1.5 - one.turn, -PI, PI) / falls
	one.hops = 0


## Trodden on, it goes up on its end and over, into the face.
func _fan_flips() -> void:
	var one: Loose = _loose[0]
	var share: float = clampf((_t - TREADS) / (STRUCK - TREADS), 0.0, 1.0)
	var lay := Vector2(_began.get_origin().x - _free * BESIDE, _floor())
	var up: float = pow(share, 0.8)
	one.hops = -1
	one.at = lay.lerp(_face_at() - Vector2(_free * 14.0, -22.0), up) - Vector2(_free * 18.0 * sin(up * PI), 0.0)
	one.turn = lerpf(-_free * 1.5, _free * 0.5, share)
	one.put()


func _is_struck() -> void:
	LookCues.ask(struck_cue, -1, _face_at(), Vector2(_free, 0.0))
	if not _loose.is_empty():
		var one: Loose = _loose[0]
		one.hops = 1
		one.speed = Vector2(-_free * 75.0, -150.0)
		one.spin = -_free * 9.0
	for n in _leaves.size():
		var leaf: Loose = _let_go(_leaves[n], _floor() + 4.0 * n)
		leaf.drifts = true
		leaf.speed = Vector2(34.0 if n == 0 else -30.0, 0.0)
		leaf.spin = 0.7 if n == 0 else -0.8


func _spring_off() -> void:
	while _pinged < _springy.size() and _flat_for >= SPRINGS * (_pinged + 1):
		var one: Loose = _let_go(_springy[_pinged], _floor() + 6.0 * (_pinged - 1))
		one.speed = Vector2(_free * (30.0 + 35.0 * _pinged), -190.0 - 25.0 * _pinged)
		one.spin = _free * (11.0 - 3.0 * _pinged)
		LookCues.ask(springs_cue, -1, one.at, Vector2(_free, -1.0))
		_pinged += 1


## `piece` is on its own from here on, as it hangs now.
func _let_go(piece: Sprite2D, floor_y: float) -> Loose:
	var one := Loose.new()
	one.sprite = piece
	one.at = piece.global_position
	one.turn = piece.global_rotation
	one.size = piece.global_scale
	one.floor_y = floor_y
	_loose.append(one)
	return one


func _floor() -> float:
	return feet if is_finite(feet) else _began.get_origin().y + _drop


## The middle of its face now (its head is the last of its shaft's pieces).
func _face_at() -> Vector2:
	return _bends[-1].global_transform * Vector2(0.0, -30.0) if not _bends.is_empty() else global_position


func _copy_of(called: StringName) -> Sprite2D:
	return find_child(String(called), true, false) as Sprite2D


## Its leaves are one picture: each half of it goes by itself.
func _halve(both: Sprite2D) -> void:
	if both == null or both.texture == null:
		return
	var size: Vector2 = both.texture.get_size()
	var half: float = floorf(size.x * 0.5)
	var other := both.duplicate() as Sprite2D
	both.add_sibling(other)
	for n in 2:
		var leaf: Sprite2D = both if n == 0 else other
		leaf.region_enabled = true
		leaf.region_rect = Rect2(half * n, 0.0, half, size.y)
		leaf.offset.x += (float(n) - 0.5) * half
		_leaves.append(leaf)

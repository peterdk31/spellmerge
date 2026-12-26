class_name BowedPart
extends BodyPart
## A part on a `BowedBody`, which must be above it in the tree. Besides what every part does (`BodyPart`):
##
## - **bends** (`bends`, its share of the shaft's `BowedBody.bend`): the lengths of the shaft, each on a spring of its own,
##   looser the higher up, so the bend runs up it and its tip whips after;
## - **hangs plumb** (`plumb`): turns back that share of all the shaft under it does, swinging as it comes to rest (a head,
##   a lantern on its hook), but where its blow has come down;
## - **burns** (`burns_rate`): goes through its frames round and round, so many a second;
## - **stands up bare** (`bares`): it is only there with the body's cap off (`BowedBody.bare`), growing out of its place.
##
## Drawn only. Nothing here allocates.

@export_group("Bowed")
@export var bends: float = 0.0
@export_range(0.0, 1.0, 0.01) var plumb: float = 0.0
@export var stiffness: float = 260.0
@export var damping: float = 15.0
@export var burns_rate: float = 0.0
@export var bares: bool = false
## Degrees it turns to stand upright as its body turns round (`BowedBody.turning`).
@export var rights: float = 0.0
@export_group("")

const SPRING_STEP: float = 1.0 / 120.0
## The most it is off its rest (degrees).
const MOST: float = 110.0
## How small it is before it grows out of its place, and how far past its size it goes.
const SMALL: float = 0.35
const PAST: float = 1.7

var _body: BowedBody = null
var _below: Array[BowedPart] = []
var _off: float = 0.0
var _speed: float = 0.0
var _time: float = 0.0
## The hand its body was last drawn in (`BowedBody.facing`).
var _hand: float = 1.0
## Degrees it leant on the screen, in that hand.
var _leant: float = 0.0


func take_rest() -> void:
	if _rested:
		return
	super.take_rest()
	var at: Node = get_parent()
	while at != null and _body == null:
		_body = at as BowedBody
		if at is BowedPart:
			_below.append(at as BowedPart)
		at = at.get_parent()
	if _body == null:
		push_warning("%s: a BowedPart with no BowedBody above it moves as any part." % name)


func show_pose(body: BodyPose) -> void:
	take_rest()
	_time = body.time
	if _body != null:
		_turn_over()
		_swing(_wanted(), _body.since())
		_leant = _leans()
		if bares:
			_stand_up(_body.bare())
	super.show_pose(body)


func turned_by(_pose: BodyPose) -> float:
	return _off


## Degrees its art leans as it is drawn.
func art_leans() -> float:
	return 0.0


## Degrees it is off its rest now.
func off() -> float:
	return _off


func frame_for(pose: int) -> int:
	return posmod(int(_time * burns_rate + phase * hframes * vframes), hframes * vframes) if burns_rate > 0.0 else super.frame_for(pose)


func _wanted() -> float:
	var to: float = bends * _body.bend() + rights * _body.turning()
	if plumb > 0.0:
		to -= plumb * (1.0 - _body.landed()) * _under()
	return clampf(to, -MOST, MOST)


## Degrees all the shaft under it is turned by now. (The foot turns in the picture, the parts on it in its mirrored one.)
func _under() -> float:
	var under: float = rad_to_deg(_body.rotation - _body.rest_rotation) * signf(_body.facing())
	for part in _below:
		under += part.off()
	return under


## Degrees its art leans now, all told.
func _leans() -> float:
	return _under() + rad_to_deg(rest_rotation) + _off + art_leans()


## As its body is mirrored to its other hand, what hangs plumb or `rights` is too: it leans on the screen as it did the
## step before, and swings over from there (the shaft is straight by then, and the same from either side).
func _turn_over() -> void:
	var hand: float = -1.0 if _body.facing() < 0.0 else 1.0
	if hand == _hand:
		return
	_hand = hand
	if plumb <= 0.0 and is_zero_approx(rights):
		return
	_off -= _leans() + _leant
	_speed = -_speed


func _swing(to: float, delta: float) -> void:
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, SPRING_STEP)
		_speed += ((to - _off) * stiffness - _speed * damping) * dt
		_off += _speed * dt
		left -= dt


func _stand_up(bare: float) -> void:
	visible = bare > 0.0
	if not visible:
		return
	var late: float = bare - 1.0
	var there: float = 1.0 + (PAST + 1.0) * late * late * late + PAST * late * late
	rest_scale = _made_scale / float(ArtDetail.of(texture)) * lerpf(SMALL, 1.0, there)

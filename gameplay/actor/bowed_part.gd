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
		_swing(_wanted(), _body.since())
		if bares:
			_stand_up(_body.bare())
	super.show_pose(body)


func turned_by(_pose: BodyPose) -> float:
	return _off


## Degrees it is off its rest now.
func off() -> float:
	return _off


func frame_for(pose: int) -> int:
	return posmod(int(_time * burns_rate + phase * hframes * vframes), hframes * vframes) if burns_rate > 0.0 else super.frame_for(pose)


func _wanted() -> float:
	var to: float = bends * _body.bend()
	if plumb > 0.0:
		var under: float = 0.0
		for part in _below:
			under += part.off()
		# (The foot turns in the picture, the parts on it in its mirrored one.)
		to -= plumb * (1.0 - _body.landed()) * (under + rad_to_deg(_body.rotation - _body.rest_rotation) * signf(_body.facing()))
	return clampf(to, -MOST, MOST)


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

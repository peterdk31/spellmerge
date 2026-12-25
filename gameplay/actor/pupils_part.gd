class_name PupilsPart
extends BodyPart
## The pupils of a layered body's own eyes: they look the way it aims, however far the head they are on is turned, and
## its dazed ones (`dazed_art`, as big as its own) are shown while it is dazed.
##
## Drawn only, as every part.

## How far they go (px of its art) and how fast (a share of the way a second).
@export var looks: float = 6.0
@export var follows: float = 9.0
@export var dazed_art: Texture2D = null

var _gaze: Vector2 = Vector2.ZERO
var _clock: float = -1.0
var _own_art: Texture2D = null
var _dazed: bool = false


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var delta: float = clampf(body.time - _clock, 0.0, 0.1) if _clock >= 0.0 else 0.0
	_clock = body.time
	var dazed: bool = body.daze > 0.5 and dazed_art != null
	if dazed != _dazed:
		_dazed = dazed
		if dazed:
			_own_art = texture
		wear(dazed_art if dazed else _own_art)
	var wanted: Vector2 = Vector2.ZERO if dazed else body.aim.limit_length(1.0).rotated(-(get_parent() as Node2D).global_rotation) * looks
	_gaze = _gaze.lerp(wanted, 1.0 - exp(-follows * delta))
	position += _gaze.round()


func forget_phases() -> void:
	super.forget_phases()
	_clock = -1.0
	_gaze = Vector2.ZERO
	_dazed = false

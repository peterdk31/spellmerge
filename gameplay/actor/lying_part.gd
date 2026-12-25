class_name LyingPart
extends BodyPart
## What of a body shows only as it lies in wait (`LyingPose`): the turf its head sinks into, which closes over it as it
## comes down flat and is thrown off as it leaves the floor, standing upright however its body lies; or its lids, which
## come down as it lies still and fly open once it is sprung (one that `peeks` opens for whoever comes near). What a shot
## passes over stirs (`stir`).
##
## Drawn only, as every part.

enum Shows { FLAT, SHUT }

@export var shows: Shows = Shows.FLAT
## The size it grows from (a share).
@export_range(0.0, 1.0) var from_size: float = 0.35
@export var peeks: bool = false

## Stirred, it leans so far (radians) and back, so often a second, over so many seconds; so near a shot stirs it (px).
const STIRS: float = 0.5
const STIR_RATE: float = 5.0
const STIR_FOR: float = 0.55
const STIR_NEAR: float = 46.0

var _stirred: float = 0.0
var _clock: float = 0.0


## A shot passed at `at` (the world).
func stir(at: Vector2) -> void:
	if at.distance_to(global_position) < STIR_NEAR:
		_stirred = STIR_FOR


func show_pose(body: BodyPose) -> void:
	var laid: LyingPose = body.lying
	_stirred = maxf(_stirred - maxf(body.time - _clock, 0.0), 0.0)
	_clock = body.time
	var share: float = 0.0
	if laid != null:
		share = laid.flat if shows == Shows.FLAT else laid.shut * (1.0 - laid.peek if peeks else 1.0)
	if visible != (share > 0.01):
		visible = share > 0.01
	if not visible:
		return
	super.show_pose(body)
	if shows == Shows.SHUT:
		scale.y *= share
		return
	scale *= lerpf(from_size, 1.0, share)
	self_modulate.a = share
	global_rotation = STIRS * _stirred / STIR_FOR * sin((STIR_FOR - _stirred) * STIR_RATE * TAU)

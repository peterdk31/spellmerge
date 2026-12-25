class_name TurnedPart
extends BodyPart
## A part held out before the body and drawn from all round (a `FrontGuard`'s look: the Pallbearer's
## slab): its sheet has `turns` frames, one for each way the body aims (the first aims right, then on
## clockwise), `stages` times over, each stage further down into the ground. It goes round the body at
## `distance`, behind it while the body aims up the screen, and its own `position` is the floor under
## the body.
##
## Drawn only, as every part.

## How much a length along the floor away from the viewer is shortened in a drawn body.
const FLOOR_SHORT: float = 0.7

@export var turns: int = 48
@export var stages: int = 5
## Pixels from the body's middle to its own.
@export var distance: float = 12.0

## The aim and the guard it was last drawn at (a guard below 0: none yet).
var _aim: Vector2 = Vector2.ZERO
var _guard: float = -1.0


func show_pose(body: BodyPose) -> void:
	if body.motion != null:
		# A staff's (`StaffMotion`): it is held still, and nothing is set that stands.
		if body.aim == _aim and body.guard == _guard:
			return
		_aim = body.aim
		_guard = body.guard
		position = rest_position
	else:
		super.show_pose(body)
	var at: Vector2 = Vector2(body.aim.x, body.aim.y * FLOOR_SHORT) * distance
	position += (at * _parent_detail * float(ArtDetail.of(texture))).round() / float(ArtDetail.of(texture))
	show_behind_parent = body.aim.y < 0.0
	var stage: int = stage_of(body.guard)
	visible = stage < stages
	if visible:
		frame = stage * turns + turn_of(body.aim)


func forget_phases() -> void:
	super.forget_phases()
	_guard = -1.0


## The frame of its stage in play: `super` shows the one a pose names, a turned part names none.
func frame_for(_pose: int) -> int:
	return frame


## The turn that shows a body aiming along `aim`.
func turn_of(aim: Vector2) -> int:
	return posmod(roundi(aim.angle() / TAU * float(turns)), turns)


## How far down it is drawn at `up` (1 up, 0 down): 0 whole, `stages` gone into the ground.
func stage_of(up: float) -> int:
	return clampi(roundi((1.0 - up) * float(stages)), 0, stages)

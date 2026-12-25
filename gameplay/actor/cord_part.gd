class_name CordPart
extends BodyPart
## A winding of the cord that binds a body's limbs together (`LeanPart`): two frames, whole, then pulled thin.
## It stretches and quivers by how hard the limbs pull (`LeanPart.pull_of`), shows its second frame from
## `thins` on (and in its `pose_frames`, as any part), and its `threads` fly off as each pull is at its hardest.
##
## Drawn only, as every part.

## The pull it goes thin from, how much wider it is at the hardest (a share), and how far it quivers then (px).
@export_range(0.0, 1.0, 0.01) var thins: float = 0.3
@export var widens: float = 0.45
@export var quivers: float = 1.6
## The threads that fly off it (null: none).
@export var threads: MoteSource = null

## The threads fly while the pull is at least this share of the hardest of late.
const FLY_AT: float = 0.8
const LEAST: float = 0.12
## How fast it is stretched and lets go (shares of the hardest a second): a cast begun in a pull never snaps it.
const RATE: float = 7.0

var _hardest: float = 0.0
var _motes: Node2D = null
var _pull: float = 0.0
var _clock: float = -1.0


func show_pose(body: BodyPose) -> void:
	_pull = move_toward(_pull, LeanPart.pull_of(body), RATE * maxf(body.time - _clock, 0.0)) if _clock >= 0.0 else LeanPart.pull_of(body)
	_clock = body.time
	super.show_pose(body)
	if _pull <= 0.0:
		_hardest = 0.0
	_hardest = maxf(_hardest, _pull)
	var flying: bool = threads != null and _pull >= maxf(_hardest * FLY_AT, LEAST)
	if flying != (_motes != null):
		_motes = MoteSource.hang(self, threads) if flying else MoteSource.unhang(_motes)
	if _pull > 0.0:
		scale.x *= 1.0 + widens * _pull
		position += Vector2(sin((body.time + phase) * SHAKE_RATE.x), 0.5 * cos((body.time + phase) * SHAKE_RATE.y)) * quivers * _pull * _parent_detail


func frame_for(shown_pose: int) -> int:
	return mini(1, hframes - 1) if _pull >= thins else super.frame_for(shown_pose)


func forget_phases() -> void:
	super.forget_phases()
	_clock = -1.0

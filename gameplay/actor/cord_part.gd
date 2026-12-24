class_name CordPart
extends BodyPart
## The cord a body is bound with: its frames are the cord with fewer and fewer windings, shown by how much
## of the body's health is gone, the last at `spent`. A winding that goes jolts it and throws its threads
## off (`threads`); the fewer are left, the more it quivers.
##
## Drawn only, as every part.

## The share of the body's health gone when its last frame shows.
@export_range(0.05, 1.0, 0.01) var spent: float = 0.5
## The threads a lost winding throws off, for how long (s).
@export var threads: MoteSource = null
@export var throws_for: float = 0.35
## How far it quivers at its last winding (px), and how much a lost one jolts it (a share of its width).
@export var quivers: float = 0.8
@export var jolts: float = 0.3

const JOLT_LASTS: float = 0.45

var _motes: Node2D = null
var _jolt: float = 0.0
var _clock: float = -1.0


## The frame shown with `whole` of the health left.
func frame_at(whole: float) -> int:
	return clampi(int((1.0 - whole) / spent * float(hframes)), 0, hframes - 1)


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var delta: float = maxf(body.time - _clock, 0.0) if _clock >= 0.0 else 0.0
	var first: bool = _clock < 0.0
	_clock = body.time
	var shown: int = frame_at(body.whole)
	if frame != shown:
		if shown > frame and not first:
			_jolt = JOLT_LASTS
			_throw_threads()
		frame = shown
	if _jolt > 0.0:
		_jolt = maxf(_jolt - delta, 0.0)
		var by: float = jolts * _jolt / JOLT_LASTS * sin(_jolt * 40.0)
		scale *= Vector2(1.0 + by, 1.0 - by * 0.5)
		if _jolt <= throws_off_at():
			_drop_threads()
	var loose: float = float(frame) / float(maxi(hframes - 1, 1))
	if loose > 0.0:
		position += Vector2(sin(body.time * SHAKE_RATE.x), cos(body.time * SHAKE_RATE.y)) * quivers * loose * _parent_detail


func throws_off_at() -> float:
	return maxf(JOLT_LASTS - throws_for, 0.0)


func _throw_threads() -> void:
	if threads == null or _motes != null:
		return
	_motes = Node2D.new()
	_motes.name = "Threads"
	MoteSource.put(_motes, threads, NodePath(".."), true)
	add_child(_motes)


func _drop_threads() -> void:
	if _motes != null:
		remove_child(_motes)
		_motes.free()
		_motes = null


func forget_phases() -> void:
	super.forget_phases()
	_clock = -1.0


func frame_for(_pose: int) -> int:
	return frame

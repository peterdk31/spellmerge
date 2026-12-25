extends RefCounted
## What the benchmark's bots took of each drawn frame: their thinking is the benchmark's work, not the
## game's, and it runs on the main thread at each tick's start, so a frame's time holds it. `TimedBot`
## tells its own; a runner begins the count as its measuring begins and reads it by frame
## (stress_runner.gd's `--bot-times`, which tools/web_budget.py takes out of the frames it measures).

## The frame last told of and its microseconds so far (kept before `begin`: the frame the measuring
## begins in had its tick already).
var _frame: int = -1
var _usec: int = 0
## The first frame counted (-1: none yet), and each one's microseconds from it on.
var _from: int = -1
var _by_frame: PackedInt64Array = PackedInt64Array()


## A bot thought for `usec` microseconds in drawn frame `frame` (`Engine.get_process_frames()`).
func add(frame: int, usec: int) -> void:
	if frame != _frame:
		_frame = frame
		_usec = 0
	_usec += usec
	if _from >= 0:
		_put(frame, _usec)


## Count from `frame` on, with what was told of it already.
func begin(frame: int) -> void:
	_from = frame
	_by_frame.clear()
	if _frame == frame:
		_put(frame, _usec)


## The microseconds of each frame from the first counted up to `before` (not of it).
func until(before: int) -> PackedInt64Array:
	var out: PackedInt64Array = _by_frame.duplicate()
	out.resize(maxi(before - _from, 0) if _from >= 0 else 0)
	return out


func _put(frame: int, usec: int) -> void:
	if frame - _from >= _by_frame.size():
		_by_frame.resize(frame - _from + 1)
	_by_frame[frame - _from] = usec

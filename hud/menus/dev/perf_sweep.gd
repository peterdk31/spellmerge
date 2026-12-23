extends RefCounted
## The performance overlay's measure (F6): the picture as it is for a while, then with each of its
## parts taken away in turn, then as it is again, so one press tells which part costs what on this
## machine, the GPU's share included (which the web never reports). Pure: it says which part should be
## off now (`off`) and keeps each stage's frames; `perf_overlay.gd` switches them and feeds it.

const BASE_SECONDS: float = 5.0
const PART_SECONDS: float = 1.5
## Seconds after a switch whose frames are not counted.
const SETTLE_SECONDS: float = 0.5
## The first and last stages' names.
const START: StringName = &"(everything on)"
const END: StringName = &"(everything on, again)"

const FrameSplit := preload("res://hud/menus/dev/frame_split.gd")

## Each stage's name (a part's id between START and END), and its frames' ms and main thread's ms once run.
var stages: Array[StringName] = []
var frame_ms: PackedFloat32Array = PackedFloat32Array()
var busy_ms: PackedFloat32Array = PackedFloat32Array()

var _at: int = 0
var _spent: float = 0.0
var _split: FrameSplit = null
var _fresh: bool = false


## A measure of `parts`, reading its frames from `split` (cleared at each stage).
func _init(parts: Array[StringName], split: FrameSplit) -> void:
	stages.append(START)
	stages.append_array(parts)
	stages.append(END)
	_split = split
	_split.clear()


func is_done() -> bool:
	return _at >= stages.size()


## The part to be off now (empty: none).
func off() -> StringName:
	return &"" if is_done() or stages[_at] == START or stages[_at] == END else stages[_at]


## The seconds left.
func left() -> float:
	var out: float = -_spent
	for at in range(_at, stages.size()):
		out += _seconds(at)
	return maxf(out, 0.0)


## `delta` seconds on. True when the stage changed (switch `off()`).
func step(delta: float) -> bool:
	if is_done():
		return false
	_spent += delta
	if not _fresh and _spent >= SETTLE_SECONDS:
		_fresh = true
		_split.clear()
	if _spent < _seconds(_at) or _split.held == 0:
		return false
	frame_ms.append(FrameSplit.mean(_split.sorted(&"frame")))
	busy_ms.append(FrameSplit.at_share(_split.sorted(&"busy"), 0.5))
	_at += 1
	_spent = 0.0
	_fresh = false
	return true


func _seconds(at: int) -> float:
	return BASE_SECONDS if stages[at] == START or stages[at] == END else PART_SECONDS

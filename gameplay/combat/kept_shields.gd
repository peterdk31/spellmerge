class_name KeptShields
extends RefCounted
## Each wizard's barrier as a saved run keeps it (run saves RS2, docs/milestones/run-saves.md), the record
## `RECORD` of a `RunCheckpoint`: how many hits it still blocks and for how long, by seat (0: none). Its
## start barrier is in it once it was given, so a continued run gives none anew.

const RECORD: StringName = &"shields"
const SEATS: int = 4

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"hits", &"left"]

var hits: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var left: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return "" if hits.size() == SEATS and left.size() == SEATS else "not one for each player"

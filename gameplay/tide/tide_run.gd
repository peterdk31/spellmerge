class_name TideRun
extends RefCounted
## One room's tide in play (BJ1): what the next wave waits for, or how far the one coming in is. The
## tide area (tide.gd) keeps one a room with a tide and moves it on; all of it is state.

enum Phase {
	## The sea is still; `clock` counts to `wait`.
	REST,
	## A wave comes: `clock` counts from its foam's start. It breaks at the tide's `warn`.
	COMING,
}

## The room's number (`room_built`).
var room: int = 0
var phase: Phase = Phase.REST
var clock: float = 0.0
var wait: float = 0.0
## The waves begun so far (its rolls' counter).
var waves: int = 0
## How far each lane of the wave coming in runs, and the longest of them.
var reaches: PackedFloat32Array = PackedFloat32Array()
var most: float = 0.0
## The tide its next wave, or the one coming in, is of: the room's own, or one it is called by.
var tide: RoomTide = null
## Who calls its waves in place of the room's own (`tides_called`; -1: nobody), the tides it calls and how many
## of them have had their turn.
var caller: int = -1
var called: Array[RoomTide] = []
var turn: int = 0
## How many rows of cells the wave has wetted.
var wetted: int = 0
## The last wave's tide, its lanes and its rows wetted, which the sea draws back from: seconds since it broke,
## and how many of the rows are let go.
var left_tide: RoomTide = null
var left_reaches: PackedFloat32Array = PackedFloat32Array()
var left_rows: int = 0
var since: float = 0.0
var drained: int = 0


## Its waves are the room's own again.
func let_go() -> void:
	caller = -1
	called = []
	turn = 0


## How far in the wave's front is (below 0 before it breaks), and its back.
func front() -> float:
	return (clock - tide.warn) * tide.speed if phase == Phase.COMING else -INF


## True while the wave itself runs, its foam's warning over.
func is_breaking() -> bool:
	return phase == Phase.COMING and clock >= tide.warn


## True when `far` pixels in on `lane` is in the wave now, whose front is at `front_at`.
func holds(lane: int, far: float, front_at: float, depth: float) -> bool:
	return lane >= 0 and lane < reaches.size() and far <= front_at and far >= front_at - depth and far >= 0.0 and far <= reaches[lane]

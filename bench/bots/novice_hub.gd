extends "res://bench/bots/bot_hub.gd"
## A beginner's errand in the hub (bench/bots/novice.gd): as the other bot's, the Armory's build first and the stone last,
## and in between to the rack, when staffs hang on it, to take the one that looks best along (`rack_take_requested`, as the
## rack's menu sends it there).

const BuilderScript := preload("res://bench/bots/novice_builder.gd")
const KEY_RACK: int = -5
## How near the rack it goes (its place's own reach is wider).
const RACK_REACH: float = 30.0
const TAKE_TRIES: int = 3

## Whether it takes a staff along at all.
var takes_kept: bool = true
## What to ask the rack for, this step (-1: nothing).
var rack_at: Vector2 = Vector2.INF
var best_peg: int = -1
var has_peg: int = -1
var _takes_sent: int = 0
var _rack_ticks: int = 0


func reset() -> void:
	super.reset()
	_takes_sent = 0
	_rack_ticks = 0


## The rack as it is shown (`rack_told`): where it stands, what hangs on it, and the peg this seat took from.
func rack_told(stands: bool, at: Vector2, staffs: Array[KeptStaff], taken: int) -> void:
	rack_at = at if stands else Vector2.INF
	has_peg = taken
	best_peg = best_of(staffs)


## The peg of the staff that looks best (-1: none hangs there).
static func best_of(staffs: Array[KeptStaff]) -> int:
	var best: int = -1
	for peg in staffs.size():
		if best < 0 or BuilderScript.score(staffs[peg].numbers) > BuilderScript.score(staffs[best].numbers):
			best = peg
	return best


func step(seat: int, wizard: Actor, build: Dictionary, starter: bool, flow: Node) -> Vector2:
	if stage != Stage.STONE or not _wants_rack():
		return super.step(seat, wizard, build, starter, flow)
	tap = &""
	ask = Ask.NONE
	command = &""
	_since_tap += 1
	_rack_ticks += 1
	var way: Vector2 = _walk(wizard, rack_at, RACK_REACH, KEY_RACK)
	if way == Vector2.ZERO and _since_tap >= RETRY:
		_takes_sent += 1
		_since_tap = 0
		EventBus.of(flow.get_tree().root).rack_take_requested.emit(seat, best_peg)
	return way


func _wants_rack() -> bool:
	return takes_kept and rack_at.is_finite() and best_peg >= 0 and has_peg != best_peg and _takes_sent < TAKE_TRIES and _rack_ticks <= ARMORY_TICKS

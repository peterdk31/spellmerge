class_name StateOffer
extends RefCounted
## The game's state made ready for a machine that comes into the run, a little after each tick so the game plays on
## (docs/milestones/online-runs.md, step 4): what rests is copied first (`SnapshotAhead`), then the rest in one go
## between two ticks, where the recording stands at `point`; then it is written (`StateWriter`).
##
##     var offer := StateOffer.new(Tick.state_areas, get_tree().root)
##     # after each tick, until it says it is done:
##     offer.step(frames, 2000)
##     # then, if `problem` is "": `bytes` is the state before tick `point.tick`

## Rounds of making ready before the copy: the second is short, and takes what the first saw move.
const ROUNDS: int = 2
## Ticks it makes ready for at the most, whatever is left.
const MOST_TICKS: int = 300

## Where the recording stood as the state was copied (null: not yet).
var point: JoinPoint = null
var bytes: PackedByteArray = PackedByteArray()
var problem: String = ""

var _areas: Callable
var _world: Node
var _ahead := SnapshotAhead.new()
var _rounds: int = 0
var _ticks: int = 0
var _writer: StateWriter = null


## `areas`: the game's areas by name (`Tick.state_areas`); `world`: the node the bodies' parents are under.
func _init(areas: Callable, world: Node) -> void:
	_areas = areas
	_world = world


## Goes on for about `budget_usec` (0: to the end), but for the copy itself. Call it between two ticks. True when it is
## done, or cannot be (`problem`).
func step(frames: Node, budget_usec: int) -> bool:
	if _writer != null:
		return _write(budget_usec)
	var areas: Dictionary = _areas.call()
	_ticks += 1
	if _rounds < ROUNDS and _ticks < MOST_TICKS and budget_usec > 0:
		# The first state of a process: what it is written with is looked up now, not after the copy.
		if not StateForm.make_ready(budget_usec):
			return false
		_rounds += 1 if _ahead.prepare(areas, _world, budget_usec) else 0
		return false
	point = frames.call(&"join_point") as JoinPoint
	if point == null:
		# The run begins anew at the next step: copied after that.
		return false
	_writer = StateWriter.new(Snapshot.take(areas, _world, _ahead), StateWriter.services_of(areas))
	_ahead = null
	return _write(0) if budget_usec <= 0 else false


func _write(budget_usec: int) -> bool:
	if not _writer.step(budget_usec):
		return false
	problem = _writer.problem
	bytes = _writer.bytes
	return true

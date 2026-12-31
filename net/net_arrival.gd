class_name NetArrival
extends RefCounted
## The state of a run under way, coming in from its host (docs/milestones/online-runs.md, step 4; `NetClient`): where the
## recording stood (JOIN), then the state's parts (STATE), in order and as many bytes as were said; then it is read, a
## slice each physics step, so this machine goes on saying it is there.

var point := JoinPoint.new()
## What was wrong with the state ("": nothing yet).
var problem: String = ""
## What was read, once `read` says it is done (null: `problem`).
var snapshot: Snapshot = null

var _size: int = 0
var _bytes: PackedByteArray = PackedByteArray()
var _reader: StateReader = null


## Takes the JOIN message `message`: "" when it is sound, else why not.
func take_join(message: NetMessage) -> String:
	_size = message.size
	return point.decode(message.body)


## Takes the next part.
func take_part(part: PackedByteArray) -> String:
	if _bytes.size() + part.size() > _size:
		return "more state than the %d bytes said" % _size
	_bytes.append_array(part)
	return ""


func is_whole() -> bool:
	return _bytes.size() == _size


## Reads on for about `budget_usec`, for the game whose areas are `areas`. True when it is done.
func read(areas: Dictionary, budget_usec: int) -> bool:
	if _reader == null:
		_reader = StateReader.new(_bytes, areas, false)
	if not _reader.step(budget_usec):
		return false
	problem = _reader.problem
	snapshot = _reader.snapshot
	_bytes = PackedByteArray()
	return true


## How far it is (0 to 1): the first half as it comes in, the second as it is read.
func share() -> float:
	if _reader != null:
		return 0.5 + 0.5 * _reader.share()
	return 0.5 * float(_bytes.size()) / float(_size)

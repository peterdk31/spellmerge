class_name AddsCalls
extends RefCounted
## The calls whose adds come one after another (`EnemyAdds.gap`) or later (`EnemyAdds.wait`), each as a
## row: whose call it is, its entry, how many of its adds have stood and how many come in all, where its
## ring turned, and the seconds to the next. The first add of a call that does not wait stands at once
## (Flow), the rest from here. A call stands still
## while its caller is possessed (whoever drives it calls nobody), and ends with the caller's death or
## its phase. Flow's state (it holds one).

## State as who they point at (core/sim/README.md).
const REFS: Array[StringName] = [&"callers"]

var callers: Array[Node] = []
var entries: Array[EnemyAdds] = []
## Which of its caller's entries each call is of (`Phases.adds_key`).
var keys: PackedInt32Array = PackedInt32Array()
var next: PackedInt32Array = PackedInt32Array()
var totals: PackedInt32Array = PackedInt32Array()
var turns: PackedInt32Array = PackedInt32Array()
var left: PackedFloat64Array = PackedFloat64Array()


## A call of `caller`'s `entry` (its entry `key`): its add `first` of `total` comes a gap from now (the
## first of all: its wait), on a ring turned by `turn` (`RoomAdds.ring`).
func add(caller: Node, entry: EnemyAdds, key: int, first: int, total: int, turn: int) -> void:
	if first >= total:
		return
	callers.append(caller)
	entries.append(entry)
	keys.append(key)
	next.append(first)
	totals.append(total)
	turns.append(turn)
	left.append(entry.gap if first > 0 else entry.wait)


## How many adds of `caller`'s entry `key` are still to come.
func to_come(caller: Node, key: int) -> int:
	var many: int = 0
	for i in callers.size():
		if callers[i] == caller and keys[i] == key:
			many += totals[i] - next[i]
	return many


## Every call's time on by `delta`; `stand` stands each add that is due:
## (caller: Actor, entry: EnemyAdds, key: int, n: int, of: int, turn: int). True when a call ended.
func step(delta: float, stand: Callable) -> bool:
	var ended: bool = false
	var i: int = 0
	while i < callers.size():
		var caller := callers[i] as Actor if is_instance_valid(callers[i]) else null
		if caller == null or caller.is_dying() or not _in_its_phase(caller, keys[i]):
			_forget(i)
			ended = true
			continue
		if caller.possessed_by == null:
			left[i] -= delta
		while left[i] <= 0.0 and next[i] < totals[i]:
			left[i] += entries[i].gap
			next[i] += 1
			stand.call(caller, entries[i], keys[i], next[i] - 1, totals[i], turns[i])
		if next[i] >= totals[i]:
			_forget(i)
			ended = true
			continue
		i += 1
	return ended


## Whether an add still to come may wake a prop of the role `role` in `room` (its caller's room).
func may_wake(role: StringName, room: int) -> bool:
	for i in callers.size():
		var caller := callers[i] as Actor if is_instance_valid(callers[i]) else null
		if caller != null and caller.room == room and entries[i].prop_roles.has(role):
			return true
	return false


## The calls of `caller`'s entry `key` end: none of their adds still to come does.
func drop(caller: Node, key: int) -> bool:
	var before: int = callers.size()
	for i in range(callers.size() - 1, -1, -1):
		if callers[i] == caller and keys[i] == key:
			_forget(i)
	return callers.size() < before


## No calls (the room's enemies went).
func clear() -> void:
	for i in range(callers.size() - 1, -1, -1):
		_forget(i)


static func _in_its_phase(caller: Actor, key: int) -> bool:
	return caller.phases != null and Phases.adds_key(caller.phases.current, 0) == key - key % Phases.ADDS_MOST


func _forget(at: int) -> void:
	callers.remove_at(at)
	entries.remove_at(at)
	keys.remove_at(at)
	next.remove_at(at)
	totals.remove_at(at)
	turns.remove_at(at)
	left.remove_at(at)

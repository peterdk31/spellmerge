class_name BurstLines
extends RefCounted
## The pieces of each body that burst (`EnemyPhase.bursts`), standing in the room: each piece with the
## body it burst from (its actor id: that body is gone) and that body's enemy id, so when the last of a
## line falls Flow tells the payoff the body's death held back (`burst_paid`). Flow's state (it holds
## one); the pieces are among Flow's enemies too, so the room is cleared only when they are down.

## State as who they point at (core/sim/README.md).
const REFS: Array[StringName] = [&"pieces"]

## The pieces standing, in the order they stood.
var pieces: Array[Node] = []
## The actor id of the body each burst from (its line).
var lines: PackedInt32Array = PackedInt32Array()
## The enemy id of the body each burst from (whose payoff its line finishes with).
var payoffs: Array[StringName] = []


## The piece `piece` stood in the burst of the body `line` (an actor id) of enemy `payoff`.
func track(piece: Node, line: int, payoff: StringName) -> void:
	pieces.append(piece)
	lines.append(line)
	payoffs.append(payoff)


## The piece `body` fell: forgotten, and the line it finished as [its body's actor id, its enemy id]
## when no other piece of its line stands; [] otherwise (or when it was no piece).
func fell(body: Node) -> Array:
	var at: int = pieces.find(body)
	if at < 0:
		return []
	var line: int = lines[at]
	var payoff: StringName = payoffs[at]
	_forget(at)
	for i in pieces.size():
		if lines[i] == line and is_instance_valid(pieces[i]):
			return []
	return [line, payoff]


## How many pieces of the line `line` stand.
func standing(line: int) -> int:
	var found: int = 0
	for i in pieces.size():
		if lines[i] == line and is_instance_valid(pieces[i]):
			found += 1
	return found


## Forget every piece freed without a death told (its line pays nothing: it left some other way).
func forget_gone() -> void:
	for i in range(pieces.size() - 1, -1, -1):
		if not is_instance_valid(pieces[i]):
			_forget(i)


## Every piece forgotten (the room's enemies went).
func clear() -> void:
	pieces.clear()
	lines.clear()
	payoffs.clear()


func _forget(at: int) -> void:
	pieces.remove_at(at)
	lines.remove_at(at)
	payoffs.remove_at(at)

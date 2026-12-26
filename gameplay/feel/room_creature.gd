extends RefCounted
## One thing that lives in a room's art, as `room_creatures.gd` holds it: it takes hold of its scene's parts, and moves them.

const VIEW_ONLY: bool = true

## A frame longer than this counts as this: a hitch is not a jump.
const LONGEST: float = 0.1

## Makes one of the room's small sounds at a place of the world (`RoomNoises.say`: an id, where). None: it makes none.
var say: Callable = Callable()

## From how far a blast is heard (px).
var hears: float = 520.0


## Takes hold of the art under `node`; false when a part is missing.
func take(_node: Node2D) -> bool:
	return false


## It makes the sound `id` at `node`; false when there was no room for it just now.
func _say(id: StringName, node: Node2D) -> bool:
	return not say.is_valid() or say.call(id, node.global_position)


## `delta` seconds on; `loud`: how loud it is where it is (0 to 1).
func step(_delta: float, _loud: float) -> void:
	pass

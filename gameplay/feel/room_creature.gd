extends RefCounted
## One thing that lives in a room's art, as `room_creatures.gd` holds it: it takes hold of its scene's parts, and moves them.

const VIEW_ONLY: bool = true

## A frame longer than this counts as this: a hitch is not a jump.
const LONGEST: float = 0.1

## From how far a blast is heard (px).
var hears: float = 520.0


## Takes hold of the art under `node`; false when a part is missing.
func take(_node: Node2D) -> bool:
	return false


## `delta` seconds on; `loud`: how loud it is where it is (0 to 1).
func step(_delta: float, _loud: float) -> void:
	pass

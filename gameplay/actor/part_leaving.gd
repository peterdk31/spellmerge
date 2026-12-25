class_name PartLeaving
extends Sprite2D
## What a part of a layered body leaves as its body dies, in place of a copy of its art that flies
## apart (`BodyPart.depart`; Feel's remnants own, step and free it: gameplay/feel/remnants.gd). The
## base is gone at once.
##
## Drawn only: nothing in the game reads it.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The floor under its body (the world's y), told by who steps it; INF: not told.
var feet: float = INF


## Draw it `delta` seconds of Feel's clock on. False once it is over.
func step(_delta: float) -> bool:
	return false

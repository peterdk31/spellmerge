class_name CoilGesture
extends BodyGesture
## What a body with a great spring in it (`CoilPart`) does as it winds one kind of cast up, besides what its body
## does (`BodyGesture`).
##
## Drawn only, as every gesture.

## How tight the spring is wound by the wind-up's end (shares of the way it would come undone: 0.2 is a fifth of that
## the other way), and how far it springs open as the cast leaves.
@export_range(-1.0, 1.0, 0.01) var winds: float = 0.0
@export_range(-1.0, 2.0, 0.01) var springs: float = 0.0

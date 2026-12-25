class_name VaneGesture
extends BodyGesture
## What a weathercock (`VaneBody`) does as it winds one kind of cast up, besides what its body does
## (`BodyGesture`).
##
## Drawn only, as every gesture.

## How far it throws its head back and opens its beak by the wind-up's end (0 to 1), and how far it throws its
## wing open.
@export_range(0.0, 1.0, 0.05) var crows: float = 0.0
@export_range(0.0, 1.0, 0.05) var opens: float = 0.0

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
## The share of the wind-up its crow and its wing begin at, and the one they are whole at.
@export var crows_in: Vector2 = Vector2(0.15, 0.75)
## Whole turns it is flung round its shaft, fast at first, over the first `whirls_for` of the wind-up (what dazed it is
## thrown off).
@export_range(0, 4) var whirls: int = 0
@export_range(0.05, 1.0, 0.05) var whirls_for: float = 0.4
## New charges rise only from this share of the wind-up on, as something brings them (0: at once).
@export_range(0.0, 1.0, 0.01) var charges_at: float = 0.0

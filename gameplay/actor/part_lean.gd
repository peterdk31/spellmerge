class_name PartLean
extends Resource
## What one of a body's several limbs (`LeanPart`: a staff of three bound together) does while its body winds
## up one kind of cast, picked by the wind-up cue as the body's own gesture is (`BodyGesture.cue`): the one
## whose cast it is leans out and strikes, the others lean out of its way.
##
## Drawn only.

## The wind-up cue it goes with.
@export var cue: StringName = &""
## True: this cast is its own (its head's glow, motes and eyes: `LeanPart.charge`).
@export var own: bool = false
## Degrees it turns from its rest by the wind-up's end, and as the cast leaves: x while the body aims
## right, y while it aims left.
@export var wind: Vector2 = Vector2.ZERO
@export var strike: Vector2 = Vector2.ZERO
## Pixels it is pushed out along itself meanwhile (below 0: drawn in): x winding up, y as the cast leaves.
@export var reach: Vector2 = Vector2.ZERO
## How far it shakes by the wind-up's end, and as the cast has struck, dying away (degrees).
@export var shakes: float = 0.0
@export var shaken: float = 0.0
## Seconds its strike takes, straight from where it was (a slam; 0: its spring swings it over).
@export var strikes_in: float = 0.0
## The share of the wind-up that begins at.
@export_range(0.5, 1.0, 0.01) var strikes_from: float = 0.96
## Its strike lies along its body's aim, whichever way that is, in place of `strike`.
@export var along_aim: bool = false

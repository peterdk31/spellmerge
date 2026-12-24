class_name NeckLean
extends Resource
## What one neck of a body with several heads (`NeckPart`) does while its body winds up one kind of cast,
## picked by the wind-up cue as the body's own gesture is (`BodyGesture.cue`): the head whose cast it is
## leans out and strikes, the others lean out of its way.
##
## Drawn only.

## The wind-up cue it goes with.
@export var cue: StringName = &""
## True: this cast is its head's own (its look, its glow and its motes: `NeckPart.charge`).
@export var own: bool = false
## Degrees it turns from its rest by the wind-up's end, and as the cast leaves: x while the body aims
## right, y while it aims left.
@export var wind: Vector2 = Vector2.ZERO
@export var strike: Vector2 = Vector2.ZERO
## Pixels it is pushed out along itself meanwhile (below 0: drawn in): x winding up, y as the cast leaves.
@export var reach: Vector2 = Vector2.ZERO
## How far it shakes by the wind-up's end (degrees).
@export var shakes: float = 0.0

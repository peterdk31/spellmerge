class_name LookGlance
extends Resource
## Where a body looks for a moment of the change into a phase (`PhaseLook.glances`), until the next one or the change's
## end. Drawn only.

## Seconds into the change.
@export var at: float = 0.0
## The way it looks (zero: where it aims), or toward the nearest prop of this id (`PropBase.id`), if there is one.
@export var way: Vector2 = Vector2.ZERO
@export var toward: StringName = &""

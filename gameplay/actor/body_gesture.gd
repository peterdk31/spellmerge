class_name BodyGesture
extends Resource
## What a layered body does as it winds one kind of cast up, besides what it does for every one
## (`BodyPose`): a boss's flick, stroke and charge each told apart by how it moves. It is picked by the
## wind-up cue of the staff that winds up (`StaffBase.wind_cue`; `CreatureLook.gestures`), shown by the
## parts that say so (`BodyPart.gestures`), and follows through as the cast leaves.
##
## Drawn only: the warning is the cast's own, and nothing in the game reads this.

## The staff's wind-up cue it goes with (empty: any staff with none).
@export var cue: StringName = &""
## How far it tips back from the way it aims by the wind-up's end, and how far over it is thrown as the
## cast leaves (degrees).
@export var back: float = 0.0
@export var strike: float = 0.0
## How high it rises meanwhile (px; below 0: it crouches).
@export var lift: float = 0.0
## How far it rocks from side to side, and how often in a wind-up (degrees; times).
@export var rock: float = 0.0
@export var rocks: float = 2.0
## How hard it quivers by the end (px).
@export var quiver: float = 0.0

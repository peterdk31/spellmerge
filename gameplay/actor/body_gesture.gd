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
## True: its head is turned to point along its aim by the wind-up's end, and held there as the cast leaves (a
## lance levelled, whichever way that is).
@export var points: bool = false
## Its head comes down on the floor along its aim, whichever way that is, straight and faster and faster, in this last
## share of the wind-up, so it lies there as the cast leaves and for the follow-through (0: it does not). `back` and
## `bends` are then taken away from the side it comes down on.
@export_range(0.0, 0.5, 0.01) var lands: float = 0.0
## How far its staff bends back like a spring by the wind-up's end (degrees, over all its `BodyPart.bends`); it whips the
## other way as the cast leaves, and quivers out.
@export var bends: float = 0.0
## How far the whole body is drawn back from its aim meanwhile, and thrown after it as the cast leaves (px).
@export var draw: float = 0.0
@export var thrust: float = 0.0
## How deep it is driven into the floor by the wind-up's end (px): what is under the floor is not drawn, of a
## part that can be buried (`BodyPart.buried`).
@export var digs: float = 0.0
## Seconds the cast's follow-through lasts.
@export var follows: float = 0.22

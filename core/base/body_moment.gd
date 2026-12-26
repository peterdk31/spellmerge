class_name BodyMoment
extends Resource
## One thing a layered body does, as a name and the states that show it (`BodyMoments`): what a review plays,
## and what a fight hangs its casts and phases on.

## Its name, and how long it is played for (s).
@export var id: StringName = &""
@export var seconds: float = 2.0
## The body's pose while it lasts (`BodyPose.Pose` as a number: 0 idle, 1 winding up, 2 its own move, 3 at a wall, 4 hurt,
## 5 casting, 6 a phase change).
@export var pose: int = 0
## The wind-up cue of the gesture it winds up, and for how long before the cast leaves (s).
@export var cue: StringName = &""
@export var wind_up: float = 0.0
## The carrier whose staff animation its body goes round with (`BodyGesture.swings`; null: none).
@export var carrier: CarrierCard = null
## How far its own move carries it once the cast has left (px), and over how long (s).
@export var moves: Vector2 = Vector2.ZERO
@export var move_seconds: float = 0.0
## The way it aims as it starts, and at its end.
@export var aim: Vector2 = Vector2.DOWN
@export var aim_to: Vector2 = Vector2.ZERO
## It puts out a light with its cap (`Snuffing`), whose flame is so far from its feet (px).
@export var snuffs: LightSnuff = null
@export var flame_at: Vector2 = Vector2.ZERO
## How many of its phases have begun (-1: the last `BodyMoments.looks` it had; 0 its first look); with `changes`, that
## phase begins in it.
@export var phase: int = 0
@export var changes: bool = false
## How many charges it holds as it starts, and once its cast has left (-1: as many as before).
@export var charges: int = 0
@export var charges_to: int = -1
## How much of its health is left as it starts, and at its end.
@export var whole: Vector2 = Vector2.ONE
## It is dazed; it comes in by its entrance; it dies.
@export var dazed: bool = false
@export var enters: bool = false
@export var dies: bool = false


## How long its carrier's blow lasts (s; 0: none).
func swings_for() -> float:
	return carrier.lifetime if carrier != null else 0.0

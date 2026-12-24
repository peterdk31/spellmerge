class_name BodyActs
extends Resource
## What a layered body does of its own accord between its casts, as data (`CreatureLook.acts`; null: nothing but
## stand): how it is found as its fight opens, the small things it does while it has nothing to do, and how it
## minds the body it fights beside (`EnemyBase.partners`): it starts as that one is hit, and has a move of its
## own as they pass each other. Each is a `BodyGesture` done in its own `seconds`; `ActPlayer` says when.
##
## Drawn only: a wind-up ends one at once, so none ever hides a warning, and nothing in the game reads them.

## As its fight opens, done toward its partner (null: nothing).
@export var opening: BodyGesture = null
## While it stands with nothing to do, one after another, so many seconds apart.
@export var idle: Array[BodyGesture] = []
@export var idle_every: float = 3.0
## As its partner is hit, toward it, at most every so many seconds.
@export var beside_hit: BodyGesture = null
@export var beside_every: float = 2.5
## As it and its partner come within `passing_near` px of each other, at most every so many seconds.
@export var passing: BodyGesture = null
@export var passing_near: float = 60.0
@export var passing_every: float = 5.0

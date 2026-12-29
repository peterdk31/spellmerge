class_name CanopyGesture
extends BodyGesture
## What a body with a canopy (`CanopyBody`) does with it as it winds one kind of cast up, besides what its
## body does (`BodyGesture`): shuts it, spins it, turns it into a bowl.
##
## Drawn only, as every gesture.

## Its ribs by the wind-up's end and as the cast leaves (`CanopyLook.ribs`; zero: as at rest).
@export var ribs: Vector2 = Vector2.ZERO
@export var strike_ribs: Vector2 = Vector2.ZERO
## How far it is furled round its pole by the wind-up's end (radians from its top to its hem).
@export var furl: float = 0.0
## How often it goes between its rest and `ribs` in a wind-up, in place of once (0).
@export var pumps: float = 0.0
## How fast it spins by the wind-up's end and as the cast leaves (turns a second).
@export var spin: float = 0.0
@export var strike_spin: float = 0.0
## How far it is tipped toward the viewer meanwhile (radians; below 0: away), and to the side it aims.
@export var nods: float = 0.0
@export var tips: float = 0.0
## It is held along the pole's own way to whom it aims at, and seen so: from its top where it points at the viewer, from
## inside where it points away (a pole that `points`).
@export var levelled: bool = false
## Something lies in it, to be thrown as the cast leaves (coconuts).
@export var loaded: bool = false

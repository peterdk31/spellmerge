class_name BearerGesture
extends BodyGesture
## What a body that bears a staff in its hands (`StaffBearer`) does with it as it winds one kind of cast up, besides
## what every body does (`BodyGesture`): how it draws the staff back, and where the staff strikes, so what is seen to
## strike is what hurts.
##
## Drawn only, as every gesture.

enum How {
	## The staff's head strikes the floor `reach` px along its aim (it goes round with the blow if it `swings`).
	HEAD,
	## Its foot is thrust `reach` px along its aim.
	FOOT,
	## It is held out toward the aim, its head `reach` px off, over the floor.
	POINT,
	## Its foot is set on the floor where it stands at rest, and light runs down it from its head.
	PLANT,
}

@export var how: How = How.HEAD
## How far from the body's feet what strikes is as it strikes (px).
@export var reach: float = 77.0
## Where its first hand is once the staff is drawn back (px from its body's middle, for an aim to the right: it is
## mirrored for one to the left), and the way the staff's head points then (degrees from upright, toward its aim).
@export var wound_hand: Vector2 = Vector2(-20.0, 10.0)
@export var wound_turn: float = -50.0
## How far it leans from its aim meanwhile, and into it as it strikes (px at its top).
@export var leans_back: float = 10.0
@export var leans_in: float = 22.0
## Whether both hands are on the staff.
@export var both: bool = true

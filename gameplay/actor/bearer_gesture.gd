class_name BearerGesture
extends BodyGesture
## What a body that bears a staff in its hands (`StaffBearer`) does with it as it winds one kind of cast up, besides
## what every body does (`BodyGesture`): how it draws the staff back, and where the staff strikes, so what is seen to
## strike is what hurts.
##
## Drawn only, as every gesture.

enum How {
	## The staff's head comes down `reach` px along its aim (it goes round with the blow if it `swings`).
	HEAD,
	## Its foot is thrust `reach` px along its aim.
	FOOT,
	## Its foot is set on the floor where it stands at rest, and light runs down it from its head.
	PLANT,
}

@export var how: How = How.HEAD
## How far from the body's feet what strikes is as it strikes (px).
@export var reach: float = 77.0
## Where that hurts, shown on the floor as light while the staff is drawn back: from how far to how far of its middle
## there (`StaffBearer.floor_at`; px, for where a wizard stands, so its hurt circle is counted; zero: nothing is shown) and how wide (degrees, 360: all round it, 0: one round spot).
@export var hurts: Vector2 = Vector2.ZERO
@export var hurts_arc: float = 360.0
## Half how wide a thrust hurts along its line, a wizard's hurt circle counted (px): its light is a lane, and no arc (0: it is no lane).
@export var hurts_wide: float = 0.0
## Where its first hand is once the staff is drawn back (px from its body's middle, for an aim to the right: it is
## mirrored for one to the left), and the way the staff's head points then (degrees from upright, toward its aim).
@export var wound_hand: Vector2 = Vector2(-20.0, 10.0)
@export var wound_turn: float = -50.0
## How much higher than its blow goes a staff that `swings` is held as it is drawn back (px), so it is not over the floor it
## will strike.
@export var held_high: float = 40.0
## How far it leans from its aim meanwhile, and into it as it strikes (px at its top).
@export var leans_back: float = 10.0
@export var leans_in: float = 22.0
## Whether both hands are on the staff.
@export var both: bool = true
## What it leaves in the floor where it strikes (`StrikeScar`): how far its cracks reach (px; 0: nothing), and how far the
## ring of its shock runs.
@export var scars: float = 0.0
@export var shocks: float = 0.0
## How deep the staff's head is in the floor while it lies where it struck (px; 0: on it).
@export var sinks: float = 0.0
## Seconds it takes to heave the staff up again after its follow-through (0: it goes home at once).
@export var heaves: float = 0.0

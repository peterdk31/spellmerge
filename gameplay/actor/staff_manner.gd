class_name StaffManner
extends Resource
## How a living staff carries itself (docs/milestones/enemy-looks.md, "The language"): the numbers a
## `StaffMotion` moves its whole body by, as data, shared by every enemy that moves alike
## (content/enemies/manners/). A creature's look with none (`CreatureLook.manner`) stands stiff.
##
## Turns are degrees, moves world pixels. Drawn only: nothing in the game reads it.

@export_group("Standing")
## It sways this far, this many times a second, and breathes by this share of its height.
@export var sway: float = 1.6
@export var sway_rate: float = 0.35
@export_range(0.0, 0.2, 0.001) var breath: float = 0.018

@export_group("Walking")
## It leans this far into the way it goes at `full_speed` px/s, and rocks this far from hop to hop.
@export var lean: float = 9.0
@export var full_speed: float = 60.0
@export var rock: float = 4.0
## How high it hops and how much it squashes as it lands (and stretches at the top).
@export var hop: float = 4.0
@export_range(0.0, 0.5, 0.01) var hop_squash: float = 0.1
## Above 0 it walks in steps this long (px) instead of hopping along (`StaffStride`): its foot stands where it was set
## down while its body goes on over it. `hop` is then how high the foot is lifted, `hop_squash` how much it gives as it
## comes down, and it does not `rock`.
@export var stride: float = 0.0
## The cue as its foot sets off for a step, where that stands (content/cues; empty: none): one that drags its foot scrapes.
@export var step_cue: StringName = &""

@export_group("Casting")
## Winding up it rears back from its aim, bows its top back with it, crouches by this share and
## draws back this far; near the end it trembles this much.
@export var rear: float = 11.0
@export var bow: float = 6.0
@export_range(0.0, 0.5, 0.01) var crouch: float = 0.1
@export var draw_back: float = 2.0
@export var tremble: float = 0.8
## At the cast it whips over into its aim (degrees a second) and is knocked back (px a second).
@export var whip: float = 420.0
@export var recoil: float = 60.0

@export_group("Hurt")
## A hit knocks it over the way the hit went (degrees a second) and shoves it along (px a second).
@export var flinch: float = 330.0
@export var shove: float = 70.0
## Dazed, it reels this far.
@export var reel: float = 11.0
## The pieces its picture breaks into as it dies (0: motes alone; a body of parts comes apart by them).
@export_range(0, 4) var pieces: int = 2

@export_group("Flying")
## Above 0 it flies lying down, as a witch's broom does (`StaffFlight`): so far over (degrees, 90 level), its
## nose up or down by so many more as it flies up or down the screen.
@export var lies: float = 0.0
@export var nose: float = 18.0
## The point it turns about, px up its shaft, and how high over its feet that flies while it lies.
@export var grip: float = 27.0
@export var flies_at: float = 14.0
## How far wound up it is brought upright (1: all the way).
@export_range(0.0, 1.0, 0.01) var rears_up: float = 1.0
## How long it stays so once its cast has left (s).
@export var stays_up: float = 0.0
## It rises and sinks this far (px), this many times a second.
@export var bobs: float = 1.5
@export var bobs_rate: float = 0.5
@export var turn_spring: float = 60.0
@export var turn_damping: float = 9.0

@export_group("Springs")
## How hard it is pulled back to where it stands and how soon it is still again, and how much its top
## lags behind its foot (seconds).
@export var spring: float = 170.0
@export var damping: float = 11.0
@export_range(0.0, 0.2, 0.005) var give: float = 0.05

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

@export_group("Springs")
## How hard it is pulled back to where it stands and how soon it is still again, and how much its top
## lags behind its foot (seconds).
@export var spring: float = 170.0
@export var damping: float = 11.0
@export_range(0.0, 0.2, 0.005) var give: float = 0.05

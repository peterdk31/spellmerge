class_name StaffFlight
extends RefCounted
## A living staff that flies lying down, as a witch's broom does (the owner, 2026-12-24; docs/milestones/
## enemy-looks.md, "Flyers"): on its way it lies level, head first, its shaft trailing, by the "Flying"
## numbers of its `StaffManner`. It is one more turn, on a spring, on top of what its `StaffMotion` does
## (which has it as `flight`): from upright (0) over to the right or the left, about its `grip`, which flies
## `flies_at` px over its feet, so its head and its body are where it is hit and only its shaft trails out.
##
## It turns round by swinging up over its tail, so it is never upside down; its nose goes up as it flies
## up the screen and down as it flies down; it rears up as it winds up, hangs from its head while it is
## dazed, and stands as it comes in. The face goes with it, and is never turned (`Face`).
##
## Drawn only, on the looks' clock. Nothing here allocates.

## Its way to the side must be this much (px a second going, a share of its aim standing) to turn it round,
## and last this long (s), so a hit's push does not.
const TURNS_FROM: float = 8.0
const TURNS_AFTER: float = 0.2
const AIMS_FROM: float = 0.2
## Turning faster than this (degrees a second) its look steps it every frame.
const SLOW: float = 60.0

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

var manner: StaffManner = null
## How far over it lies (degrees; 0 upright, above 0 to the right) and how fast it turns (degrees a second).
var turn: float = 0.0
var speed: float = 0.0
## The way it lies: 1 to the right, -1 to the left.
var side: float = 1.0
var _bobbed: float = 0.0
var _other_way: float = 0.0


func _init(its_manner: StaffManner) -> void:
	manner = its_manner


## Move on by `delta` seconds: the body goes at `velocity` and aims along `aim`; `up` (0 to 1) is how far
## it is brought upright, at `time` on its clock.
func step(delta: float, velocity: Vector2, aim: Vector2, up: float, time: float) -> void:
	var wanted: float = side
	if absf(velocity.x) > TURNS_FROM:
		wanted = signf(velocity.x)
	elif velocity.length_squared() < TURNS_FROM * TURNS_FROM and absf(aim.x) > AIMS_FROM:
		wanted = signf(aim.x)
	_other_way = _other_way + delta if wanted != side else 0.0
	if _other_way > TURNS_AFTER:
		side = wanted
	var nose: float = manner.nose * clampf(velocity.y / maxf(manner.full_speed, 1.0), -1.0, 1.0)
	var goal: float = side * (manner.lies + nose) * (1.0 - up)
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, StaffMotion.LONGEST)
		speed += ((goal - turn) * manner.turn_spring - speed * manner.turn_damping) * dt
		turn += speed * dt
		left -= dt
	_bobbed = manner.bobs * sin(time * manner.bobs_rate * TAU)


## How level it lies: -1 to the left, 0 upright, 1 to the right.
func over() -> float:
	return clampf(turn / manner.lies, -1.0, 1.0)


func slow() -> bool:
	return absf(speed) < SLOW


## The body standing as `stands` about its `tip` (its feet's place at rest), flown.
func flown(stands: Transform2D, tip: Vector2) -> Transform2D:
	var level: float = absf(over())
	var held := Vector2(tip.x, tip.y - manner.grip)
	var at := Vector2(tip.x, tip.y - lerpf(manner.grip, manner.flies_at, level) - _bobbed)
	return Transform2D(deg_to_rad(snappedf(turn, StaffMotion.TURN_STEP)), at) * Transform2D(0.0, -held) * stands


## Forget what moved it (a snapshot gave the body its state back): it lies as it will.
func forget() -> void:
	speed = 0.0
	_other_way = 0.0
	turn = side * manner.lies

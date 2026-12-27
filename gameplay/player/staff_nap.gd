class_name StaffNap
extends RefCounted
## The nap of a staff that nods off after its row (`StaffBase.nods_off`; docs/milestones/wizard-boss.md, "What you
## get"): how far it is asleep, and how its look shows that. Its head sinks toward the floor and its eyes shut, it
## breathes, and a moment before it is ready again it starts up. `StaffLook` steps it and draws by what it says.
##
## Drawn only: the rest itself is the staff's cooldown, the simulation's. Nothing here allocates.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The seconds it takes to nod off and to start up; it starts up so long before its rest is over.
const DOWN: float = 0.5
const UP: float = 0.2
## Fully asleep: the most its head sinks from the way it points (radians) and how far it sags (px).
const TURN_MOST: float = 0.8
const SAG: float = 3.0
## Its breath: the seconds of one, and how far its head goes with it (radians).
const BREATH: float = 1.1
const BREATH_TURN: float = 0.06
## How far asleep its eyes are shut.
const SHUT_AT: float = 0.6

## How far asleep it is (0: awake, 1: fast asleep), eased (`sunk`).
var share: float = 0.0
## This step it began to nod off, it started up, it breathed out.
var fell: bool = false
var woke: bool = false
var breathed: bool = false

var _asleep: bool = false
var _age: float = 0.0
## The seconds of its rest left, and of all of it.
var _left: float = 0.0
var _whole: float = 0.0


## `delta` seconds on, with `rest` seconds of its rest left (0: it does not rest).
func step(delta: float, rest: float) -> void:
	fell = false
	woke = false
	breathed = false
	_take(rest)
	var asleep: bool = rest > UP
	if asleep != _asleep:
		_asleep = asleep
		fell = asleep
		woke = not asleep and share > 0.0
		_age = 0.0
	if not asleep and share <= 0.0:
		return
	share = move_toward(share, 1.0 if asleep else 0.0, delta / (DOWN if asleep else UP))
	var before: int = int(_age / BREATH)
	_age += delta
	breathed = asleep and share >= 1.0 and int(_age / BREATH) != before


## Another staff is on show, or its body lies: as far asleep as it is (`rest` seconds left of `whole`), at once and
## unheard.
func settle(rest: float, whole: float = 0.0) -> void:
	_take(rest)
	_whole = maxf(_whole, whole)
	_asleep = rest > UP
	share = 1.0 if _asleep else 0.0
	_age = 0.0
	fell = false
	woke = false
	breathed = false


func _take(rest: float) -> void:
	_whole = maxf(_whole, rest) if rest > 0.0 else 0.0
	_left = rest


## How much of its rest is left (1: all of it, 0: it is over).
func left() -> float:
	return _left / _whole if _whole > 0.0 else 0.0


func is_awake() -> bool:
	return share <= 0.0


## How far down its head and its body are (0 to 1).
func sunk() -> float:
	return smoothstep(0.0, 1.0, share)


## How far its head is turned from `way`, the way it points, toward the floor (radians); one pointing straight up sinks
## to the side it faces (`left`).
func turn(way: Vector2, left: bool) -> float:
	if share <= 0.0:
		return 0.0
	var to_floor: float = angle_difference(way.angle(), PI * 0.5)
	if absf(to_floor) > PI - 0.01:
		to_floor = -PI if left else PI
	return (clampf(to_floor, -TURN_MOST, TURN_MOST) + sin(_age / BREATH * TAU) * BREATH_TURN) * sunk()


## How open its eyes are as it nods off or starts up (`Face.lids`), and whether they are shut.
func lids() -> float:
	return clampf(1.0 - share / SHUT_AT, 0.0, 1.0)


func is_shut() -> bool:
	return share >= SHUT_AT

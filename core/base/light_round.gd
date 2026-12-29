class_name LightRound
extends Resource
## How the staffs of an attack go round the room's lights (`StaffPlant.rounds`), as a hand goes round a dial: after a cast
## or a few it goes on to the next light, burning or not. The lights count from the topmost, clockwise round their middle
## (`RoomLights.dial`). A light glows a few casts before its turn, so what comes is seen before it leaves.
## With `dug` they go round what the body itself dug instead (`AttackPlan.digs`: a spade's graves).

## The state a prop the body dug is in to have its turn: those in it are gone round instead of the lights, in the order
## they were dug, and each cast leaves from its middle. With none, nothing is cast, and what stands ends; one that leaves
## the state under a wind-up breaks it off. None: the lights.
@export var dug: StringName = &""
## One a player stands in, this near its middle (px), lies still and is left out: a whole ring let go under somebody's feet
## would hit with every shot at once.
@export_range(0.0, 100.0) var clear: float = 0.0
## By place in the attack's staffs (the last one's goes for any more): the light it begins at, and how many lights on
## it goes on after its `casts` (below 0: against the clock).
@export var begins: PackedInt32Array = PackedInt32Array([0])
@export var goes_on: PackedInt32Array = PackedInt32Array([1])
## By place: how many casts leave from each light.
@export var casts: PackedInt32Array = PackedInt32Array([1])
## The staffs, by place, that cast at the body's target; the others across, at the light opposite.
@export var at_target: PackedInt32Array = PackedInt32Array()
## By place: the cue at a light's wick `ahead` casts before its own (none: nothing shows).
@export var glows: Array[StringName] = []
@export_range(0, 6) var ahead: int = 2


## The light, from the topmost, that cast number `cast` (from 0) of staff number `number` leaves from.
func light_of(number: int, cast: int) -> int:
	return _of(begins, number) + _of(goes_on, number) * floori(float(cast) / _of(casts, number))


## Whether cast number `cast` of staff number `number` is the first from its light.
func is_first(number: int, cast: int) -> bool:
	return cast % _of(casts, number) == 0


func glow_of(number: int) -> StringName:
	return glows[mini(number, glows.size() - 1)] if not glows.is_empty() else &""


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if begins.is_empty() or goes_on.is_empty() or goes_on.has(0):
		found.append("begins %s, goes_on %s; a number a staff each, and goes_on never 0 (that one would stand still)." % [begins, goes_on])
	if casts.is_empty() or Array(casts).any(func(each: int) -> bool: return each < 1):
		found.append("casts %s; a number a staff, 1 or more." % casts)
	if dug != &"" and not glows.is_empty():
		found.append("it goes round what the body dug (dug), where nothing glows ahead: a wind-up's cue shows there.")
	return found


static func _of(list: PackedInt32Array, number: int) -> int:
	return list[mini(number, list.size() - 1)]

class_name PropDig
extends Resource
## A prop an attack puts into its room (`AttackPlan.digs`; docs/milestones/mini-bosses.md, the Spade's graves):
## which, how many of them may be there at once, and how much ground is left free round it. Flow finds the place
## and stands it (`prop_dig_requested`, `Diggings`); the body that asked keeps count of its own (`Digs`), and as
## it dies every one still there is filled in.

## The prop (its id). It comes in its first state, which warns of it.
@export var prop: StringName = &""
## The states in which it counts as there.
@export var counts: Array[StringName] = []
## The state each is set into as the body that dug it dies: one that leaves nothing in anybody's way.
@export var fills: StringName = &""
## The most there may be at once with one player, how many more for each player after the first, and the most
## with any number.
@export_range(1, 16) var most: int = 2
@export_range(0, 4) var per_player: int = 0
@export_range(1, 16) var most_of_all: int = 2
## How far from the body, toward its target, its place is looked for (px).
@export_range(0.0, 400.0) var ahead: float = 56.0
## How far off that line it is looked for, to one side and the other in turn (degrees): what stands on the line itself
## takes every shot its target fires at the body.
@export_range(0.0, 90.0) var aside: float = 0.0
## How far from there the nearest free place is looked for (px); none: nothing is dug.
@export_range(0.0, 400.0) var within: float = 240.0
## The gesture its body makes as it digs with no staff (`BodyGesture.cue`; none: the wind-up of any cast).
@export var wind_cue: StringName = &""
## The free ground kept all round what of it blocks (px): wide enough to walk, so none ever closes a way.
@export_range(24.0, 128.0) var ring: float = 32.0
## The free ground kept round its middle, where nothing of it blocks (px).
@export_range(0.0, 128.0) var mouth: float = 24.0


## How many may be there at once with `players` in play.
func most_with(players: int) -> int:
	return mini(most + per_player * (maxi(players, 1) - 1), most_of_all)


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if prop == &"" or fills == &"" or counts.is_empty():
		found.append("it names no prop, no state that counts or none that fills it in.")
	if counts.has(fills):
		found.append("it counts one that is filled in ('%s')." % fills)
	if most_of_all < most:
		found.append("most_of_all %d is under its most %d." % [most_of_all, most])
	return found


## What is wrong with it for the prop it names, `data` (null: there is none).
func prop_problems(data: PropBase) -> PackedStringArray:
	var found := PackedStringArray()
	if data == null or data.states == null:
		found.append("'%s' is no prop with states." % prop)
		return found
	for one: StringName in counts + ([fills] as Array[StringName]):
		if data.states.state_at(one) < 0:
			found.append("'%s' has no state '%s'." % [prop, one])
	var filled: int = data.states.state_at(fills)
	if filled >= 0 and data.states.list[filled].blocks:
		found.append("'%s' still blocks once it is filled in ('%s')." % [prop, fills])
	return found

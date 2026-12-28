class_name WanderRule
extends Resource
## Where an enemy that belongs to no place comes (`EnemyBase.wanders`; the Shepherd, the owner, 2026-12-28: "From
## biome 3 and up. A pact let's it spawn from biome 1 and allow more to spawn"): in an ordinary fight's room of any
## place of a run, from the `from_place`-th place entered on. As such a room is first entered Flow rolls whether one
## comes (`Wanderers`); it takes the place of ordinary foes worth as much, or comes on top of them (`on_top`). A pact may
## give an enemy another rule (`WanderEffect`).

## With so many players and more, `most_of_crowd` holds.
const CROWD: int = 3

## The first place it comes in, by the order a run's places are entered (0: the first).
@export_range(0, 16) var from_place: int = 0
## How likely one comes in a room, and, one having come, each further one.
@export_range(0.0, 1.0) var share: float = 0.25
@export_range(0.0, 1.0) var again: float = 0.0
## The most that come in one room, and with CROWD players or more (0: as many).
@export_range(1, 8) var most: int = 1
@export_range(0, 8) var most_of_crowd: int = 0
## It comes on top of the room's foes and takes nobody's place (a pact's, which makes a run harder).
@export var on_top: bool = false


## The most in a room with `players` in play.
func most_for(players: int) -> int:
	return maxi(most, most_of_crowd) if players >= CROWD else most


## What is wrong with it, one line each, named with `owner`.
func problems(owner: String) -> PackedStringArray:
	var out := PackedStringArray()
	if from_place < 0:
		out.append("%s wanders from place %d; the first is 0." % [owner, from_place])
	if not (share > 0.0 and share <= 1.0):
		out.append("%s wanders at a share of %s: above 0, at most 1." % [owner, share])
	if most < 1:
		out.append("%s wanders at most %d to a room: at least 1." % [owner, most])
	if (most > 1 or most_of_crowd > 1) and not (again > 0.0 and again <= 1.0):
		out.append("%s wanders by several, but never comes again (again %s)." % [owner, again])
	return out

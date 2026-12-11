class_name PuzzleRules
extends Resource
## How hard a puzzle room's puzzles are rolled (open-world OW6, docs/milestones/open-world.md; the
## owner, 2026-12-10: "They should at least require some logical thinking to solve"): the numbers each
## puzzle is rolled by, a sub-resource of a puzzle room's kind (`RoomKind.puzzle`). Flow's
## `PuzzleRooms` rolls each room's puzzle by them (purpose `puzzle`, keyed by the room, counted) and its
## solver keeps a roll only when it is solvable, needs at least the least moves here and is not solved
## at its start; after `tries` rolls it lays the hand-made puzzle instead. The board's size is the
## template's (its puzzle zone).

## The most a count here may be (the editor's ranges).
const MOST: int = 32

@export_group("Beam and mirrors")
## The mirrors on the way the beam must take from the crystal to the last target, at least and at most
## (each turns it a quarter).
@export_range(2, 32) var beam_bends_least: int = 5
@export_range(2, 32) var beam_bends_most: int = 7
## How many of the way's mirrors are fixed (they never turn: a given of the puzzle).
@export_range(0, 32) var beam_fixed: int = 1
## The targets every one of which must be lit at once.
@export_range(1, 8) var beam_targets: int = 3
## Turning mirrors off the way (they open ways that lead nowhere), and pillars that stop the beam.
@export_range(0, 32) var beam_decoys: int = 3
@export_range(0, 32) var beam_pillars: int = 3
## The fewest mirror turns that solve it, at least (its solver's count).
@export_range(1, 32) var beam_turns_least: int = 4

@export_group("Rune grid")
## The runes stepped on to make its goal from its start when it is rolled, at least and at most.
@export_range(1, 32) var rune_steps_least: int = 6
@export_range(1, 32) var rune_steps_most: int = 9
## The fewest steps that solve it, at least (its solver's count).
@export_range(1, 32) var rune_moves_least: int = 5

@export_group("Rolls")
## Rolls tried before the hand-made puzzle is laid.
@export_range(1, 256) var tries: int = 48


## What is wrong with the numbers (empty: nothing).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if beam_bends_least > beam_bends_most:
		found.append("beam_bends_least %d is over beam_bends_most %d." % [beam_bends_least, beam_bends_most])
	if beam_fixed >= beam_bends_least:
		found.append("beam_fixed %d leaves no mirror of the way to turn (beam_bends_least %d)." % [beam_fixed, beam_bends_least])
	if beam_turns_least > beam_bends_most - beam_fixed + beam_decoys:
		found.append("beam_turns_least %d is more turning mirrors than a board holds." % beam_turns_least)
	if rune_steps_least > rune_steps_most:
		found.append("rune_steps_least %d is over rune_steps_most %d." % [rune_steps_least, rune_steps_most])
	if rune_moves_least > rune_steps_most:
		found.append("rune_moves_least %d is over the steps rolled (rune_steps_most %d)." % [rune_moves_least, rune_steps_most])
	return found

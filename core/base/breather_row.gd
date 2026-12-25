class_name BreatherRow
extends Resource
## One row of a chamber level's that is no fight (docs/milestones/chamber-runs.md, "The map"): the row
## and the kinds of room that stand in it, in place of the level's kind table. A sub-resource of
## `ChamberRules.breather_rows`. The row holds a room a kind, each once, as many as the level's rows are
## wide (which of more kinds, by chance); a row naming one kind is one room, since a choice between two
## alike is none.

## The level's row (0: its first room; below 0 from the end, -1 the boss's, -2 the row before it).
@export var row: int = 0
## The kinds of its rooms (`RoomKind` ids), each once.
@export var kinds: Array[StringName] = []


## `of_kinds` in row `at`.
static func make(at: int, of_kinds: Array[StringName]) -> BreatherRow:
	var made := BreatherRow.new()
	made.row = at
	made.kinds = of_kinds
	return made

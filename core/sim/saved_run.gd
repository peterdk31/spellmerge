class_name SavedRun
extends RefCounted
## What a saved run shows before it goes on (run saves RS6, docs/milestones/run-saves.md): the save picker's card
## and the party screen. Flow fills it in from a checkpoint as it is asked (`saved_run_asked`), so whoever shows it
## knows nothing of the areas' records.

## Why this build cannot go on with it ("": it can). Until it is filled in, nobody has looked.
var problem: String = "nobody looked at it"
## The run's kind (content/runs).
var run_id: StringName = &""
## Where it goes on: its place by the name people see ("The Vaults"), and which room of the run that is.
var place: String = ""
var rooms: int = 0
## True for a world to walk about in, false for a run of chambers.
var is_world: bool = false
## By seat, its wizards as this build has them (null: none in this run).
var wizards: Array[KeptWizard] = [null, null, null, null]


## Where it goes on, in words: "The Vaults, room 7".
func where() -> String:
	return "%s, room %d" % [place, rooms]


## Its kind, in words.
func kind() -> String:
	return "World run" if is_world else "Chamber run"


## How many wizards it has.
func players() -> int:
	var count: int = 0
	for wizard: KeptWizard in wizards:
		count += 1 if wizard != null else 0
	return count

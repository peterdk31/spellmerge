extends RefCounted
## Reads the slots' saved runs (run saves, docs/milestones/run-saves.md): the run of a slot whole, or why there is
## none, and what it shows (`SavedRun`, which flow fills in: `saved_run_asked`). For the run keeper, the save picker
## and the main menu. It writes nothing but takes a file away whose run is over.

const EventsScript := preload("res://core/events/events.gd")

var events: EventsScript = null
var slots: SaveSlots = null
## Why the run read last cannot be read ("": it can, or there is none).
var problem: String = ""


func _init(bus: EventsScript = null, catalogue: SaveSlots = null) -> void:
	events = bus
	slots = catalogue


## The saved run of slot `of`, read whole, or null: none, one over already, or one this build cannot read
## (`problem` says why, and the file stays).
func read(of: int) -> RunCheckpoint:
	problem = ""
	if slots == null or not slots.is_used(of):
		return null
	var file: RunFile = slots.run_of(of)
	if not file.exists():
		return null
	var bytes: PackedByteArray = file.read()
	var made := RunCheckpoint.new()
	problem = file.problem if bytes.is_empty() else made.decode(bytes)
	if problem != "":
		return null
	var start: RunStart = RunStart.in_checkpoint(made)
	if start == null:
		problem = "a saved run with no start"
		return null
	if slots.open(of).is_run_counted(start.run_seed):
		file.delete()
		return null
	return made


## What the run of slot `of` shows: null with none; one that cannot go on has its `problem`.
func shown(of: int) -> SavedRun:
	var checkpoint: RunCheckpoint = read(of)
	if checkpoint != null:
		return look(checkpoint)
	if problem == "":
		return null
	var told := SavedRun.new()
	told.problem = problem
	return told


## What `checkpoint` shows, and whether it can go on (`SavedRun.problem`).
func look(checkpoint: RunCheckpoint) -> SavedRun:
	var told := SavedRun.new()
	if events != null and checkpoint != null:
		events.saved_run_asked.emit(checkpoint, told)
	return told

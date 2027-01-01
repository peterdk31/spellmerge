extends Node
## Keeps the run in play in its save slot (run saves RS5, docs/milestones/run-saves.md; the owner, 2026-12-30:
## "The game should save when entering a new room"): the view's half of a saved run, made by the save keeper
## (`save_keeper.gd`), which says which slot is in play (`play_in`).
##
## - **Written after the steps.** Flow tells the run as the party enters a new room (`run_checkpoint_told`), a
##   copy; here it becomes bytes a little each drawn frame (BUDGET), paused or not, and is written whole
##   (`RunFile`): a stop at any moment leaves the room before or this one. The main menu, another slot and the
##   game closing write at once what is under way.
## - **Told only to one who keeps it.** With no used slot in play nothing listens, so a benchmark, a test run or
##   a guest's game pays nothing for it. A replay played and one of the developer menu's
##   trial runs (`RunDefinition.trial`) are not kept. A dev run is (`dev_run_marked`), and it goes on as one.
## - **Never over a newer version's** (a tab or a game left open through an update): what the slot holds then stays,
##   the run in play is not saved, and that is said once (`refused_newer`). Any other file this build cannot read
##   stays too, until a new run's first save takes its place.
## - **Gone with the run's end** (`forget`): won, lost or given up. A saved run whose end was counted already (a
##   stop between the two) is none (`saved`).

const EventsScript := preload("res://core/events/events.gd")
const SavedRunsScript := preload("res://hud/panels/saved_runs.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const FramesScript := preload("res://core/sim/frames.gd")

## How the run in play stands with its slot (`standing`): not one to keep, not saved yet (its first room), saved, or
## its last save went wrong, or a newer version's is in the slot.
enum Standing { NONE, NOT_YET, SAVED, FAILED, NEWER }

## The slot holds a newer version's run, so this one is not saved. Once for a slot in play.
signal refused_newer()
## The run as it is now is on its way to the slot's file, and it is in it.
signal taken()
signal kept()

const RUNS: StringName = &"runs"
## Microseconds a drawn frame gives to a save's bytes (at least one piece is made).
const BUDGET: int = 1000

var events: EventsScript = null
var frames: FramesScript = null
var slots: SaveSlots = null
## The slot in play (SaveSlots.NONE: none, or an unused one).
var slot: int = SaveSlots.NONE
var registry: RegistryScript = null
## True while a trial run is played: none to keep.
var trial: bool = false
## The run being made into bytes (null: none), and why the last one was not kept ("").
var problem: String = ""
## Whether the slot held one as it came into play, for the pause menu's words.
var _holds_newer_now: bool = false
## True once the slot was found to hold a newer version's run.
var _found_newer: bool = false
var _writing: RunCheckpoint = null
## The seed of the run the slot's file holds (0: not known, none), and of the one under way.
var _kept_seed: int = 0
var _writing_seed: int = 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func bind(bus: EventsScript, frames_service: FramesScript, catalogue: SaveSlots, content: RegistryScript = null) -> void:
	events = bus
	registry = content
	frames = frames_service
	slots = catalogue
	if events == null:
		return
	ViewLater.hear(events.run_checkpoint_chosen, _on_run_checkpoint_chosen)
	ViewLater.hear(events.run_begun, _on_run_begun)
	ViewLater.hear(events.run_restored, func(run_id: StringName, _room_id: StringName) -> void: _on_run_begun(run_id, 0))
	ViewLater.hear(events.hub_changed, _on_hub_changed)


## The slot in play is `chosen` from now on (NONE: none): what is under way goes to the one before.
func play_in(chosen: int) -> void:
	flush()
	slot = chosen if slots != null and slots.is_used(chosen) else SaveSlots.NONE
	trial = false
	problem = ""
	_found_newer = false
	_holds_newer_now = false
	_kept_seed = 0
	if events == null:
		return
	if slot == SaveSlots.NONE:
		ViewLater.unhear(events.run_checkpoint_told, _on_run_checkpoint_told)
	else:
		ViewLater.hear(events.run_checkpoint_told, _on_run_checkpoint_told)
		_holds_newer_now = _holds_newer()


## The saved run of slot `of`, read whole, or null: none, one over already, or one this build cannot read
## (`problem` says why, and the file stays).
func saved(of: int) -> RunCheckpoint:
	var reader := SavedRunsScript.new(events, slots)
	var read: RunCheckpoint = reader.read(of)
	problem = reader.problem
	return read


## The run of seed `run_seed` is over: its saved one goes. Another run's stays.
func forget(run_seed: int) -> void:
	if _writing != null and _writing_seed == run_seed:
		_writing = null
	if run_seed != _kept_seed:
		return
	_kept_seed = 0
	if slots != null and slot != SaveSlots.NONE and not _holds_newer() and not slots.run_of(slot).delete():
		push_warning("RunKeeper: the saved run of a run that is over cannot be taken away")


## How the run in play stands with its slot, for the pause menu's words.
func standing() -> Standing:
	if slot == SaveSlots.NONE or trial or (frames != null and frames.is_playing()):
		return Standing.NONE
	if _found_newer or _holds_newer_now:
		return Standing.NEWER
	if problem != "":
		return Standing.FAILED
	return Standing.SAVED if _writing != null or _kept_seed != 0 else Standing.NOT_YET


## True when the slot's file holds the run in play, as it was at its last new room.
func is_kept() -> bool:
	return _kept_seed != 0


## True while a run is being made into bytes.
func is_writing() -> bool:
	return _writing != null


func _process(_delta: float) -> void:
	if _writing == null:
		return
	var from: int = Time.get_ticks_usec()
	while _writing.encode_next():
		if Time.get_ticks_usec() - from >= BUDGET:
			return
	# The file in a frame of its own, but for the smallest.
	if Time.get_ticks_usec() - from < BUDGET:
		flush()


## Write what is under way, at once.
func flush() -> void:
	if _writing == null:
		return
	var checkpoint: RunCheckpoint = _writing
	_writing = null
	var bytes: PackedByteArray = checkpoint.encode()
	problem = checkpoint.problem
	if problem == "" and not slots.is_used(slot):
		problem = "its slot is gone"
	elif problem == "" and _holds_newer():
		problem = "a newer version of the game saved there"
		if not _found_newer:
			_found_newer = true
			refused_newer.emit()
	elif problem == "" and not slots.run_of(slot).write(bytes):
		problem = "it cannot be written"
	if problem == "":
		_holds_newer_now = false
		_kept_seed = _writing_seed
		kept.emit()
	else:
		push_warning("RunKeeper: the run is not saved: %s" % problem)


## Whether a later version of the game wrote the slot's run.
func _holds_newer() -> bool:
	var file: RunFile = slots.run_of(slot)
	var bytes: PackedByteArray = file.read()
	return file.is_newer or (not bytes.is_empty() and RunCheckpoint.is_newer(bytes))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		flush()


func _on_run_checkpoint_told(checkpoint: RunCheckpoint) -> void:
	if trial or (frames != null and frames.is_playing()):
		return
	_writing = checkpoint
	_writing_seed = _seed_of(checkpoint)
	taken.emit()


## A saved run goes on: the slot's file is its.
func _on_run_checkpoint_chosen(checkpoint: RunCheckpoint) -> void:
	_kept_seed = _seed_of(checkpoint)


func _on_run_begun(run_id: StringName, _players: int) -> void:
	var run := registry.get_resource(RUNS, run_id) as RunDefinition if registry != null else null
	trial = run != null and run.trial


func _on_hub_changed(in_hub: bool) -> void:
	if in_hub:
		trial = false
		problem = ""


static func _seed_of(checkpoint: RunCheckpoint) -> int:
	var start: RunStart = RunStart.in_checkpoint(checkpoint)
	return start.run_seed if start != null else 0

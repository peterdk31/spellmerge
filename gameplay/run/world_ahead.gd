class_name WorldAhead
extends RefCounted
## The next run's world made ahead (open-world, the third place): while the party rises from the hub
## (`run_foreseen`, Flow's departure), a worker thread makes the world the run will ask for, so its start,
## which stands still under the loading screen, waits only for what is left of it.
##
## It changes no result: a world is a pure function of what it is made from (`WorldGenerator.generate`),
## and it is taken only for a run of the very same (`take`: the run's id, seed, players, unlocks and
## meta); for any other, or where none was made ahead, Run makes it at the run's start as ever. So every
## machine, replay and snapshot plays the same world, made ahead there or not.
##
## The thread writes nothing but its own world, and reads what nobody changes meanwhile: the rules, the
## content and the templates' shapes (gathered on the caller's thread), and a sim of its own (`SimApart`).
##
## One world at a time: a second one asked for while the first is still being made is not made ahead.

const DERIVED: Array[StringName] = [&"_task", &"_made", &"_run_id", &"_players", &"_sim"]

## The job's task on the engine's worker threads (-1: none), and the world it made.
var _task: int = -1
var _made: WorldMap = null
## What it is made from: the run, its players, and a sim of its seed, unlocks and meta.
var _run_id: StringName = &""
var _players: int = 0
var _sim: SimApart = null


## Whether this machine makes worlds ahead: a build with threads and a core to spare (the web's cores are
## not known, so one with threads does).
static func can() -> bool:
	return OS.has_feature("threads") and (OS.has_feature("web") or OS.get_processor_count() > 1)


## Make the world of run `run_id` for `players` players, of `played`, `content` and `shapes` by the chance
## of `sim` (its own from now on), beside the game. False when it is not made ahead (`can`, or one is
## still being made).
func begin(run_id: StringName, played: RunDefinition, content: RunContent, shapes: Dictionary, sim: SimApart, players: int) -> bool:
	if not can() or (_task >= 0 and not WorkerThreadPool.is_task_completed(_task)):
		return false
	forget()
	_run_id = run_id
	_players = players
	_sim = sim
	# The one table the generators read that is filled as it is first asked for: on this thread, here.
	Carriers.exists(&"")
	_task = WorkerThreadPool.add_task(_make.bind(played, content, shapes, sim, players), true, "The next run's world")
	return true


func _make(played: RunDefinition, content: RunContent, shapes: Dictionary, sim: SimApart, players: int) -> void:
	_made = WorldGenerator.generate(played, content, shapes, sim, players)


## The world made ahead for run `run_id` of `sim` (its seed, unlocks and meta) for `players` players,
## waited for if it is still being made; null when none was made of the same. Nothing is kept after it.
func take(run_id: StringName, sim: Sim, players: int) -> WorldMap:
	var same: bool = _task >= 0 and run_id == _run_id and players == _players and sim.run_seed == _sim.run_seed and sim.unlocks.equals(_sim.unlocks) and sim.meta.equals(_sim.meta)
	if not same:
		return null
	_wait()
	var made: WorldMap = _made
	forget()
	return made


## True while a world is made or being made for a run that has not begun (tests).
func is_kept() -> bool:
	return _task >= 0


## Waits for a world still being made, and lets it go.
func forget() -> void:
	_wait()
	_made = null
	_sim = null


func _wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

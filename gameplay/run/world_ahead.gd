class_name WorldAhead
extends RefCounted
## The next run's world made ahead (open-world, the third place): from the moment the hub stands a worker
## thread makes the world the run will ask for, so its start, which stands still under the loading
## screen, finds it made. Told anew whenever what the run will be changes, and as the party departs
## (`run_foreseen`, Flow's; the hub's meta, Progression's: gameplay/run/run.gd).
##
## It changes no result: a world is a pure function of what it is made from (`WorldGenerator.generate`, `ChamberGenerator.generate`),
## and it is taken only for a run of the very same (`take`, `Job.is_for`: the run's id, seed, players,
## unlocks and meta); for any other, or where none was made ahead, Run makes it at the run's start as
## ever. So every machine, replay and snapshot plays the same world, made ahead there or not.
##
## The thread writes nothing but its own world, and reads what nobody changes meanwhile: the rules, the
## content and the templates' shapes (gathered on the caller's thread), and a sim of its own (`SimApart`).
##
## **One worker at the most** (gameplay/feel/feel_jobs.gd, "Who may take a worker"): a world told while
## another is being made takes its place on the same worker, which gives the old one up at its next try
## (`SimApart.give_up`) and goes on to the new one.

const DERIVED: Array[StringName] = [&"_task", &"_job", &"_next", &"_working", &"_lock"]


## A run's map to make: what it is made from (its sim: the seed, unlocks and meta), and the world made, or a chamber
## run's one map (docs/milestones/chamber-runs.md).
class Job:
	extends RefCounted
	const DERIVED: Array[StringName] = [&"run_id", &"played", &"content", &"shapes", &"sim", &"players", &"world", &"chambers"]

	var run_id: StringName = &""
	var played: RunDefinition = null
	var content: RunContent = null
	var shapes: Dictionary = {}
	var sim: SimApart = null
	var players: int = 0
	var world: WorldMap = null
	var chambers: ChamberMap = null

	## Whether a run `id` of `of`'s seed, unlocks and meta for `count` players is what this one is made for.
	func is_for(id: StringName, of: Sim, count: int) -> bool:
		return id == run_id and count == players and of.run_seed == sim.run_seed and of.unlocks.equals(sim.unlocks) and of.meta.equals(sim.meta)

	func make() -> void:
		if played.is_chambers():
			chambers = ChamberGenerator.generate(played, content, shapes, sim, players)
		else:
			world = WorldGenerator.generate(played, content, shapes, sim, players)


## The worker's task (-1: none), and the world told last (null: none).
var _task: int = -1
var _job: Job = null
## Shared with the worker, under `_lock`: the job it takes next, and whether it still looks for one.
var _next: Job = null
var _working: bool = false
var _lock: Mutex = Mutex.new()


## Whether this machine makes worlds ahead: a build with threads and a core to spare (the web's cores are
## not known, so one with threads does).
static func can() -> bool:
	return OS.has_feature("threads") and (OS.has_feature("web") or OS.get_processor_count() > 1)


## Whether the world of run `run_id` of `sim` for `players` players is made or being made.
func holds(run_id: StringName, sim: Sim, players: int) -> bool:
	return _job != null and _job.is_for(run_id, sim, players)


## Make the world of run `run_id` for `players` players, of `played`, `content` and `shapes` by the chance
## of `sim` (its own from now on), beside the game, in place of any told before. False when this machine
## makes none (`can`).
func begin(run_id: StringName, played: RunDefinition, content: RunContent, shapes: Dictionary, sim: SimApart, players: int) -> bool:
	if not can():
		return false
	give_up()
	_job = Job.new()
	_job.run_id = run_id
	_job.played = played
	_job.content = content
	_job.shapes = shapes
	_job.sim = sim
	_job.players = players
	# The one table the generators read that is filled as it is first asked for: on this thread, here.
	Carriers.exists(&"")
	_lock.lock()
	_next = _job
	var idle: bool = not _working
	_working = true
	_lock.unlock()
	if idle:
		# The task before, if any, is past its last job: closed at once.
		_close()
		_task = WorkerThreadPool.add_task(_work, true, "The next run's world")
	return true


## The worker: job after job until none waits.
func _work() -> void:
	while true:
		_lock.lock()
		var job: Job = _next
		_next = null
		_working = job != null
		_lock.unlock()
		if job == null:
			return
		job.make()


## The job done ahead for run `run_id` of `sim` (its seed, unlocks and meta) for `players` players, its `world` or
## `chambers` made, waited for if it is still being made; null when none was made of the same. Nothing is kept after it.
func take(run_id: StringName, sim: Sim, players: int) -> Job:
	if not holds(run_id, sim, players):
		return null
	_close()
	var done: Job = _job
	_job = null
	return done


## True while a world is made or being made for a run that has not begun (tests).
func is_kept() -> bool:
	return _job != null


## The world told last is wanted no more: not begun it never is, and one being made stops at its next
## try. Waits for nothing.
func give_up() -> void:
	if _job == null:
		return
	_job.sim.give_up()
	_job = null
	_lock.lock()
	_next = null
	_lock.unlock()


## Given up, and the worker waited for (at most to the end of the try it is in).
func forget() -> void:
	give_up()
	_close()


func _close() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

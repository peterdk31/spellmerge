extends RefCounted
## Feel's per-frame work on independent pieces, on the engine's worker threads on the desktop (the
## owner's decision of 2026-11-22, "the per-frame effects on worker threads"): a room's mist parted,
## a view's part of the light grid lit. One place knows threads; an
## effect hands it a job, a Callable taking a piece's number, and how many pieces there are.
##
## - **The rules a job keeps:** a piece writes only what is its own (its room's arrays, its view's
##   cells) and reads what no piece writes; it touches no node, no scene tree, no RenderingServer and
##   no resource another piece holds; it allocates nothing. Whatever is handed to the GPU is handed
##   after the join, on the main thread, in the pieces' order. So what is drawn is the same on one
##   thread or many, and does not hang on the threads' timing (`test_feel_jobs.gd` compares the
##   threaded effects' arrays byte for byte; the play frames' `--shots` with and without
##   `--one-thread` compare whole frames pixel for pixel). But for the spells' light (`start`, glow_field.gd): no
##   frame waits for it, so a late one is drawn a frame or more behind.
## - **How:** `run(job, count)` hands pieces 1 to count - 1 to `WorkerThreadPool` as one group task,
##   runs piece 0 on the calling thread meanwhile, and returns once every piece is done: nothing
##   waits longer than it did on one thread. One group at a time (a job may not run another).
## - **One thread:** with `threaded` off every piece runs in order on the calling thread, as in a
##   build without threads (`OS.has_feature("threads")` false) and on a machine of fewer than
##   CORES_FOR_THREADS cores; `Feel.set_effect_threads`
##   switches it, and benchmarks and tests run both ways. It is this machine's, never a run's: it
##   changes no result.
## - **The web** is threaded (the owner's decision of 2026-11-28, #998: the engine's pool there has 4
##   workers, `threads/godot_pool_size`), so its pieces run on them too (perf plan F5, measured in
##   headless Chromium: Feel's step 0.24 to 0.29 ms lower a frame in each of three paired runs of the
##   web stress scene, the tick and the frame the same within their noise). The engine's web build
##   says at most 2 cores whatever the machine has (its `navigator.hardwareConcurrency` capped), so
##   the web takes its threads without the cores' rule: under it no web build ever ran a piece on a
##   worker, and every mirrored room's ground was drawn on the game's thread as the room came in
##   (50 to 130 ms a fight room in headless Chromium; the room-load hitches task of 2026-12-14).
## - **A job beside the frames** (`start_beside`, `is_done`, `wait`; the crossing task of 2026-12-11):
##   one long job that is no frame's piece (a piece's ground drawn ahead, `ground/ground_drawings.gd`)
##   runs on a worker thread while the frames go on, under the same rules (it writes only its own
##   result, touches no node, tree, texture or RenderingServer). Only where pieces run on threads by
##   default (`default_threaded`): elsewhere none is started and its caller does the work when it is
##   needed, as before.
## - **Who may take a worker** (measured on Godot 4.7.2, 2026-12-26; `test_feel_jobs.gd` holds it). A task of
##   high priority takes any worker, and with all of them at such tasks a frame's group waits for one: 200 ms
##   a frame with six 200 ms tasks kept going on the web. Tasks of low priority run on a third of the workers
##   (one of the web's four), the engine's own loading among them, so whoever waits for one waits for all
##   before it. So the game starts two of high priority, one of each at a time: the next run's world
##   (gameplay/run/world_ahead.gd) and `start`'s, which is short: one task does all that is started, one after another,
##   and who waits for one not begun yet does it itself, so none waits behind another's. With the low ones that is three workers of
##   four, and the fourth is the groups'. Another long job is a `start_beside`. And no task waits for a group:
##   four that do wait for ever.
## - **Measuring on the web:** never `print` in a job. A worker's line waits for the main thread, and holds the
##   worker until then.
## View only: nothing here touches the simulation.

## The fewest cores on which Feel's pieces run on the worker threads by default (`threads_by_default`).
const CORES_FOR_THREADS: int = 4

## Whether pieces run on the worker threads (false: all on the calling thread). The default is the
## build's: threads where the engine has them (the desktop and the threaded web).
var threaded: bool = default_threaded()
## Groups run on the threads and pieces run in all since made (for tests and benchmarks).
var groups: int = 0
var pieces: int = 0

## The job of the group running now, and the Callable the pool runs (made once: no allocation a frame).
var _job: Callable = Callable()
var _offset_job: Callable = Callable()

## The jobs begun and not taken up yet, first come first, whether a worker is at them, and its task (-1: none).
var _line: Array[InFrame] = []
var _at_line: bool = false
var _line_task: int = -1
var _lock: Mutex = Mutex.new()


## One piece of work done beside the frame's other, frame after frame: made once by who has it, begun with `start`.
class InFrame:
	extends RefCounted
	var _work: Callable
	## Where it is begun (null: it is not).
	var _jobs: RefCounted = null
	var _begun: bool = false
	var _over: bool = false
	var _done: Semaphore = Semaphore.new()

	func _init(work: Callable) -> void:
		_work = work

	## Whether nothing of it is still to be done.
	func is_done() -> bool:
		return _jobs == null or _over

	## Done as this returns: one no worker has taken up yet is done here, on the calling thread.
	func wait() -> void:
		_end(true)

	## Begun no more, as who has it goes: under way it is waited for, else it is not done.
	func let_go() -> void:
		_end(false)

	func _end(work: bool) -> void:
		if _jobs == null:
			return
		var lock: Mutex = _jobs.get("_lock")
		lock.lock()
		var here: bool = not _begun
		if here:
			(_jobs.get("_line") as Array).erase(self)
		lock.unlock()
		if not here:
			_done.wait()
		elif work:
			_work.call()
		_over = false
		_jobs = null


func _init() -> void:
	_offset_job = _run_offset


## Whether this build runs Feel's pieces on threads by default (`threads_by_default` on this machine).
static func default_threaded() -> bool:
	return threads_by_default(OS.has_feature("threads"), OS.get_processor_count(), OS.has_feature("web"))


## Whether a build with threads (`has_threads`: the engine has them, the web's among them) on a machine
## of `cores` cores runs Feel's pieces on them by default: with CORES_FOR_THREADS or more (the owner's
## answer on #917, 2026-11-22: on fewer, the workers take the cores the rest of the frame needs). On the
## `web` the cores are not known (the engine says at most 2: the class doc, "The web"), so a web build
## with threads runs them there (#998).
static func threads_by_default(has_threads: bool, cores: int, web: bool = false) -> bool:
	return has_threads and (web or cores >= CORES_FOR_THREADS)


## `job` started on a worker thread beside the frames (the class doc); its task, or -1 where none
## may be started (`default_threaded` false): the caller does the work itself.
static func start_beside(job: Callable) -> int:
	if not default_threaded():
		return -1
	return WorkerThreadPool.add_task(job, false, "Feel beside the frames")


## `job` begun on a worker thread while the calling thread goes on with the frame's other work (the spells' light on its
## grid, glow_field.gd; the long shades, shade_field.gd), after those begun before it, or `next` of all (this frame waits
## for it, not for the others'); whether it was: with `threaded` off the caller does the work itself. The class doc's rules hold for it, and it goes before the jobs beside the frames.
func start(job: InFrame, next: bool = false) -> bool:
	if not threaded:
		return false
	job.wait()
	job._jobs = self
	job._begun = false
	_lock.lock()
	if next:
		_line.push_front(job)
	else:
		_line.append(job)
	var idle: bool = not _at_line
	_at_line = true
	_lock.unlock()
	if idle:
		wait(_line_task)
		_line_task = WorkerThreadPool.add_task(_do_line, true, "Feel in the frame")
	return true


## The jobs of the line, one after another, till there is none (on a worker).
func _do_line() -> void:
	while true:
		_lock.lock()
		var job: InFrame = _line.pop_front() if not _line.is_empty() else null
		if job != null:
			job._begun = true
		else:
			_at_line = false
		_lock.unlock()
		if job == null:
			return
		job._work.call()
		job._over = true
		job._done.post()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		wait(_line_task)


## True when the job beside the frames `task` is done (a task of -1 never started: done).
static func is_done(task: int) -> bool:
	return task < 0 or WorkerThreadPool.is_task_completed(task)


## The calling thread waits until the job beside the frames `task` is done, and the task is let go
## (every started task is waited for once).
static func wait(task: int) -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)


## Run `job` (taking a piece's number, 0 to `count` - 1) on every piece, on the threads while
## `threaded` (piece 0 on the calling thread), and return when all are done.
func run(job: Callable, count: int) -> void:
	if count <= 0:
		return
	if _job.is_valid():
		# Called from a piece (not done today): in turn on its thread, writing nothing here.
		for piece in count:
			job.call(piece)
		return
	pieces += count
	if not threaded or count == 1:
		for piece in count:
			job.call(piece)
		return
	_job = job
	groups += 1
	var group: int = WorkerThreadPool.add_group_task(_offset_job, count - 1, -1, true)
	job.call(0)
	WorkerThreadPool.wait_for_group_task_completion(group)
	_job = Callable()


## The pool's piece `index` is the job's piece `index` + 1 (piece 0 runs on the caller).
func _run_offset(index: int) -> void:
	_job.call(index + 1)

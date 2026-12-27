class_name TickThread
extends RefCounted
## The tick's own thread and the one wait (perf plan T4-11c, docs/milestones/perf-t4-11.md): what
## the Tick hands its steps to, and the only way the main thread waits for them. Not used in a
## build without threads (`available`); on the web its start is bounded ("The web" below). Made by the Tick's threaded mode (T4-11j: the machine's "Simulation thread"
## setting, `SimThreadSetting`, on by default since 2026-12-14; the steps run while the main thread draws) and its waited mode (`Tick.waited`, a test's: the main thread waits meanwhile).
##
##     var thread := TickThread.new()
##     thread.start()                 # made once, parked on a semaphore
##     thread.hand(steps)             # the steps are open: the tick's thread runs them
##     thread.wait()                  # the one wait: until they are done (true), or lost (false)
##     thread.end()                   # the thread ended and joined
##
## **The one wait** (`wait`) parks the main thread until the steps are done, and meanwhile does
## what the tick's thread asks of it, the tick's thread parked for exactly that long: so the two
## never wait on each other, and never work at once on what the other holds.
## - `ask_main(work)`, from the tick's thread: the main thread calls `work` inside its wait and
##   hands back what it returns. `TreeLater.on_main` is its caller: a world swapped in a step.
## - `park(work)`, a test's hook: the same hand-over, to act on the main thread while the steps
##   are open (a step calls it; nothing in the game does).
## Called on any other thread (the main thread among them, so on one thread), both call `work` at
## once.
##
## **Work in slices** (2026-12-27: a run's start on the web stood still for 5 s): asked work that is not
## done answers MORE and is called again. The one wait goes round until it is done, unless its caller
## may leave between two slices (`wait(true)`, the Tick's in a physics step): then it returns with the
## asker still parked (`is_half_done`), the main thread draws a frame, and the next wait goes on. To the
## tick's thread it is one answer either way, so the steps compute the same.
##
## **"Is the caller the tick's thread, in its steps?"** is `TickThread.in_steps()`: true only on a
## tick's thread, from `hand` to the steps' end (on that thread only; never on the main thread,
## whatever it does for the asker meanwhile). The steps' flags are told
## whose they are by the Tick, at the hand-over (`Tick.run`, `id`; perf plan T4-11d: each flag
## holds for that thread alone, and the hot paths ask a member of their own, not this).
##
## **The engine's checks** (`checked`). Godot refuses, with an error, a call of a node in the tree
## made from another thread than the main one: the call is not made (an event of the bus, a Node,
## is not sent; a place read answers zero). That is what must hold while the main thread draws
## beside the steps (the threaded mode, T4-11j), so it is the default. The waited mode turns it off for the tick's
## thread (`Thread.set_thread_safety_checks_enabled`, the tick's thread's own word): the main thread
## is parked for the whole of the steps there, so a node's call is as safe as on one thread, and
## the game computes the same. Never to be off while the main thread works meanwhile: that is its
## caller's to keep (the Tick sets it for its waited mode alone).
##
## **The web** (the owner, 2026-12-03: "allow me to test the thread in a browser"; perf-t4-11.md
## section 4, "Web spike"): the web build's threads are a fixed pool of workers made before the
## game starts (`threads/emscripten_pool_size`, sized for this thread: native/README.md, "How
## many"), and a thread asked for past them starts only once the main thread returns to the
## browser, so a start that waited for it would never end. There `start` waits a bounded time for
## the thread to say it runs (`bounded`, `_started_in_time`): one that has not by then is left to
## end itself once it starts, never joined, and `start` says false (the Tick then plays on one
## thread for the session, with a warning). Nothing waits for the thread before it has said it runs.
##
## **No real time here** but that bounded start. A wait is a semaphore's; nothing reads a clock. A
## wait that must end (a test's, with a watchdog: tests/support/watchdog.gd) is ended from a third thread by `give_up`,
## and `wait` then returns false, now and ever after: the steps are lost, the thread is left behind
## (not joined while it hangs), and this object hands nothing more.
##
## **Its owner ends it** (`end`: the Tick's, as it leaves the tree or is freed). A started thread
## runs on this object, so the object is kept (`_kept`) until `end` has joined it, whoever lets go
## of it: a thread never ended is a leak, never a crash.

## What asked work answers that is not done yet (the class doc, "Work in slices").
const MORE: StringName = &"tick_thread_more"
## No thread's id.
const NO_THREAD: int = -1
## The bounded start (`_started_in_time`): this many looks, a millisecond apart.
const START_TRIES: int = 500
## The tick's thread's id while its steps are open (`OS.get_thread_caller_id`), else NO_THREAD: read
## by any thread, written only at a hand-over's two ends (the main thread's, the tick's parked).
static var _open_id: int = NO_THREAD
## The thread whose steps are open, for `ask_main` and `park` asked without one in hand.
static var _open: TickThread = null
## Every started thread's object until `end` joins it: its thread runs on it.
static var _kept: Array[TickThread] = []

## The engine's checks of a node's calls on the tick's thread (the class doc, "The engine's
## checks"): on, but in the waited mode. Taken by the tick's thread at each hand-over.
var checked: bool = true

## Hand-overs made since the thread started, and what the main thread was asked inside its waits
## (tests and measurements read them).
var handed: int = 0
var asked: int = 0

var _thread: Thread = null
## The tick's thread parks on `_go`; the main thread waits on `_back`.
var _go: Semaphore = Semaphore.new()
var _back: Semaphore = Semaphore.new()
## Guards the words the two threads (and a watchdog's) pass: written under it, read under it.
var _lock: Mutex = Mutex.new()
## The tick's thread's own id, told by it as it starts.
var _id: int = NO_THREAD
## The steps in hand (the tick's thread calls it once).
var _steps: Callable = Callable()
## What the tick's thread asks of the main thread now, and its answer.
var _asking: bool = false
var _wanted: Callable = Callable()
var _answer: Variant = null
var _steps_open: bool = false
var _steps_done: bool = false
var _ending: bool = false
var _lost: bool = false
## True while the main thread is inside `wait` (the one wait, serving what the tick's thread asks
## meanwhile): what is asked there must not wait again (`is_waiting`).
var _waiting: bool = false
## True while asked work is under way, a slice or more of it done, and the asker parked.
var _half_done: bool = false
## Whether `start` waits only a bounded time for the thread (the class doc, "The web"): the web's;
## a test sets it to try the give-up on the desktop.
var bounded: bool = OS.has_feature("web")
## A test's stand-in for a thread past the browser's pool: the thread, once running, does not say
## so until `release_start` (set before `start`).
var hold_start: bool = false
var _held: Semaphore = Semaphore.new()
## True when the bounded start gave up on the thread (`_started_in_time`).
var _late: bool = false


## Whether this build may run the tick on a thread of its own: any build with threads, the web's
## too (the owner, 2026-12-03; its start is bounded there: the class doc, "The web").
static func available() -> bool:
	return OS.has_feature("threads")


## True when the caller is a tick's thread in its steps.
static func in_steps() -> bool:
	return _open_id != NO_THREAD and OS.get_thread_caller_id() == _open_id


## True while a tick's thread has steps open (from `hand` to the wait that saw them done), whoever
## asks: what R2's check asks first (`SimDoors.called`).
static func steps_open() -> bool:
	return _open_id != NO_THREAD


## Calls `work` on the main thread and returns what it returns: asked by a tick's thread in its
## steps, the main thread does it inside its wait while the asker is parked; asked anywhere else,
## at once.
static func ask_main(work: Callable) -> Variant:
	# Read once: a wait given up meanwhile (a watchdog's) lets go of it.
	var open: TickThread = _open
	if open == null or not in_steps():
		return work.call()
	return open._ask(work)


## Gives up the wait of whichever thread has steps open (`give_up`), if any: for a watchdog that
## cannot know the thread (a game's Tick makes its own at its first waited tick). Any thread's.
static func give_up_open() -> void:
	var open: TickThread = _open
	if open != null:
		open.give_up()


## A test's hook: a step calls it, and `work` runs on the main thread while the steps are open
## (the step parked meanwhile). On one thread, at once.
static func park(work: Callable) -> void:
	ask_main(work)


## Makes the thread (once) and parks it. False where it cannot be made (`available`, or the
## engine's refusal): the caller stays on one thread.
func start() -> bool:
	if _thread != null:
		return not _lost
	if not available() or _lost:
		return false
	# Started again after an `end`: as new.
	_ending = false
	_steps_open = false
	_steps_done = false
	var made := Thread.new()
	if made.start(_run) != OK:
		return false
	_thread = made
	_kept.append(self)
	# It tells its id first, so `in_steps` never compares with one not yet known.
	if bounded:
		return _started_in_time()
	_back.wait()
	return true


## The bounded start (the class doc, "The web"): true once the thread has told its id, within
## START_TRIES milliseconds. Else it is lost and told to end as soon as it starts (it starts
## once the main thread returns to the browser, and ends at once), and `start` says false: a start
## slower than the bound reads as no free worker. The object stays in `_kept`, never joined (`end`
## joins it only once it has ended): one thread object a process, the spike's price.
func _started_in_time() -> bool:
	for i in START_TRIES:
		if _back.try_wait():
			return true
		OS.delay_usec(1000)
	_lock.lock()
	_lost = true
	_ending = true
	_lock.unlock()
	_late = true
	_go.post()
	return false


## A test's: the held thread (`hold_start`) says it runs, as a late worker of the browser's would.
func release_start() -> void:
	_held.post()


## True once the bounded start gave up on the thread (`_started_in_time`): the game on one thread.
func is_late() -> bool:
	return _late


## True while the thread made by `start` is running (a late one too, once it starts): a test's.
func is_alive() -> bool:
	return _thread != null and _thread.is_alive()


## True once the thread made by `start` has been joined (`end`), or none was made.
func is_joined() -> bool:
	return _thread == null


## The thread's id (`OS.get_thread_caller_id` as it reads it), or NO_THREAD before `start`: whose
## the steps' flags are while it runs them (`Tick.run`, perf plan T4-11d).
func id() -> int:
	return _id


## True while the thread is there to be handed steps.
func is_started() -> bool:
	return _thread != null and not _lost


## True from `hand` until the wait that saw the steps done.
func is_open() -> bool:
	return _steps_open


## True while the main thread is inside `wait`: work it does there for the tick's thread (an
## `on_main`'s) must never wait for these steps itself (the Tick's `settle` asks this first).
func is_waiting() -> bool:
	return _waiting


## Hands `steps` to the tick's thread, which runs them now: the steps are open until `wait` says
## they are done. The main thread's, with no steps open.
func hand(steps: Callable) -> void:
	if not is_started() or _steps_open:
		push_error("TickThread: steps handed with no thread started, or while steps are open (core/sim/tick_thread.gd)")
		return
	_steps = steps
	_steps_open = true
	_steps_done = false
	handed += 1
	_open = self
	_open_id = _id
	# The doors are watched while the steps are open (R2's check, core/sim/sim_doors.gd).
	SimDoors.watch(true)
	_go.post()


## The one wait (the main thread's): until the steps in hand are done, doing meanwhile what the
## tick's thread asks (`ask_main`, `park`). True once they are done (at once with none open);
## false when the wait was given up (`give_up`): the steps are lost. With `may_leave` it returns false
## after one slice of asked work that is not done too (`is_half_done`): wait again for the rest.
func wait(may_leave: bool = false) -> bool:
	_waiting = true
	var done: bool = _wait_done(may_leave)
	_waiting = false
	return done


## True between two slices of asked work (`wait`'s `may_leave`): the asker is parked till it is done.
func is_half_done() -> bool:
	return _half_done


func _wait_done(may_leave: bool) -> bool:
	while _steps_open:
		# Asked before the wait too: a wait given up stays given up (its post was taken once).
		if is_lost():
			_forget()
			return false
		if not _half_done:
			_back.wait()
		_lock.lock()
		var lost: bool = _lost
		var done: bool = _steps_done
		var asking: bool = _asking
		var wanted: Callable = _wanted
		_lock.unlock()
		if lost:
			_forget()
			return false
		if done:
			_steps_open = false
			_steps = Callable()
			_open_id = NO_THREAD
			_open = null
			SimDoors.watch(false)
		elif asking:
			# The asker is parked on `_go` until the answer is there (null for work that cannot be called).
			if not _half_done:
				asked += 1
			var answer: Variant = wanted.call() if wanted.is_valid() else null
			_half_done = is_same(answer, MORE)
			if _half_done:
				if may_leave:
					return false
				continue
			_lock.lock()
			_answer = answer
			_asking = false
			_wanted = Callable()
			_lock.unlock()
			_go.post()
	return true


## `hand`, then `wait`.
func run(steps: Callable) -> bool:
	hand(steps)
	return wait()


## Ends a wait that will not end (any thread's: a watchdog's): `wait` returns false, the thread is
## left behind, and nothing more is handed.
func give_up() -> void:
	_lock.lock()
	_lost = true
	_lock.unlock()
	_back.post()


## True once a wait was given up.
func is_lost() -> bool:
	_lock.lock()
	var lost: bool = _lost
	_lock.unlock()
	return lost


## Ends the thread (the main thread's): the steps in hand are waited for through the one wait, then
## it is joined. A lost thread is joined only once its steps have returned after all (it ends itself
## then); while it hangs it is left behind, and `end` returns at once.
func end() -> void:
	if _thread == null:
		return
	# A thread that did not start in time (`_started_in_time`) may not have started yet: it can
	# only once the main thread returns to the browser, so a join here would never end.
	if not wait() or _late:
		if not _thread.is_alive():
			_join()
		return
	_lock.lock()
	_ending = true
	_lock.unlock()
	_go.post()
	_join()


func _join() -> void:
	_thread.wait_to_finish()
	_thread = null
	_kept.erase(self)


## A lost thread's steps are open for no one.
func _forget() -> void:
	_half_done = false
	if _open == self:
		_open = null
		_open_id = NO_THREAD
		SimDoors.watch(false)


## The tick's thread: parked on `_go`, it runs each steps handed and says so on `_back`.
func _run() -> void:
	if hold_start:
		_held.wait()
	_lock.lock()
	_id = OS.get_thread_caller_id()
	_lock.unlock()
	_back.post()
	while true:
		_go.wait()
		_lock.lock()
		var ending: bool = _ending
		var steps: Callable = _steps
		_lock.unlock()
		if ending:
			return
		# This thread's own word, so set by it: written by the main thread before the hand-over.
		Thread.set_thread_safety_checks_enabled(checked)
		steps.call()
		_lock.lock()
		_steps_done = true
		var lost: bool = _lost
		_lock.unlock()
		if lost:
			# Nobody waits for these steps any more: the thread ends itself.
			return
		_back.post()


## The tick's thread asks the main thread for `work` and parks until it is done.
func _ask(work: Callable) -> Variant:
	_lock.lock()
	_asking = true
	_wanted = work
	_lock.unlock()
	_back.post()
	_go.wait()
	_lock.lock()
	var answer: Variant = _answer
	_answer = null
	_lock.unlock()
	return answer

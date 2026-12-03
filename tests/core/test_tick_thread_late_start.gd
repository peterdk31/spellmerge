extends "res://tests/support/suite.gd"
## A tick's thread that does not start in time (core/sim/tick_thread.gd, "The web"; perf-t4-11.md
## section 4, "Web spike"): in a browser a thread asked for past the pool of workers starts only
## once the main thread returns to the browser, so a start that waited for it would hang the game.
## The bounded start (`TickThread.bounded`, the web's) gives up after START_TRIES ms: `start` says
## false, the thread is left to end itself, never joined, and the Tick plays on one thread for the
## session. Played here on the desktop with a stand-in for the browser's late worker
## (`hold_start`: the thread runs but does not say so until `release_start`).

const TickScript := preload("res://core/sim/tick.gd")

## Milliseconds the late thread is given to end once released (it ends at once).
const END_TRIES: int = 2000


class Area:
	extends Node
	var steps: int = 0
	var thread_ids: Array[int] = []

	func step(_delta: float) -> void:
		steps += 1
		thread_ids.append(OS.get_thread_caller_id())


var _tick: TickScript
var _area: Area
var _late: TickThread


func before_each() -> void:
	_area = own(Area.new()) as Area
	_area.name = "Projectiles"
	root.add_child(_area)
	_tick = own(TickScript.new()) as TickScript
	_tick.add_area(&"Projectiles", _area).steps(&"Projectiles", _area.step).fresh_because("a stand-in")
	_late = null


func after_each() -> void:
	_tick.end_thread()
	# The late thread let go and joined, so nothing outlives the test.
	if _late != null:
		_late.release_start()
		_ended(_late)
		_late.end()


## A thread that will not say it runs, with the bounded start.
func _held() -> TickThread:
	var thread := TickThread.new()
	thread.bounded = true
	thread.hold_start = true
	_late = thread
	return thread


## Waits (bounded) until the released late thread has ended.
func _ended(thread: TickThread) -> void:
	for i in END_TRIES:
		if not thread.is_alive():
			return
		OS.delay_usec(1000)


func test_a_thread_that_does_not_start_in_time_is_given_up_without_a_hang() -> void:
	if not TickThread.available():
		print("NOTE: this build has no threads; nothing to test")
		return
	var thread: TickThread = _held()
	var since: int = Time.get_ticks_msec()
	check(not thread.start(), "start says false")
	var took: int = Time.get_ticks_msec() - since
	# Only the lower bound is held: a loaded machine's waits run long, never short.
	check(took >= TickThread.START_TRIES / 2, "after about %d ms, not at once (%d)" % [TickThread.START_TRIES, took])
	check(thread.is_late() and not thread.is_started(), "late, and not there to be handed steps")
	check(not thread.start(), "asked again: still false, at once")
	# Held, the thread never says it runs: a join here would never return (the test would hang).
	thread.end()
	check(thread.is_alive() and not thread.is_joined(), "ending it does not wait for the thread (it may never start)")
	# The worker comes after all (the browser's, once the main thread returned to it): it ends itself.
	thread.release_start()
	_ended(thread)
	check(not thread.is_alive(), "the late thread ended by itself, running no steps")
	thread.end()
	check(thread.is_joined(), "and once ended it is joined")


func test_a_thread_that_starts_in_time_is_used_as_ever() -> void:
	if not TickThread.available():
		return
	var thread := TickThread.new()
	thread.bounded = true
	check(thread.start(), "a free worker: started")
	check(thread.is_started() and not thread.is_late(), "there to be handed steps")
	var ran: Array[int] = []
	check(thread.run(func() -> void: ran.append(OS.get_thread_caller_id())), "steps run and waited for")
	check(ran.size() == 1 and ran[0] == thread.id() and ran[0] != OS.get_thread_caller_id(), "on the tick's thread")
	thread.end()


func test_the_game_plays_on_one_thread_when_its_thread_does_not_start() -> void:
	if not TickThread.available():
		return
	_tick.thread = _held()
	check(not _tick.go_threaded(), "the threaded mode is refused")
	check(not _tick.threaded and not _tick.views_detached, "the Tick stays on one thread, attached")
	var main: int = OS.get_thread_caller_id()
	for i in 5:
		_tick.run(TickScript.DT)
	check_equal(_area.steps, 5, "it plays on: five ticks")
	for id in _area.thread_ids:
		check_equal(id, main, "each on the main thread")
	check(not _tick.threaded, "and stays on one thread")

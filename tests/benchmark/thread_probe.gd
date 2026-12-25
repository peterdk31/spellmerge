extends RefCounted
## How many more threads this process can start now (the web spike, docs/milestones/perf-t4-11.md
## section 4, "Web spike"). A browser's threads are a fixed pool of workers made before the game
## starts (`threads/emscripten_pool_size`); a thread asked for past them starts only once the main
## thread returns to the browser. So the probe starts threads one at a time, each told to wait,
## and counts those that say they run within WAIT_TRIES milliseconds: the pool's free workers. The
## first that does not stops it; it is let go and left to run and end whenever it starts (a join
## would wait on the browser forever), and the process's pool is one worker larger after it.
## Started threads are let go and joined before it returns. On the desktop every thread starts, so
## the count is MOST.
##
##     var probe = preload("res://tests/benchmark/thread_probe.gd").new()
##     var free: int = probe.count()      # in a benchmark's report, after its measuring
##     probe.waits                        # how long each start took (us), the last a give-up's

## The most threads it starts.
const MOST: int = 16
## Milliseconds a thread is given to start.
const WAIT_TRIES: int = 500

## A thread that did not start in time and its probe, kept: a Thread freed while it runs is an
## error, and the thread runs on its probe.
static var _left: Array[RefCounted] = []

## Each start's wait (microseconds, by the clock): the threads that started, then the one given up,
## if any (about WAIT_TRIES ms when the waits really wait).
var waits: PackedInt64Array = PackedInt64Array()

var _started: Semaphore = Semaphore.new()
var _release: Semaphore = Semaphore.new()


## The threads that started in time, at most MOST.
func count() -> int:
	var running: Array[Thread] = []
	var late: Thread = null
	for i in MOST:
		var thread := Thread.new()
		var since: int = Time.get_ticks_usec()
		if thread.start(_body) != OK:
			break
		var came: bool = _came()
		waits.append(Time.get_ticks_usec() - since)
		if not came:
			late = thread
			break
		running.append(thread)
	for i in running.size() + (1 if late != null else 0):
		_release.post()
	for thread in running:
		thread.wait_to_finish()
	if late != null:
		_left.append(late)
		_left.append(self)
	return running.size()


func _came() -> bool:
	for i in WAIT_TRIES:
		if _started.try_wait():
			return true
		OS.delay_usec(1000)
	return false


func _body() -> void:
	_started.post()
	_release.wait()

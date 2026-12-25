extends RefCounted
## A time limit for a wait on another thread (perf plan T4-11c): a thread of its own that calls
## `fire` once when `limit` seconds of real time pass before `stop`. So a test of the tick's thread
## that hangs ends as a failed test in seconds, not as a hung runner: its `fire` gives the wait up
## (`TickThread.give_up`, core/sim/tick_thread.gd).
##
##     var dog := Watchdog.new(10.0, tick.thread.give_up)
##     ...the waits...
##     check(not dog.stop(), "no wait ran into the time limit")
##
## Test code: it reads the clock, which the simulation and the Tick never do. Whoever starts one
## stops it (`stop` joins its thread); until then it keeps itself (`_kept`), as its thread runs on it.

## How often the thread looks at the clock and at `stop` (milliseconds).
const LOOK_MSEC: int = 5

static var _kept: Array[RefCounted] = []

var _thread: Thread = Thread.new()
var _lock: Mutex = Mutex.new()
var _fire: Callable
var _until: int = 0
var _stopped: bool = false
var _fired: bool = false


## Starts counting: `fire` is called on the watchdog's thread after `limit` seconds unless stopped.
func _init(limit: float, fire: Callable) -> void:
	_fire = fire
	_until = Time.get_ticks_msec() + int(limit * 1000.0)
	_kept.append(self)
	_thread.start(_watch)


## Ends the watch (joined); true when it had fired.
func stop() -> bool:
	_lock.lock()
	_stopped = true
	_lock.unlock()
	if _thread.is_started():
		_thread.wait_to_finish()
	_kept.erase(self)
	return _fired


func _watch() -> void:
	while true:
		_lock.lock()
		var stopped: bool = _stopped
		_lock.unlock()
		if stopped:
			return
		if Time.get_ticks_msec() >= _until:
			_fired = true
			_fire.call()
			return
		OS.delay_msec(LOOK_MSEC)

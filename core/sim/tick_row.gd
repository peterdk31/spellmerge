class_name TickRow
extends RefCounted
## A late frame's ticks in a row (the Tick's threaded mode, core/sim/README.md, "Ticks in a row"): how many
## ticks the frame's further physics steps asked of the tick's thread, which runs one after the other
## beside the drawing instead of the main thread waiting for all but the last. This is the count the two
## threads share, under a lock, and nothing else: what a tick is and what stops a row is the Tick's.
##
##     row.begin()                        # the main thread, before the first tick is handed over
##     row.ask()                          # the main thread, a further physics step: one more tick
##     while row.goes_on(nothing_stops):  # the tick's thread, at a tick's end: the next begins
##     row.take_back()                    # the main thread, before it waits: no further tick begins
##     row.take_left(most)                # the main thread, at the next frame: those asked and not run
##
## So the main thread never waits for a tick that has not begun, and no tick asked for is lost to a row
## that was stopped: it is run first in the next drawn frame.

## Whether late frames run their ticks in a row (the developer menu's switch, the owner's to feel the
## difference by; never saved). Off: the main thread waits for all but a frame's last tick.
static var on: bool = true

## The ticks this row ran after its first: written by the tick's thread, read by the main thread once it
## waited for the row.
var ran: int = 0
## Summed since the game began (tests and benchmarks): the ticks run after a row's first, and those a row
## was asked for and left to the next frame.
var ran_total: int = 0
var left_total: int = 0

var _lock: Mutex = Mutex.new()
## Asked for and not begun, and whether the tick's thread still takes more.
var _asked: int = 0
var _open: bool = false
## Taken back, for the next frame (the main thread's alone).
var _left: int = 0


## A row begins with the tick about to be handed over; `ahead` further ticks are asked for at once.
func begin(ahead: int = 0) -> void:
	_lock.lock()
	ran = 0
	_asked = ahead
	_open = true
	_lock.unlock()


## One more tick asked for; false when the row's last tick is done already (or none began).
func ask() -> bool:
	_lock.lock()
	var taken: bool = _open
	if taken:
		_asked += 1
	_lock.unlock()
	return taken


## The tick's thread, at a tick's end: true when another tick begins now (asked for, and `may`), else the
## row is over.
func goes_on(may: bool) -> bool:
	_lock.lock()
	var goes: bool = _open and may and _asked > 0
	if goes:
		_asked -= 1
		ran += 1
		ran_total += 1
	else:
		_open = false
	_lock.unlock()
	return goes


## No further tick begins: those asked for and not begun are left to the next frame. Returns how many.
func take_back() -> int:
	_lock.lock()
	_open = false
	var back: int = _asked
	_asked = 0
	_lock.unlock()
	_left += back
	left_total += back
	return back


## The ticks left by the row before, at most `most` (the rest are dropped: the game runs slower, as when the
## engine drops physics steps).
func take_left(most: int) -> int:
	var taken: int = clampi(_left, 0, maxi(most, 0))
	_left = 0
	return taken

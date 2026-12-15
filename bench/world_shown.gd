extends RefCounted
## Whether a runner's new world is shown as a player sees it (the owner, 2026-12-15: "the benchmark
## does not show the gameplay anymore. It just shows a loading screen"): its load done (the
## "Loading" autoload), the world made (Flow's `world`), no longer waiting for its screens (Flow's
## `ScreenWait`, `world_waiting_changed`) and its first looks near the picture drawn (Feel's
## `world_settle.gd`, `view_settling_changed`): the loading screen has nothing left to hold it for (it rises over the
## next COVER_FRAMES frames, inside the warm-up). A
## runner waits for this before its warm-up, so the settling's work (the looks drawn on a big budget
## under the screen) is never in its measured frames.
##
## Read as a player's screen would: events (heard after a tick's steps, `ViewLater`) and autoloads by
## name. `begin` before the run is asked
## for; `step` once a drawn frame after. Never unbounded: a world whose view never says it began to
## settle counts as settled after NO_SETTLE_FRAMES frames standing, and `timed_out` says when
## SHOWN_MOST frames passed (the game's own guards, Feel's ten seconds and ScreenWait's minute, let go
## well before).

## Frames a made world may stand with no word of its view settling before it counts as settled
## (a view with no picture to settle, a world built before `begin`).
const NO_SETTLE_FRAMES: int = 120
## Frames, at most, from `begin` to the world shown.
const SHOWN_MOST: int = 7200

var _events: EventBus = null
var _waiting: bool = false
var _settle_begun: bool = false
var _settled: bool = false
var _frames: int = 0
var _standing: int = 0


func _init(events: EventBus) -> void:
	_events = events
	if _events != null:
		ViewLater.hear(_events.world_waiting_changed, _on_world_waiting)
		ViewLater.hear(_events.view_settling_changed, _on_settling)


## Stop hearing the bus (the runner leaves).
func close() -> void:
	if _events == null:
		return
	ViewLater.unhear(_events.world_waiting_changed, _on_world_waiting)
	ViewLater.unhear(_events.view_settling_changed, _on_settling)
	_events = null


## A new run is about to be asked for: nothing of it is shown yet.
func begin() -> void:
	_waiting = false
	_settle_begun = false
	_settled = false
	_frames = 0
	_standing = 0


## One drawn frame on, with `flow` (the Flow autoload) and `loading` (the Loading autoload, or null).
## True once the world is shown.
func step(flow: Node, loading: Node) -> bool:
	_frames += 1
	if loading != null and bool(loading.call(&"is_loading")):
		return false
	if flow == null or flow.get(&"world") == null:
		return false
	_standing += 1
	if _waiting:
		return false
	return _settled or (not _settle_begun and _standing >= NO_SETTLE_FRAMES)


## True while the world is made and stands on no screen's word (not waiting, `world_waiting_changed`):
## a runner on the fixed clock may hold its ticks meanwhile (fixed_steps.gd's `held`), so the game
## does not step a number of ticks that the real time of the settling decides. A waiting world needs
## its ticks: its screen's word comes in a tick's frame.
func may_hold(flow: Node) -> bool:
	return not _waiting and flow != null and flow.get(&"world") != null


## True once SHOWN_MOST frames passed since `begin`.
func timed_out() -> bool:
	return _frames >= SHOWN_MOST


func _on_world_waiting(waiting: bool) -> void:
	_waiting = waiting


func _on_settling(settling: bool) -> void:
	# The last word stands: a world that settles again is waited for again.
	if settling:
		_settle_begun = true
		_settled = false
	elif _settle_begun:
		_settled = true

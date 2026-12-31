extends RefCounted
## A new world's first looks finished behind the loading screen (the owner, 2026-12-14: "the game lags
## after the loading screen ... at least add the work it is doing to the loading screen"). A world's
## start hands its slow looks to `LaidLooks` (`laid_looks.gd`): its pieces' ground drawn and baked,
## their art loaded, their mists and cover views, and the first frames drawn make what is made on first
## draw (the light's and the mist's half-size targets, a shader's first use). Done over the frames after
## the start, they landed after the loading screen had gone: a run's first frames ran 15 to 22 ms
## against a 7 ms median for a second, after a 500 ms frame as the screen went up (`load_frames.gd`).
##
## So from the frame a new world is built (`room_built` of the first room) Feel's view is **settling**
## (`view_settling_changed`, true) until it has drawn MIN_FRAMES frames, no job of `LaidLooks` waits
## for a piece in or near the picture (`LaidLooks.ready_box`: the ones done before a frame is drawn), and
## none waits that the game's thread could do now (`ready_waiting`: a far piece's mist or cover view, a
## floor's bake; 200 and more at a run's start, 30 frames of twice the median after the screen with the
## REACH of Flow's laying alone): the HUD's loading screen, if it covers the picture, stays down
## meanwhile (hud/panels/loading/), and the laid looks spend SETTLE_BUDGET_USEC a frame on them, not
## their cheap `BUDGET_USEC`. What is left goes on as before: the pieces whose ground is still drawn on
## a worker thread or whose art still loads (then only put on by the game's thread, on the cheap
## budget; waiting for those workers held a run's start 1.5 s and more for little). A world built with
## no load behind it (a test's, a snapshot's) settles the same way, its budget the cheap one: nothing
## covers its picture (`covered`).
##
## **No time cap** (the owner, 2026-12-15: "the screen holds until everything near the view is ready,
## however long it takes"): it settles only when the looks are drawn. One guard, so it can never hang:
## when the looks waiting stand unchanged for STALL_MSEC of drawn frames (Feel's frame time, at most a
## quarter second a frame: a hidden tab's return does not count as the wait) it lets go and logs it
## (`gave_up`). Meanwhile it
## tells how far it is (`view_settle_progressed`: the looks drawn of the most that waited), which the
## loading screen's bar fills its last part from.
##
## View only: it reads the laid looks and the picture, and tells; nothing of the game reads it back.

const EventsScript := preload("res://core/events/events.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")

## Frames drawn after a world is built before it may be settled: its first draws (half-size targets,
## a shader's first use) made under the screen.
const MIN_FRAMES: int = 3
## The laid looks' budget a frame while settling under a cover (µs): the screen hides a long frame.
const SETTLE_BUDGET_USEC: int = 40000
## How long the looks waiting may stand unchanged (ms of drawn frames) before it lets go.
const STALL_MSEC: int = 10000
## How near a world's build a cover's word (a load started or ended, a departure's cover wanted or
## not) must be for the world to count as covered (ms): a load cancelled long before does not.
const COVER_MSEC: int = 1000
## What may cover the picture, for as long as it was told (`_covers`), a bit each.
const COVER_LOAD: int = 1
const COVER_DEPARTURE: int = 2
const COVER_WAITING: int = 4

var events: EventsScript = null
## True from a world's build until its looks near the picture are drawn (`view_settling_changed`).
var settling: bool = false
## True when this world was built under the loading screen (a load's or a departure's cover told
## within COVER_MSEC of its build, either side) or is under it still (a run's world is made over many
## frames): the laid looks may spend SETTLE_BUDGET_USEC.
var covered: bool = false
## True while the picture is hidden whole from the world's first frame on: a load or a departure covered it as the
## world was begun. (The wait for its screens alone brings the screen down over a world already shown.) The looks
## in the picture may then wait too (`LaidLooks.paced`).
var hides: bool:
	get:
		return settling and covered and _hid_first
## Frames stepped with a picture since the world was built, when it was built, and when a cover was
## last told (ms; -1: never).
var frames: int = 0
## True when the last world was let go by the guard (STALL_MSEC), not settled (tests read it).
var gave_up: bool = false
## The most looks that waited since the world was built (the bar's whole), the looks waiting last
## frame, and how long (ms of drawn frames) they have stood so: the guard's.
var most: int = 0
var _last_left: int = -1
var _still_ms: float = 0.0
var _told_done: int = -1
var _began: int = 0
var _cover_at: int = -1
var _covers: int = 0
## Whether a load or a departure covered the picture as this world was begun, and the drawn frame one last told in (-1: never):
## a load that ends as the world is begun hides it still, one that ended frames before is on its way up.
var _hid_first: bool = false
var _hidden_frame: int = -1
## True when this frame draws a rehearsal (`rehearsed`): it does not settle in it.
var _holds: bool = false


func hear() -> void:
	if events == null:
		return
	ViewLater.hear(events.room_built, _on_room_built)
	ViewLater.hear(events.loading_started, _on_loading_started)
	ViewLater.hear(events.loading_finished, _on_loading_finished)
	ViewLater.hear(events.world_waiting_changed, _on_world_waiting)
	ViewLater.hear(events.run_departure_changed, _on_departure_changed)


func _on_room_built(_room_id: StringName, number: int, _layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		begin()


func _on_cover(cover: int, on: bool) -> void:
	_cover_at = Time.get_ticks_msec()
	_covers = _covers | cover if on else _covers & ~cover
	if cover != COVER_WAITING:
		_hidden_frame = Engine.get_process_frames()


func _on_loading_started() -> void:
	_on_cover(COVER_LOAD, true)


func _on_loading_finished() -> void:
	_on_cover(COVER_LOAD, false)


func _on_departure_changed(departing: bool) -> void:
	_on_cover(COVER_DEPARTURE, departing)


func _is_covered() -> bool:
	return _covers != 0 or (_cover_at >= 0 and absi(_cover_at - _began) <= COVER_MSEC)


## A run's world waits for its screens (Flow's `ScreenWait`): the loading screen is over it, and the
## view settles from now (so the HUD never hears the world waiting before it hears it settling).
func _on_world_waiting(waiting: bool) -> void:
	if waiting:
		_on_cover(COVER_WAITING, true)
		if not settling:
			begin()
	else:
		_covers &= ~COVER_WAITING


## A new world was built: settling until its looks near the picture are drawn (said again even while
## the last one settles: a screen up for this one may have dropped that).
func begin() -> void:
	frames = 0
	gave_up = false
	most = 0
	_last_left = -1
	_still_ms = 0.0
	_told_done = -1
	_holds = false
	_began = Time.get_ticks_msec()
	covered = _is_covered()
	_hid_first = _covers & ~COVER_WAITING != 0 or _hidden_frame == Engine.get_process_frames()
	settling = false
	_tell(true)


## Whether this frame is left to a picture over the cover that moves as a whole (the journey's, `TreeLater.Picture`): the
## looks wait for it, a second or so.
func gives_way() -> bool:
	return settling and covered and TreeLater.picture == TreeLater.Picture.SWEEPS


## Whether this frame may draw what the play will need later (the split screen's views): the picture is hidden whole,
## and the world has drawn a frame, so what draws in it is there. `rehearsed` tells that it did.
func may_rehearse() -> bool:
	return hides and frames > 0


## This frame draws a rehearsal in place of the picture's own light and mist: one frame more under the cover, which
## puts them back.
func rehearsed() -> void:
	_holds = true


## Once a drawn frame of `delta` seconds (Feel's, at most a quarter second), after `looks` stepped for
## `picture` (the world shown; empty: none). The laid looks' budget for the next frame is set here.
func step(looks: LaidLooksScript, picture: Rect2, delta: float = 1.0 / 60.0) -> void:
	if not settling:
		looks.budget_usec = LaidLooksScript.BUDGET_USEC
		return
	covered = _is_covered()
	looks.budget_usec = SETTLE_BUDGET_USEC if covered else LaidLooksScript.BUDGET_USEC
	# Counted only with a picture: a camera placed a few frames late is still waited for.
	if picture.has_area():
		frames += 1
	var left: int = 0
	if picture.has_area():
		left = looks.waiting_in(LaidLooksScript.ready_box(picture)) + looks.ready_waiting()
	if left != _last_left:
		_last_left = left
		_still_ms = 0.0
	else:
		_still_ms += minf(delta, 0.25) * 1000.0
	most = maxi(most, left)
	_tell_progress(most - left)
	if _holds:
		_holds = false
		return
	var stalled: bool = _still_ms >= float(STALL_MSEC)
	if not stalled and (frames < MIN_FRAMES or left > 0):
		return
	if stalled and (left > 0 or frames < MIN_FRAMES):
		push_warning("WorldSettle: %s for %d s; the loading screen lets go (gameplay/feel/world_settle.gd)" % ["%d looks near the picture stood undrawn" % left if left > 0 else "no picture", STALL_MSEC / 1000])
	gave_up = stalled and (left > 0 or frames < MIN_FRAMES)
	covered = false
	looks.budget_usec = LaidLooksScript.BUDGET_USEC
	_tell(false)


func _tell_progress(done: int) -> void:
	if done == _told_done:
		return
	_told_done = done
	if events != null:
		events.view_settle_progressed.emit(done, most)


func _tell(now: bool) -> void:
	if now == settling:
		return
	settling = now
	if events != null:
		events.view_settling_changed.emit(now)

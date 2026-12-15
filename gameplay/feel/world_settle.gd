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
## budget; waiting for those workers held a run's start 1.5 s and more for little). MOST_MSEC at most:
## a slow machine (the web's software drawing) is let go then, as the HUD's screen is. A world built with no load behind it (a test's, a snapshot's) settles
## the same way, its budget the cheap one: nothing covers its picture (`covered`).
##
## View only: it reads the laid looks and the picture, and tells; nothing of the game reads it back.

const EventsScript := preload("res://core/events/events.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")

## Frames drawn after a world is built before it may be settled: its first draws (half-size targets,
## a shader's first use) made under the screen.
const MIN_FRAMES: int = 3
## The laid looks' budget a frame while settling under a cover (µs): the screen hides a long frame.
const SETTLE_BUDGET_USEC: int = 40000
## How long it settles at most (ms, by the clock): then it says it is done whatever waits (the HUD's
## screen holds for it as long at most, `LoadingScreen.SETTLE_MOST`), and the budget is the cheap one.
const MOST_MSEC: int = 3000

var events: EventsScript = null
## True from a world's build until its looks near the picture are drawn (`view_settling_changed`).
var settling: bool = false
## True while the loading screen is wanted over the picture (a load, a departure's cover), or until
## the next world built after it settles: the laid looks may spend SETTLE_BUDGET_USEC.
var covered: bool = false
## Frames stepped since the world was built, and when it was (ms).
var frames: int = 0
var _began: int = 0


func hear() -> void:
	if events == null:
		return
	ViewLater.hear(events.room_built, _on_room_built)
	ViewLater.hear(events.loading_started, _on_loading_started)
	ViewLater.hear(events.run_departure_changed, _on_departure_changed)


func _on_room_built(_room_id: StringName, number: int, _layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		begin()


func _on_loading_started() -> void:
	covered = true


func _on_departure_changed(departing: bool) -> void:
	if departing:
		covered = true


## A new world was built: settling until its looks near the picture are drawn (said again even while
## the last one settles: a screen up for this one may have dropped that).
func begin() -> void:
	frames = 0
	_began = Time.get_ticks_msec()
	settling = false
	_tell(true)


## Once a drawn frame, after `looks` stepped for `picture` (the world shown; empty: none). The laid
## looks' budget for the next frame is set here.
func step(looks: LaidLooksScript, picture: Rect2) -> void:
	if not settling:
		looks.budget_usec = LaidLooksScript.BUDGET_USEC
		return
	frames += 1
	looks.budget_usec = SETTLE_BUDGET_USEC if covered else LaidLooksScript.BUDGET_USEC
	if frames < MIN_FRAMES:
		return
	if Time.get_ticks_msec() - _began < MOST_MSEC and picture.has_area() and (looks.waiting_in(LaidLooksScript.ready_box(picture)) > 0 or looks.ready_waiting() > 0):
		return
	covered = false
	looks.budget_usec = LaidLooksScript.BUDGET_USEC
	_tell(false)


func _tell(now: bool) -> void:
	if now == settling:
		return
	settling = now
	if events != null:
		events.view_settling_changed.emit(now)

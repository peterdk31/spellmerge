extends CanvasLayer
## Each view darkened by its own seats' fade (the owner, 2026-12-13: "Short fade"; Flow's `MoveFade`,
## heard as `view_fade_told`): a far move's view goes dark while its place is laid and its wizard
## moved, then clears. View only: nothing in the game reads it.
##
## - **One picture** (no split): a rect over the whole screen on LAYER (over the world, under the HUD's
##   panels and the markers), as dark as the darkest of this machine's seats.
## - **Split**: each view's cell darkens by its own seats' (`SplitScreen.seat_darkness`, read as the
##   views are drawn), so only the views of the wizards who move go dark; the rect stays clear.
##
## **Smooth** (docs/STYLE.md): Flow tells a step a tick (0 to 1 in `MoveFade.STEPS` ticks); the look
## is eased (`look_of`: smoothstep), so it starts and ends gently, and lightens no faster than
## `LIGHTEN` (`advance`: a slow frame the game catches up on never jumps it). Nothing is allocated a
## frame.
##
## **A far cut of this machine's own** (`asked`): a possession that begins or ends out of the picture moves
## no wizard, so Flow tells no fade; the cameras' change of body (`followed_bodies.gd`) asks for one here, as
## quick and as smooth, for as long as it asks.
##
## **The arrival's looks behind the dark**: a moved wizard's new place may have ground still drawn on
## worker threads (Feel's `LaidLooks`); while every view of this machine is dark (`hides`), Feel has
## those wait for the workers rather than draw them on the game's thread (a frame of 100 to 400 ms on
## the desktop), and a dark view stays dark until they are drawn (`looks_waiting`), `HOLD_MOST` at
## most.

const SEATS: int = 4
## Over the world and the split screen's views (5), under the HUD's panels (10) and the markers (11).
const LAYER: int = 6
## The dark it fades to: the void's (SplitScreen's divider).
const DARK := Color(0.02, 0.016, 0.04)
## How fast a view lightens at most, a second: a step of Flow's (`MoveFade.STEPS` to clear) a tick.
const LIGHTEN: float = 12.0
## How long a dark view is held dark at most for its slow looks, in seconds.
const HOLD_MOST: float = 1.0

## The most of the way to dark an asked fade goes in one drawn frame (Smooth: at least three frames).
const ASKED_STEP_MOST: float = 1.0 / 3.0

## The seats a cut on this machine asks to be dark (a bit a seat; Feel's, read at `advance`).
var asked: int = 0
## By seat: how dark its views are drawn now (0 clear, 1 dark: `advance`'s look of what Flow told).
var darkness: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## True while a slow look of the picture (a laid piece's ground, Feel's `LaidLooks`) still waits to be
## drawn on a worker: a dark view stays dark for it (Feel's, read at `advance`).
var looks_waiting: bool = false
## By seat: the eased look of what Flow told last, and the seconds a dark view has been held for the
## looks (`HOLD_MOST` at most).
var _told: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _held_for: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## By seat: how far an asked fade has come, 0 to 1 (before its look is eased).
var _asked_for: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _rect: ColorRect = null


func _ready() -> void:
	layer = LAYER
	_rect = ColorRect.new()
	_rect.name = "Dark"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color(DARK, 0.0)
	_rect.visible = false
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.view_fade_told, _on_view_fade_told)


func _on_view_fade_told(seat: int, told: float) -> void:
	if seat >= 0 and seat < SEATS:
		_told[seat] = look_of(told)
		# Darkening is drawn as told (the move waits for the dark: the laying's frame is dark).
		darkness[seat] = maxf(darkness[seat], _told[seat])


## The look of a fade told `told` (0 to 1): eased in and out (smoothstep).
static func look_of(told: float) -> float:
	var t: float = clampf(told, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## A drawn frame, `delta` real seconds on, before the views are drawn: each seat's darkness follows
## what Flow told or what is `asked` (as fast as it lightens), whichever is darker, darkening at once and lightening no faster than LIGHTEN a second (a slow frame the
## game catches up on never jumps it), and a dark one held dark while `looks_waiting`, HOLD_MOST at most.
func advance(delta: float) -> void:
	for seat in SEATS:
		_asked_for[seat] = minf(_asked_for[seat] + minf(LIGHTEN * delta, ASKED_STEP_MOST), 1.0) if asked & (1 << seat) != 0 else 0.0
		var want: float = maxf(_told[seat], look_of(_asked_for[seat]))
		if want >= darkness[seat]:
			darkness[seat] = want
			_held_for[seat] = 0.0
			continue
		if darkness[seat] >= 1.0 and looks_waiting and _held_for[seat] < HOLD_MOST:
			_held_for[seat] += delta
			continue
		darkness[seat] = maxf(want, darkness[seat] - LIGHTEN * delta)


## The seats whose view is fully dark (a bit a seat). Asked before `advance`, it is what the last frame
## drew and what Flow told since, so a slow frame that darkens, moves and lightens a view still says so.
func dark_seats() -> int:
	var dark: int = 0
	for seat in SEATS:
		if darkness[seat] >= 1.0:
			dark |= 1 << seat
	return dark


## True while everything this machine shows is drawn fully dark: the one picture as dark as the
## darkest of `seats` (a bit a seat; 0: every seat), or, `split`, every view, each of its own seats (a
## seat of `seats` not dark shows its view). What is shown then can wait for its slow looks (Feel's
## `LaidLooks.hidden`).
func hides(seats: int, split: bool) -> bool:
	if not split:
		return darkest(seats) >= 1.0
	if seats == 0:
		return false
	for seat in SEATS:
		if seats & (1 << seat) != 0 and darkness[seat] < 1.0:
			return false
	return true


## A drawn frame: the one picture's rect as dark as the darkest of `seats` (a bit a seat, this
## machine's; 0: every seat), or clear while the screen is `split` (each view's cell darkens itself).
func step(seats: int, split: bool) -> void:
	var most: float = 0.0
	if not split:
		most = darkest(seats)
	_rect.visible = most > 0.0
	_rect.color = Color(DARK, most)


## The darkest of `seats` (a bit a seat; 0: every seat, as the cameras take it: no seat on this
## machine, a recording playing).
func darkest(seats: int) -> float:
	var most: float = 0.0
	for seat in SEATS:
		if seats == 0 or seats & (1 << seat) != 0:
			most = maxf(most, darkness[seat])
	return most


## The one picture's rect (for tests).
func rect() -> ColorRect:
	return _rect

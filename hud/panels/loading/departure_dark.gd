extends TextureRect
## The departure's darkening (the owner, 2026-12-04): the party's departure, to a run from the hub's
## lit stone or back to the hub at a run's end, covers the game by darkening the screen to black, in
## the boot screen's colour (the loading screen's BACKING, so nothing flashes), instead of the loading
## screen sliding down. It is told by events alone:
## - `party_rising` (flow: a departure for a run, its beams of light): DARK_AFTER seconds in, it
##   closes in a step each SLOW_SECONDS, black before the rise is over (Departure.RISE_TICKS);
## - `run_departure_changed` (flow: the cover wanted, past the rise, and over a return until the hub
##   stands): it closes the rest of the way a step each STEP_SECONDS (at least one a frame), so it is
##   black in 0.1 s from wherever it is, at any frame rate, before the next world is made
##   (`Departure.TICKS`, 0.2 s of ticks, which a slow machine runs up to three a frame).
## Wanted no more, it opens the same way, a step each STEP_SECONDS, but not while it is held black
## (`hold`: the loading screen over it, `loading_screen.gd`'s `follow`). It says when it turns black
## and when it stops being black (`black_changed`), so the loading screen can come down over it while
## the next world is built (the owner, 2026-12-04: "use the loading screen when loading stuff").
##
## **Smooth** (docs/STYLE.md): never a fade. Each of its STEPS is an ordered dither of whole layout
## pixels, each pixel fully clear or fully the backing colour, denser a step, the last fully black:
## STEPS - 1 looks between clear and black. It takes no input and holds nobody up. Drawing only: it
## runs on real time (`_process`), and the run's start waits only on the departure's ticks.

const LoadingScreenScript := preload("res://hud/panels/loading/loading_screen.gd")
const EventsScript := preload("res://core/events/events.gd")

## The backing colour: the boot screen's (the loading screen's).
const BACKING: Color = LoadingScreenScript.BACKING
## Its steps from clear to black, and the ordered dither (4 x 4) whose cells each step fills: step
## `s` fills the cells under FILLED[s - 1] of the 16.
const STEPS: int = 6
const FILLED: Array[int] = [3, 6, 8, 11, 14, 16]
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const TILE: int = 4
## Seconds into a run's rise before it closes in, and a step's time as it does: black at
## DARK_AFTER + (STEPS - 1) * SLOW_SECONDS, inside the rise (`Departure.RISE_TICKS`: 1 s; a test
## holds them).
const DARK_AFTER: float = 0.7
const SLOW_SECONDS: float = 0.05
## A step's time under the cover and as it opens (one a frame at 60 frames a second).
const STEP_SECONDS: float = 1.0 / 60.0

## It turned black (`black` true) or stopped being black.
signal black_changed(black: bool)

var events: EventsScript = null
## What wants it: a run's rise (and how long it has risen), the cover.
var _rising: bool = false
var _rise_clock: float = 0.0
var _departing: bool = false
## How dark it is (0: clear and hidden, STEPS: black).
var _step: int = 0
## Held black (the loading screen is over it): it does not open.
var _held: bool = false
var _was_black: bool = false
## Its steps' dither tiles, made once.
var _tiles: Array[ImageTexture] = []


func _init() -> void:
	name = "DepartureDark"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stretch_mode = TextureRect.STRETCH_TILE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for s in range(1, STEPS + 1):
		_tiles.append(ImageTexture.create_from_image(tile_of(s)))
	set_process(false)


func _ready() -> void:
	if events == null:
		events = EventBus.of(self)
	if events != null:
		ViewLater.hear(events.party_rising, _on_rising)
		ViewLater.hear(events.run_departure_changed, _on_departure_changed)


func _process(delta: float) -> void:
	# A rise waits with the paused game (its beams and its ticks wait); the cover never does.
	if get_tree().paused and _rising and not _departing:
		return
	advance(delta)


## The dither tile of step `s` (1 to STEPS): each pixel clear or the backing colour, fully.
static func tile_of(s: int) -> Image:
	var image := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	var filled: int = FILLED[clampi(s, 1, STEPS) - 1]
	# Its bytes rounded, as the boot screen's (`set_pixel` cuts a channel's fraction off).
	var backing := Color8(BACKING.r8, BACKING.g8, BACKING.b8)
	for y in TILE:
		for x in TILE:
			image.set_pixel(x, y, backing if BAYER[y * TILE + x] < filled else Color(0.0, 0.0, 0.0, 0.0))
	return image


## The step a run's rise wants `seconds` into it (0 before DARK_AFTER).
static func rise_step(seconds: float) -> int:
	if seconds < DARK_AFTER:
		return 0
	return clampi(floori((seconds - DARK_AFTER) / SLOW_SECONDS + 0.0001) + 1, 0, STEPS)


func _on_rising(rising: bool) -> void:
	_rising = rising
	_rise_clock = 0.0
	_wake()


func _on_departure_changed(departing: bool) -> void:
	_departing = departing
	_wake()


## True while a departure wants it (it may still be closing in or opening).
func is_wanted() -> bool:
	return _rising or _departing


## One frame of `delta` seconds: under the cover as many steps darker as its time holds (at least
## one); in a run's rise, a step at a time toward the rise's step; else as many steps lighter.
func advance(delta: float = STEP_SECONDS) -> void:
	var steps: int = maxi(1, roundi(delta / STEP_SECONDS))
	if _departing:
		_step = mini(_step + steps, STEPS)
	elif _rising:
		_rise_clock += maxf(delta, 0.0)
		if _step < rise_step(_rise_clock):
			_step += 1
	elif not _held:
		_step = maxi(_step - steps, 0)
	_show()
	if _step == 0 and not is_wanted():
		set_process(false)


## How dark it is (0 to STEPS).
func step() -> int:
	return _step


## True once it is black.
func is_black() -> bool:
	return _step == STEPS


## Held black while `on` (the loading screen over it), so it opens only once that has gone.
func hold(on: bool) -> void:
	_held = on
	_wake()


func _wake() -> void:
	set_process(true)


func _show() -> void:
	visible = _step > 0
	texture = _tiles[_step - 1] if _step > 0 else null
	if is_black() != _was_black:
		_was_black = is_black()
		black_changed.emit(_was_black)

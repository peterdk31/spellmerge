extends "res://tests/support/suite.gd"
## The departure's darkening (the owner, 2026-12-04; hud/panels/loading/departure_dark.gd): a run's
## departure darkens the screen to black late in its rise (`party_rising`) and the cover
## (`run_departure_changed`) closes the rest at once, a step a frame; each step an ordered dither of
## whole pixels, each fully clear or fully the boot screen's colour (never a partial alpha), denser a
## step, the last fully black, black before the departure's ticks run out, on any machine; it opens
## the same way, and a rise called off opens it again. Its frames are stepped by hand (`advance`).

const DarkScript := preload("res://hud/panels/loading/departure_dark.gd")
const ScreenScript := preload("res://hud/panels/loading/loading_screen.gd")
const EventsScript := preload("res://core/events/events.gd")

const FRAME: float = 1.0 / 60.0

var _bus: EventsScript = null
var _dark: DarkScript = null


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_dark = DarkScript.new()
	_dark.events = _bus
	root.add_child(own(_dark))
	_dark.set_process(false)


## Its step after each of `frames` frames of `delta`, stepped by hand.
func _steps(frames: int, delta: float = FRAME) -> Array[int]:
	var out: Array[int] = []
	for i in frames:
		_dark.advance(delta)
		_dark.set_process(false)
		out.append(_dark.step())
	return out


## How many of a tile's pixels are filled.
func _filled(image: Image) -> int:
	var count: int = 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				count += 1
	return count


## Every step a whole-pixel dither: each pixel clear or the backing colour, fully; denser a step,
## the last fully black; at least three looks between clear and black (Smooth).
func test_each_step_is_a_dither_of_whole_pixels_with_no_partial_alpha() -> void:
	check_equal(DarkScript.BACKING, ScreenScript.BACKING, "the boot screen's colour, as the loading screen")
	check(DarkScript.STEPS - 1 >= 3, "at least three looks between clear and black")
	var last: int = 0
	for s in range(1, DarkScript.STEPS + 1):
		var tile: Image = DarkScript.tile_of(s)
		for y in tile.get_height():
			for x in tile.get_width():
				var c: Color = tile.get_pixel(x, y)
				check(c.a == 0.0 or (c.a8 == 255 and c.r8 == DarkScript.BACKING.r8 and c.g8 == DarkScript.BACKING.g8 and c.b8 == DarkScript.BACKING.b8), "step %d (%d, %d): fully clear or fully the backing colour (%s)" % [s, x, y, c])
		var filled: int = _filled(tile)
		check(filled > last, "step %d: denser (%d after %d)" % [s, filled, last])
		last = filled
	check_equal(last, DarkScript.TILE * DarkScript.TILE, "the last step fully black")
	check_equal(_dark.self_modulate, Color.WHITE, "drawn as it is: never a fade")
	check_equal(_dark.modulate, Color.WHITE, "nor through its modulate")
	check_equal(_dark.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "its pixels never blurred")


## A run's departure: clear while the beams start, then a step at a time, black before the rise is
## over, and black under the cover until the next world is made.
func test_a_runs_departure_is_black_before_its_ticks_run_out() -> void:
	check(not _dark.visible, "hidden at first")
	_bus.party_rising.emit(true)
	var rise: Array[int] = _steps(Departure.RISE_TICKS)
	check_equal(rise[0], 0, "clear as the beams start")
	check(rise[floori(DarkScript.DARK_AFTER * 60.0) - 2] == 0, "clear until late in the rise")
	var last: int = 0
	var looks: int = 0
	for s in rise:
		check(s >= last and s - last <= 1, "a step at a time (%d after %d)" % [s, last])
		if s != last:
			looks += 1
		last = s
	check_equal(looks, DarkScript.STEPS, "through every step")
	check(_dark.is_black(), "black before the rise is over")
	check(DarkScript.DARK_AFTER + float(DarkScript.STEPS - 1) * DarkScript.SLOW_SECONDS < float(Departure.RISE_TICKS) / 60.0, "its steps inside the rise")
	# In Flow's order: the cover, then the rise's end.
	_bus.run_departure_changed.emit(true)
	_bus.party_rising.emit(false)
	_steps(Departure.TICKS)
	check(_dark.is_black(), "black until the next world is made")
	_bus.run_departure_changed.emit(false)
	var open: Array[int] = _steps(DarkScript.STEPS)
	check_equal(open[0], DarkScript.STEPS - 1, "it opens a step a frame")
	check_equal(open.back(), 0, "to clear")
	check(not _dark.visible, "and is hidden")


## The cover from wherever it is (a hitch, or a departure back to the hub with no rise): black in
## STEPS frames, before the departure's TICKS; on a slow machine (50 ms frames, three ticks a frame)
## too.
func test_the_cover_closes_it_before_the_next_world_on_any_machine() -> void:
	check(DarkScript.STEPS < Departure.TICKS, "STEPS frames, inside the cover's ticks")
	_bus.run_departure_changed.emit(true)
	var down: Array[int] = _steps(DarkScript.STEPS)
	check_equal(down, [1, 2, 3, 4, 5, 6] as Array[int], "a step a frame")
	check(_dark.is_black(), "black")
	_bus.run_departure_changed.emit(false)
	_steps(DarkScript.STEPS)
	_bus.run_departure_changed.emit(true)
	var frames: int = 0
	while not _dark.is_black() and frames < 100:
		_dark.advance(0.05)
		frames += 1
	check(frames * 3 < Departure.TICKS, "in %d frames of three ticks, before the %d ticks of the cover" % [frames, Departure.TICKS])


## A rise called off before the cover (the game left for the main menu mid-rise: `Departure.cancel`):
## it opens again from where it was.
func test_a_rise_called_off_opens_it_again() -> void:
	_bus.party_rising.emit(true)
	_steps(Departure.RISE_TICKS - 6)
	var at: int = _dark.step()
	check(at > 0 and not _dark.is_black(), "part way dark (%d)" % at)
	_bus.party_rising.emit(false)
	var open: Array[int] = _steps(at)
	check_equal(open[0], at - 1, "a step lighter a frame")
	check_equal(open.back(), 0, "clear")
	check(not _dark.visible, "hidden")
	check_equal(_dark.mouse_filter, Control.MOUSE_FILTER_IGNORE, "it takes no input")


## Held black (the loading screen over it, `loading_screen.gd`'s `follow`): wanted no more, it stays
## black until let go, then opens a step a frame; it says when it turns black and when it stops.
func test_held_black_it_opens_only_once_let_go() -> void:
	var told: Array[bool] = []
	_dark.black_changed.connect(func(black: bool) -> void: told.append(black))
	_bus.run_departure_changed.emit(true)
	_steps(DarkScript.STEPS)
	check_equal(told, [true] as Array[bool], "told black once")
	_dark.hold(true)
	_bus.run_departure_changed.emit(false)
	_steps(10)
	check(_dark.is_black(), "held black")
	_dark.hold(false)
	var open: Array[int] = _steps(DarkScript.STEPS)
	check_equal(open[0], DarkScript.STEPS - 1, "let go, it opens a step a frame")
	check_equal(open.back(), 0, "to clear")
	check_equal(told, [true, false] as Array[bool], "and told it is black no more")

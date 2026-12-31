extends "res://tests/support/suite.gd"
## The loading screen (hud/panels/loading/): up for a load (`loading_started` to `loading_finished`,
## with its bar) and over a departure's black while its next world is built (the owner, 2026-12-04:
## "use the loading screen when loading stuff"; the darkening, tests/hud/test_departure_dark.gd); it
## comes down from above over COVER_FRAMES frames and goes back up the same way, by whole pixels and
## never in one jump (docs/STYLE.md, "Smooth"), and turns round where it is. Its frames are stepped by
## hand (`advance`), on a bus of its own.

const ScreenScript := preload("res://hud/panels/loading/loading_screen.gd")
const EventsScript := preload("res://core/events/events.gd")
const LoadingScript := preload("res://core/loading/loading.gd")
const DarkScript := preload("res://hud/panels/loading/departure_dark.gd")

var _bus: EventsScript = null
var _screen: ScreenScript = null


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_screen = ScreenScript.new()
	_screen.events = _bus
	root.add_child(own(_screen))
	_screen.set_process(false)


func test_a_machine_on_its_way_into_a_run_sees_it_with_its_bar() -> void:
	_bus.online_coming_in_changed.emit(true, 0.0)
	check(_screen.is_up() and _screen.bar_wanted(), "down, with the bar")
	_tops(ScreenScript.COVER_FRAMES)
	_bus.online_coming_in_changed.emit(true, 0.5)
	_tops(60)
	var half: float = _screen._filled
	check(half > 0.0 and half < 1.0, "the bar fills with the way (%s)" % half)
	# The world made on the way, as any new one: its first looks do not take the bar back.
	_bus.loading_started.emit()
	_bus.loading_finished.emit()
	check(_screen.is_up() and _screen.is_down(), "a load within it does not lift it")
	_bus.online_coming_in_changed.emit(true, 0.9)
	_tops(60)
	check(_screen._filled >= half, "nor does the bar go back (%s)" % _screen._filled)
	_bus.online_coming_in_changed.emit(false, 0.0)
	check(not _screen.is_up(), "there, it goes")
	_tops(ScreenScript.COVER_FRAMES)
	check(not _screen.visible, "up as it came")


## The owner, 2026-12-31: "there was a loading bar for a second or so, before the map was shown".
func test_before_a_journey_it_says_nothing_for_a_second() -> void:
	_screen.is_quiet = func() -> bool: return true
	_bus.loading_started.emit()
	var quiet: int = floori(ScreenScript.QUIET_TIME / ScreenScript.STEP_SECONDS) - 1
	_tops(quiet)
	check(_screen.visible and _screen.is_down(), "its colour covers all")
	check_equal(_screen._words.modulate.a, 0.0, "no words and no bar")
	_tops(3)
	check(_screen._words.modulate.a > 0.0 and _screen._words.modulate.a < 1.0, "kept longer, they fade in")
	_tops(20)
	check_equal(_screen._words.modulate.a, 1.0, "and stand")
	_bus.loading_finished.emit()
	_tops(ScreenScript.COVER_FRAMES)
	_screen.is_quiet = func() -> bool: return false
	_bus.loading_started.emit()
	check_equal(_screen._words.modulate.a, 1.0, "any other load says so at once")


func test_back_gives_up_the_way_into_a_run_and_nothing_else() -> void:
	var left: Array[int] = []
	_bus.main_menu_requested.connect(func(player: int) -> void: left.append(player))
	var back := InputEventJoypadButton.new()
	back.device = 3
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	_bus.loading_started.emit()
	_tops(ScreenScript.COVER_FRAMES)
	_screen._input(back)
	check_equal(left, [] as Array[int], "a load is waited for")
	check_equal(_screen._leave.modulate.a, 0.0, "and says nothing of leaving")
	_bus.loading_finished.emit()
	_bus.online_coming_in_changed.emit(true, 0.1)
	_tops(ScreenScript.COVER_FRAMES * 3)
	check_equal(_screen._leave.modulate.a, 1.0, "on the way into a run it says how to leave")
	_screen._input(back)
	check_equal(left, [0] as Array[int], "a gamepad's B goes to the main menu")
	_screen._input(escape)
	check_equal(left, [0, 0] as Array[int], "and Escape")
	_bus.online_coming_in_changed.emit(false, 0.0)
	_tops(ScreenScript.COVER_FRAMES * 3)
	check(not _screen.visible, "and it goes up")


## Its top edge in each of `frames` frames, stepped by hand.
func _tops(frames: int) -> Array[float]:
	var out: Array[float] = []
	for i in frames:
		_screen.advance()
		# Shown on a paused tree too: nothing else steps it.
		_screen.set_process(false)
		out.append(_screen.position.y)
	return out


func test_a_load_brings_it_down_and_its_end_takes_it_up() -> void:
	check(not _screen.visible, "hidden at first")
	_bus.loading_started.emit()
	check(_screen.visible and _screen.is_up(), "a load shows it")
	check(not _screen.is_down(), "but it is not down yet")
	var height: float = PictureGrid.layout_of(_screen.get_viewport()).y
	check_equal(_screen.position.y, -height, "it starts just above the screen")
	var down: Array[float] = _tops(ScreenScript.COVER_FRAMES)
	check(_screen.is_down(), "down after COVER_FRAMES frames")
	check_equal(down.back(), 0.0, "covering everything")
	check(ScreenScript.COVER_FRAMES >= 3, "a change of look plays at least 3 frames")
	var last: float = -height
	for top in down:
		check(top > last, "it moves down every frame (%s after %s)" % [top, last])
		check_equal(top, roundf(top), "by whole pixels")
		last = top
	_bus.loading_finished.emit()
	check(not _screen.is_up(), "the load's end lets it go")
	check(_screen.visible, "but it does not vanish")
	var up: Array[float] = _tops(ScreenScript.COVER_FRAMES)
	check_equal(up.back(), -height, "it goes back up the same way")
	check(not _screen.visible, "and is hidden there")


## A departure's darkening that the screen follows (as Panels wire them), on the same bus.
func _dark() -> DarkScript:
	var dark := DarkScript.new()
	dark.events = _bus
	_screen.follow(dark)
	root.add_child(own(dark))
	dark.set_process(false)
	return dark


## One frame of both, darkening first (its node is under the screen's), stepped by hand.
func _frame(dark: DarkScript, delta: float = 1.0 / 60.0) -> void:
	dark.advance(delta)
	dark.set_process(false)
	_screen.advance(delta)
	_screen.set_process(false)


## A departure (here back to the hub: no rise) darkens the screen first; once it is black the
## loading screen comes down over it, in its colour (no flash), its words alone moving, down before
## the next world is built; as that stands it goes up over the black, which opens only after.
func test_a_departure_brings_it_down_over_the_black_while_the_world_is_built() -> void:
	var dark: DarkScript = _dark()
	check_equal(_screen.color, DarkScript.BACKING, "the darkening's colour: nothing flashes between them")
	_bus.run_departure_changed.emit(true)
	check(not _screen.visible, "not over a screen that is not black yet")
	var frames: int = 0
	while not _screen.is_down() and frames < 100:
		_frame(dark)
		frames += 1
		if _screen.visible:
			check(dark.is_black(), "frame %d: it shows only over the black" % frames)
	check(_screen.is_down(), "down")
	check(not (_screen.get_child(0).get_child(1) as Control).visible, "no bar: a departure has nothing to count")
	check(frames < Departure.TICKS, "black and down in %d frames, before the %d ticks of the cover" % [frames, Departure.TICKS])
	check(ScreenScript.COVER_FRAMES / ScreenScript.OVER_BLACK >= 3, "over the black, still at least three frames")
	_bus.run_departure_changed.emit(false)
	var up: int = 0
	while _screen.visible and up < 100:
		_frame(dark)
		up += 1
		check(dark.is_black() or not _screen.visible, "frame %d: the black held under it" % up)
	check(not _screen.visible, "it goes up as the next world stands")
	for i in DarkScript.STEPS:
		_frame(dark)
	check_equal(dark.step(), 0, "then the black opens")


## A slow machine (50 ms frames, three ticks a frame): black and down before the next world is built.
func test_over_the_black_on_a_slow_machine_it_is_down_before_the_world_is_built() -> void:
	var dark: DarkScript = _dark()
	_bus.run_departure_changed.emit(true)
	var frames: int = 0
	while not _screen.is_down() and frames < 100:
		_frame(dark, 0.05)
		frames += 1
	check(frames * 3 < Departure.TICKS, "in %d frames of three ticks, before the %d ticks of the cover" % [frames, Departure.TICKS])


## A run's rise darkens to black before its cover: nothing loads yet, so no loading screen until the
## cover is wanted (the biome built under it).
func test_the_rises_black_brings_it_only_with_the_cover() -> void:
	var dark: DarkScript = _dark()
	_bus.party_rising.emit(true)
	for i in Departure.RISE_TICKS:
		_frame(dark)
	check(dark.is_black(), "black before the rise is over")
	check(not _screen.visible, "no loading screen while nothing loads")
	_bus.run_departure_changed.emit(true)
	_bus.party_rising.emit(false)
	var frames: int = 0
	while not _screen.is_down() and frames < 100:
		_frame(dark)
		frames += 1
	check(frames <= ScreenScript.COVER_FRAMES / ScreenScript.OVER_BLACK, "down over the black in %d frames" % frames)


## A slow machine (a frame of 50 ms): it is down in 0.1 s all the same, still by whole pixels.
func test_on_a_slow_machine_it_is_down_before_the_loads_first_unit() -> void:
	_bus.loading_started.emit()
	var frames: int = 0
	while not _screen.is_down() and frames < 100:
		_screen.advance(0.05)
		frames += 1
		check_equal(_screen.position.y, roundf(_screen.position.y), "by whole pixels")
	check(_screen.is_down(), "down")
	check(frames < LoadingScript.WAIT_FRAMES, "in %d frames, before the load's first unit" % frames)


func test_it_turns_round_where_it_is() -> void:
	_bus.loading_started.emit()
	var down: Array[float] = _tops(2)
	_bus.loading_finished.emit()
	var up: Array[float] = _tops(1)
	check(up[0] < down[1] and up[0] > -PictureGrid.layout_of(_screen.get_viewport()).y, "wanted no more half way down: it goes up from where it was")
	_bus.loading_started.emit()
	check_equal(_tops(1)[0], down[1], "wanted again: down from there")


func test_a_load_shows_its_bar_and_is_down_before_its_first_unit() -> void:
	_bus.loading_started.emit()
	check(_screen.is_up(), "a load shows it")
	check((_screen.get_child(0).get_child(1) as Control).visible, "with its bar")
	check(ScreenScript.COVER_FRAMES < LoadingScript.WAIT_FRAMES, "down before the load's first unit freezes the game")
	_bus.loading_progressed.emit(1, 4)
	check_equal(_screen.progress(), 0.25 * ScreenScript.LOAD_SHARE, "the bar follows the load in its first LOAD_SHARE")
	_bus.loading_finished.emit()
	check(not _screen.is_up(), "and lets go when nothing does")
	check_equal(_screen.mouse_filter, Control.MOUSE_FILTER_IGNORE, "it takes no input")


## A new world's first looks drawn behind it (Feel's `view_settling_changed`; the owner, 2026-12-14:
## "add the work it is doing to the loading screen"): a load's end leaves it down while they are, its
## bar held full, and it goes up once they are done.
func test_a_new_worlds_first_looks_hold_it_down() -> void:
	_bus.loading_started.emit()
	_tops(ScreenScript.COVER_FRAMES)
	_bus.loading_progressed.emit(3, 3)
	_bus.loading_finished.emit()
	# The world is built as the load ends, and Feel says its looks are drawn behind the screen.
	_bus.view_settling_changed.emit(true)
	check(_screen.is_up(), "held for the new world's looks")
	_tops(10)
	check(_screen.is_down(), "still covering everything")
	check((_screen.get(&"_bar") as Control).visible, "its bar shown")
	check_equal(_screen.progress(), ScreenScript.LOAD_SHARE, "the load's part full, the looks' to come")
	_bus.view_settle_progressed.emit(5, 10)
	check_equal(_screen.progress(), ScreenScript.LOAD_SHARE + 0.5 * (1.0 - ScreenScript.LOAD_SHARE), "the last part fills as the looks drain")
	_bus.view_settling_changed.emit(false)
	check(not _screen.is_up(), "the looks drawn let it go")
	_tops(ScreenScript.COVER_FRAMES)
	check(not _screen.visible, "and it goes up")


## A departure's world is made over many frames (2026-12-27): the bar fills as Flow tells how much is, from
## its first piece (Feel's view settles from then), and never back.
func test_the_bar_fills_as_a_departures_world_is_made() -> void:
	_bus.run_departure_changed.emit(true)
	_screen._on_black(true)
	_tops(ScreenScript.COVER_FRAMES)
	check(not (_screen.get(&"_bar") as Control).visible, "nothing to count before the world is begun")
	_bus.view_settling_changed.emit(true)
	check((_screen.get(&"_bar") as Control).visible, "its first piece laid, the bar comes in")
	check_equal(_screen.progress(), 0.0, "empty")
	_bus.loading_progressed.emit(300, 1000)
	check_equal(_screen.progress(), 0.3 * ScreenScript.LOAD_SHARE, "as far as the world is made")
	_bus.world_waiting_changed.emit(true)
	_bus.loading_progressed.emit(900, 1000)
	_bus.run_departure_changed.emit(false)
	check_equal(_screen.progress(), ScreenScript.LOAD_SHARE, "the world stands: the load's part full")
	check(_screen.is_up(), "still down for its looks")


func test_a_worlds_first_looks_never_bring_it_down_alone() -> void:
	_bus.view_settling_changed.emit(true)
	check(not _screen.is_up() and not _screen.visible, "a world built with no screen up shows none")


## No time cap (the owner, 2026-12-15): held as long as the looks are drawn (Feel's own guard lets go).
func test_it_is_held_for_a_worlds_looks_however_long() -> void:
	_bus.loading_started.emit()
	_tops(ScreenScript.COVER_FRAMES)
	_bus.loading_finished.emit()
	_bus.view_settling_changed.emit(true)
	for frame in 300:
		_screen.advance(0.1)
		_screen.set_process(false)
	check(_screen.is_up() and _screen.is_down(), "still down after 30 s of looks")


## The bar drawn eases toward how far the work is, never jumping, and never goes back.
func test_the_bar_moves_smoothly() -> void:
	_bus.loading_started.emit()
	_bus.loading_progressed.emit(4, 4)
	var last: float = _screen.filled()
	var steps: int = 0
	for frame in 120:
		_screen.advance()
		_screen.set_process(false)
		var now: float = _screen.filled()
		check(now >= last, "never back")
		check(now - last <= ScreenScript.FILL_SPEED * ScreenScript.STEP_SECONDS + 0.0001, "a little a frame")
		if now > last:
			steps += 1
		last = now
	check(steps >= 3, "over several frames")
	check_equal(last, ScreenScript.LOAD_SHARE, "to the load's part")


## A run's world waiting for its screens (Flow's `ScreenWait`; the owner, 2026-12-15: "the run starts
## when the screen goes"): it brings the screen down, sends `world_shown_requested` for each seat here
## once down and the view has settled, and goes up when the world goes.
func test_a_waiting_world_is_told_drawn_once_down_and_settled() -> void:
	var told: Array[int] = []
	_bus.world_shown_requested.connect(func(seat: int) -> void: told.append(seat))
	_screen.seats_here = func() -> int: return 0b0101
	_bus.view_settling_changed.emit(true)
	_bus.world_waiting_changed.emit(true)
	check(_screen.is_up() and _screen.visible, "a waiting world brings it down")
	check((_screen.get(&"_bar") as Control).visible, "with its bar")
	_tops(ScreenScript.COVER_FRAMES + 5)
	check(told.is_empty(), "nothing told while the view settles")
	_bus.view_settling_changed.emit(false)
	_tops(1)
	check_equal(told, [0, 2] as Array[int], "each seat here told once the view has settled")
	_tops(5)
	check_equal(told.size(), 2, "and once only")
	check(_screen.is_down(), "still down while the world waits")
	_bus.world_waiting_changed.emit(false)
	_tops(ScreenScript.COVER_FRAMES)
	check(not _screen.visible, "up once the world goes")


func test_a_waiting_world_is_not_told_drawn_before_the_screen_is_down() -> void:
	var told: Array[int] = []
	_bus.world_shown_requested.connect(func(seat: int) -> void: told.append(seat))
	_screen.seats_here = func() -> int: return 1
	_bus.world_waiting_changed.emit(true)
	_tops(ScreenScript.COVER_FRAMES - 1)
	check(told.is_empty(), "not before it covers everything")
	_tops(1)
	check_equal(told, [0] as Array[int], "then told")


func test_a_loads_bar_does_not_show_over_a_later_departure() -> void:
	_bus.loading_started.emit()
	_tops(ScreenScript.COVER_FRAMES)
	_bus.loading_finished.emit()
	_tops(ScreenScript.COVER_FRAMES)
	check(not _screen.visible, "gone up")
	check(not (_screen.get(&"_bar") as Control).visible, "its bar hidden with it")


## Told to a host whose link was lost already: told again, for this machine's own copy of the run.
func test_a_waiting_world_is_told_again_as_the_link_is_lost() -> void:
	var told: Array[int] = []
	_bus.world_shown_requested.connect(func(seat: int) -> void: told.append(seat))
	_screen.seats_here = func() -> int: return 1
	_bus.world_waiting_changed.emit(true)
	_tops(ScreenScript.COVER_FRAMES + 1)
	check_equal(told.size(), 1, "told")
	_bus.online_changed.emit(EventBus.ONLINE_RETURNING, "", &"", {})
	_tops(3)
	check_equal(told.size(), 2, "and once more")


## A snapshot restored tells the wait again: the same wait, told drawn once only.
func test_a_wait_told_again_is_not_told_drawn_twice() -> void:
	var told: Array[int] = []
	_bus.world_shown_requested.connect(func(seat: int) -> void: told.append(seat))
	_screen.seats_here = func() -> int: return 1
	_bus.world_waiting_changed.emit(true)
	_tops(ScreenScript.COVER_FRAMES + 1)
	check_equal(told, [0] as Array[int], "told once")
	_bus.world_waiting_changed.emit(true)
	_tops(3)
	check_equal(told, [0] as Array[int], "told again by a snapshot: not sent again")

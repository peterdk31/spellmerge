extends "res://tests/support/suite.gd"
## Each view darkened by its own seats' short fade (the owner, 2026-12-13; gameplay/feel/view_fades.gd,
## Flow's `MoveFade`): the one picture as dark as the darkest of this machine's seats, clear while
## split (each split view's cell darkens by its own seats', `SplitScreen.darkness_of`), eased (Smooth).

const EventsScript := preload("res://core/events/events.gd")
const ViewFadesScript := preload("res://gameplay/feel/view_fades.gd")
const SplitScreenScript := preload("res://gameplay/feel/split_screen.gd")


func test_the_picture_darkens_by_this_machines_seats() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var fades := own(ViewFadesScript.new()) as ViewFadesScript
	root.add_child(fades)
	fades.bind(bus)
	fades.step(0b0011, false)
	check(not fades.rect().visible, "clear: nothing drawn")
	bus.view_fade_told.emit(1, 1.0)
	fades.advance(0.0)
	fades.step(0b0011, false)
	check(fades.rect().visible and is_equal_approx(fades.rect().color.a, 1.0), "seat 1's view dark")
	fades.step(0b0001, false)
	check(not fades.rect().visible, "a machine without seat 1 sees nothing of it")
	fades.step(0, false)
	check(fades.rect().visible, "no seat on this machine (a recording): the picture holds every seat, as the cameras do")
	fades.step(0b0011, true)
	check(not fades.rect().visible, "split: the picture's rect is clear, each view darkens itself")


func test_a_fade_is_eased_and_never_jumps() -> void:
	check_equal(ViewFadesScript.look_of(0.0), 0.0, "clear")
	check_equal(ViewFadesScript.look_of(1.0), 1.0, "dark")
	var last: float = 0.0
	for step in range(1, MoveFade.STEPS + 1):
		var look: float = ViewFadesScript.look_of(float(step) / MoveFade.STEPS)
		check(look > last, "darker each step")
		check(look - last < 0.5, "no step more than half the way (Smooth)")
		last = look


func test_a_split_view_darkens_by_its_own_seats() -> void:
	var split := SplitScreenScript.new()
	split.seat_darkness = PackedFloat32Array([0.0, 0.75, 0.0, 0.25])
	check_equal(split.darkness_of(0b0001), 0.0, "seat 0's view clear")
	check_equal(split.darkness_of(0b0010), 0.75, "seat 1's view as dark as seat 1")
	check_equal(split.darkness_of(0b1010), 0.75, "a view of two seats: the darker")
	split.free()


func test_a_view_lightens_steadily_and_waits_dark_for_its_looks() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var fades := own(ViewFadesScript.new()) as ViewFadesScript
	root.add_child(fades)
	fades.bind(bus)
	bus.view_fade_told.emit(0, 1.0)
	check_equal(fades.darkness[0], 1.0, "darkened as told, at once")
	check(fades.hides(0b0011, false), "one picture holding seat 0: all dark")
	check(fades.hides(0b0001, true), "split, seat 0's view: dark")
	check(not fades.hides(0b0011, true), "split, seat 1's view is not")
	check(fades.hides(0, false) and not fades.hides(0, true), "no seat here: the one picture as the darkest, a split never")
	bus.view_fade_told.emit(0, 0.0)
	fades.looks_waiting = true
	fades.advance(0.5)
	check_equal(fades.darkness[0], 1.0, "told clear at once (a slow frame caught up), but its looks wait: held dark")
	fades.advance(ViewFadesScript.HOLD_MOST)
	fades.advance(1.0 / 60.0)
	check(fades.darkness[0] < 1.0, "held HOLD_MOST at most")
	fades.looks_waiting = false
	var last: float = fades.darkness[0]
	fades.advance(1.0 / 60.0)
	check(fades.darkness[0] < last and last - fades.darkness[0] <= ViewFadesScript.LIGHTEN / 60.0 + 0.0001, "lightens a step a tick, never at once")
	for _i in 60:
		fades.advance(1.0 / 60.0)
	check_equal(fades.darkness[0], 0.0, "clear")


func test_the_dark_seats_are_told_before_a_slow_frame_lightens_them() -> void:
	var fades: ViewFadesScript = own(ViewFadesScript.new()) as ViewFadesScript
	fades._on_view_fade_told(1, 0.5)
	check_equal(fades.dark_seats(), 0, "half dark is not dark")
	# All told within one drawn frame: dark, the move, light again.
	fades._on_view_fade_told(1, 1.0)
	fades._on_view_fade_told(1, 0.0)
	check_equal(fades.dark_seats(), 0b0010, "seat 1's view was dark since the last frame")
	fades.advance(1.0)
	check_equal(fades.dark_seats(), 0, "and is not once it lightened")

extends "res://tests/support/suite.gd"
## A far move's short fade (the owner, 2026-12-13: "Short fade"; gameplay/flow/move_fade.gd): a seat
## asked darkens a step a tick to dark, holds dark HOLD ticks once no longer asked, then lightens; each
## seat its own, told to the view as it changes, the same through a snapshot of its state.

const EventsScript := preload("res://core/events/events.gd")

var _told: Array = []


func _on_told(seat: int, darkness: float) -> void:
	_told.append([seat, darkness])


func test_a_seat_asked_darkens_holds_then_lightens() -> void:
	var fade := MoveFade.new()
	var ticks: int = 0
	while not fade.dark(1 << 2):
		fade.step()
		ticks += 1
		if ticks > 20:
			break
	check_equal(ticks, MoveFade.STEPS, "dark after STEPS ticks of asking")
	check_equal(fade.darkness[2], MoveFade.STEPS, "its seat dark")
	check_equal(fade.darkness[0], 0, "another seat stays clear")
	fade.step()
	# No longer asked (the move made): it holds dark, then lightens a step a tick.
	var seen: PackedInt32Array = PackedInt32Array()
	for _i in MoveFade.HOLD + MoveFade.STEPS + 2:
		fade.step()
		seen.append(fade.darkness[2])
	var want: PackedInt32Array = PackedInt32Array()
	for _i in MoveFade.HOLD:
		want.append(MoveFade.STEPS)
	for at in MoveFade.STEPS:
		want.append(MoveFade.STEPS - 1 - at)
	want.append(0)
	want.append(0)
	check_equal(seen, want, "HOLD ticks dark, then a step a tick to clear (Smooth: never in one jump)")
	check(not fade.fading(2), "clear again")


func test_a_move_given_up_lightens_from_where_it_was() -> void:
	var fade := MoveFade.new()
	for _i in 2:
		fade.dark(1)
		fade.step()
	check_equal(fade.darkness[0], 2, "darkening")
	fade.step()
	check_equal(fade.darkness[0], 1, "not asked before it was dark: it lightens at once (no hold)")
	fade.step()
	check_equal(fade.darkness[0], 0, "clear")


func test_seats_together_are_dark_only_once_all_are() -> void:
	var fade := MoveFade.new()
	fade.dark(1)
	fade.step()
	for _i in MoveFade.STEPS:
		check(not fade.dark(0b11), "not yet dark: one seat started a tick later")
		fade.step()
	check(fade.dark(0b11), "both dark")


func test_the_view_is_told_as_it_changes_and_again_after_a_restore() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	bus.view_fade_told.connect(_on_told)
	var fade := MoveFade.new()
	fade.events = bus
	fade.step()
	check_equal(_told.size(), MoveFade.SEATS, "every seat told once at first")
	_told.clear()
	fade.step()
	check(_told.is_empty(), "nothing changed: nothing told")
	fade.dark(1 << 3)
	fade.step()
	check_equal(_told, [[3, 1.0 / MoveFade.STEPS]], "a step told, 0 to 1")
	_told.clear()
	fade.forget()
	check_equal(_told.size(), MoveFade.SEATS, "every seat told again")
	_told.clear()
	fade.clear()
	check_equal(_told, [[3, 0.0]], "cleared: told clear")


func test_a_move_that_never_goes_lets_its_view_lighten() -> void:
	var fade := MoveFade.new()
	var dark_ticks: int = 0
	for _i in MoveFade.STEPS + MoveFade.DARK_MOST + MoveFade.HOLD + MoveFade.STEPS + 4:
		if fade.dark(1):
			dark_ticks += 1
		fade.step()
	check(dark_ticks > 0 and dark_ticks <= MoveFade.DARK_MOST + 1, "dark for DARK_MOST ticks at most while asked")
	check(not fade.dark(1), "given up: still asked, it says no")
	check_equal(fade.darkness[0], 0, "and its view lightened")
	fade.step()
	fade.step()
	check(not fade.fading(0), "clear")
	fade.dark(1)
	fade.step()
	check_equal(fade.darkness[0], 1, "not asked for a tick, a new move darkens it again")

extends "res://tests/support/suite.gd"
## The selector of a player joining a run that is going (hud/panels/join_selectors.gd,
## hud/widgets/wizard_picker.gd; the owner, 2026-12-30): in its seat's corner, through the wizards nobody plays,
## its presses its alone, the press that joined picking nothing; smooth.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const JoinSelectorsScript := preload("res://hud/panels/join_selectors.gd")
const PickerScript := preload("res://hud/widgets/wizard_picker.gd")
const SeatCornersScript := preload("res://hud/panels/seat_corners.gd")

const DT: float = 1.0 / 60.0

var _bus: EventsScript
var _input: InputManagerScript
var _selectors: JoinSelectorsScript
var _picks: Array = []
var _leaves: Array = []
var _spots: PackedInt32Array = PackedInt32Array([0, 2, 4, 6])


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_selectors = own(JoinSelectorsScript.new()) as JoinSelectorsScript
	root.add_child(_selectors)
	_selectors.size = Vector2(640.0, 360.0)
	_selectors.bind(_bus, _input, root.get_node("Registry"))
	_input.add_virtual_device(1)
	_picks.clear()
	_leaves.clear()
	_bus.wizard_pick_requested.connect(func(seat: int, wizard: int) -> void: _picks.append([seat, wizard]))
	_bus.seat_leave_requested.connect(func(seat: int) -> void: _leaves.append(seat))


func _frames(count: int) -> void:
	for _i in count:
		_selectors.step(DT, _spots)


func _press(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_frames(1)
	_input.send_virtual(seat, action, 0.0)
	_frames(1)


## By seat, a wizard for each of `seats`.
func _wizards(seats: Array) -> Array[KeptWizard]:
	var out: Array[KeptWizard] = []
	for seat in 4:
		out.append(null)
		if seats.has(seat):
			out[seat] = KeptWizard.new()
			out[seat].health = 10.0 * (seat + 1)
			out[seat].max_health = 100.0
	return out


func test_it_scrolls_and_picks() -> void:
	_input.send_virtual(1, &"accept", 1.0)
	_bus.wizard_choice_told.emit(1, _wizards([0, 2, 3]))
	_frames(3)
	check(_selectors.is_open(1) and not _selectors.is_open(0), "that seat's alone")
	check_equal(_picks, [], "the press that joined picks nothing")
	check(_input.is_captured(1), "its input moves nothing else")
	_input.send_virtual(1, &"accept", 0.0)
	check_equal(_selectors.picker_of(1).choice(), 0, "the first to be had")
	_press(1, &"move_right")
	check_equal(_selectors.picker_of(1).choice(), 2, "past the ones that are not")
	_press(1, &"move_left")
	_press(1, &"move_left")
	check_equal(_selectors.picker_of(1).choice(), 3, "and round")
	_press(1, &"accept")
	check_equal(_picks, [[1, 3]], "picked")
	_bus.wizard_choice_told.emit(1, _wizards([]).slice(0, 0))
	check(not _selectors.is_open(1) and not _input.is_captured(1), "chosen: its input is its wizard's")
	_press(1, &"accept")
	check_equal(_picks.size(), 1, "and it picks no more")


func test_its_own_seat_s_wizard_is_first_and_one_taken_goes() -> void:
	_bus.wizard_choice_told.emit(1, _wizards([0, 1, 3]))
	var picker: PickerScript = _selectors.picker_of(1)
	check_equal([picker.choice(), picker.place(), picker.count()], [1, 2, 3], "its own")
	_frames(30)
	_bus.wizard_choice_told.emit(1, _wizards([0, 3]))
	check_equal([picker.choice(), picker.count()], [3, 2], "taken by another: the next")
	check(picker.is_sliding(), "sliding in, never in one jump")
	_frames(30)
	check(not picker.is_sliding(), "and there")


func test_it_opens_anew_on_its_own_wizard() -> void:
	_bus.wizard_choice_told.emit(1, _wizards([1, 3]))
	_press(1, &"move_right")
	check_equal(_selectors.picker_of(1).choice(), 3, "looking at another")
	_bus.wizard_choice_told.emit(1, _wizards([]).slice(0, 0))
	_frames(30)
	_bus.wizard_choice_told.emit(1, _wizards([1, 3]))
	check_equal(_selectors.picker_of(1).choice(), 1, "the next time its own first again")
	check(not _selectors.picker_of(1).is_sliding(), "with nothing sliding")


func test_arrows_say_there_is_another() -> void:
	_bus.wizard_choice_told.emit(1, _wizards([0, 3]))
	_frames(30)
	check_equal(_selectors.picker_of(1).arrows_shown(), 1.0, "two: arrows")
	_bus.wizard_choice_told.emit(1, _wizards([0]))
	_frames(1)
	var left: float = _selectors.picker_of(1).arrows_shown()
	check(left > 0.0 and left < 1.0, "one: they fade")
	_frames(30)
	check_equal(_selectors.picker_of(1).arrows_shown(), 0.0, "and are gone")


## Seat 1 picks the wizard of seat 2, whose player still chooses: that player's selector goes over to seat 1's
## corner from where it is, showing what it showed.
func test_who_still_chooses_slides_over_with_its_choice() -> void:
	_input.add_virtual_device(2)
	_bus.wizard_choice_told.emit(1, _wizards([0, 2, 3]))
	_bus.wizard_choice_told.emit(2, _wizards([0, 2, 3]))
	_frames(30)
	_press(2, &"move_right")
	check_equal(_selectors.picker_of(2).choice(), 3, "seat 2's player looks at 3")
	_frames(30)
	var there: Vector2 = SeatCornersScript.panel_spot(_spots[2], _selectors.size, (_selectors.get_child(2) as Control).size)
	_bus.seat_move_requested.emit(1, 2)
	_bus.wizard_choice_told.emit(1, _wizards([0, 3]))
	_bus.wizard_choice_told.emit(2, _wizards([]).slice(0, 0))
	check(_selectors.is_open(1) and not _selectors.is_open(2), "that player is seat 1's now")
	check_equal([_selectors.picker_of(1).choice(), _selectors.picker_of(1).is_sliding()], [3, false], "looking at 3 still")
	check(_input.is_captured(1) and not _input.is_captured(2), "seat 2 plays")
	_frames(1)
	var over: Control = _selectors.picker_of(1).get_parent() as Control
	check(_selectors.shown_of(1) == 1.0 and over.position.distance_to(there) < 60.0 and over.position != there, "sliding from where it was")
	_frames(90)
	check_equal(over.position, SeatCornersScript.panel_spot(_spots[1], _selectors.size, over.size), "to its corner")
	_press(1, &"accept")
	check_equal(_picks, [[1, 3]], "and it picks for that seat")


func test_back_leaves() -> void:
	_bus.wizard_choice_told.emit(1, _wizards([0]))
	_frames(2)
	_press(1, &"move_right")
	check_equal(_selectors.picker_of(1).choice(), 0, "one: it stays")
	_press(1, &"back")
	check_equal([_leaves, _picks], [[1], []], "it leaves, and picks nothing")


func test_it_is_in_its_corner_and_fades() -> void:
	_bus.wizard_choice_told.emit(1, _wizards([0]))
	_frames(1)
	var shown: float = _selectors.shown_of(1)
	check(shown > 0.0 and shown < 1.0, "it fades in")
	_frames(30)
	var selector: Control = _selectors.get_child(1) as Control
	check_equal(selector.position, Vector2(640.0 - selector.size.x, 0.0), "in the seat's corner")
	_spots[1] = 6
	_frames(1)
	check(selector.position.y > 0.0 and selector.position.y < 360.0 - selector.size.y, "sliding to another")
	_frames(60)
	check_equal(selector.position, Vector2(640.0, 360.0) - selector.size, "and there")
	_spots[1] = 2
	_bus.wizard_choice_told.emit(1, _wizards([]).slice(0, 0))
	_frames(1)
	check(selector.visible and _selectors.shown_of(1) < 1.0, "it fades out")
	_frames(30)
	check(not selector.visible, "and is gone")


## The run is gone with the main menu, so no answer closes it.
func test_none_stays_over_the_main_menu() -> void:
	_bus.wizard_choice_told.emit(1, _wizards([1, 2]))
	_frames(30)
	check(_selectors.is_open(1) and _input.is_captured(1), "open")
	_selectors.close_all()
	check(not _selectors.is_open(1) and _selectors.shown_of(1) == 0.0 and not _input.is_captured(1), "closed, its presses the game's again")


## One kept for its own player is shown so, after those to be had, and cannot be picked.
func test_a_kept_wizard_is_shown_and_not_picked() -> void:
	var wizards: Array[KeptWizard] = _wizards([1, 2])
	wizards[1].is_kept = true
	_bus.wizard_choice_told.emit(1, wizards)
	_frames(20)
	check_equal(_selectors.picker_of(1).choice(), 2, "the one to be had comes first, though the seat's own waits")
	_press(1, &"move_right")
	check_equal([_selectors.picker_of(1).choice(), _selectors.picker_of(1).may_pick()], [1, false], "the kept one is there to see")
	_press(1, &"accept")
	check_equal(_picks, [], "not to pick")
	wizards[1] = _wizards([1])[1]
	_bus.wizard_choice_told.emit(1, wizards)
	_frames(1)
	var kept: float = _selectors.picker_of(1)._kept[1]
	check(kept > 0.0 and kept < 1.0, "free again, it brightens and does not jump")
	_press(1, &"accept")
	check_equal(_picks, [[1, 1]], "and may be picked")

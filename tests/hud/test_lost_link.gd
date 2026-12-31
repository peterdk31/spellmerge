extends "res://tests/support/suite.gd"
## The screen of a lost link (hud/panels/online/lost_link.gd; docs/milestones/online-runs.md, step 5): over the game,
## which stands still; what it says and offers follows `online_changed`, and nothing of it jumps.

const LostLinkScript := preload("res://hud/panels/online/lost_link.gd")
const LoadingScript := preload("res://hud/panels/loading/loading_screen.gd")
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const DT: float = 1.0 / 60.0


class Covering:
	extends LoadingScript
	var is_covering: bool = false

	func is_down() -> bool:
		return is_covering


var _covered: Covering
var _bus: EventBus
var _screen: LostLinkScript
## Every request sent, as [name, seat, ...].
var _sent: Array[Array] = []


func before_each() -> void:
	_sent.clear()
	_bus = own(EventsScript.new()) as EventBus
	var input: InputManagerScript = own(InputManagerScript.new()) as InputManagerScript
	input.events = _bus
	root.add_child(input)
	input.add_virtual_device(2)
	_screen = own(LostLinkScript.new()) as LostLinkScript
	root.add_child(_screen)
	_screen.size = Vector2(640.0, 360.0)
	_covered = own(Covering.new()) as Covering
	_screen.bind(_bus, input, _covered)
	_screen.set_process(false)
	_bus.pause_requested.connect(func(seat: int, on: int) -> void: _sent.append([&"pause", seat, on]))
	_bus.online_alone_requested.connect(func(seat: int) -> void: _sent.append([&"alone", seat]))
	_bus.main_menu_requested.connect(func(seat: int) -> void: _sent.append([&"menu", seat]))


func _says(phase: StringName) -> void:
	_bus.online_changed.emit(phase, "", &"", {})
	_screen.set_process(false)


func _frames(count: int) -> void:
	for _i in count:
		_screen.step(DT)


## Nothing is pressed for as long as its buttons wait for.
func _quiet() -> void:
	_frames(ceili(LostLinkScript.QUIET_S / DT) + 2)


func _count(what: StringName) -> int:
	return _sent.filter(func(request: Array) -> bool: return request[0] == what).size()


## A key or a pad's button, as the engine hands it out.
func _press(event: InputEvent, down: bool) -> void:
	event.set(&"pressed", down)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_it_opens_over_the_game_that_stands() -> void:
	_says(EventsScript.ONLINE_PLAYING)
	check(not _screen.visible, "nothing while all is well")
	_says(EventsScript.ONLINE_RETURNING)
	check_equal(_sent, [[&"pause", 2, 1]], "the game stands, for a seat played here")
	_frames(3)
	check(_screen.modulate.a > 0.0 and _screen.modulate.a < 1.0, "it fades in")
	_frames(20)
	check_equal([_screen.modulate.a, _screen._words.text], [1.0, LostLinkScript.TRYING], "there, and says so")
	_quiet()
	check(_screen._alone.has_focus() and _screen._code.disabled, "Play on alone first; no code to type yet")
	_says(EventsScript.ONLINE_LINKED)
	_frames(5)
	check(_screen.is_open, "found, it stands until the game is there")
	_says(EventsScript.ONLINE_RETURNING)
	check_equal(_sent.size(), 1, "tried again: nothing more is asked")


## Lost while the journey's picture is over it: a press meant for that one presses nothing here.
func test_it_waits_for_the_screen_over_it_to_go() -> void:
	var over: Array[bool] = [true]
	_screen.is_under = func() -> bool: return over[0]
	_says(EventsScript.ONLINE_RETURNING)
	_quiet()
	check(not _screen._alone.has_focus() and _screen.modulate.a == 0.0, "not there yet, and hears nothing")
	over[0] = false
	_quiet()
	check(_screen._alone.has_focus() and _screen.modulate.a == 1.0, "then it is")


func test_play_on_alone() -> void:
	_says(EventsScript.ONLINE_RETURNING)
	_frames(20)
	_screen._alone.pressed.emit()
	check_equal(_sent.back(), [&"alone", 2], "asked")
	_says(EventsScript.ONLINE_ENDED)
	check_equal(_sent.back(), [&"pause", 2, 0], "the game goes on")
	_screen._alone.pressed.emit()
	check_equal(_sent.size(), 3, "a press as it goes does nothing")
	_frames(3)
	check(_screen.visible and _screen.modulate.a < 1.0, "it fades out")
	_frames(20)
	check(not _screen.visible, "gone")


func test_the_way_back_gone() -> void:
	_says(EventsScript.ONLINE_RETURNING)
	_frames(20)
	var at: Vector2 = _screen._alone.global_position
	_says(EventsScript.ONLINE_WAY_LOST)
	_frames(3)
	check(_screen._words.text == LostLinkScript.TRYING and _screen._words.modulate.a < 1.0, "the words fade")
	check(_screen._code.modulate.a > 0.0 and _screen._code.modulate.a < 1.0, "the button for a code fades in")
	_frames(40)
	check_equal([_screen._words.text, _screen._words.modulate.a], [LostLinkScript.GONE, 1.0], "it says what to do")
	_quiet()
	check(_screen._code.has_focus() and not _screen._code.disabled and _screen._alone.global_position == at, "and nothing else moved")
	_screen._code.pressed.emit()
	check_equal(_sent.back(), [&"menu", 2], "to the main menu, where a code is typed")
	_says(EventsScript.ONLINE_OFF)
	check(not _sent.has([&"pause", 2, 0]), "no pause to end: that game is gone")


func _events_of_a_fight() -> Dictionary[String, InputEvent]:
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	var take := InputEventJoypadButton.new()
	take.device = 3
	take.button_index = JOY_BUTTON_A
	return {"Space, a cast": space, "A, a take": take}


## The link drops in a fight: what is held then, and tapped on, ends nothing.
func test_a_key_mashed_as_it_opens_presses_nothing() -> void:
	_check_mashed(_events_of_a_fight()["Space, a cast"])


func test_a_pads_button_mashed_as_it_opens_presses_nothing() -> void:
	_check_mashed(_events_of_a_fight()["A, a take"])


func _check_mashed(event: InputEvent) -> void:
	_press(event, true)
	_says(EventsScript.ONLINE_RETURNING)
	_frames(90)
	check(not _screen._alone.has_focus() and _screen._alone.modulate.a < 1.0, "held: its buttons are dim and wait")
	_press(event, false)
	for i in 12:
		_frames(20)
		_press(event, true)
		_frames(3)
		_press(event, false)
	check(_screen.is_open and _count(&"alone") == 0, "tapped on for four seconds: nothing pressed")
	_quiet()
	_frames(20)
	check(_screen._alone.has_focus() and _screen._alone.modulate.a == 1.0, "let go: they are lit")
	_press(event, true)
	_press(event, false)
	check_equal(_count(&"alone"), 1, "it then presses the first")


## A stick that drifts, or a trigger that hangs, is "held" for ever.
func test_what_never_lets_go_keeps_nobody_here() -> void:
	var drift := InputEventJoypadMotion.new()
	drift.device = 3
	drift.axis = JOY_AXIS_TRIGGER_RIGHT
	drift.axis_value = 0.9
	Input.parse_input_event(drift)
	Input.flush_buffered_events()
	_says(EventsScript.ONLINE_RETURNING)
	_frames(120)
	check(Input.is_anything_pressed() and not _screen._alone.has_focus(), "held: it waits")
	_frames(90)
	check(_screen._alone.has_focus(), "and then no longer")
	drift.axis_value = 0.0
	Input.parse_input_event(drift)
	Input.flush_buffered_events()


## One who fights on with the triggers alone.
func test_a_trigger_pulled_on_and_on_is_a_fights() -> void:
	var pull := InputEventJoypadMotion.new()
	pull.device = 3
	pull.axis = JOY_AXIS_TRIGGER_RIGHT
	_says(EventsScript.ONLINE_RETURNING)
	for i in 12:
		for value: float in [0.9, 0.0]:
			pull.axis_value = value
			Input.parse_input_event(pull)
			Input.flush_buffered_events()
			_frames(15)
	check(not _screen._alone.has_focus(), "six seconds of it: the buttons wait")
	_quiet()
	check(_screen._alone.has_focus(), "until it stops")


## Behind the loading screen it hears nothing, and nothing at once after.
func test_nothing_is_pressed_under_the_loading_screen() -> void:
	_says(EventsScript.ONLINE_RETURNING)
	_quiet()
	check(_screen._alone.has_focus(), "lit")
	_covered.is_covering = true
	_frames(2)
	for event: InputEvent in _events_of_a_fight().values():
		_press(event, true)
		_press(event, false)
	check(not _screen._pad.is_open() and not _screen._alone.has_focus() and _count(&"alone") == 0, "nothing hears a press")
	_covered.is_covering = false
	_frames(5)
	check(not _screen._alone.has_focus(), "nor just after")
	_quiet()
	check(_screen._alone.has_focus(), "lit again")


func test_a_gamepad_presses_its_buttons() -> void:
	_says(EventsScript.ONLINE_RETURNING)
	_quiet()
	var press := InputEventJoypadButton.new()
	press.device = 3
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	root.push_input(press)
	check_equal(_sent.back(), [&"alone", 2], "A on Play on alone")

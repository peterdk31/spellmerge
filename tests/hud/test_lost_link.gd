extends "res://tests/support/suite.gd"
## The screen of a lost link (hud/panels/online/lost_link.gd; docs/milestones/online-runs.md, step 5): over the game,
## which stands still; what it says and offers follows `online_changed`, and nothing of it jumps.

const LostLinkScript := preload("res://hud/panels/online/lost_link.gd")
const LoadingScript := preload("res://hud/panels/loading/loading_screen.gd")
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const DT: float = 1.0 / 60.0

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
	_screen.bind(_bus, input, own(LoadingScript.new()) as LoadingScript)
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


func test_it_opens_over_the_game_that_stands() -> void:
	_says(EventsScript.ONLINE_PLAYING)
	check(not _screen.visible, "nothing while all is well")
	_says(EventsScript.ONLINE_RETURNING)
	check_equal(_sent, [[&"pause", 2, 1]], "the game stands, for a seat played here")
	_frames(3)
	check(_screen.modulate.a > 0.0 and _screen.modulate.a < 1.0, "it fades in")
	_frames(20)
	check_equal([_screen.modulate.a, _screen._words.text], [1.0, LostLinkScript.TRYING], "there, and says so")
	check(_screen._alone.has_focus() and _screen._code.disabled, "Play on alone first; no code to type yet")
	_says(EventsScript.ONLINE_LINKED)
	_frames(5)
	check(_screen.is_open, "found, it stands until the game is there")
	_says(EventsScript.ONLINE_RETURNING)
	check_equal(_sent.size(), 1, "tried again: nothing more is asked")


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
	check(_screen._code.has_focus() and not _screen._code.disabled and _screen._alone.global_position == at, "and nothing else moved")
	_screen._code.pressed.emit()
	check_equal(_sent.back(), [&"menu", 2], "to the main menu, where a code is typed")
	_says(EventsScript.ONLINE_OFF)
	check(not _sent.has([&"pause", 2, 0]), "no pause to end: that game is gone")


func test_a_gamepad_presses_its_buttons() -> void:
	_says(EventsScript.ONLINE_RETURNING)
	var press := InputEventJoypadButton.new()
	press.device = 3
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	root.push_input(press)
	check_equal(_sent.back(), [&"alone", 2], "A on Play on alone")

extends "res://tests/support/suite.gd"
## The main menu with a gamepad (the owner, 2026-12-16: "easier to navigate using a controller"): the
## same stepper rules as every menu (`hud/menus/pad_menu/`): a fresh push wraps round, a held repeat
## stops at the end, the online box: B is Cancel, Join focuses Paste (and
## Connect once a code is in), so the d-pad never moves a caret; the prompts row; and the focus is
## where it was when the picker's Back brings the menu again.

const MenuScene: PackedScene = preload("res://hud/menus/main_menu/main_menu.tscn")
const EventsScript := preload("res://core/events/events.gd")
const SLOTS: String = "user://test_main_menu_pad_slot_"

var _bus: EventsScript
var _menu: Control
var _slots: SaveSlots
var _sent: Array[Array] = []


func before_each() -> void:
	_sent.clear()
	_slots = SaveSlots.new(SLOTS)
	_bus = own(EventsScript.new()) as EventsScript
	_bus.online_leave_requested.connect(func(player: int) -> void: _sent.append([&"leave", player]))
	_menu = MenuScene.instantiate() as Control
	_menu.set("events", _bus)
	_menu.set("slots", _slots)
	_menu.set("display", null)
	root.add_child(own(_menu))
	await process_frame


func after_each() -> void:
	for slot in SaveSlots.COUNT:
		_slots.delete(slot)


func _button(node: String) -> Button:
	return _menu.get_node("%" + node) as Button


func _focused_name() -> String:
	var focused: Control = _menu.get_viewport().gui_get_focus_owner()
	return String(focused.name) if focused != null else ""


func _pad() -> Node:
	return _menu.call("pad") as Node


func _step(way: Vector2i, repeat: bool = false) -> bool:
	return _pad().step_focus(way, repeat)


func test_a_fresh_push_wraps_and_a_held_repeat_stops_at_the_ends() -> void:
	check_equal(_focused_name(), "Play", "Play has the focus")
	check(not _step(Vector2i.UP, true), "a held repeat up from the first button stops")
	check_equal(_focused_name(), "Play", "on Play")
	check(_step(Vector2i.UP, false), "a fresh push up wraps")
	check_equal(_focused_name(), "Licences", "to the last row")
	check(not _step(Vector2i.DOWN, true), "a held repeat down from the last row stops")
	_step(Vector2i.DOWN, false)
	check_equal(_focused_name(), "Play", "a fresh push down wraps to Play")


func test_the_buttons_go_in_order() -> void:
	var seen: Array[String] = []
	for i in 6:
		_step(Vector2i.DOWN)
		seen.append(_focused_name())
	check_equal(seen, ["Unlocked", "Fullscreen", "Benchmark", "Join", "Licences", "Play"] as Array[String], "down goes through the buttons")


func test_b_in_the_online_box_is_cancel() -> void:
	_button("Join").pressed.emit()
	check((_menu.get_node("%Online") as Control).visible, "the online box is open")
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	_menu._unhandled_input(cancel)
	check(not (_menu.get_node("%Online") as Control).visible, "B closes the box")
	check_equal(_sent, [[&"leave", 0]] as Array[Array], "and says the player gave up")
	check_equal(_focused_name(), "Join", "the focus back on Join")


func test_join_focuses_paste_and_a_code_in_moves_it_to_connect() -> void:
	_button("Join").pressed.emit()
	check_equal(_focused_name(), "Paste", "Join focuses Paste, not the box")
	_menu.set("clipboard_reader", func() -> String: return "SM1.code")
	_menu.set("clipboard_is_late", false)
	_button("Paste").pressed.emit()
	check_equal(_focused_name(), "Connect", "a code in: Connect")
	_step(Vector2i.LEFT)
	check_equal(_focused_name(), "Paste", "left is Paste again")
	_step(Vector2i.DOWN)
	check_equal(_focused_name(), "Cancel", "down is Cancel")


func test_the_prompts_follow_the_online_box() -> void:
	var words: Callable = func() -> Array:
		var made: Array = []
		for entry: Dictionary in _menu.call("prompts"):
			made.append(String(entry.get(&"lead", "")))
		return made
	check_equal(words.call(), ["Enter: Choose"], "Choose, on the buttons")
	_button("Join").pressed.emit()
	check_equal(words.call(), ["Enter: Choose", "Esc: Cancel"], "Choose and Cancel in the online box")


func test_the_focus_is_where_it_was_when_the_picker_goes_back() -> void:
	_step(Vector2i.DOWN)
	_button("Unlocked").pressed.emit()
	var picker: Control = _menu.get("picker") as Control
	check(picker.visible, "the picker is open")
	picker.get("_back").pressed.emit()
	check_equal(_focused_name(), "Unlocked", "back on Unlocked save")
	_step(Vector2i.DOWN)
	check_equal(_focused_name(), "Fullscreen", "and the pad steps from there")


func test_the_focus_is_never_left_nowhere_and_a_text_box_keeps_its_arrows() -> void:
	_button("Join").pressed.emit()
	_menu.set("clipboard_reader", func() -> String: return "SM1.code")
	_menu.set("clipboard_is_late", false)
	_button("Paste").pressed.emit()
	_bus.online_changed.emit(&"making", "", &"", {})
	check_equal(_focused_name(), "Cancel", "the row of the other's code goes: the focus goes to Cancel")
	_bus.online_changed.emit(&"failed", "", &"", {})
	check_equal(_focused_name(), "Paste", "the box back (Join, failed): the focus on its Paste")
	_step(Vector2i.DOWN)
	check_equal(_focused_name(), "Cancel", "and it is stepped from there")
	_bus.online_changed.emit(&"failed", "", &"", {})
	check_equal(_focused_name(), "Cancel", "a repeated update does not take the focus off Cancel")
	var box: LineEdit = _menu.get_node("%Theirs") as LineEdit
	box.grab_focus()
	check(box.has_focus(), "box focused first (%s)" % _focused_name())
	Input.action_press(&"ui_left")
	_pad().advance(0.016)
	Input.action_release(&"ui_left")
	check(box.has_focus(), "an arrow in the text box does not step the focus (%s, %s)" % [_focused_name(), box.is_visible_in_tree()])


## Godot's own menu actions have no gamepad button for A and B: the menus read them themselves.
func test_a_gamepads_a_presses_and_b_goes_back() -> void:
	_button("Join").grab_focus()
	_pad_press(JOY_BUTTON_A)
	check((_menu.get_node("%Online") as Control).visible, "A on Join online opens its box")
	_pad_press(JOY_BUTTON_B)
	check(not (_menu.get_node("%Online") as Control).visible, "B closes it")
	_button("Unlocked").grab_focus()
	_pad_press(JOY_BUTTON_A)
	var picker: Control = _menu.get("picker") as Control
	check(picker.visible, "A opens the picker")
	_pad_press(JOY_BUTTON_B)
	check_equal(_focused_name(), "Unlocked", "B leaves it")


func _pad_press(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 2
		event.button_index = button
		event.pressed = down
		root.push_input(event)

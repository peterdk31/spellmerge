extends "res://tests/support/suite.gd"
## Every menu a gamepad reaches, by real button presses (`InputEventJoypadButton`, never the action they should stand
## for): Godot's own `ui_accept` and `ui_cancel` have no gamepad button, so a test that sends the action does not see
## a button that does nothing. Before a game: the main menu, its box for joining, the save picker and its question, the
## licences page. In a game every menu is read by `UIFocus` from the seat's own device, tested here once for all.

const MenuScene: PackedScene = preload("res://hud/menus/main_menu/main_menu.tscn")
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const PickerScript := preload("res://hud/menus/save_picker/save_picker.gd")
const ResultsScript := preload("res://bench/results_screen.gd")
const SLOTS: String = "user://test_menus_by_gamepad_slot_"
const PAD: int = 2

var _bus: EventsScript
var _menu: Control
var _slots: SaveSlots
var _chosen: Array[int] = []


func before_each() -> void:
	_chosen.clear()
	_slots = SaveSlots.new(SLOTS)
	_bus = own(EventsScript.new()) as EventsScript
	_bus.save_slot_chosen.connect(func(slot: int) -> void: _chosen.append(slot))
	_menu = MenuScene.instantiate() as Control
	_menu.set("events", _bus)
	_menu.set("slots", _slots)
	_menu.set("display", null)
	root.add_child(own(_menu))
	await process_frame


func after_each() -> void:
	for slot in SaveSlots.COUNT:
		_slots.delete(slot)


func _event(button: JoyButton, down: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = PAD
	event.button_index = button
	event.pressed = down
	return event


## `button` pressed and let go, as the engine hands it to the window.
func _press(button: JoyButton) -> void:
	root.push_input(_event(button, true))
	(_menu.call("pad") as Node).call("advance", 0.016)
	root.push_input(_event(button, false))


func _focused() -> String:
	var focused: Control = root.gui_get_focus_owner()
	return String(focused.name) if focused != null else ""


func _picker() -> PickerScript:
	return _menu.get("picker") as PickerScript


func test_the_main_menu() -> void:
	var pressed: Array[String] = []
	for node: String in ["Play", "Unlocked", "Fullscreen", "Benchmark", "Join", "Licences"]:
		var button := _menu.get_node("%" + node) as Button
		for heard: Dictionary in button.pressed.get_connections():
			button.pressed.disconnect(heard["callable"])
		button.pressed.connect(func() -> void: pressed.append(node))
		button.grab_focus()
		_press(JOY_BUTTON_A)
	check_equal(pressed, ["Play", "Unlocked", "Fullscreen", "Benchmark", "Join", "Licences"] as Array[String], "A presses each button, once")


func test_the_box_for_joining() -> void:
	var box := _menu.get_node("%Online") as Control
	(_menu.get_node("%Join") as Button).grab_focus()
	_press(JOY_BUTTON_A)
	check(box.visible, "A on Join opens it")
	_press(JOY_BUTTON_B)
	check(not box.visible, "B closes it")
	_press(JOY_BUTTON_A)
	(_menu.get_node("%Cancel") as Button).grab_focus()
	_press(JOY_BUTTON_A)
	check(not box.visible, "and A on Cancel")
	_press(JOY_BUTTON_A)
	(_menu.get_node("%Theirs") as LineEdit).grab_focus()
	_press(JOY_BUTTON_A)
	check(box.visible and _focused() == "Theirs", "A in the text box presses nothing")
	_press(JOY_BUTTON_B)
	check(not box.visible, "B closes it from there too")


func test_the_save_picker_and_its_question() -> void:
	_slots.create(0).record_run("The Crypt", 3, false)
	(_menu.get_node("%Unlocked") as Button).grab_focus()
	_press(JOY_BUTTON_A)
	check(_picker().visible, "A opens it")
	_press(JOY_BUTTON_B)
	check(not _picker().visible and _focused() == "Unlocked", "B leaves it")
	_press(JOY_BUTTON_A)
	_press(JOY_BUTTON_A)
	check(_picker().asking(), "A on a used slot asks")
	_press(JOY_BUTTON_B)
	check(_picker().visible and not _picker().asking(), "B keeps it")
	_press(JOY_BUTTON_A)
	_press(JOY_BUTTON_A)
	check(_picker().visible and not _picker().asking() and _slots.open(0).runs() == 1, "and A on Keep it")
	(_picker().get("_back") as Button).grab_focus()
	_press(JOY_BUTTON_A)
	check(not _picker().visible, "A on Back leaves it")
	check_equal(_chosen, [] as Array[int], "nothing chosen yet")
	(_menu.get_node("%Play") as Button).grab_focus()
	_press(JOY_BUTTON_A)
	_press(JOY_BUTTON_A)
	check_equal(_chosen, [0] as Array[int], "A on a slot chooses it")


func test_the_licences_page() -> void:
	(_menu.get_node("%Licences") as Button).grab_focus()
	_press(JOY_BUTTON_A)
	var page := _menu.get("licences") as Control
	check(page != null and bool(page.call("is_open")), "A opens it")
	if page == null:
		return
	_press(JOY_BUTTON_B)
	check(not bool(page.call("is_open")) and _focused() == "Licences", "B closes it")


## The benchmark, which the main menu starts, ends on a screen with one button.
func test_the_benchmarks_results() -> void:
	# The benchmark left the main menu.
	_menu.visible = false
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_B]:
		var left: Array[int] = []
		var screen := ResultsScript.new(PackedStringArray(), PackedStringArray(["a"]), [] as Array[PackedStringArray], PackedStringArray(), func() -> void: left.append(1))
		root.add_child(screen)
		_press(button)
		check_equal(left, [1] as Array[int], "%s goes back to the main menu" % ("A" if button == JOY_BUTTON_A else "B"))
		if left.is_empty():
			screen.queue_free()
		await process_frame


## What moved the focus and held to delete always did, by the same real presses.
func test_the_d_pad_and_x() -> void:
	_slots.create(0).record_run("The Crypt", 3, false)
	(_menu.get_node("%Play") as Button).grab_focus()
	_press(JOY_BUTTON_DPAD_DOWN)
	check_equal(_focused(), "Unlocked", "down")
	_press(JOY_BUTTON_DPAD_UP)
	check_equal(_focused(), "Play", "up")
	(_menu.get_node("%Play") as Button).pressed.emit()
	root.push_input(_event(JOY_BUTTON_X, true))
	check(_picker().get("_holding") != null, "X held on a used slot")
	root.push_input(_event(JOY_BUTTON_X, false))
	check(_picker().get("_holding") == null, "and let go")


## The menus of a game (pause, equipment, builder, rewards, places...): `UIFocus` over the pad of the seat.
func test_the_menus_of_a_game() -> void:
	var input := own(InputManagerScript.new()) as InputManagerScript
	input.events = _bus
	var focus := own(UIFocusScript.new()) as UIFocusScript
	focus.input = input
	focus.events = _bus
	focus._ready()
	input.join_as(PAD, 1)
	var button := own(Button.new()) as Button
	var said: Array[String] = []
	focus.activated.connect(func(player: int, _on: Control) -> void: said.append("A %d" % player))
	focus.cancelled.connect(func(player: int) -> void: said.append("B %d" % player))
	focus.alternate.connect(func(player: int, _on: Control) -> void: said.append("X %d" % player))
	focus.open(1, [button] as Array[Control])
	for at: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_B]:
		for down: bool in [true, false]:
			input.handle_event(_event(at, down))
			focus.poll(0.016)
	check_equal(said, ["A 1", "X 1", "B 1"] as Array[String], "A presses, X does the other thing, B goes back")

extends "res://tests/support/suite.gd"
## The Sendoff's menu (docs/milestones/kept-staffs.md, KS3; hud/menus/sendoff, hud/panels): A at the slingshot opens the
## seat's own list of its staffs; one goes only by a second A; a full rack asks which comes down.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const SendoffMenuScript := preload("res://hud/menus/sendoff/sendoff_menu.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const SLING: Vector2 = Vector2(40, 30)

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
## Every `staff_send_requested` sent, as [seat, number, instead].
var _asked: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.events = _bus
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	_asked = []
	_bus.staff_send_requested.connect(func(seat: int, number: int, instead: int) -> void: _asked.append([seat, number, instead]))
	for seat in 4:
		_input.add_virtual_device(seat)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_sendoff_menu_save.cfg")
	root.add_child(_hud)
	own(_hud)
	for seat in 4:
		_bus.player_joined.emit(seat)
	_bus.room_entered.emit(&"test_room", 0)


func _tap(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)


func _frame() -> void:
	_hud.poll()
	_focus.poll()


func _staff(key: String, at: int, as_name: String) -> Dictionary:
	return {key: at, "name": as_name, "staff": null, "numbers": StaffNumbers.new()}


## At the slingshot with two staffs, of numbers 4 and 7, and a full rack when `full`.
func _at_sling(seat: int, full: bool = false, sent: bool = false) -> void:
	var staffs: Array[Dictionary] = []
	var rack: Array[Dictionary] = []
	if not sent:
		staffs = [_staff("number", 4, "Curl staff"), _staff("number", 7, "Star staff")]
		if full:
			rack = [_staff("peg", 0, "Old A"), _staff("peg", 3, "Old D")]
	_bus.sendoff_near_changed.emit(seat, true, SLING, staffs, rack)


func _press(seat: int, action: StringName) -> void:
	_tap(seat, action)
	_frame()


func test_a_at_the_slingshot_opens_the_seats_own_menu() -> void:
	_at_sling(0, false, true)
	check(not _hud.get_item_hints().hint_of(0).visible, "nothing is said once it sent one")
	_press(0, &"take")
	check(not _hud.get_sendoff(0).is_open(), "and A opens nothing")
	_at_sling(0)
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Send home a staff", "a staff to send")
	_press(0, &"take")
	var menu: SendoffMenuScript = _hud.get_sendoff(0)
	check(menu.is_open() and not _hud.get_sendoff(1).is_open(), "A opens its own, nobody else's")
	check_equal([menu.rows()[0].call(&"words"), menu.rows()[1].call(&"words")], ["Curl staff", "Star staff"], "a row a staff")
	check_equal(menu.rows()[0].call(&"numbers_words"), "4 slots, 100 mana, +10/s, cooldown 0.5s", "with what it is")


func test_a_staff_goes_only_by_a_second_press() -> void:
	_at_sling(0)
	_press(0, &"take")
	var menu: SendoffMenuScript = _hud.get_sendoff(0)
	_press(0, &"accept")
	check(menu.is_asking(), "it asks")
	check_equal(menu.title_text(), "Send it home?", "and says so")
	_press(0, &"move_down")
	check(not menu.is_asking(), "moving on takes it back")
	_press(0, &"accept")
	_press(0, &"back")
	check(menu.is_open() and not menu.is_asking(), "B takes it back too")
	check_equal(_asked, [], "nothing sent")
	for press in 3:
		_press(0, &"accept")
	check_equal(_asked, [[0, 7, -1]], "sent once, no other coming down")
	_bus.staff_sent_home.emit(0, KeptStaff.new(), null, SLING)
	ViewLater.run()
	check(not menu.is_open(), "and it closes")


func test_a_full_rack_asks_which_comes_down() -> void:
	_at_sling(0, true)
	_press(0, &"take")
	var menu: SendoffMenuScript = _hud.get_sendoff(0)
	_press(0, &"move_down")
	_press(0, &"accept")
	check(menu.is_at_rack(), "the rack is shown")
	check_equal([menu.title_text(), menu.rows()[1].call(&"words")], ["Which one comes down?", "Old D"], "and asked about")
	_press(0, &"back")
	check(menu.is_open() and not menu.is_at_rack() and menu.focused_row() == 1, "B goes back to the staff it was for")
	_press(0, &"accept")
	_press(0, &"move_down")
	_press(0, &"accept")
	check_equal(menu.title_text(), "Take it down for good?", "no staff comes down by one press")
	check_equal(_asked, [], "nothing sent yet")
	_press(0, &"accept")
	check_equal(_asked, [[0, 7, 3]], "the staff, and the peg of the one that comes down")


func test_a_rack_changed_while_asking_asks_again() -> void:
	_at_sling(0, true)
	_press(0, &"take")
	var menu: SendoffMenuScript = _hud.get_sendoff(0)
	_press(0, &"accept")
	_press(0, &"accept")
	check(menu.is_asking(), "asked about the first")
	_bus.sendoff_near_changed.emit(0, true, SLING, [_staff("number", 4, "Curl staff")] as Array[Dictionary], [_staff("peg", 3, "Old D"), _staff("peg", 12, "New")] as Array[Dictionary])
	_frame()
	check(menu.is_at_rack() and not menu.is_asking(), "another took it down: it asks no more")
	_bus.staff_send_refused.emit(0, &"full")
	ViewLater.run()
	check_equal(menu.title_text(), "The rack changed. Choose again", "a refusal says why")


func test_leaving_closes_it_and_four_have_theirs_at_once() -> void:
	for seat in 4:
		_at_sling(seat)
		_press(seat, &"take")
	check((range(4) as Array).all(func(seat: int) -> bool: return _hud.get_sendoff(seat).is_open()), "all four open")
	_bus.sendoff_near_changed.emit(2, false, Vector2.ZERO, [] as Array[Dictionary], [] as Array[Dictionary])
	ViewLater.run()
	check(not _hud.get_sendoff(2).is_open() and _hud.get_sendoff(3).is_open(), "who walks off closes only theirs")


func test_a_staff_from_the_rack_says_it_goes_home_by_itself() -> void:
	var mine: Dictionary = _staff("number", 4, "Moon staff")
	mine["home"] = true
	_bus.sendoff_near_changed.emit(0, true, SLING, [mine, _staff("number", 7, "Star staff")] as Array[Dictionary], [] as Array[Dictionary])
	_press(0, &"take")
	var menu: SendoffMenuScript = _hud.get_sendoff(0)
	check_equal([menu.rows()[0].call(&"note_words"), menu.rows()[1].call(&"note_words")], ["From the rack", ""], "its row says where it is from")
	_press(0, &"accept")
	_press(0, &"accept")
	check_equal([menu.title_text(), _asked], ["It goes home by itself", []], "A says so and sends nothing")
	_press(0, &"move_down")
	check_equal(menu.title_text(), "Send a staff home", "moving on, the title is back")

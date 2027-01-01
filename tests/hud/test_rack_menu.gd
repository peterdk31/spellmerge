extends "res://tests/support/suite.gd"
## The menu at the hub's rack (docs/milestones/kept-staffs.md, KS4; hud/menus/rack, hud/panels): A there opens the seat's
## own list of the staffs kept, A takes one along or hangs it back, one another player has is not to be had, and an
## empty rack says what it is for.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const RackMenuScript := preload("res://hud/menus/rack/rack_menu.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const RACK: Vector2 = Vector2(40, 30)
const NOBODY: PackedInt32Array = [-1, -1, -1, -1]

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
## Every `rack_take_requested` sent, as [seat, peg].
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
	_bus.rack_take_requested.connect(func(seat: int, peg: int) -> void: _asked.append([seat, peg]))
	for seat in 4:
		_input.add_virtual_device(seat)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_rack_menu_save.cfg")
	root.add_child(_hud)
	own(_hud)
	for seat in 4:
		_bus.player_joined.emit(seat)
	_bus.room_entered.emit(&"test_room", 0)


func _press(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)
	_hud.poll()
	_focus.poll()


func _tell(ids: Array[StringName], takes: PackedInt32Array = NOBODY) -> void:
	var staffs: Array[KeptStaff] = []
	for id in ids:
		var kept := KeptStaff.new()
		kept.id = id
		kept.numbers = StaffNumbers.new()
		kept.numbers.name = "Old %s" % id
		staffs.append(kept)
	_bus.rack_told.emit(true, RACK, staffs, takes)
	ViewLater.run()


func _stand(seat: int, there: bool = true) -> void:
	_bus.place_near_changed.emit(seat, PropBase.PLACE_STAFF_RACK if there else &"", RACK)
	ViewLater.run()


func test_an_empty_rack_says_what_it_is_for() -> void:
	_tell([])
	_stand(0)
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Staffs you send home hang here", "a note")
	_press(0, &"take")
	check(not _hud.get_rack(0).is_open(), "and A opens nothing")
	_tell([&"moon"])
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Visit Staff Rack", "one came: A opens it")


func test_a_takes_one_along_and_hangs_it_back() -> void:
	_tell([&"moon", &"star"])
	_stand(0)
	_press(0, &"take")
	var menu: RackMenuScript = _hud.get_rack(0)
	check(menu.is_open() and not _hud.get_rack(1).is_open() and not _hud.get_place(0).is_open(), "A opens its own, nobody else's")
	check_equal([menu.rows()[0].call(&"words"), menu.rows()[1].call(&"words")], ["Old moon", "Old star"], "a row a staff")
	_press(0, &"move_down")
	_press(0, &"accept")
	_press(0, &"accept")
	check_equal(_asked, [[0, 1]], "asked for once, until it is answered")
	_tell([&"moon", &"star"], PackedInt32Array([1, -1, -1, -1]))
	check(menu.is_open() and menu.focused_row() == 1, "it stays open, on the same staff")
	check_equal(menu.rows()[1].call(&"note_words"), "With you", "which says who has it")
	check_equal(menu._choose_word(), "Hang back", "A hangs it back now")
	_press(0, &"accept")
	check_equal(_asked, [[0, 1], [0, 1]], "by the same command")


func test_one_another_player_has_is_not_to_be_had() -> void:
	_tell([&"moon"], PackedInt32Array([-1, 0, -1, -1]))
	for seat in 2:
		_stand(seat)
		_press(seat, &"take")
	var menu: RackMenuScript = _hud.get_rack(0)
	check(menu.is_open() and _hud.get_rack(1).is_open(), "both look at once")
	check_equal(menu.rows()[0].call(&"note_words"), "Player 2", "it says whose")
	_press(0, &"accept")
	check_equal([_asked, menu.title_text()], [[], "Player 2 takes that one"], "A says so and sends nothing")
	_bus.rack_refused.emit(0, &"busy")
	ViewLater.run()
	check_equal(menu.title_text(), "Not in the middle of a spell", "a refusal says why")
	_stand(0, false)
	check(not menu.is_open() and _hud.get_rack(1).is_open(), "who walks off closes only theirs")


func test_a_staff_this_build_has_not_is_left_out() -> void:
	_tell([&"no_such_staff", &"moon"])
	_stand(0)
	_press(0, &"take")
	_press(0, &"accept")
	check_equal(_asked, [[0, 1]], "its peg is still its own")

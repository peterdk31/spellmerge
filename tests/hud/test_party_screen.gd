extends "res://tests/support/suite.gd"
## The party screen of a saved run (hud/menus/party/party_screen.gd; the owner, 2026-12-30): players join with
## real devices, scroll, pick, go back, and start on their wizards' seats.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const PartyScript := preload("res://hud/menus/party/party_screen.gd")
const SpotScript := preload("res://hud/menus/party/party_spot.gd")
const KEYBOARD: int = InputManagerScript.KEYBOARD
const DT: float = 1.0 / 60.0

var _input: InputManagerScript
var _party: PartyScript
var _started: Array[int] = []
var _closed: Array[bool] = []


func before_each() -> void:
	_input = own(InputManagerScript.new()) as InputManagerScript
	_party = own(PartyScript.new()) as PartyScript
	_party.events = own(EventsScript.new()) as EventsScript
	_party.input = _input
	_party.registry = root.get_node("Registry")
	root.add_child(_party)
	_party.set_process(false)
	_started.clear()
	_closed.clear()
	_party.started.connect(func(seat: int) -> void: _started.append(seat))
	_party.closed.connect(func() -> void: _closed.append(true))


func _open(seats: Array, device: int = KEYBOARD) -> void:
	var saved := SavedRun.new()
	saved.problem = ""
	saved.place = "The Vaults"
	saved.rooms = 7
	for seat: int in seats:
		saved.wizards[seat] = KeptWizard.new()
		saved.wizards[seat].health = 50.0
		saved.wizards[seat].max_health = 100.0
	_party.open(saved, device)
	_party.set_process(false)


func _frames(count: int) -> void:
	for _i in count:
		_party.step(DT)


func _pad(device: int, button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = down
		_input.handle_event(event)
		_frames(1)


func _key(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		_input.handle_event(event)
		_frames(1)


func test_alone_with_one_wizard_one_press_starts() -> void:
	_open([2])
	check_equal(_party.spot(0).shows, SpotScript.Shows.PICKED, "picked already")
	check_equal((_party.find_child("Which", true, false) as Label).text, "The Vaults, room 7 · Chamber run", "which run it is")
	_key(KEY_ENTER)
	check_equal(_started, [2], "started")
	check_equal(_input.device_of(2), KEYBOARD, "the keyboard plays that wizard's seat")
	check(not _party.visible, "and the screen is gone")


func test_who_chose_the_save_starts_on_the_first_wizard() -> void:
	_input.join(5)
	_input.join(7)
	_open([1, 3], 7)
	check_equal([_input.device_of(0), _input.device_of(1)], [7, InputManagerScript.NO_DEVICE], "that pad alone has joined")
	check_equal(_party.spot(0).picker.choice(), 1, "on the first saved wizard")
	check_equal(_party.spot(1).shows, SpotScript.Shows.EMPTY, "the rest press to join")


## A pad, the keyboard and another pad: scrolled, taken, left, joined again, and started on each its seat.
func test_three_join_pick_and_start() -> void:
	_open([0, 1, 2], 4)
	_key(KEY_ENTER)
	check_equal(_party.spot(1).shows, SpotScript.Shows.CHOOSING, "the press that joined picks nothing")
	_pad(4, JOY_BUTTON_DPAD_RIGHT)
	check_equal(_party.spot(0).picker.choice(), 1, "scrolled")
	check_equal(_party.spot(1).picker.choice(), 1, "two may look at one")
	_pad(4, JOY_BUTTON_A)
	check_equal(_party.spot(1).picker.choice(), 2, "taken: the other goes on to the next")
	_pad(4, JOY_BUTTON_A)
	check_equal(_started, [], "nobody starts while one chooses")
	_key(KEY_A)
	check_equal(_party.spot(1).picker.choice(), 0, "back to the first")
	_key(KEY_ENTER)
	_pad(9, JOY_BUTTON_A)
	check_equal(_party.spot(2).picker.choice(), 2, "the third has the one that is left")
	_pad(9, JOY_BUTTON_B)
	check(not _input.is_joined(2), "and leaves")
	_pad(9, JOY_BUTTON_A)
	_pad(9, JOY_BUTTON_A)
	_pad(9, JOY_BUTTON_A)
	check_equal(_started, [2], "the last one started")
	check_equal([_input.device_of(0), _input.device_of(1), _input.device_of(2)], [KEYBOARD, 4, 9], "each on its wizard's seat")


func test_one_more_than_the_wizards_gets_a_new_one() -> void:
	_open([0])
	_key(KEY_T)  # The keyboard is in use: a pad is another player.
	_pad(3, JOY_BUTTON_A)
	check_equal(_party.spot(1).shows, SpotScript.Shows.NEW, "new, at once")
	_pad(3, JOY_BUTTON_A)
	check_equal([_started, _input.device_of(1)], [[1], 3], "ready to start")


## The owner, 2026-12-30: the screen comes for a new game too, with new wizards and nothing to pick.
func test_with_no_run_each_spot_has_a_new_wizard() -> void:
	_party.open(null, 7)
	_party.set_process(false)
	check_equal((_party.find_child("Which", true, false) as Label).text, PartyScript.NO_RUN, "where they start")
	check_equal([_party.spot(0).shows, _input.device_of(0)], [SpotScript.Shows.NEW, 7], "who chose the save is ready")
	_key(KEY_ENTER)
	check_equal(_party.spot(1).shows, SpotScript.Shows.NEW, "and so is who joins, at once")
	_pad(9, JOY_BUTTON_A)
	_pad(9, JOY_BUTTON_B)
	check(not _input.is_joined(2), "back leaves")
	_pad(7, JOY_BUTTON_A)
	check_equal(_started, [0], "one press starts")
	check_equal([_input.device_of(0), _input.device_of(1), _input.device_of(2)], [7, KEYBOARD, InputManagerScript.NO_DEVICE], "each on its spot's seat")


func test_a_new_wizard_is_drawn_with_the_staff_it_starts_with() -> void:
	check_equal(SpotScript.NEW_STAFF, (load("res://gameplay/flow/flow.gd") as GDScript).get_script_constant_map()["STARTER_HEADS"][0], "the first of a new wizard's staffs")


## The orchestrator, 2026-12-30: a click on Play, then the pad in hand, is one player.
func test_the_first_pad_takes_over_a_keyboard_that_pressed_nothing() -> void:
	for saved: bool in [true, false]:
		_started.clear()
		_leave_all()
		if saved:
			_open([2])
		else:
			_party.open(null)
			_party.set_process(false)
		_pad(4, JOY_BUTTON_A)
		check_equal([_input.device_of(0), _input.device_of(1), _started], [4, InputManagerScript.NO_DEVICE, []], "the pad has the first spot, and starts nothing by it")
		_key(KEY_ENTER)
		check_equal([_input.device_of(1), _started], [KEYBOARD, []], "the keyboard may still join, as the second")
		_pad(4, JOY_BUTTON_A)
		check_equal(_started, [2 if saved else 0], "the next press starts")


func test_a_keyboard_in_use_keeps_its_spot() -> void:
	for saved: bool in [true, false]:
		_leave_all()
		if saved:
			_open([0, 1])
		else:
			_party.open(null)
			_party.set_process(false)
		_key(KEY_D)
		_pad(4, JOY_BUTTON_A)
		check_equal([_input.device_of(0), _input.device_of(1)], [KEYBOARD, 4], "it pressed something here: the pad is a second player")


func test_a_pad_that_chose_the_save_keeps_its_spot() -> void:
	_open([0, 1], 7)
	_pad(4, JOY_BUTTON_A)
	check_equal([_input.device_of(0), _input.device_of(1)], [7, 4], "two pads are two players")


func _leave_all() -> void:
	for seat in 4:
		_input.leave(seat)


func test_back_again_and_again_closes() -> void:
	_open([0])
	_key(KEY_E)
	check_equal([_party.spot(0).shows, _closed], [SpotScript.Shows.CHOOSING, []], "back to choosing")
	_key(KEY_E)
	check_equal([_closed, _party.visible, _input.joined_count()], [[true], false, 0], "nobody left: the picker")


func test_a_pad_that_goes_frees_its_wizard() -> void:
	_open([0, 1])
	_key(KEY_T)  # The keyboard is in use: a pad is another player.
	_pad(3, JOY_BUTTON_A)
	_pad(3, JOY_BUTTON_A)
	check_equal(_party.spot(1).shows, SpotScript.Shows.PICKED, "picked")
	_input._on_joy_connection_changed(3, false)
	_frames(1)
	check_equal([_party.spot(1).shows, _party.choice.to_be_had()[1] != null], [SpotScript.Shows.EMPTY, true], "its wizard is to be had again")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	check_equal(_started, [0], "and the other starts without it")


func test_a_spot_fades_from_look_to_look() -> void:
	_open([0, 1])
	_key(KEY_T)  # The keyboard is in use: a pad is another player.
	_pad(3, JOY_BUTTON_A)
	var share: float = _party.spot(1).share_of(SpotScript.Shows.CHOOSING)
	check(share > 0.0 and share < 1.0, "fading in")
	_frames(20)
	check_equal([_party.spot(1).share_of(SpotScript.Shows.CHOOSING), _party.spot(1).share_of(SpotScript.Shows.EMPTY)], [1.0, 0.0], "there")


func test_online_shows_the_code_a_new_one_and_closes() -> void:
	var asked: Array[StringName] = []
	_party.events.online_open_requested.connect(func(_player: int) -> void: asked.append(&"open"))
	_party.events.online_code_requested.connect(func(_player: int) -> void: asked.append(&"code"))
	_party.events.online_close_requested.connect(func(_player: int) -> void: asked.append(&"close"))
	_open([])
	_key(KEY_R)
	check_equal(asked, [&"open"] as Array[StringName], "Online opens the party to others")
	_party.events.online_room_changed.emit(EventsScript.ROOM_OPEN, "K7RMX", 900, &"")
	_frames(30)
	_key(KEY_R)
	check_equal(asked, [&"open", &"code"] as Array[StringName], "again: a new code")
	while _closed.is_empty() and _party.visible:
		_key(KEY_E)
	check_equal(asked, [&"open", &"code", &"close"] as Array[StringName], "back to the saves closes the room")
	check_equal(_closed.size(), 1, "and the screen")

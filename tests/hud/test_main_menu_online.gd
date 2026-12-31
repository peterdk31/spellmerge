extends "res://tests/support/suite.gd"
## The main menu's Join online (docs/milestones/online-runs.md, step 1c: no Host here): the menu sends only what its
## player asked (`online_join_requested` with the text of the code box as it is, `online_leave_requested`) and shows
## only what `online_changed` says, in a line of words. It names nothing of a network.

const OnlineLineScript := preload("res://hud/widgets/online_line.gd")
const MenuScene: PackedScene = preload("res://hud/menus/main_menu/main_menu.tscn")
const EventsScript := preload("res://core/events/events.gd")
const MENU_SCRIPT: String = "res://hud/menus/main_menu/main_menu.gd"
## The save slots' files of these tests.
const SLOTS: String = "user://test_main_menu_online_slot_"

var _bus: EventsScript
var _menu: Control
## Every online request sent, as [name, args...].
var _sent: Array[Array] = []


func before_each() -> void:
	_sent.clear()
	_bus = own(EventsScript.new()) as EventsScript
	_bus.online_join_requested.connect(func(player: int, code: String) -> void: _sent.append([&"join", player, code]))
	_bus.online_leave_requested.connect(func(player: int) -> void: _sent.append([&"leave", player]))
	_menu = MenuScene.instantiate() as Control
	_menu.set("events", _bus)
	_menu.set("slots", SaveSlots.new(SLOTS))
	root.add_child(own(_menu))


func after_each() -> void:
	for slot in SaveSlots.COUNT:
		SaveSlots.new(SLOTS).delete(slot)


func _button(node: String) -> Button:
	return _menu.get_node("%" + node) as Button


func _shown(node: String) -> bool:
	return (_menu.get_node("%" + node) as Control).is_visible_in_tree()


func _status() -> String:
	return (_menu.get_node("%OnlineStatus") as Label).text


func _box() -> LineEdit:
	return _menu.get_node("%Theirs") as LineEdit


func test_join_is_there_and_no_host() -> void:
	check(_button("Join").is_visible_in_tree() and _menu.get_node_or_null("%Host") == null, "Join online shows, and no Host")
	check(not _shown("Online"), "the online box is closed")
	check_equal(_sent, [], "nothing is asked of anyone before a press")
	_bus.online_changed.emit(&"code", "a code", &"", {})
	check(not _shown("Online"), "and what net/ says to a closed box opens nothing")


func test_join_asks_nothing_until_connect() -> void:
	_button("Join").pressed.emit()
	check_equal(_sent, [], "Join alone asks nothing: no machine is talked to before a code is given")
	check(_shown("TheirsRow") and _status().contains("Online in their pause menu"), "the box for the code, and where it is found")
	_button("Connect").pressed.emit()
	check_equal(_sent, [], "Connect with an empty box asks nothing")
	_box().text = " k7rmx\n"
	_box().text_submitted.emit(_box().text)
	check_equal(_sent, [[&"join", 0, " k7rmx\n"]], "Enter in the box is Connect: the code passed on as it is")
	_bus.online_changed.emit(&"making", "", &"", {})
	check(not _shown("TheirsRow") and _status() == "Connecting...", "the box goes meanwhile")
	_bus.online_changed.emit(&"failed", "", OnlineWhy.NO_ROOM, {OnlineWhy.ROOM: "ABCDE"})
	check(_shown("TheirsRow") and _status().begins_with("There is no room with the code ABCDE."), "failed: why, and the box again for another try (%s)" % _status())
	_bus.online_changed.emit(&"failed", "", &"a name the menu has never heard", {})
	check(_status().begins_with("That didn't work.") and _status().contains("try again"), "a reason with no words still says it failed, never the name (%s)" % _status())
	_box().text = "SM1.other"
	_button("Connect").pressed.emit()
	check_equal(_sent.back(), [&"join", 0, "SM1.other"], "another code may be given")


func test_cancel_closes_the_box_and_says_so() -> void:
	_button("Join").pressed.emit()
	_button("Cancel").pressed.emit()
	check_equal(_sent.back(), [&"leave", 0], "Cancel says the player gave up")
	check(not _shown("Online") and _shown("Join") and _shown("Play"), "the box closes; the buttons are back")


func test_the_open_box_hushes_the_huds_online_line() -> void:
	var line := OnlineLineScript.new()
	root.add_child(own(line))
	line.bind(_bus)
	_button("Join").pressed.emit()
	_bus.online_changed.emit(&"failed", "", OnlineWhy.NO_SERVER, {})
	check(_status().begins_with("Could not reach the game's server.") and not line.visible, "the box says why it failed; the line over the menu does not say it again")
	_button("Cancel").pressed.emit()
	_bus.online_changed.emit(&"failed", "", OnlineWhy.NO_SERVER, {})
	check(line.visible, "the box closed: the line speaks again")
	_button("Join").pressed.emit()
	check(not line.visible, "open again: hushed")
	root.remove_child(_menu)
	check(line.visible, "the menu gone (a run starts): the line speaks")
	root.add_child(_menu)


func _paste_keys() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_V
	event.ctrl_pressed = true
	event.pressed = true
	return event


func test_a_paste_replaces_what_the_box_holds() -> void:
	var clipboard: Array[String] = ["SM1.first"]
	_menu.set("clipboard_reader", func() -> String: return clipboard[0])
	_menu.set("clipboard_is_late", false)
	_button("Join").pressed.emit()
	_button("Paste").pressed.emit()
	check_equal(_box().text, "SM1.first", "Paste fills the box from the clipboard")
	clipboard[0] = "SM1.second"
	_box().gui_input.emit(_paste_keys())
	check_equal(_box().text, "SM1.second", "the paste keys in the box replace it: a second paste never adds to the first")
	clipboard[0] = ""
	_button("Paste").pressed.emit()
	check_equal(_box().text, "SM1.second", "an empty clipboard leaves the box as it is")
	clipboard[0] = "x".repeat(40000)
	_button("Paste").pressed.emit()
	check_equal(_box().text.length(), _box().max_length, "a huge clipboard is cut to the box's limit")


## A browser hands the clipboard over a moment after it is asked for: the box is filled when it
## has come, from one press.
func test_a_paste_in_a_browser_fills_the_box_when_the_text_arrives() -> void:
	var asked: Array[int] = [0]
	var arrived: Array[String] = ["what was copied before"]
	_menu.set("clipboard_reader", func() -> String:
		asked[0] += 1
		# The first ask only starts the read; the text is there from the second.
		return arrived[0] if asked[0] == 1 else "SM1.fresh")
	_menu.set("clipboard_is_late", true)
	_button("Join").pressed.emit()
	_box().gui_input.emit(_paste_keys())
	check_equal([asked[0], _box().text], [1, ""], "asked for at once, and the stale text is not shown")
	var wait: float = float(_menu.get("PASTE_WAIT"))
	_menu.call("_process", wait * 0.5)
	check_equal(_box().text, "", "not yet")
	_menu.call("_process", wait * 0.6)
	check_equal(_box().text, "SM1.fresh", "a moment later the box holds the pasted code")
	for i in 10:
		_menu.call("_process", wait)
	check(asked[0] <= 1 + int(_menu.get("PASTE_CHECKS")) and not _menu.is_processing(), "and the clipboard is read only a few times (%d)" % asked[0])


func test_the_box_holds_no_more_than_a_code_could_be() -> void:
	check(_box().max_length > 0 and _box().max_length >= NetCode.MAX_CHARS, "the code box has a limit, and a code fits it (%d)" % _box().max_length)


func test_the_menu_names_nothing_of_a_network() -> void:
	var source: String = FileAccess.get_file_as_string(MENU_SCRIPT)
	for word: String in ["NetPlay", "NetRtc", "NetHost", "NetClient", "WebRTC", "res://net/"]:
		check(not source.contains(word), "the main menu does not name %s" % word)


## The longest reasons, at the largest text: Cancel stays above the prompts, the name giving way.
func test_cancel_stays_in_view_under_a_long_reason() -> void:
	var was: int = UiText.text_size
	UiText.apply(TextSize.LARGE)
	_button("Join").pressed.emit()
	var status: Label = _menu.get_node("%OnlineStatus") as Label
	status.text = "The two machines could not reach each other. ".repeat(8)
	for i in 4:
		await process_frame
	var bottom: float = _button("Cancel").get_global_rect().end.y
	var room: float = root.get_visible_rect().size.y
	var named: bool = (_menu.get_node("%Logo") as Control).visible
	status.text = "Short."
	for i in 4:
		await process_frame
	var back: bool = (_menu.get_node("%Logo") as Control).visible
	UiText.apply(was)
	check(bottom < room - 40.0, "Cancel ends at %.0f of %.0f" % [bottom, room])
	check(not named and back, "the name gave way, and is back with a short line")


## The friend's start screen comes in the box's place, and the box again when it is over; Back there gives it up.
func test_the_friend_s_start_screen_takes_the_box_s_place() -> void:
	_button("Join").pressed.emit()
	var party: Control = _menu.get_node("PartyScreen") as Control
	_bus.online_party_shown.emit(PartyTold.new())
	check(party.visible and not _shown("Online"), "the spots, and no box")
	_bus.online_party_shown.emit(null)
	_bus.online_changed.emit(&"failed", "", OnlineWhy.HOST_LEFT, {})
	check(not party.visible and _shown("Online") and _shown("TheirsRow"), "over: the box says why (%s)" % _status())
	_bus.online_party_shown.emit(PartyTold.new())
	var back := InputEventAction.new()
	back.action = &"ui_cancel"
	back.pressed = true
	back.device = 3
	party._unhandled_input(back)
	check_equal([party.visible, _shown("Online"), _button("Play").is_visible_in_tree()], [false, false, true], "back: the menu")
	check_equal(_sent, [[&"leave", 0]], "and the friend's game is left")


## The game this machine was in last (docs/milestones/online-runs.md, step 5).
func test_join_again_shows_only_while_it_can() -> void:
	check(not _shown("Again"), "nothing to join again")
	_bus.online_rejoin_requested.connect(func(player: int) -> void: _sent.append([&"rejoin", player]))
	_bus.online_way_back_told.emit(true)
	check(_shown("Again") and not _shown("Hint"), "offered, in the hint's place")
	_button("Again").pressed.emit()
	check_equal(_sent, [[&"rejoin", 0]], "asked")
	_bus.online_changed.emit(&"making", "", &"", {})
	check(_shown("Online") and not _shown("Again") and _status() == "Connecting...", "the online box says how it goes")
	_bus.online_changed.emit(&"failed", "", OnlineWhy.CODE_RAN_OUT, {})
	check(_shown("TheirsRow"), "and takes another code when that one is out")


func test_the_menu_asks_whether_it_can() -> void:
	var asked: Array[bool] = []
	_bus.online_way_back_asked.connect(func() -> void:
		asked.append(true)
		_bus.online_way_back_told.emit(true))
	var other: Control = own(MenuScene.instantiate()) as Control
	other.set("events", _bus)
	other.set("slots", SaveSlots.new(SLOTS))
	root.add_child(other)
	check_equal(asked, [true] as Array[bool], "once, as it comes up")
	check((other.get_node("%Again") as Button).is_visible_in_tree(), "and shows it at once")

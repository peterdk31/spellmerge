extends "res://tests/support/suite.gd"
## The code others join a party by (hud/widgets/room_code.gd): what it shows as the room opens, closes and is gone.

const EventsScript := preload("res://core/events/events.gd")
const OnlineWords := preload("res://hud/widgets/online_words.gd")
const RoomCodeScript := preload("res://hud/widgets/room_code.gd")
## The room the pause menu's card and the start screen's column give it.
const WIDE_ENOUGH: Dictionary[int, float] = {RoomCodeScript.Lay.TALL: 180.0, RoomCodeScript.Lay.WIDE: 360.0}

var _bus: EventsScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript


func _made(lay: RoomCodeScript.Lay) -> RoomCodeScript:
	var room := own(RoomCodeScript.new(lay)) as RoomCodeScript
	root.add_child(room)
	room.set_process(false)
	room.bind(_bus, null)
	room.size = Vector2(WIDE_ENOUGH[lay], room.full_size().y)
	return room


func _say(room: RoomCodeScript, state: StringName, code: String = "", left_s: int = -1, reason: StringName = &"") -> void:
	_bus.online_room_changed.emit(state, code, left_s, reason)
	for i in 30:
		room.step(1.0 / 60.0)


func test_a_room_closed_on_purpose_keeps_its_last_look() -> void:
	var room: RoomCodeScript = _made(RoomCodeScript.Lay.WIDE)
	_say(room, EventsScript.ROOM_OPEN, "K7RMX", 900)
	_say(room, EventsScript.ROOM_SHUT)
	check(not room.is_open() and room.shown().code == "K7RMX", "it fades as it was, never to another code's words")
	room.show_at_once()
	check_equal([room.shown().code, room.shown().lines[0]], ["", RoomCodeScript.MAKING], "opened anew: a code is on its way")


func test_nothing_is_made_anew_while_nothing_changed() -> void:
	var room: RoomCodeScript = _made(RoomCodeScript.Lay.TALL)
	_say(room, EventsScript.ROOM_OPEN, "K7RMX", 900)
	var look: RefCounted = room.shown()
	for i in 30:
		room.step(1.0 / 60.0)
	check(room.shown() == look, "the same look")
	room._process(61.0)
	for i in 30:
		room.step(1.0 / 60.0)
	check_equal(room.shown().lines[1], "Works for 14 more minutes.", "a minute later its time is another")


## Every sentence there is, at the largest text: in the widget's room, whole.
func test_why_a_room_is_gone_fits_in_both_lays() -> void:
	var was: int = UiText.text_size
	for text_size: int in [TextSize.DEFAULT, TextSize.LARGE]:
		UiText.apply(text_size)
		for lay: RoomCodeScript.Lay in [RoomCodeScript.Lay.TALL, RoomCodeScript.Lay.WIDE]:
			var room: RoomCodeScript = _made(lay)
			var beside: float = room._cells_size().x + RoomCodeScript.SIDE_GAP if lay == RoomCodeScript.Lay.WIDE else 0.0
			for reason: StringName in [OnlineWhy.CODE_RAN_OUT, OnlineWhy.NO_SERVER, OnlineWhy.SERVER_FAILED, OnlineWhy.ROOM_CLOSED, OnlineWhy.NO_LINK]:
				_say(room, EventsScript.ROOM_GONE, "", -1, reason)
				var said: PackedStringArray = room.shown().gone
				check_equal(" ".join(said), OnlineWords.said(reason, {}), "all of it is said")
				check(said.size() * RoomCodeScript._line_height() <= room.size.y, "%s at size %d: %d lines in %s" % [reason, text_size, said.size(), room.size])
				for line: String in said:
					check(beside + RoomCodeScript._text_width(line) <= room.size.x, "%s at size %d: %s" % [reason, text_size, line])
	UiText.apply(was)

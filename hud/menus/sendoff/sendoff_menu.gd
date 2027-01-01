extends "res://hud/menus/list_menu.gd"
## A seat's menu at a Sendoff's slingshot (docs/milestones/kept-staffs.md, KS3): a row a staff of its body
## (`sendoff_row.gd`), and over them what sending one means. It is a `list_menu.gd` (how it opens, moves and looks);
## nodes Root/Sendoff1 to Root/Sendoff4.
##
## **No staff goes by one press:** A on a row asks, and A again sends it (`staff_send_requested`). With a full rack A on a
## staff shows the rack's instead, and the one chosen there, asked the same way, comes down for it. Moving on, or B, takes
## a question back; B then goes back from the rack, and then closes it. It closes as the staff goes.

const RowScript := preload("res://hud/menus/sendoff/sendoff_row.gd")

const TITLE_TEXT: String = "Send a staff home"
const SURE_TEXT: String = "Send it home?"
const RACK_TEXT: String = "Which one comes down?"
const RACK_SURE_TEXT: String = "Take it down for good?"
## Under the title: what sending does, and what a full rack means.
const HEAD_TEXTS: Array[String] = ["It hangs in the hub after this run.", "You play on without it."]
const RACK_HEAD_TEXTS: Array[String] = ["The rack is full.", "One must make room, and is gone."]
## A staff lent from the rack (the view's `home`; KS4): it hangs there again after the run as it is.
const HOME_TEXT: String = "It goes home by itself"
const HOME_NOTE: String = "From the rack"
const REFUSED_TEXTS: Dictionary = {
	&"reach": "Move closer to the slingshot",
	&"sent": "You sent one from here",
	&"no_staff": "You no longer have that staff",
	&"full": "The rack changed. Choose again",
	&"home": HOME_TEXT,
}
const CHOOSE_WORD: String = "Choose"
const SEND_WORD: String = "Send"
const CLOSE_WORD: String = "Close"
const BACK_WORD: String = "Back"
const HEAD_ROLE: UiText.Role = UiText.Role.LABEL
const HEAD_GAP: float = 3.0
const NONE: int = -1

## Finds what its staffs have built in (the HUD's registry).
var registry: Node = null
## What it may send, and the full rack (empty: it has room).
var _staffs: Array[Dictionary] = []
var _rack: Array[Dictionary] = []
## The staff (its number) the rack's list is open for (NONE: the staffs' list is shown).
var _for_staff: int = NONE
## The row A was pressed on once (its key; empty: none).
var _asked: Dictionary = {}


func bind(events: EventsScript, ui_focus: UIFocusScript) -> void:
	super(events, ui_focus)
	if _events != null:
		ViewLater.hear(_events.sendoff_near_changed, _on_sendoff_near_changed)
		ViewLater.hear(_events.staff_sent_home, _on_staff_sent_home)
		ViewLater.hear(_events.staff_send_refused, _on_staff_send_refused)


func open_menu() -> bool:
	if is_open():
		return false
	_asked = {}
	_for_staff = NONE
	_items = _staffs.duplicate()
	return super()


## True while it asks whether to go through with the row focused, and while it shows the rack (tests).
func is_asking() -> bool:
	return _open and not _asked.is_empty()


func is_at_rack() -> bool:
	return _open and _for_staff != NONE


func _on_sendoff_near_changed(player: int, near: bool, _at: Vector2, staffs: Array[Dictionary], rack: Array[Dictionary]) -> void:
	if player != index:
		return
	_staffs = staffs
	_rack = rack
	if _rack.is_empty() or not _staffs.any(func(staff: Dictionary) -> bool: return staff["number"] == _for_staff):
		_for_staff = NONE
	_take_items(near, _staffs if _for_staff == NONE else _rack)
	if _open and (_asked.is_empty() or _asked != _key_of(_window.focus())):
		_ask({})


func _on_staff_sent_home(player: int, _staff: KeptStaff, _instead: KeptStaff, _at: Vector2) -> void:
	if player == index:
		_pending = false
		close_menu()


func _on_staff_send_refused(player: int, reason: StringName) -> void:
	if player == index:
		_pending = false
		_ask({})
		_say(String(REFUSED_TEXTS.get(reason, TITLE_TEXT)))


## Ask whether to go through with `item` (empty: ask no more).
func _ask(item: Dictionary) -> void:
	_asked = _item_key(item) if not item.is_empty() else {}
	_say(_title_text())
	_show_actions(true)


## The list of the rack for staff `number` (NONE: the staffs' again, the focus back on the one it was for).
func _show_rack(number: int) -> void:
	var back_to: Dictionary = {"number": _for_staff}
	_for_staff = number
	_window.focus_to(0)
	_take_items(_near, _staffs if number == NONE else _rack)
	var again: int = _find(back_to)
	if again >= 0:
		_window.focus_to(again)
		_list.place(_pitch())
		_slide_rim()
	_ask({})


func _choose(item: Dictionary) -> void:
	UiSounds.send(_events, UiSounds.CHOOSE)
	if item.get("home", false):
		_say(HOME_TEXT)
	elif _for_staff == NONE and not _rack.is_empty():
		_show_rack(int(item["number"]))
	elif _asked != _item_key(item):
		_ask(item)
	elif _events != null:
		_pending = true
		var number: int = _for_staff if _for_staff != NONE else int(item["number"])
		_events.staff_send_requested.emit(index, number, int(item.get("peg", NONE)))


func _focus_moved() -> void:
	_ask({})


func _step_back() -> bool:
	if _pending:
		return false
	if not _asked.is_empty():
		_ask({})
		return true
	if _for_staff != NONE:
		_show_rack(NONE)
		return true
	return false


func _new_row() -> Control:
	return RowScript.new()


func _row_width() -> float:
	return RowScript.WIDTH


func _row_height() -> float:
	return RowScript.row_height()


func _show_row(row: Control, item: Dictionary) -> void:
	var view: Dictionary = item
	if item.get("home", false):
		view = item.duplicate()
		view.merge({"note": HOME_NOTE, "note_ramp": index})
	(row as RowScript).registry = registry
	(row as RowScript).show_staff(view, index)


func _item_key(item: Dictionary) -> Dictionary:
	return {"peg": item["peg"]} if item.has("peg") else {"number": item.get("number")}


func _title_text() -> String:
	if _for_staff != NONE:
		return RACK_TEXT if _asked.is_empty() else RACK_SURE_TEXT
	return TITLE_TEXT if _asked.is_empty() else SURE_TEXT


func _choose_word() -> String:
	return CHOOSE_WORD if _asked.is_empty() else SEND_WORD


func _close_word() -> String:
	return CLOSE_WORD if _asked.is_empty() and _for_staff == NONE else BACK_WORD


static func _line() -> float:
	return ceilf(UiText.font().get_height(UiText.size_of(HEAD_ROLE)))


func _head_height() -> float:
	return _line() * HEAD_TEXTS.size() + HEAD_GAP


func _draw_head(at: Rect2) -> void:
	var font: Font = UiText.font()
	var words_size: int = UiText.size_of(HEAD_ROLE)
	var texts: Array[String] = HEAD_TEXTS if _for_staff == NONE else RACK_HEAD_TEXTS
	for line in texts.size():
		draw_string(font, (at.position + Vector2(0.0, _line() * line + font.get_ascent(words_size))).round(), texts[line], HORIZONTAL_ALIGNMENT_LEFT, at.size.x, words_size, HudArt.TEXT_MUTED)

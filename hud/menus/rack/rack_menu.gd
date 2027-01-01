extends "res://hud/menus/list_menu.gd"
## A seat's menu at the hub's rack (docs/milestones/kept-staffs.md, KS4): a row a staff the save keeps
## (`hud/menus/sendoff/sendoff_row.gd`), with who takes it along. It is a `list_menu.gd` (how it opens, moves and looks);
## nodes Root/Rack1 to Root/Rack4.
##
## A on a staff takes it along into the next run, and A on the one this seat has hangs it back
## (`rack_take_requested`); one another player has says so and sends nothing. It stays open: the rows follow the rack as
## it is told (`rack_told`), whoever changed it. It closes on B, or as its seat walks off (`place_near_changed`).

const RowScript := preload("res://hud/menus/sendoff/sendoff_row.gd")
const PLACE: StringName = PropBase.PLACE_STAFF_RACK

const TITLE_TEXT: String = "Take a staff along"
## Under the title: what it means, and what of it stays.
const HEAD_TEXTS: Array[String] = ["It takes your build's cards.", "After the run it hangs here again."]
const YOURS: String = "With you"
const THEIRS: String = "Player %d"
const TAKEN_TEXT: String = "Player %d takes that one"
const REFUSED_TEXTS: Dictionary = {
	&"reach": "Move closer to the rack",
	&"no_staff": "That staff is not here",
	&"taken": "Another player takes that one",
	&"given": "Get your staff back first",
	&"busy": "Not in the middle of a spell",
}
const TAKE_WORD: String = "Take along"
const BACK_WORD: String = "Hang back"
const NO_WORD: String = "Taken"
const HEAD_ROLE: UiText.Role = UiText.Role.LABEL
const HEAD_GAP: float = 3.0
const NONE: int = -1

## Finds a staff's look by its id (the HUD's registry).
var registry: Node = null
## Whether its seat stands at the rack, and the rack's staffs, a view each.
var _at_rack: bool = false
var _staffs: Array[Dictionary] = []


func bind(events: EventsScript, ui_focus: UIFocusScript) -> void:
	super(events, ui_focus)
	if _events != null:
		ViewLater.hear(_events.rack_told, _on_rack_told)
		ViewLater.hear(_events.rack_refused, _on_rack_refused)
		ViewLater.hear(_events.place_near_changed, _on_place_near_changed)


func _on_rack_told(_stands: bool, _at: Vector2, staffs: Array[KeptStaff], takes: PackedInt32Array) -> void:
	_staffs = []
	for peg in staffs.size():
		var base: StaffBase = Inventory.staff_content(registry, staffs[peg].id) if registry != null else null
		# A staff this build has no longer hangs there unseen: it can't be taken.
		if base == null:
			continue
		var seat: int = takes.find(peg)
		_staffs.append({
			"peg": peg, "name": staffs[peg].to_stack(base, peg).shown_name(), "staff": base, "numbers": staffs[peg].numbers, "taker": seat,
			"note": "" if seat == NONE else YOURS if seat == index else THEIRS % (seat + 1), "note_ramp": seat,
		})
	_pending = false
	_refresh()


func _on_place_near_changed(player: int, place: StringName, _at: Vector2) -> void:
	if player == index:
		_at_rack = place == PLACE
		_refresh()


func _refresh() -> void:
	_take_items(_at_rack, _staffs)
	if _open:
		_say(_title_text())
		_show_actions(true)


func _on_rack_refused(player: int, reason: StringName) -> void:
	if player == index:
		_pending = false
		_say(String(REFUSED_TEXTS.get(reason, TITLE_TEXT)))


func _choose(item: Dictionary) -> void:
	UiSounds.send(_events, UiSounds.CHOOSE)
	var taker: int = item["taker"]
	if taker != NONE and taker != index:
		_say(TAKEN_TEXT % (taker + 1))
	elif _events != null:
		_pending = true
		_events.rack_take_requested.emit(index, int(item["peg"]))


func _focus_moved() -> void:
	_say(_title_text())
	_show_actions(true)


func _new_row() -> Control:
	return RowScript.new()


func _row_width() -> float:
	return RowScript.WIDTH


func _row_height() -> float:
	return RowScript.row_height()


func _show_row(row: Control, item: Dictionary) -> void:
	(row as RowScript).show_staff(item, index)


func _item_key(item: Dictionary) -> Dictionary:
	return {"peg": item["peg"]}


func _title_text() -> String:
	return TITLE_TEXT


func _choose_word() -> String:
	var taker: int = int(_focused().get("taker", NONE))
	return TAKE_WORD if taker == NONE else BACK_WORD if taker == index else NO_WORD


static func _line() -> float:
	return ceilf(UiText.font().get_height(UiText.size_of(HEAD_ROLE)))


func _head_height() -> float:
	return _line() * HEAD_TEXTS.size() + HEAD_GAP


func _draw_head(at: Rect2) -> void:
	var font: Font = UiText.font()
	var words_size: int = UiText.size_of(HEAD_ROLE)
	for line in HEAD_TEXTS.size():
		draw_string(font, (at.position + Vector2(0.0, _line() * line + font.get_ascent(words_size))).round(), HEAD_TEXTS[line], HORIZONTAL_ALIGNMENT_LEFT, at.size.x, words_size, HudArt.TEXT_MUTED)

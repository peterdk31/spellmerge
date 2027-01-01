extends "res://hud/menus/rack/staffs_menu.gd"
## A seat's menu at the hub's rack (docs/milestones/kept-staffs.md, KS4, KS6): a row a staff the save keeps, with who takes
## it along, and behind A on one its sheet (`rack_sheet.gd`): taking it along, growing its numbers with Heartwood, and
## undoing that, which asks first. How it follows the rack is `staffs_menu.gd`'s; nodes Root/Rack1 to Root/Rack4. Taking
## has its own command (`rack_take_requested`) and its own refusals (`rack_refused`).

const SheetScript := preload("res://hud/menus/rack/rack_sheet.gd")
const PLACE: StringName = PropBase.PLACE_STAFF_RACK

const TITLE_TEXT: String = "Your staffs"
const SURE_TEXT: String = "Undo all it has grown?"
## The same where the Staffsmith built cards into it, which go too.
const SURE_CARDS_TEXT: String = "Undo all, its cards too?"
## Under the title: what taking one means, and what of it stays.
const HEAD_TEXTS: Array[String] = ["One goes with you, with your build's cards.", "After the run it hangs here again."]
const TAKEN_TEXT: String = "Player %d takes that one"
const REFUSED_TEXTS: Dictionary = {
	&"reach": "Move closer to the rack",
	&"no_staff": "That staff is not here",
	&"taken": "Another player takes that one",
	&"busy": "Not in the middle of a spell",
}

## The peg this seat was last told to take (an answer to its own taking).
var _mine: int = NONE


func bind(events: EventsScript, ui_focus: UIFocusScript) -> void:
	super(events, ui_focus)
	if _events != null:
		ViewLater.hear(_events.rack_refused, _on_rack_refused)


func place_id() -> StringName:
	return PLACE


func _staffs_title() -> String:
	return TITLE_TEXT


func _sure_text() -> String:
	var kept: KeptStaff = _shown().get("kept") as KeptStaff
	return SURE_TEXT if kept == null or kept.numbers.built_in.is_empty() else SURE_CARDS_TEXT


func _sheet_rows(staff: Dictionary) -> Array[Dictionary]:
	return SheetScript.rows_of(staff["kept"], staff["taker"], index, _heartwood, StaffUpgrades.of(registry), _is_fixed(staff))


func _head_texts(staff: Dictionary) -> Array[String]:
	if staff.is_empty():
		return HEAD_TEXTS
	var sigils: Array[StringName] = staff["sigils"]
	if _is_fixed(staff):
		# It has nothing to grow: the room is for what it does.
		var cards: String = BuiltInLook.lines_of(staff["staff"] as StaffBase, registry)
		var does: String = cards if cards != "" else BuiltInLook.sigil_lines_of(sigils, registry)
		if does != "":
			return _wrapped(does)
	var texts: Array[String] = [SheetScript.head_of(_is_fixed(staff))]
	var built_in: String = BuiltInLook.words_of(staff.get("staff") as StaffBase, registry)
	if built_in == "":
		built_in = BuiltInLook.sigil_words_of(sigils, registry)
	if built_in != "":
		texts.append(built_in)
	return texts


## What another player changed is no answer to this seat: its place act has its own event, its taking shows in `takes`.
func _heard_takes(takes: PackedInt32Array) -> void:
	var mine: int = takes[index] if index < takes.size() else NONE
	if mine != _mine:
		_mine = mine
		if not _acting:
			_pending = false


func _on_rack_refused(player: int, reason: StringName) -> void:
	if player == index:
		_pending = false
		_say(String(REFUSED_TEXTS.get(reason, _title_text())))


## The number that grew glows.
func _done(row_id: StringName) -> void:
	super(row_id)
	for row in _rows:
		if (row as RowScript).view.get("key", &"") == row_id:
			(row as RowScript).shine()


func _do(item: Dictionary) -> void:
	var taker: int = _shown()["taker"]
	if item["key"] == SheetScript.TAKE:
		UiSounds.send(_events, UiSounds.CHOOSE)
		if taker != NONE and taker != index:
			_say(TAKEN_TEXT % (taker + 1))
		else:
			_send(func() -> void: _events.rack_take_requested.emit(index, _peg))
	elif not item.has("price"):
		_say(GrowRow.TOP)
	elif item["short"]:
		_say(GrowRow.SHORT)
	elif item["key"] == UngrowRow.ID and not _asked:
		_ask(true)
	else:
		_act(item["key"], _peg)

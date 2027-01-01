extends "res://hud/menus/list_menu.gd"
## A seat's menu at the hub's rack (docs/milestones/kept-staffs.md, KS4, KS6): a row a staff the save keeps, with who takes
## it along, and behind A on one its sheet (`rack_sheet.gd`): taking it along, growing its numbers with Heartwood, and
## undoing that. It is a `list_menu.gd` (how it opens, moves and looks); nodes Root/Rack1 to Root/Rack4.
##
## **A on the sheet** takes the staff along or hangs the seat's own back (`rack_take_requested`), or asks the one place
## command of the hub for the row (`place_act_requested`, its arg the peg), which Progression answers (`place_act_done`).
## What can't be done says why and sends nothing. Undoing asks first. B goes back to the staffs, then closes. It stays open
## and follows the rack and the Heartwood as they are told (`rack_told`, `hub_meta_told`), whoever changed them, and closes
## as its seat walks off (`place_near_changed`).

const RowScript := preload("res://hud/menus/rack/rack_row.gd")
const SheetScript := preload("res://hud/menus/rack/rack_sheet.gd")
const PLACE: StringName = PropBase.PLACE_STAFF_RACK

const TITLE_TEXT: String = "Your staffs"
const SURE_TEXT: String = "Undo all it has grown?"
## Under the title: what taking one means, and what of it stays.
const HEAD_TEXTS: Array[String] = ["One goes with you, with your build's cards.", "After the run it hangs here again."]
const YOURS: String = "With you"
const THEIRS: String = "Player %d"
const TAKEN_TEXT: String = "Player %d takes that one"
const REFUSED_TEXTS: Dictionary = {
	&"reach": "Move closer to the rack",
	&"no_staff": "That staff is not here",
	&"taken": "Another player takes that one",
	&"busy": "Not in the middle of a spell",
}
const LOOK_WORD: String = "Look at"
const BACK_WORD: String = "Back"
const HEAD_ROLE: UiText.Role = UiText.Role.LABEL
const HEAD_GAP: float = 3.0
const WOOD_ICON: float = 10.0
const NONE: int = -1
## The share of its way to a new room it goes in a frame.
const GLIDE: float = 0.25

## Finds a staff's look and what grows it (the HUD's registry).
var registry: Node = null
## Whether its seat stands at the rack, and the rack's staffs, a view each.
var _at_rack: bool = false
var _staffs: Array[Dictionary] = []
## The Heartwood the hub has now.
var _heartwood: int = 0
## The peg of the staff whose sheet is open (NONE: the staffs), and whether its undoing was asked for once.
var _peg: int = NONE
var _asked: bool = false
## Whether what was sent and is not answered yet is a place act.
var _acting: bool = false
## Where its bottom middle stands now, and the peg this seat was last told to take (an answer to its own taking).
var _foot: Vector2 = Vector2.ZERO
var _mine: int = NONE
## The peg last told as looked at.
var _looked: int = NONE


func bind(events: EventsScript, ui_focus: UIFocusScript) -> void:
	super(events, ui_focus)
	if _events != null:
		ViewLater.hear(_events.rack_told, _on_rack_told)
		ViewLater.hear(_events.rack_refused, _on_rack_refused)
		ViewLater.hear(_events.place_near_changed, _on_place_near_changed)
		ViewLater.hear(_events.place_act_done, _on_place_act_done)
		ViewLater.hear(_events.hub_meta_told, _on_hub_meta_told)


func open_menu() -> bool:
	if is_open():
		return false
	_peg = NONE
	_asked = false
	_acting = false
	_items = _staffs.duplicate()
	var opened: bool = super()
	_tell_looked()
	return opened


## The peg of the staff whose sheet is open (NONE: the staffs; for tests and screenshots).
func sheet_of() -> int:
	return _peg if _open else NONE


func step() -> void:
	super()
	if visible and _foot != _stands_at():
		var to: Vector2 = _stands_at()
		_foot = to if _foot.distance_to(to) < 0.5 else _foot.lerp(to, GLIDE)
		_apply_height()
	for row in _rows:
		(row as RowScript).step(FRAME)


func _on_rack_told(_stands: bool, _at: Vector2, staffs: Array[KeptStaff], takes: PackedInt32Array) -> void:
	_staffs = []
	for peg in staffs.size():
		var base: StaffBase = Inventory.staff_content(registry, staffs[peg].id) if registry != null else null
		# A staff this build has no longer hangs there unseen: it can't be taken.
		if base == null:
			continue
		var seat: int = takes.find(peg)
		_staffs.append({
			"peg": peg, "name": staffs[peg].to_stack(base, peg).shown_name(), "staff": base, "numbers": staffs[peg].numbers, "sigils": staffs[peg].sigils, "taker": seat, "kept": staffs[peg],
			"note": "" if seat == NONE else YOURS if seat == index else THEIRS % (seat + 1), "note_ramp": seat,
		})
	# What another player changed is no answer to this seat: its place act has its own event, its taking shows in `takes`.
	var mine: int = takes[index] if index < takes.size() else NONE
	if mine != _mine:
		_mine = mine
		if not _acting:
			_pending = false
	_refresh()


func _on_hub_meta_told(meta: RunMeta) -> void:
	_heartwood = meta.heartwood
	_refresh()


func _on_place_near_changed(player: int, place: StringName, _at: Vector2) -> void:
	if player == index:
		_at_rack = place == PLACE
		_refresh()


## The view of the staff whose sheet is open (empty: none, or it hangs there no more).
func _shown() -> Dictionary:
	for staff in _staffs:
		if staff["peg"] == _peg:
			return staff
	return {}


func _refresh() -> void:
	_lay_items()
	_tell_looked()


func _lay_items() -> void:
	var was: Dictionary = _key_of(_window.focus())
	var staff: Dictionary = _shown()
	if staff.is_empty():
		_peg = NONE
		_take_items(_at_rack, _staffs)
	else:
		var kept: KeptStaff = staff["kept"]
		_take_items(_at_rack, SheetScript.rows_of(kept, staff["taker"], index, _heartwood, StaffUpgrades.of(registry), _is_fixed(staff)))
	if _open:
		# A question whose row is gone (another player undid it) is not asked of the row now there.
		if _key_of(_window.focus()) != was:
			_asked = false
		_say(_title_text())
		_show_actions(true)


## The peg this seat looks at is told as it changes: the rack lifts its staff (`rack_looked`; NONE: its menu is closed).
func _tell_looked() -> void:
	var peg: int = NONE if not _open else _peg if _peg != NONE else int(_focused().get("peg", NONE))
	if peg != _looked:
		_looked = peg
		if _events != null:
			_events.rack_looked.emit(index, peg)


func _on_closed(player: int) -> void:
	super(player)
	_tell_looked()


## It stands on its room's bottom and unrolls upward: the rack is over its seat's body, and stays in sight.
func _apply_height() -> void:
	super()
	position = Vector2(roundf(_foot.x - size.x * 0.5), maxf(roundf(_foot.y) - size.y, 0.0))


func _place() -> void:
	_foot = _stands_at()
	_apply_height()


## Where its bottom middle stands in its room.
func _stands_at() -> Vector2:
	var space: Rect2 = _space()
	return Vector2(space.get_center().x, space.end.y)


## Its room changed (its corner slides, a seat came or went): refitted, it glides there (`step`).
func move_room(next: Rect2) -> void:
	if next == room:
		return
	super(next)
	_apply_height()


func is_moving() -> bool:
	return super() or (visible and _foot != _stands_at())


func _is_fixed(staff: Dictionary) -> bool:
	return (staff["staff"] as StaffBase).unique


## Show the sheet of the staff of peg `peg` (NONE: the staffs again, the focus back on the one it was of).
func _show_sheet(peg: int) -> void:
	var back_to: Dictionary = {"peg": _peg}
	_peg = peg
	_asked = false
	_window.focus_to(0)
	_lay_items()
	var again: int = _find(back_to)
	if again >= 0:
		_window.focus_to(again)
		_list.place(_pitch())
		_slide_rim()
	_show_actions(true)
	_tell_looked()


func _on_rack_refused(player: int, reason: StringName) -> void:
	if player == index:
		_pending = false
		_say(String(REFUSED_TEXTS.get(reason, _title_text())))


## Progression did what was asked for (its number glows), or says why not.
func _on_place_act_done(player: int, place: StringName, row_id: StringName, why: String) -> void:
	if player != index or place != PLACE:
		return
	_pending = false
	_acting = false
	if why != "":
		_say(why)
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	for row in _rows:
		if (row as RowScript).view.get("key", &"") == row_id:
			(row as RowScript).shine()


func _choose(item: Dictionary) -> void:
	if _peg == NONE:
		UiSounds.send(_events, UiSounds.CHOOSE)
		_show_sheet(int(item["peg"]))
		return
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
		_ask(false)
		_acting = true
		_send(func() -> void: _events.place_act_requested.emit(index, PLACE, item["key"], _peg))


func _send(command: Callable) -> void:
	if _events != null:
		_pending = true
		command.call()


func _ask(on: bool) -> void:
	_asked = on
	_say(_title_text())
	_show_actions(true)


func _focus_moved() -> void:
	_ask(false)
	_tell_looked()


func _step_back() -> bool:
	if _asked:
		_ask(false)
		return true
	if _peg != NONE and not _pending:
		_show_sheet(NONE)
		return true
	return _pending


func _new_row() -> Control:
	return RowScript.new()


func _row_width() -> float:
	return RowScript.WIDTH


func _row_height() -> float:
	return RowScript.row_height()


func _show_row(row: Control, item: Dictionary) -> void:
	(row as RowScript).registry = registry
	(row as RowScript).show_staff(item, index)


func _item_key(item: Dictionary) -> Dictionary:
	return {"peg": item["peg"]} if item.has("peg") else {"key": item.get("key")}


func _title_text() -> String:
	if _asked:
		return SURE_TEXT
	return String(_shown().get("name", TITLE_TEXT))


func _choose_word() -> String:
	return LOOK_WORD if _peg == NONE else String(_focused().get("word", ""))


func _close_word() -> String:
	return super() if _peg == NONE else BACK_WORD


static func _line() -> float:
	return ceilf(UiText.font().get_height(UiText.size_of(HEAD_ROLE)))


func _head_height() -> float:
	return _line() * HEAD_TEXTS.size() + HEAD_GAP


func _draw_head(at: Rect2) -> void:
	var staff: Dictionary = _shown()
	var texts: Array[String] = HEAD_TEXTS
	if not staff.is_empty():
		texts = [SheetScript.head_of(_is_fixed(staff))]
		var built_in: String = BuiltInLook.words_of(staff.get("staff") as StaffBase, registry)
		if built_in == "":
			built_in = BuiltInLook.sigil_words_of(staff["sigils"] as Array[StringName], registry)
		if built_in != "":
			texts.append(built_in)
	var font: Font = UiText.font()
	var words_size: int = UiText.size_of(HEAD_ROLE)
	for line in texts.size():
		draw_string(font, (at.position + Vector2(0.0, _line() * line + font.get_ascent(words_size))).round(), texts[line], HORIZONTAL_ALIGNMENT_LEFT, at.size.x, words_size, HudArt.TEXT_MUTED)
	if not staff.is_empty() and not _is_fixed(staff):
		_draw_heartwood(font, Vector2(at.end.x, at.position.y - WOOD_ICON * 0.5))


## What there is to spend, ending at `right`, by the title.
func _draw_heartwood(font: Font, right: Vector2) -> void:
	var number_size: int = UiText.size_of(RowScript.PRICE_ROLE)
	var said: String = str(_heartwood)
	var width: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
	var icon := Rect2(Vector2(right.x - WOOD_ICON - RowScript.PAD * 2.0, right.y).round(), Vector2(WOOD_ICON, WOOD_ICON))
	draw_texture_rect(RowScript.HeartwoodCount.ICON, icon, false)
	draw_string(font, Vector2(icon.position.x - RowScript.PAD - width, right.y + font.get_ascent(number_size) - 2.0).round(), said, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, RowScript.HeartwoodCount.WARM)

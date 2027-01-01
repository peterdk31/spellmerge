extends "res://hud/menus/rack/staffs_menu.gd"
## A seat's menu at the Staffsmith (docs/milestones/staffsmith.md): a row a staff on the rack, and behind A on one its
## sheet (`smith_sheet.gd`): another card for a place, one more place, the last one taken out again. How it follows the
## rack is `staffs_menu.gd`'s; nodes Root/Smith1 to Root/Smith4.
##
## **The draw** is shown where its card will stand (`card_reel.gd`), from the press on: the sheet already has the card, the
## row tells it only as the icons settle. Any press of the seat's ends it at once. What another player has him do shows at once.

const SmithRowScript := preload("res://hud/menus/smith/smith_row.gd")
const SheetScript := preload("res://hud/menus/smith/smith_sheet.gd")
const ReelScript := preload("res://hud/menus/smith/card_reel.gd")

const TITLE_TEXT: String = "The Staffsmith"
const HEAD_TEXTS: Array[String] = ["\"Cards fall out of slots.\"", "\"They don't fall out of wood.\""]
## A step through his cards for the icons that run past, so no two alike in kind follow one another.
const STRIDE: int = 7

## The draw shown (null: none), and the place of the staff on its sheet it is for.
var _reel: ReelScript = null
var _reel_at: int = NONE
## The card that stood there before, and whether the draw was answered: the answer and the staff with its new card are
## told apart, in either order.
var _reel_was: SpellComponent = null
var _answered: bool = false
## The icons of what he may draw, worked out once.
var _icons: Array[Texture2D] = []


func place_id() -> StringName:
	return Staffsmith.PLACE


func _staffs_title() -> String:
	return TITLE_TEXT


func _sheet_rows(staff: Dictionary) -> Array[Dictionary]:
	return SheetScript.rows_of(staff["kept"], _heartwood, Staffsmith.of(registry), _is_fixed(staff), registry)


## Over a card what it does, else what he says of it.
func _head_texts(staff: Dictionary) -> Array[String]:
	if staff.is_empty():
		return HEAD_TEXTS
	var item: Dictionary = _focused()
	if _reel != null and int(item.get("at", NONE)) == _reel_at:
		return []
	if item.has("about"):
		return _wrapped(item["about"])
	var said: Array[String] = []
	said.assign(item.get("says", []))
	return said


## `words` on as many lines as stand under the title.
func _wrapped(words: String) -> Array[String]:
	var font: Font = UiText.font()
	var words_size: int = UiText.size_of(HEAD_ROLE)
	var lines: Array[String] = [""]
	for word: String in words.split(" ", false):
		var longer: String = word if lines[-1] == "" else "%s %s" % [lines[-1], word]
		if font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size).x <= _row_width() or lines[-1] == "" or lines.size() == HEAD_LINES:
			lines[-1] = longer
		else:
			lines.append(word)
	return lines


func _do(item: Dictionary) -> void:
	if _reel != null:
		_end_reel()
	elif not item.has("price"):
		_say(Staffsmith.FIXED)
	elif item["short"]:
		_say(GrowRow.SHORT)
	elif item["key"] == ClosePlaceRow.ID:
		_act(ClosePlaceRow.ID, Staffsmith.arg_of(_peg))
	else:
		var kept: KeptStaff = _shown()["kept"]
		var opens: bool = item["key"] == OpenPlaceRow.ID
		# A place the wood remembers is no draw.
		if not opens or kept.remembered() == &"":
			_start_reel(kept.places() if opens else int(item["at"]))
		_act(OpenPlaceRow.ID if opens else AnotherCardRow.ID, Staffsmith.arg_of(_peg, 0 if opens else int(item["at"])))


func _start_reel(at: int) -> void:
	if _icons.is_empty():
		var cards: Array[SpellComponent] = Staffsmith.of(registry).cards_of(registry)
		for n in cards.size():
			var card: SpellComponent = cards[n * STRIDE % cards.size()]
			_icons.append(IconDetail.fitting(card.icon, card.icon_small, SmithRowScript.CARD))
	_reel = ReelScript.through(_icons)
	_reel_at = at
	_reel_was = _focused().get("card")
	_answered = false
	_show_reel()


## The row of the place it is for shows the draw.
func _show_reel() -> void:
	for row in _rows:
		var smith_row := row as SmithRowScript
		smith_row.reel = _reel if int(smith_row.view.get("at", NONE)) == _reel_at else null
		smith_row.queue_redraw()
	queue_redraw()


func _end_reel() -> void:
	var at: int = _reel_at
	_reel = null
	_reel_at = NONE
	_show_reel()
	for row in _rows:
		if int((row as SmithRowScript).view.get("at", NONE)) == at:
			(row as SmithRowScript).shine()
	UiSounds.send(_events, UiSounds.CHOOSE)


func step() -> void:
	super()
	if _reel == null:
		return
	_reel.step(FRAME)
	if _reel.is_over():
		_end_reel()
	else:
		_show_reel()


func is_moving() -> bool:
	return super() or _reel != null


## What was not drawn is done with a click.
func _done(row_id: StringName) -> void:
	if _reel == null:
		super(row_id)
		return
	_answered = true
	_settle()


func _lay_items() -> void:
	super()
	_settle()


## The card is drawn and here: the icons slow to it.
func _settle() -> void:
	if _reel == null or not _answered:
		return
	for item in _items:
		if int(item.get("at", NONE)) == _reel_at and item["card"] != null and item["card"] != _reel_was:
			var card: SpellComponent = item["card"]
			_reel.settle_on(IconDetail.fitting(card.icon, card.icon_small, SmithRowScript.CARD))
			_answered = false
			_focus_on(item)
			_show_reel()
			return


## The focus goes to `item` of the list: the place just built in.
func _focus_on(item: Dictionary) -> void:
	var at: int = _find(_item_key(item))
	if at >= 0 and at != _window.focus():
		_window.focus_to(at)
		_list.place(_pitch())
		_slide_rim()
		_show_actions(true)


func _on_place_act_done(player: int, place: StringName, row_id: StringName, why: String) -> void:
	if player == index and place == place_id() and why != "" and _reel != null:
		_reel = null
		_reel_at = NONE
		_show_reel()
	super(player, place, row_id, why)


func _focus_moved() -> void:
	if _reel != null:
		_end_reel()
	super()


func _step_back() -> bool:
	if _reel != null:
		_end_reel()
		return true
	return super()


func _on_closed(player: int) -> void:
	if player == index:
		_reel = null
		_reel_at = NONE
		_show_reel()
	super(player)


func _new_row() -> Control:
	return SmithRowScript.new()


func _show_row(row: Control, item: Dictionary) -> void:
	super(row, item)
	(row as SmithRowScript).reel = _reel if _reel != null and int(item.get("at", NONE)) == _reel_at else null

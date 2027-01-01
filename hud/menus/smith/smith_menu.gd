extends "res://hud/menus/rack/staffs_menu.gd"
## A seat's menu at the Staffsmith (docs/milestones/staffsmith.md): a row a staff on the rack, and behind A on one its
## sheet (`smith_sheet.gd`): another card for a place, or one more place. How it follows the
## rack is `staffs_menu.gd`'s; nodes Root/Smith1 to Root/Smith4.
##
## **The draw** is shown where its card will stand (`card_reel.gd`), from the press on: the sheet already has the card, the
## row tells it only as the icons settle. Any press of the seat's ends it at once. What another player has him do shows at once.

const SmithRowScript := preload("res://hud/menus/smith/smith_row.gd")
const SheetScript := preload("res://hud/menus/smith/smith_sheet.gd")
const ReelScript := preload("res://hud/menus/smith/card_reel.gd")

const TITLE_TEXT: String = "The Staffsmith"
const HEAD_TEXTS: Array[String] = ["\"Cards fall out of slots.\"", "\"They don't fall out of wood.\""]
## A after a draw has settled does nothing for so long (seconds): a press meant to end it never pays for another.
const REST: float = 0.35

## The draw shown (null: none), and the place of the staff on its sheet it is for (one more: where it will be).
var _reel: ReelScript = null
var _reel_at: int = NONE
## Whether it is for one more place; how many places there were, and how many cards were drawn for this one, as it began.
var _opens: bool = false
var _places_before: int = 0
var _draws_before: int = 0
## Whether Progression answered: the answer and the staff with its new card are told apart, in either order.
var _answered: bool = false
## The seconds A still does nothing.
var _rest: float = 0.0
## What the save has unlocked, and the icons of what he may draw by it (empty: not worked out yet).
var _meta: RunMeta = null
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
	elif _rest > 0.0:
		pass
	elif not item.has("price"):
		_say(Staffsmith.FIXED)
	elif item["short"]:
		_say(GrowRow.SHORT)
	else:
		var opens: bool = item["key"] == OpenPlaceRow.ID
		_start_reel(opens, item)
		_act(OpenPlaceRow.ID if opens else AnotherCardRow.ID, Staffsmith.arg_of(_peg, 0 if opens else int(item["at"])))


func _start_reel(opens: bool, item: Dictionary) -> void:
	var kept: KeptStaff = _shown()["kept"]
	_opens = opens
	_places_before = kept.places()
	_reel_at = _places_before if opens else int(item["at"])
	_draws_before = 0 if opens else kept.draws[_reel_at]
	_answered = false
	# What stands there now is the first to go.
	_reel = ReelScript.through(_passing(), _icon_of(item.get("card") as SpellComponent))
	_show_reel()


## The icons of the cards that could come up, mixed.
func _passing() -> Array[Texture2D]:
	if _icons.is_empty():
		var cards: Array[SpellComponent] = Staffsmith.of(registry).cards_of(registry).filter(func(card: SpellComponent) -> bool: return ContentPool.is_unlocked(card.id, card.blueprint, _meta))
		cards.sort_custom(func(a: SpellComponent, b: SpellComponent) -> bool: return hash(String(a.id)) < hash(String(b.id)))
		for card in cards:
			_icons.append(_icon_of(card))
	return _icons


static func _icon_of(card: SpellComponent) -> Texture2D:
	return IconDetail.fitting(card.icon, card.icon_small, SmithRowScript.CARD) if card != null else null


func _on_hub_meta_told(meta: RunMeta) -> void:
	_meta = meta
	_icons = []
	super(meta)


## The row of the place it is for shows the draw.
func _show_reel() -> void:
	for row in _rows:
		var smith_row := row as SmithRowScript
		smith_row.reel = _reel if int(smith_row.view.get("at", NONE)) == _reel_at else null
		smith_row.queue_redraw()
	queue_redraw()


## The draw is over, settled or ended: the card glows.
func _end_reel() -> void:
	var at: int = _reel_at
	_drop_reel()
	_rest = REST
	for row in _rows:
		if int((row as SmithRowScript).view.get("at", NONE)) == at:
			(row as SmithRowScript).shine()
	UiSounds.send(_events, UiSounds.CHOOSE)


func _drop_reel() -> void:
	_reel = null
	_reel_at = NONE
	_show_reel()


func step() -> void:
	super()
	_rest = maxf(_rest - FRAME, 0.0)
	if _reel == null:
		return
	_reel.step(FRAME)
	if _reel.is_over():
		_end_reel()
	else:
		_show_reel()


func is_moving() -> bool:
	return super() or _reel != null or _rest > 0.0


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


## The card is drawn and here: the icons slow to it. Another player may have had him work on the same staff since: what
## shows is always the card that stands there, and with its place gone (all of it undone) there is no draw to show.
func _settle() -> void:
	if _reel == null:
		return
	var staff: Dictionary = _shown()
	var kept: KeptStaff = staff.get("kept")
	if kept == null or kept.places() < _places_before:
		_drop_reel()
		return
	if not _answered or (kept.places() == _places_before if _opens else kept.draws[_reel_at] == _draws_before):
		return
	if _opens:
		# Its own is the last one, also where the other's came in between.
		_reel_at = kept.places() - 1
	for item in _items:
		if int(item.get("at", NONE)) == _reel_at:
			_reel.settle_on(_icon_of(item["card"] as SpellComponent))
			_focus_on(item)
			_show_reel()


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
		_drop_reel()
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
		_drop_reel()
	super(player)


func _new_row() -> Control:
	return SmithRowScript.new()


func _show_row(row: Control, item: Dictionary) -> void:
	super(row, item)
	(row as SmithRowScript).reel = _reel if _reel != null and int(item.get("at", NONE)) == _reel_at else null

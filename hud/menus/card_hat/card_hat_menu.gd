extends "res://hud/menus/list_menu.gd"
## A seat's menu at the Magician's hat in his card trick (docs/milestones/magician.md, "A card in the hat"): a
## row a card of its bag (`card_hat_row.gd`), and over them the board: the six things that may come out for
## the card focused, each one in six (`card_hat_near_changed`'s `board`). It is a `list_menu.gd` (how it opens,
## moves and looks); nodes Root/CardHat1 to Root/CardHat4.
##
## **No card goes by one press:** A on a row asks (the title says the card may be gone), and A again gives it
## (`card_give_requested`). Moving on, or B, takes that back; B again closes it. It closes as the card is
## given. What comes out is the Rewards area's.

const RowScript := preload("res://hud/menus/card_hat/card_hat_row.gd")

const TITLE_TEXT: String = "A card for the hat"
const SURE_TEXT: String = "Give %s? It may be gone"
const REFUSED_TEXTS: Dictionary = {
	&"reach": "Move closer to the hat",
	&"no_card": "You no longer have that card",
}
const CHOOSE_WORD: String = "Choose"
const GIVE_WORD: String = "Give"
const CLOSE_WORD: String = "Close"
const KEEP_WORD: String = "Keep it"
## Over the board, and what each of its pictures is (by `TrickLook.Way`): a word under the thing's name.
const BOARD_TEXT: String = "One of these comes out:"
const WAY_TEXTS: Array[String] = ["the card is gone", "instead", "instead", "rarer", "and a copy", "a level up"]
const TWICE_TEXT: String = "two of them"
const BACK_TEXT: String = "comes back"
const NOTHING_TEXT: String = "A rabbit"
const COLUMNS: int = 3
const TILE_GAP: float = 2.0
const TILE_PAD: float = 2.0
const BOARD_GAP: float = 4.0
const NAME_ROLE: UiText.Role = UiText.Role.LABEL
const RABBIT: Texture2D = preload("res://art/magician/rabbit@2x.png")

## The card A was pressed on once (its key; empty: none).
var _asked: Dictionary = {}


func bind(events: EventsScript, ui_focus: UIFocusScript) -> void:
	super(events, ui_focus)
	if _events != null:
		ViewLater.hear(_events.card_hat_near_changed, _on_card_hat_near_changed)
		ViewLater.hear(_events.card_given, _on_card_given)
		ViewLater.hear(_events.card_give_refused, _on_card_give_refused)


func open_menu() -> bool:
	_asked = {}
	return super()


## True while it asks whether to give the card focused (tests).
func is_asking() -> bool:
	return _open and not _asked.is_empty()


## What the board says of picture `way` for the card focused (tests): its name and the word under it.
func board_words(way: int) -> PackedStringArray:
	return _words_of(_focused(), way)


func _on_card_hat_near_changed(player: int, near: bool, _at: Vector2, cards: Array[Dictionary]) -> void:
	if player != index:
		return
	_take_items(near, cards)
	if not _asked.is_empty() and _asked != _key_of(_window.focus()):
		_ask({})


func _on_card_given(player: int, _room: int, _card: StringName, _level: int, _way: int, _got: StringName, _got_level: int, _count: int, _at: Vector2) -> void:
	if player == index:
		_pending = false
		close_menu()


func _on_card_give_refused(player: int, reason: StringName) -> void:
	if player == index:
		_pending = false
		_ask({})
		_say(String(REFUSED_TEXTS.get(reason, TITLE_TEXT)))


## Ask whether to give `card` (empty: ask no more).
func _ask(card: Dictionary) -> void:
	_asked = _item_key(card) if not card.is_empty() else {}
	_say(SURE_TEXT % RowScript.name_of(card) if not card.is_empty() else TITLE_TEXT)
	_show_actions(true)


func _choose(card: Dictionary) -> void:
	UiSounds.send(_events, UiSounds.CHOOSE)
	if _asked != _item_key(card):
		_ask(card)
	elif _events != null:
		_pending = true
		_events.card_give_requested.emit(index, StringName(card.get("id", &"")), int(card.get("level", CardLevels.FIRST)))


func _focus_moved() -> void:
	if not _asked.is_empty():
		_ask({})


func _step_back() -> bool:
	if _asked.is_empty() or _pending:
		return false
	_ask({})
	return true


func _new_row() -> Control:
	return RowScript.new()


func _row_width() -> float:
	return RowScript.WIDTH


func _row_height() -> float:
	return RowScript.row_height()


func _show_row(row: Control, card: Dictionary) -> void:
	(row as RowScript).show_card(card)


func _item_key(card: Dictionary) -> Dictionary:
	return {"id": card.get("id"), "level": card.get("level")}


func _title_text() -> String:
	return TITLE_TEXT


func _choose_word() -> String:
	return CHOOSE_WORD if _asked.is_empty() else GIVE_WORD


func _close_word() -> String:
	return CLOSE_WORD if _asked.is_empty() else KEEP_WORD


# --- The board ------------------------------------------------------------------------------------


static func _line() -> float:
	return ceilf(UiText.font().get_height(UiText.size_of(NAME_ROLE)))


static func _tile_height() -> float:
	return maxf(RowScript.ICON, _line() * 2.0) + TILE_PAD * 2.0


func _head_height() -> float:
	return _line() + 1.0 + _tile_height() * 2.0 + TILE_GAP + BOARD_GAP


func _draw_head(at: Rect2) -> void:
	var card: Dictionary = _focused()
	if card.is_empty():
		return
	var font: Font = UiText.font()
	var words_size: int = UiText.size_of(NAME_ROLE)
	draw_string(font, (at.position + Vector2(0.0, font.get_ascent(words_size))).round(), BOARD_TEXT, HORIZONTAL_ALIGNMENT_LEFT, at.size.x, words_size, HudArt.TEXT_MUTED)
	var tile := Vector2(floorf((at.size.x - TILE_GAP * (COLUMNS - 1)) / COLUMNS), _tile_height())
	var board: Array = card.get("board", [])
	for way in board.size():
		@warning_ignore("integer_division")
		var corner: Vector2 = at.position + Vector2((way % COLUMNS) * (tile.x + TILE_GAP), _line() + 1.0 + (way / COLUMNS) * (tile.y + TILE_GAP))
		HudArt.flat_tile(self, Rect2(corner, tile))
		var out: Dictionary = board[way]
		var icon_at: Vector2 = corner + Vector2(TILE_PAD, floorf((tile.y - RowScript.ICON) * 0.5))
		if out.is_empty():
			var rabbit: Vector2 = RABBIT.get_size() * 0.5
			draw_texture_rect(RABBIT, Rect2((icon_at + (Vector2(RowScript.ICON, RowScript.ICON) - rabbit) * 0.5).round(), rabbit), false)
		else:
			RowScript.draw_icon(self, out, icon_at)
		var words: PackedStringArray = _words_of(card, way)
		var x: float = icon_at.x + RowScript.ICON + 3.0
		var y: float = corner.y + floorf((tile.y - _line() * 2.0) * 0.5) + font.get_ascent(words_size)
		var room_for: float = corner.x + tile.x - x - 1.0
		draw_string(font, Vector2(x, y).round(), words[0], HORIZONTAL_ALIGNMENT_LEFT, room_for, words_size, HudArt.TEXT)
		draw_string(font, Vector2(x, y + _line()).round(), words[1], HORIZONTAL_ALIGNMENT_LEFT, room_for, words_size, HudArt.GOLD if way != TrickLook.Way.RABBIT else HudArt.TEXT_MUTED)


## Picture `way` of `card`'s board in words, true for that card: where the run has nothing else to give, its own
## comes back.
static func _words_of(card: Dictionary, way: int) -> PackedStringArray:
	var out: Dictionary = (card.get("board", []) as Array)[way]
	if out.is_empty():
		return [NOTHING_TEXT, WAY_TEXTS[way]]
	var said: String = WAY_TEXTS[way]
	if out.get("id") == card.get("id") and out.get("level") == card.get("level"):
		said = BACK_TEXT if int(out.get("count", 1)) < 2 else (WAY_TEXTS[TrickLook.Way.TWICE] if way == TrickLook.Way.TWICE else TWICE_TEXT)
	elif way == TrickLook.Way.RARER and bool(card.get("rarest", false)):
		said = WAY_TEXTS[TrickLook.Way.OTHER]
	return [String(RowScript.name_of(out)).get_slice(", level", 0), said]

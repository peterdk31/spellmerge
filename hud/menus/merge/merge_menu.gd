extends "res://hud/menus/list_menu.gd"
## A seat's merge menu at a Spellmerger's stone (docs/milestones/run-loop.md, RL6b, "Card levels and the
## Spellmerger"): what the seat may merge there (`merger_near_changed`'s pairs, the staff's cards
## first), one row a pair (`merge_row.gd`: the two copies, the card a level up, its price), under the
## title "Spellmerger". It is a `list_menu.gd` (how it opens, moves and looks); nodes Root/Merge1 to
## Root/Merge4. A on a row sends the command `card_merge_requested(seat, card, level)` and waits for the
## answer before another: a merge (`card_merged`) says so in the title and the rows follow what the seat now
## holds (said again by the Rewards area), a refusal (`card_merge_refused`) says why. What a merge does is the
## Rewards area's.

const RowScript := preload("res://hud/menus/merge/merge_row.gd")

const TITLE_TEXT: String = "Spellmerger"
const MERGED_TEXT: String = "Merged: %s"
## The title after a refusal (`card_merge_refused`), by its reason (gameplay/rewards/merger.gd).
const REFUSED_TEXTS: Dictionary = {
	&"reach": "Move closer to the Spellmerger",
	&"no_card": "You no longer have two of that card",
	&"no_coins": "Not enough coins",
	&"no_room": "Your card bag is full",
}
const MERGE_WORD: String = "Merge"


func bind(events: EventsScript, ui_focus: UIFocusScript) -> void:
	super(events, ui_focus)
	if _events != null:
		ViewLater.hear(_events.merger_near_changed, _on_merger_near_changed)
		ViewLater.hear(_events.card_merged, _on_card_merged)
		ViewLater.hear(_events.card_merge_refused, _on_card_merge_refused)


func _on_merger_near_changed(player: int, near: bool, _at: Vector2, pairs: Array[Dictionary]) -> void:
	if player == index:
		_take_items(near, pairs)


func _on_card_merged(player: int, _card: StringName, _level: int, _coins: int, _at: Vector2) -> void:
	if player == index:
		_pending = false
		var pair: Dictionary = _focused()
		_say(MERGED_TEXT % String(pair.get("name", "")) if not pair.is_empty() else TITLE_TEXT)


func _on_card_merge_refused(player: int, reason: StringName) -> void:
	if player == index:
		_pending = false
		_say(String(REFUSED_TEXTS.get(reason, TITLE_TEXT)))


func _choose(pair: Dictionary) -> void:
	UiSounds.send(_events, UiSounds.CHOOSE)
	if _events != null:
		_pending = true
		_events.card_merge_requested.emit(index, StringName(pair.get("id", &"")), int(pair.get("from", CardLevels.FIRST)))


func _new_row() -> Control:
	return RowScript.new()


func _row_width() -> float:
	return RowScript.WIDTH


func _row_height() -> float:
	return RowScript.row_height()


func _show_row(row: Control, pair: Dictionary) -> void:
	(row as RowScript).show_pair(pair)


## A pair's card and the level merged.
func _item_key(pair: Dictionary) -> Dictionary:
	return {"id": pair.get("id"), "from": pair.get("from")}


func _title_text() -> String:
	return TITLE_TEXT


func _choose_word() -> String:
	return MERGE_WORD

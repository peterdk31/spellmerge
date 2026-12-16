extends Control
## A seat's merge menu at a Spellmerger's stone (docs/milestones/run-loop.md, RL6b, "Card levels and the
## Spellmerger"): what the seat may merge there (`merger_near_changed`'s pairs, the staff's cards
## first), one row a pair (`merge_row.gd`: the two copies, the card a level up, its price), under the
## title "Spellmerger", in its seat's room under the middle, so the stone and its merge look stay in
## sight. `hud/panels/panels.gd` opens it for its seat (nodes Root/Merge1 to Root/Merge4)
## on the seat's A at the stone (`ItemHints.merger_of`); it is that seat's alone and pauses nothing
## (pillar 2; no-waiting rule 2), so four players merge at once, each from their own. `accept` on a row
## sends the command `card_merge_requested(seat, card, level)` and waits for the answer before another
## (A does nothing meanwhile): a merge (`card_merged`) says so in the title and the rows follow what the
## seat now holds (said again by the Rewards area), a refusal (`card_merge_refused`) says why. `back`
## closes it; it closes by itself when the seat's body leaves the stone's reach or has nothing left to
## merge. Display and intent only: what a merge does is the Rewards area's.
##
## **A list for a gamepad** (the owner, 2026-12-16): up and down move the focus (UIFocus opened on its
## VERTICAL axis, so a diagonal is one step and left and right do nothing); held, they repeat, and a
## fresh press at an end wraps round while a held repeat stops there. Every pair is reachable: it shows
## at most VISIBLE_ROWS at once over a scrolled list (`hud/widgets/list_window.gd`), the focus kept in
## view with a row of context, LT and RT (`UIFocus.jumped`) a screen back and on, a slim scroll cue at
## its right while the list is longer than its window. The pair focused is remembered per seat until
## the run ends (`run_started`, `run_ended`), by its card and level, so it opens again on it (where
## that pair is gone, on the row it last focused, kept in the list). UIFocus holds one control of it, the list (`_list`):
## a navigator (`UIFocus.set_navigator`) turns every move into the window's, so its controls never
## change while it is open.
##
## Smooth (docs/STYLE.md): it unrolls from its top a step a frame (OPEN_FRAMES steps of its height) as
## it opens and rolls up as it closes; when its pairs change while open, its height steps to the new one
## the same way; the gold rim slides from row to row over MOVE_FRAMES frames and the list scrolls eased
## (`ListWindow.step`, a frame of FRAME seconds); one step a drawn frame (`step`, called by `panels.gd`
## each frame).
##
## Along its bottom, over a hairline, its row of what the buttons do (`hud/widgets/action_row.gd`, as
## every Rail menu's): A "Merge", B "Close", and LT "Page" RT while the list scrolls.
##
## In the flat look (HUD redesign H5a, a "Rail" menu): a glass card (`HudArt.glass` at `GLASS_MENU`)
## with the seat's colour along its top and its seat mark and pips at its top left (whose menu it is,
## by its pips as well as its colour), the title in the thin face's sub-title role, its rows flat tiles,
## and the gold focus ring (`HudArt.focus_ring`) sliding from row to row and easing in and out with it.
## It follows the Text size: its rows and its height laid out again on NOTIFICATION_THEME_CHANGED.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const RowScript := preload("res://hud/menus/merge/merge_row.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const ListWindowScript := preload("res://hud/widgets/list_window.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")

## Its title's role in the thin face.
const TITLE_ROLE: UiText.Role = UiText.Role.SUB
## The most pairs it shows at once; the list scrolls past them.
const VISIBLE_ROWS: int = 6
const TITLE_TEXT: String = "Spellmerger"
const MERGED_TEXT: String = "Merged: %s"
## The title after a refusal (`card_merge_refused`), by its reason (gameplay/rewards/merger.gd).
const REFUSED_TEXTS: Dictionary = {
	&"reach": "Too far from the stone",
	&"no_card": "Those copies are gone",
	&"no_coins": "Not enough coins",
	&"no_room": "No room in the card bag",
}
## The action row's words, and its buttons: A merges, B closes, LT and RT page the list.
const MERGE_WORD: String = "Merge"
const CLOSE_WORD: String = "Close"
const PAGE_WORD: String = "Page"
const MERGE_ACTION: StringName = UIFocusScript.ACTIVATE
const CLOSE_ACTION: StringName = UIFocusScript.CANCEL
const PAGE_BACK: StringName = UIFocusScript.JUMP_PREV
const PAGE_ON: StringName = UIFocusScript.JUMP_NEXT
const EDGE: float = 5.0
## The title's line: its face's height and the air under it.
const TITLE_LEADING: float = 3.0
const ROW_GAP: float = 2.0
## The air over the action row along its bottom (its hairline in the middle of it).
const ACTIONS_GAP: float = 3.0
## The scroll cue's air from the rows, at their right.
const CUE_GAP: float = 1.0
## Frames to unroll (or roll up), and to slide the rim to the next row.
const OPEN_FRAMES: int = 4
const MOVE_FRAMES: int = 4
## The seconds of a drawn frame the scroll eases by (its looks step a frame at a time).
const FRAME: float = 1.0 / 60.0
## Where the seat's mark sits in the glass's top left, and the air between it and the title.
const MARK_AT: Vector2 = Vector2(3.0, 4.0)
const MARK_GAP: float = 4.0
## How far under its room's middle its top sits, as a share of the room's height.
const BELOW_MIDDLE: float = 0.12
const TITLE: Color = HudArt.TEXT
const HAIRLINE: Color = HudArt.EDGE_SIDE

## The seat it belongs to (0-3), set before it enters the tree.
var index: int = 0
## The room it is centred in (view pixels; `panels.gd` sets it before opening it). With no area, the
## viewport's.
var room: Rect2 = Rect2()

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
## Clips the rows to the window; UIFocus's one control of it.
var _list: Control = null
## The rows drawn: one more than VISIBLE_ROWS, for a row half in view as the list scrolls. Row `k`
## shows pair `_window.drawn_range().x + k`.
var _rows: Array[RowScript] = []
var _cursor: Control = null
var _actions: ActionRowScript = null
## Which pair has focus and how far the list is scrolled; kept per seat until the run ends.
var _window: ListWindowScript = ListWindowScript.new()
## The pair focused when it last closed (its "id" and "from"), found again as it opens (empty: none).
var _remembered: Dictionary = {}
## A run began or ended while it was open: it remembers nothing as it closes.
var _forgotten: bool = false
var _open: bool = false
## What the seat may merge at the stone in reach (`merger_near_changed`), and whether one is.
var _near: bool = false
var _pairs: Array[Dictionary] = []
var _title: String = TITLE_TEXT
## The first pair the rows show now.
var _first: int = -1
## A merge sent and not yet answered: A waits, so a double press never merges twice.
var _pending: bool = false
## Its whole height now (for the rows it shows) and the height shown, stepping toward it.
var _full_height: float = 0.0
var _shown_height: float = 0.0
## The rim's slide, in rows of the list: from, to and the frames taken of MOVE_FRAMES.
var _rim_from: float = 0.0
var _rim_to: float = 0.0
var _rim_frame: int = MOVE_FRAMES
## The focus ring's strength (0 to 1), easing in as it opens and out as it closes, a step a frame.
var _ring: float = 0.0
## The title's line, measured from the text size.
var _title_height: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	_list = Control.new()
	_list.name = "List"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.clip_contents = true
	add_child(_list)
	for at in VISIBLE_ROWS + 1:
		var row := RowScript.new()
		row.name = "Pair%d" % at
		row.show_pair({})
		_list.add_child(row)
		_rows.append(row)
	_cursor = Control.new()
	_cursor.name = "Rim"
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.draw.connect(_draw_rim)
	add_child(_cursor)
	_actions = ActionRowScript.new()
	_actions.name = "Actions"
	add_child(_actions)
	size = Vector2(RowScript.WIDTH + EDGE * 2.0, 0.0)
	_lay_rows()


## Its parts put under its title at the text size now.
func _lay_rows() -> void:
	_title_height = ceilf(UiText.font().get_height(UiText.size_of(TITLE_ROLE))) + TITLE_LEADING
	_list.position = Vector2(EDGE, EDGE + _title_height)
	_list.size = Vector2(RowScript.WIDTH, _window_height(VISIBLE_ROWS))
	_cursor.size = Vector2(size.x, _list.position.y + _list.size.y + EDGE)
	_place_rows()


## The pitch of a row: its height and the gap under it.
static func _pitch() -> float:
	return RowScript.row_height() + ROW_GAP


## The height of a window `shown` rows high.
static func _window_height(shown: int) -> float:
	return maxf(float(shown) * _pitch() - ROW_GAP, 0.0)


## How many rows its window shows: VISIBLE_ROWS, or as many as fit its room with its title and its
## action row (a seat's quarter of the view is low), at least one.
func _rows_fit() -> int:
	var chrome: float = _list.position.y + _actions_room() + EDGE
	var fit: int = floori((_space().size.y - chrome + ROW_GAP) / _pitch())
	return clampi(fit, 1, VISIBLE_ROWS)


## The room it lies in: its seat's (`room`), else the view's.
func _space() -> Rect2:
	if room.has_area():
		return room
	return Rect2(Vector2.ZERO, PictureGrid.layout_of(get_viewport() if is_inside_tree() else null))


func _notification(what: int) -> void:
	# The text size changed: the rows laid out again, the height stepping to the new one (`step`).
	if what == NOTIFICATION_THEME_CHANGED and _cursor != null:
		_lay_rows()
		_window.set_rows(_window.rows(), _rows_fit())
		_first = -1
		_place_rows()
		_fill_height()
		_apply_height()
		if visible:
			# Kept inside its room at the new height.
			_place()
		queue_redraw()
		_cursor.queue_redraw()


## Connect to the event bus and the focus service (called once by `panels.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript) -> void:
	_events = events
	_ui_focus = ui_focus
	_actions.bind(ui_focus.input if ui_focus != null else null)
	if _events != null:
		ViewLater.hear(_events.merger_near_changed, _on_merger_near_changed)
		ViewLater.hear(_events.card_merged, _on_card_merged)
		ViewLater.hear(_events.card_merge_refused, _on_card_merge_refused)
		ViewLater.hear(_events.run_started, _on_run_started)
		ViewLater.hear(_events.run_ended, _on_run_ended)
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.jumped.connect(_on_jumped)


func is_open() -> bool:
	return _open


## True when its seat stands at a stone with something to merge (A there would open it).
func can_open() -> bool:
	return _near and not _pairs.is_empty()


## Open it for its seat (closing any other panel of theirs), centred in `room`, on the pair focused
## when it last closed. False with nothing to merge, already open, or the seat has no device.
func open_menu() -> bool:
	if _open or _ui_focus == null or not can_open():
		return false
	_ui_focus.close(index)
	visible = true
	var controls: Array[Control] = [_list]
	if not _ui_focus.open(index, controls, UIFocusScript.Axis.VERTICAL):
		visible = false
		return false
	_ui_focus.set_navigator(index, _navigate)
	_open = true
	_pending = false
	_title = TITLE_TEXT
	_shown_height = 0.0
	_window.set_rows(_pairs.size(), _rows_fit())
	var again: int = _find(_remembered)
	if again >= 0:
		_window.focus_to(again)
	_window.snap()
	_fill()
	_place()
	_rim_to = float(_window.focus())
	_rim_from = _rim_to
	_rim_frame = MOVE_FRAMES
	_ring = 0.0
	_apply_height()
	return true


## Close it if it is open; it rolls up over OPEN_FRAMES frames.
func close_menu() -> bool:
	if not _open or _ui_focus == null:
		return false
	return _ui_focus.close(index)


## One frame of its looks: unrolling, rolling up or stepping to a new height, the rim sliding and the
## list scrolling (`panels.gd` calls it every frame; tests call it directly).
func step() -> void:
	if not visible:
		return
	var target: float = _full_height if _open else 0.0
	if _shown_height != target:
		var stride: float = maxf(ceilf(_full_height / float(OPEN_FRAMES)), 1.0)
		_shown_height = minf(_shown_height + stride, target) if target > _shown_height else maxf(_shown_height - stride, target)
		_apply_height()
	if not _open and _shown_height <= 0.0:
		visible = false
		return
	var ring_to: float = 1.0 if _open else 0.0
	if _ring != ring_to:
		_ring = move_toward(_ring, ring_to, 1.0 / float(MOVE_FRAMES))
		_cursor.queue_redraw()
	if _rim_frame < MOVE_FRAMES:
		_rim_frame += 1
		_cursor.queue_redraw()
	if _window.moving():
		_window.step(FRAME)
		_place_rows()
		_cursor.queue_redraw()
		queue_redraw()
	_actions.step()


## True while any of its looks is still changing (for tests and screenshots).
func is_moving() -> bool:
	return visible and (_shown_height != (_full_height if _open else 0.0) or _rim_frame < MOVE_FRAMES or _ring != (1.0 if _open else 0.0) or _window.moving() or _actions.is_moving())


## Its rows drawn (for tests and screenshots), the title shown, and the pair focused (-1: none).
func rows() -> Array[RowScript]:
	return _rows.duplicate()


func title_text() -> String:
	return _title


func focused_row() -> int:
	return _window.focus() if _open else -1


## The first pair its rows show now, its list's window and its action row (for tests and screenshots).
func first_shown() -> int:
	return _first


func list_window() -> ListWindowScript:
	return _window


func actions() -> ActionRowScript:
	return _actions


## Its room moved to `next` (its seat's quarter sliding): while open it moves with it by as much.
func move_room(next: Rect2) -> void:
	if visible and room.has_area():
		position += next.position - room.position
	room = next
	if _open:
		# A quarter of another height: its window refitted, its height stepping to the new one.
		_window.set_rows(_window.rows(), _rows_fit())
		_first = -1
		_place_rows()
		_fill_height()
		_show_actions(true)


## Where the pair `key` (its "id" and "from") is among the pairs now (-1: not there, or no key).
func _find(key: Dictionary) -> int:
	if key.is_empty():
		return -1
	for at in _pairs.size():
		if _pairs[at].get("id") == key.get("id") and _pairs[at].get("from") == key.get("from"):
			return at
	return -1


## The list's rows and height for the pairs now, the focus kept on its pair where it still is.
func _fill() -> void:
	_window.set_rows(_pairs.size(), _rows_fit())
	_first = -1
	_place_rows()
	_fill_height()
	_show_actions(_open and _shown_height > 0.0)
	if _open and _window.focus() != roundi(_rim_to):
		# The rows moved under the focus (a pair above it gone): the rim slides to it.
		_slide_rim()


## The rows at the list's drawn scroll: each its pair, at its place, those past the list hidden.
func _place_rows() -> void:
	if _rows.is_empty():
		return
	var drawn: Vector2i = _window.drawn_range()
	var pitch: float = _pitch()
	if drawn.x != _first:
		_first = drawn.x
		for at in _rows.size():
			var pair: int = _first + at
			_rows[at].show_pair(_pairs[pair] if pair < drawn.y and pair < _pairs.size() else {})
	for at in _rows.size():
		_rows[at].position = Vector2(0.0, roundf(_window.row_y(_first + at, pitch)))
		_rows[at].visible = _first + at < drawn.y


## Its height for the rows it shows.
func _fill_height() -> void:
	var shown: int = mini(_window.rows(), _window.visible())
	_full_height = _list.position.y + _window_height(shown) + _actions_room() + EDGE


## The room the action row takes along its bottom, its gap over it included.
static func _actions_room() -> float:
	return ACTIONS_GAP + ActionRowScript.height()


## The action row: A merges, B closes, and LT and RT page while the list is longer than its window.
func _show_actions(fade: bool) -> void:
	var entries: Array[Dictionary] = [ActionRowScript.entry(MERGE_ACTION, MERGE_WORD), ActionRowScript.entry(CLOSE_ACTION, CLOSE_WORD)]
	if _window.scrolls():
		entries.append(ActionRowScript.entry(PAGE_BACK, PAGE_WORD, ActionRowScript.Icon.NONE, PAGE_ON))
	_actions.show_entries(index, entries, fade)


## Put it in its room's lower part (under the middle by BELOW_MIDDLE of the room's height, where the
## stone and the merge look over it stay in sight: the camera keeps the party near the middle), kept
## inside it.
func _place() -> void:
	var space: Rect2 = _space()
	var whole := Vector2(size.x, _full_height)
	var at: Vector2 = Vector2(space.get_center().x - whole.x * 0.5, space.get_center().y + space.size.y * BELOW_MIDDLE).round()
	position = at.min(space.end - whole).max(space.position)


func _apply_height() -> void:
	size = Vector2(size.x, roundf(_shown_height))
	# The rows laid out (`_fill`), kept as it rolls up: its list never collapses under the glass.
	_list.size = Vector2(RowScript.WIDTH, _window_height(mini(_window.rows(), _window.visible())))
	_actions.position = Vector2(EDGE, _list.position.y + _list.size.y + ACTIONS_GAP)
	queue_redraw()


## The rim where it is drawn now: at the row it slides along (in rows of the list, at the drawn
## scroll), kept on the window.
func _rim_now() -> Rect2:
	var t: float = float(_rim_frame) / float(MOVE_FRAMES)
	var row: float = lerpf(_rim_from, _rim_to, t)
	var height: float = RowScript.row_height()
	var y: float = clampf((row - _window.offset()) * _pitch(), 0.0, maxf(_list.size.y - height, 0.0))
	return Rect2(Vector2(_list.position.x, roundf(_list.position.y + y)), Vector2(RowScript.WIDTH, height))


func _draw() -> void:
	# The glass, the seat's colour along its top and its mark at the top left, then the title after it;
	# the scroll cue at the rows' right, and a hairline over the action row.
	var seat: int = index % HudArt.PLAYERS.size()
	var ramp: PackedColorArray = HudArt.player_ramp(seat)
	# As tall as it stands now while it steps to a lower height (never a jump), else its whole height.
	HudArt.glass(self, Rect2(Vector2.ZERO, Vector2(size.x, minf(size.y, _full_height) if _open else _full_height)), HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, MARK_AT, Vector2.ONE, seat, ramp[HudArt.LIGHT])
	var font: Font = UiText.font()
	var title_size: int = UiText.size_of(TITLE_ROLE)
	var x: float = MARK_AT.x + HudArt.MARK_ARM + HudArt.PIP_GAP + HudArt.PIP_STEP * float(seat) + HudArt.PIP + MARK_GAP
	draw_string(font, Vector2(x, EDGE + font.get_ascent(title_size)).round(), _title, HORIZONTAL_ALIGNMENT_LEFT, maxf(size.x - x - EDGE, 1.0), title_size, TITLE)
	_window.draw_cue(self, Rect2(Vector2(_list.position.x + _list.size.x + CUE_GAP, _list.position.y), Vector2(ListWindowScript.CUE_WIDTH, _list.size.y)))
	HudArt.hairline(self, Vector2(EDGE, _actions.position.y - floorf(ACTIONS_GAP * 0.5) - HudArt.A), size.x - EDGE * 2.0, HAIRLINE)


func _draw_rim() -> void:
	if _window.focus() < 0:
		return
	HudArt.focus_ring(_cursor, _rim_now(), _ring)


## The rim slides from where it is drawn to the row focused now.
func _slide_rim() -> void:
	var t: float = float(_rim_frame) / float(MOVE_FRAMES)
	_rim_from = lerpf(_rim_from, _rim_to, t)
	_rim_to = float(_window.focus())
	_rim_frame = 0
	_cursor.queue_redraw()


## UIFocus's move, made the list's: a step up or down (wrapping round only on a fresh press). Answers
## the list, UIFocus's one control, so no move goes anywhere else.
func _navigate(_from: Control, direction: Vector2i) -> Control:
	if _open and direction.y != 0:
		_move(func() -> void: _window.step_by(direction.y, not _ui_focus.is_repeating(index)))
	return _list


## LT and RT: a screen back or on (a press is always fresh, so it wraps round at an end).
func _on_jumped(player: int, way: int) -> void:
	if player == index and _open:
		_move(func() -> void: _window.page(way, true))


## Move the window's focus by `moving`; the rows and the rim follow, and the focus is heard.
func _move(moving: Callable) -> void:
	var was: int = _window.focus()
	moving.call()
	if _window.focus() == was:
		return
	# Felt, not heard (`ui_sounds.gd`): UIFocus's one control never moves, so the list says it.
	if _ui_focus != null:
		UiHaptics.pulse(_ui_focus.input, index, UiHaptics.POINT)
	_place_rows()
	_slide_rim()
	queue_redraw()


func _on_merger_near_changed(player: int, near: bool, _at: Vector2, pairs: Array[Dictionary]) -> void:
	if player != index:
		return
	_near = near
	var key: Dictionary = _key_of(_window.focus())
	_pairs = pairs.duplicate()
	if not _open:
		return
	if not can_open():
		# Out of the stone's reach, or nothing left to merge: it goes.
		close_menu()
		return
	# The focus stays on its pair where the pair still is, else on its place in the list.
	_window.set_rows(_pairs.size(), _rows_fit())
	var again: int = _find(key)
	if again >= 0:
		_window.focus_to(again)
	_fill()
	queue_redraw()


## The key of pair `at` (its "id" and "from"; empty for none).
func _key_of(at: int) -> Dictionary:
	if at < 0 or at >= _pairs.size():
		return {}
	return {"id": _pairs[at].get("id"), "from": _pairs[at].get("from")}


func _on_card_merged(player: int, _card: StringName, _level: int, _coins: int, _at: Vector2) -> void:
	if player != index:
		return
	_pending = false
	if _open:
		var at: int = _window.focus()
		_title = MERGED_TEXT % String(_pairs[at].get("name", "")) if at >= 0 and at < _pairs.size() else TITLE_TEXT
		queue_redraw()


func _on_card_merge_refused(player: int, reason: StringName) -> void:
	if player != index:
		return
	_pending = false
	if _open:
		_title = String(REFUSED_TEXTS.get(reason, TITLE_TEXT))
		queue_redraw()


## A run's start or end: the pair it remembers is forgotten (the owner, 2026-12-16).
func _on_run_started(_players: int) -> void:
	_forget()


func _on_run_ended(_victory: bool) -> void:
	_forget()


## Forget the pair it remembers; open, it forgets as it closes (its pair then belongs to the run gone).
func _forget() -> void:
	_remembered = {}
	_window.forget()
	_forgotten = _open
	if not _open:
		_window.focus_to(0)


func _on_closed(player: int) -> void:
	if player != index or not _open:
		return
	_open = false
	if _forgotten:
		_forgotten = false
		_window.focus_to(0)
	else:
		_remembered = _key_of(_window.focus())
	_cursor.queue_redraw()


func _on_activated(player: int, control: Control) -> void:
	if player != index or not _open or _pending or control != _list:
		return
	var at: int = _window.focus()
	if at < 0 or at >= _pairs.size():
		return
	var pair: Dictionary = _pairs[at]
	UiSounds.send(_events, UiSounds.CHOOSE)
	if _events != null:
		_pending = true
		_events.card_merge_requested.emit(index, StringName(pair.get("id", &"")), int(pair.get("from", CardLevels.FIRST)))


func _on_cancelled(player: int) -> void:
	if player == index and _open:
		close_menu()

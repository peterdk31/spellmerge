extends Control
## A seat's own small menu of a list, opened where its body stands (docs/milestones/run-loop.md, RL6b; the
## Magician's, docs/milestones/magician.md): a title, a row an item, one of them chosen with A. What is in the
## list, how a row looks and what A does are a menu's of its own that extends this and gives the
## functions under "What a menu gives" (`merge/merge_menu.gd`, `card_hat/card_hat_menu.gd`), handing it its
## items with `_take_items`. `hud/panels/panels.gd` opens it for its seat; it is that seat's alone and
## pauses nothing (pillar 2; no-waiting rule 2), so four players have theirs open at once. It closes on B, and by
## itself when the seat's body leaves the place or nothing is left in the list. Display and intent only.
##
## **A list for a gamepad** (the owner, 2026-12-16): up and down move the focus (UIFocus opened on its
## VERTICAL axis, so a diagonal is one step and left and right do nothing); held, they repeat, and a
## fresh press at an end wraps round while a held repeat stops there. Every item is reachable: it shows
## at most VISIBLE_ROWS at once over a scrolled list (`hud/widgets/list_window.gd`), the focus kept in
## view with a row of context, LT and RT (`UIFocus.jumped`) a screen back and on, a slim scroll cue at
## its right while the list is longer than its window. The item focused is remembered per seat until
## the run ends (`run_started`, `run_ended`), by its key (`_item_key`), so it opens again on it (where
## that item is gone, on the row it last focused, kept in the list). UIFocus holds one control of it, the
## list (`_list`): a navigator (`UIFocus.set_navigator`) turns every move into the window's, so its controls
## never change while it is open.
##
## Smooth (docs/STYLE.md): it unrolls from its top a step a frame (OPEN_FRAMES steps of its height) as
## it opens and rolls up as it closes; when its items change while open, its height steps to the new one
## the same way; the gold rim slides from row to row over MOVE_FRAMES frames and the list scrolls eased
## (`ListWindow.step`, a frame of FRAME seconds); one step a drawn frame (`step`, called by `panels.gd`
## each frame).
##
## Along its bottom, over a hairline, its row of what the buttons do (`hud/widgets/action_row.gd`, as
## every Rail menu's): A, B, and LT "Page" RT while the list scrolls.
##
## In the flat look (HUD redesign H5a, a "Rail" menu): a glass card (`HudArt.glass` at `GLASS_MENU`)
## with the seat's colour along its top and its seat mark and pips at its top left (whose menu it is,
## by its pips as well as its colour), the title in the thin face's sub-title role, its rows flat tiles,
## and the gold focus ring (`HudArt.focus_ring`) sliding from row to row and easing in and out with it.
## It follows the Text size: its rows and its height laid out again on NOTIFICATION_THEME_CHANGED.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const ListWindowScript := preload("res://hud/widgets/list_window.gd")
const ScrolledRowsScript := preload("res://hud/widgets/scrolled_rows.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")

## Its title's role in the thin face.
const TITLE_ROLE: UiText.Role = UiText.Role.SUB
## The most rows it shows at once; the list scrolls past them.
const VISIBLE_ROWS: int = 6
const PAGE_WORD: String = "Page"
const CHOOSE_ACTION: StringName = UIFocusScript.ACTIVATE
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
## Clips the rows to the window and moves them with its scroll (`scrolled_rows.gd`); UIFocus's one
## control of it.
var _list: ScrolledRowsScript = ScrolledRowsScript.new()
## The rows drawn: one more than VISIBLE_ROWS, for a row half in view as the list scrolls. Row `k`
## shows item `first_shown() + k`.
var _rows: Array[Control] = []
var _cursor: Control = null
var _actions: ActionRowScript = null
## Which item has focus and how far the list is scrolled; kept per seat until the run ends.
var _window: ListWindowScript:
	get:
		return _list.window
## The key of the item focused when it last closed (`_item_key`), found again as it opens (empty: none).
var _remembered: Dictionary = {}
## A run began or ended while it was open: it remembers nothing as it closes.
var _forgotten: bool = false
var _open: bool = false
## Whether the seat stands where it opens, and the list's items (a view each).
var _near: bool = false
var _items: Array[Dictionary] = []
var _title: String = ""
## A command sent and not yet answered: A waits, so a double press never sends two.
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
	add_child(_list)
	for at in VISIBLE_ROWS + 1:
		var row: Control = _new_row()
		row.name = "Row%d" % at
		_show_row(row, {})
		_rows.append(row)
	_list.setup(_rows, _fill_row)
	_cursor = Control.new()
	_cursor.name = "Rim"
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.draw.connect(_draw_rim)
	add_child(_cursor)
	_actions = ActionRowScript.new()
	_actions.name = "Actions"
	add_child(_actions)
	size = Vector2(_row_width() + EDGE * 2.0, 0.0)
	_lay_rows()


## Its parts put under its title at the text size now.
func _lay_rows() -> void:
	_title_height = ceilf(UiText.font().get_height(UiText.size_of(TITLE_ROLE))) + TITLE_LEADING
	_list.position = Vector2(EDGE, EDGE + _title_height + _head_height())
	_list.size = Vector2(_row_width(), _window_height(VISIBLE_ROWS))
	_cursor.size = Vector2(size.x, _list.position.y + _list.size.y + EDGE)
	_list.place(_pitch())


## The pitch of a row: its height and the gap under it.
func _pitch() -> float:
	return _row_height() + ROW_GAP


## The height of a window `shown` rows high.
func _window_height(shown: int) -> float:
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
	# One never in the tree (`_ready` adds the rows' window to it) frees the window itself.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_list) and _list.get_parent() == null:
		_list.free()
	# The text size changed: the rows laid out again, the height stepping to the new one (`step`).
	if what == NOTIFICATION_THEME_CHANGED and _cursor != null:
		_lay_rows()
		_list.refit(_rows_fit(), _pitch())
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
		ViewLater.hear(_events.run_started, _on_run_started)
		ViewLater.hear(_events.run_ended, _on_run_ended)
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.jumped.connect(_on_jumped)


func is_open() -> bool:
	return _open


## True when its seat stands where it opens with something in the list (A there would open it).
func can_open() -> bool:
	return _near and not _items.is_empty()


## Open it for its seat (closing any other panel of theirs), centred in `room`, on the item focused
## when it last closed. False with nothing in the list, already open, or the seat has no device.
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
	_title = _title_text()
	_shown_height = 0.0
	_window.set_rows(_items.size(), _rows_fit())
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
	if _list.step(FRAME, _pitch()):
		_cursor.queue_redraw()
		queue_redraw()
	_actions.step()


## True while any of its looks is still changing (for tests and screenshots).
func is_moving() -> bool:
	return visible and (_shown_height != (_full_height if _open else 0.0) or _rim_frame < MOVE_FRAMES or _ring != (1.0 if _open else 0.0) or _window.moving() or _actions.is_moving())


## Its rows drawn (for tests and screenshots), the title shown, and the item focused (-1: none).
func rows() -> Array[Control]:
	return _rows.duplicate()


func title_text() -> String:
	return _title


func focused_row() -> int:
	return _window.focus() if _open else -1


## The first item its rows show now, its list's window and its action row (for tests and screenshots).
func first_shown() -> int:
	return _list.first()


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
		_list.refit(_rows_fit(), _pitch())
		_fill_height()
		_show_actions(true)


## Where the item of key `key` is in the list now (-1: not there, or no key).
func _find(key: Dictionary) -> int:
	if key.is_empty():
		return -1
	for at in _items.size():
		if _item_key(_items[at]) == key:
			return at
	return -1


## The list's rows and height for the items now, the focus kept on its item where it still is.
func _fill() -> void:
	_list.lay(_items.size(), _rows_fit(), _pitch())
	_fill_height()
	_show_actions(_open and _shown_height > 0.0)
	if _open and _window.focus() != roundi(_rim_to):
		# The rows moved under the focus (one above it gone): the rim slides to it.
		_slide_rim()


## Row `row` shows item `at` (-1: none, past the list's end).
func _fill_row(row: Control, at: int) -> void:
	_show_row(row, _items[at] if at >= 0 and at < _items.size() else {})


## Its height for the rows it shows.
func _fill_height() -> void:
	var shown: int = mini(_window.rows(), _window.visible())
	_full_height = _list.position.y + _window_height(shown) + _actions_room() + EDGE


## The room the action row takes along its bottom, its gap over it included.
static func _actions_room() -> float:
	return ACTIONS_GAP + ActionRowScript.height()


## The action row: what A and B do (`_choose_word`, `_close_word`), and LT and RT page while the list is longer
## than its window.
func _show_actions(fade: bool) -> void:
	var entries: Array[Dictionary] = [ActionRowScript.entry(CHOOSE_ACTION, _choose_word()), ActionRowScript.entry(CLOSE_ACTION, _close_word())]
	if _window.scrolls():
		entries.append(ActionRowScript.entry(PAGE_BACK, PAGE_WORD, ActionRowScript.Icon.NONE, PAGE_ON))
	_actions.show_entries(index, entries, fade)


## Put it in its room's lower part (under the middle by BELOW_MIDDLE of the room's height, where what
## it is about stays in sight: the camera keeps the party near the middle), kept
## inside it.
func _place() -> void:
	var space: Rect2 = _space()
	var whole := Vector2(size.x, _full_height)
	var at: Vector2 = Vector2(space.get_center().x - whole.x * 0.5, space.get_center().y + space.size.y * BELOW_MIDDLE).round()
	position = at.min(space.end - whole).max(space.position)


func _apply_height() -> void:
	size = Vector2(size.x, roundf(_shown_height))
	# The rows laid out (`_fill`), kept as it rolls up: its list never collapses under the glass.
	_list.size = Vector2(_row_width(), _window_height(mini(_window.rows(), _window.visible())))
	_actions.position = Vector2(EDGE, _list.position.y + _list.size.y + ACTIONS_GAP)
	queue_redraw()


## The rim where it is drawn now: at the row it slides along (in rows of the list, at the drawn
## scroll), kept on the window.
func _rim_now() -> Rect2:
	var t: float = float(_rim_frame) / float(MOVE_FRAMES)
	var row: float = lerpf(_rim_from, _rim_to, t)
	var height: float = _row_height()
	var y: float = clampf((row - _window.offset()) * _pitch(), 0.0, maxf(_list.size.y - height, 0.0))
	return Rect2(Vector2(_list.position.x, roundf(_list.position.y + y)), Vector2(_row_width(), height))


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
	_draw_head(Rect2(EDGE, EDGE + _title_height, _row_width(), _head_height()))
	_list.draw_cue(self, CUE_GAP)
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
	_list.place(_pitch())
	_slide_rim()
	_focus_moved()
	queue_redraw()


## The seat stands where it opens (`near`) with `items` in the list now. Open with none left, or away, it closes;
## the focus stays on its item where that still is, else on its place in the list.
func _take_items(near: bool, items: Array[Dictionary]) -> void:
	_near = near
	var key: Dictionary = _key_of(_window.focus())
	_items = items.duplicate()
	if not _open:
		return
	if not can_open():
		close_menu()
		return
	_window.set_rows(_items.size(), _rows_fit())
	var again: int = _find(key)
	if again >= 0:
		_window.focus_to(again)
	_fill()
	queue_redraw()


## The key of item `at` (empty for none).
func _key_of(at: int) -> Dictionary:
	return _item_key(_items[at]) if at >= 0 and at < _items.size() else {}


## The title says `words` while it is open.
func _say(words: String) -> void:
	if _open:
		_title = words
		queue_redraw()


## The item focused (empty: none).
func _focused() -> Dictionary:
	var at: int = _window.focus()
	return _items[at] if at >= 0 and at < _items.size() else {}


## A run's start or end: the item it remembers is forgotten (the owner, 2026-12-16).
func _on_run_started(_players: int) -> void:
	_forget()


func _on_run_ended(_victory: bool) -> void:
	_forget()


## Forget the item it remembers; open, it forgets as it closes (its item then belongs to the run gone).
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
	var item: Dictionary = _focused()
	if not item.is_empty():
		_choose(item)


func _on_cancelled(player: int) -> void:
	if player == index and _open and not _step_back():
		close_menu()


# --- What a menu gives ----------------------------------------------------------------------------


## A row of it, showing nothing; one's size; and `row` showing `item` (empty: nothing, hidden).
func _new_row() -> Control:
	return Control.new()


func _row_width() -> float:
	return 0.0


func _row_height() -> float:
	return 0.0


func _show_row(_row: Control, _item: Dictionary) -> void:
	pass


## What finds an item again after the list changed.
func _item_key(item: Dictionary) -> Dictionary:
	return item


## Its title as it opens, and what the action row says of A and B.
func _title_text() -> String:
	return ""


func _choose_word() -> String:
	return ""


func _close_word() -> String:
	return "Close"


## A was pressed on `item`; the focus moved to another; B: true when it only took a step back.
func _choose(_item: Dictionary) -> void:
	pass


func _focus_moved() -> void:
	pass


func _step_back() -> bool:
	return false


## The room it keeps between its title and its list, and what it draws there.
func _head_height() -> float:
	return 0.0


func _draw_head(_at: Rect2) -> void:
	pass

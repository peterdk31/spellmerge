extends Control
## A seat's menu at a hub place (meta progression MP6; docs/milestones/meta-progression.md, "The hub's
## places"): the one generic menu every place uses (the Runekeeper's boons now; later the blueprint
## table, the tome, the pact stone, the codex, the perk satchel). It knows no place and no kind of row:
## it lists the rows offered at the place its seat stands at (`place_near_changed`; the registry's
## `PlaceRow`s there, `PlaceRow.rows_at`), each drawn from the `RowView` the row makes of the hub's meta
## now (`hub_meta_told`, Progression's; `PlaceRow.view`), with the hub's Runedust at its title's right.
##
## `hud/panels/panels.gd` opens it for its seat (nodes Root/Place1 to Root/Place4) on the seat's A at the
## place (`ItemHints.place_of`); it is that seat's alone and pauses nothing (pillar 2; no-waiting rules
## 1 and 2), so four players shop at once, each from their own. `accept` on a row sends the one place command `place_act_requested(seat, place, row, 0)` and waits
## for its answer (`place_act_done`) before another, so a double press never buys twice: done, the
## title says so ("Bought: Full Purse") and the rows follow the hub's meta as Progression tells it;
## refused, the title says why. A row that cannot be acted on now says why in the title and sends
## nothing. `back` closes it; it closes by itself when the seat's wizard leaves the place.
##
## It lists only the rows shown with the hub's meta now (`PlaceRow.shown`: a blueprint once found and
## until built, MP9), those that can be acted on now first, filled again as the meta changes (the focus
## kept on its row by its id); a place with rows but none shown opens saying so (EMPTY_TEXT). A done
## act's title takes the row's own verb (`RowView.done_verb`: "Built" for a blueprint).
##
## **A list for a gamepad**, as the merge menu's (`merge_menu.gd`; the owner, 2026-12-16): up and down
## move the focus (UIFocus on its VERTICAL axis), repeating while held, a fresh press at an end wrapping
## round and a held repeat stopping there; at most VISIBLE_ROWS show at once over a scrolled list
## (`hud/widgets/list_window.gd`), LT and RT a screen back and on, a slim scroll cue at its right while
## the list is longer than its window, so every row is reachable. The row focused at each place is
## remembered per seat, by its id, until the run ends (`run_started`, `run_ended`). UIFocus holds one
## control of it, the list, and a navigator turns every move into the window's.
##
## Smooth (docs/STYLE.md): it unrolls from its top a step a frame (OPEN_FRAMES steps of its height) as
## it opens and rolls up as it closes; the gold rim slides from row to row over MOVE_FRAMES frames and
## the list scrolls eased; one step a drawn frame (`step`, called by `panels.gd` each frame). Along its
## bottom, over a hairline, its row of what the buttons do (`hud/widgets/action_row.gd`): A the focused row's own word
## (`RowView.act_word`: a pact's "Turn on" or "Turn off"), else "Buy", B
## "Close", and LT "Page" RT while the list scrolls. In the flat look of the merge menu: a glass card
## with the seat's colour along its top and its seat mark, the title in the thin face's sub-title role.
## Display and intent only: what an act does is Progression's.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const RowScript := preload("res://hud/menus/place/row_tile.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const RunedustLook := preload("res://hud/widgets/runedust_look.gd")
const ListWindowScript := preload("res://hud/widgets/list_window.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")

const TITLE_ROLE: UiText.Role = UiText.Role.SUB
const BALANCE_ROLE: UiText.Role = UiText.Role.NUMBER
## The most rows it shows at once; the list scrolls past them.
const VISIBLE_ROWS: int = 8
## The title after a done act (the row's verb, `RowView.done_verb`, and its name).
const DONE_TEXT: String = "%s: %s"
## Its title at a place with rows but none shown with the hub's meta now.
const EMPTY_TEXT: String = "Nothing here yet"
## The action row's words, and its buttons: A acts, B closes, LT and RT page the list.
const ACT_WORD: String = "Buy"
const CLOSE_WORD: String = "Close"
const PAGE_WORD: String = "Page"
const ACT_ACTION: StringName = UIFocusScript.ACTIVATE
const CLOSE_ACTION: StringName = UIFocusScript.CANCEL
const PAGE_BACK: StringName = UIFocusScript.JUMP_PREV
const PAGE_ON: StringName = UIFocusScript.JUMP_NEXT
const EDGE: float = 5.0
const TITLE_LEADING: float = 3.0
const ROW_GAP: float = 2.0
## The air over the action row along its bottom (its hairline in the middle of it).
const ACTIONS_GAP: float = 3.0
## The scroll cue's air from the rows, at their right.
const CUE_GAP: float = 1.0
const OPEN_FRAMES: int = 4
const MOVE_FRAMES: int = 4
## The seconds of a drawn frame the scroll eases by (its looks step a frame at a time).
const FRAME: float = 1.0 / 60.0
const MARK_AT: Vector2 = Vector2(3.0, 4.0)
const MARK_GAP: float = 4.0
## Runedust's icon at the title's right, and the air between it and the number.
const DUST_ICON: float = 10.0
const DUST_GAP: float = 2.0
## How far under its room's middle its top sits, as a share of the room's height.
const BELOW_MIDDLE: float = 0.08
const TITLE: Color = HudArt.TEXT
const GOLD: Color = HudArt.GOLD
const RED: Color = Color("#e0592f")
const HAIRLINE: Color = HudArt.EDGE_SIDE

## The seat it belongs to (0-3), set before it enters the tree.
var index: int = 0
## The room it is centred in (view pixels; `panels.gd` sets it before opening it).
var room: Rect2 = Rect2()

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
## Finds the place's rows (the HUD's registry; anything with `get_folders` and `get_all`).
var _registry: Object = null
## Clips the rows to the window; UIFocus's one control of it.
var _list: Control = null
## The rows drawn: one more than VISIBLE_ROWS, for a row half in view as the list scrolls. Row `k`
## shows offered row `_window.drawn_range().x + k`.
var _rows: Array[RowScript] = []
var _cursor: Control = null
var _actions: ActionRowScript = null
## Which row has focus and how far the list is scrolled; kept per seat until the run ends.
var _window: ListWindowScript = ListWindowScript.new()
## Per place: the id of the row focused when it last closed there.
var _remembered: Dictionary = {}
## A run began or ended while it was open: it remembers nothing as it closes.
var _forgotten: bool = false
## The first offered row its rows show now.
var _first: int = -1
var _open: bool = false
## The place its seat stands at (`&""`: none), the rows offered there (found as it opens) and the hub's
## meta as last told.
var _place: StringName = &""
var _offered: Array[PlaceRow] = []
## The rows offered there shown with the hub's meta now (`PlaceRow.shown`), those that can be acted on
## first (`_fill`): the list it shows.
var _shown_rows: Array[PlaceRow] = []
var _offered_at: StringName = &""
var _meta: RunMeta = null
var _title: String = ""
var _title_warns: bool = false
## An act sent and not yet answered: A waits.
var _pending: bool = false
var _full_height: float = 0.0
var _shown_height: float = 0.0
## The rim's slide, in rows of the list: from, to and the frames taken of MOVE_FRAMES.
var _rim_from: float = 0.0
var _rim_to: float = 0.0
var _rim_frame: int = MOVE_FRAMES
var _ring: float = 0.0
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
		row.name = "Row%d" % at
		row.show_view(null)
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
	if what == NOTIFICATION_THEME_CHANGED and _cursor != null:
		_lay_rows()
		_window.set_rows(_window.rows(), _rows_fit())
		_first = -1
		_place_rows()
		_fill_height()
		_apply_height()
		if visible:
			_place_in_room()
		queue_redraw()
		_cursor.queue_redraw()


## Connect to the event bus, the focus service and the registry the rows are found in (called once by
## `panels.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript, registry: Object) -> void:
	_events = events
	_ui_focus = ui_focus
	_registry = registry
	_actions.bind(ui_focus.input if ui_focus != null else null)
	if _events != null:
		ViewLater.hear(_events.place_near_changed, _on_place_near_changed)
		ViewLater.hear(_events.hub_meta_told, _on_hub_meta_told)
		ViewLater.hear(_events.place_act_done, _on_place_act_done)
		ViewLater.hear(_events.run_started, _on_run_started)
		ViewLater.hear(_events.run_ended, _on_run_ended)
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.jumped.connect(_on_jumped)


func is_open() -> bool:
	return _open


## True when its seat stands at a place with rows (A there would open it).
func can_open() -> bool:
	return _place != &"" and not _rows_of(_place).is_empty()


## Open it for its seat (closing any other panel of theirs), centred in `room`, on the row focused
## when it last closed at this place (else the first). False with no place or no rows, already open,
## or the seat has no device.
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
	_shown_height = 0.0
	_gather()
	_say(_place_name() if not _shown_rows.is_empty() else EMPTY_TEXT, false)
	_window.set_rows(_shown_rows.size(), _rows_fit())
	_window.focus_to(maxi(_find(StringName(_remembered.get(_place, &""))), 0))
	_window.snap()
	_fill()
	_place_in_room()
	_rim_to = float(_window.focus())
	_rim_from = _rim_to
	_rim_frame = MOVE_FRAMES
	_ring = 0.0
	_apply_height()
	return true


func close_menu() -> bool:
	if not _open or _ui_focus == null:
		return false
	return _ui_focus.close(index)


## One frame of its looks (`panels.gd` calls it every frame; tests call it directly).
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


## Its rows drawn (for tests and screenshots), the title shown, the row focused (-1: none) and the
## place.
func rows() -> Array[RowScript]:
	return _rows.duplicate()


func title_text() -> String:
	return _title


func focused_row() -> int:
	return _window.focus() if _open else -1


## The first offered row its rows show now, its list's window and its action row (for tests and
## screenshots).
func first_shown() -> int:
	return _first


func list_window() -> ListWindowScript:
	return _window


func actions() -> ActionRowScript:
	return _actions


func place() -> StringName:
	return _place


## The hub's Runedust as last told (0 before any).
func balance() -> int:
	return _meta.runedust if _meta != null else 0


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


## The rows offered at `place` (found once a place, in their order).
func _rows_of(place: StringName) -> Array[PlaceRow]:
	if place != _offered_at:
		_offered_at = place
		_offered = PlaceRow.rows_at(_registry, place)
	return _offered


func _place_name() -> String:
	return String(_place).capitalize()


## Where the row `id` is among the place's rows (-1: not there).
func _find(id: StringName) -> int:
	var offered: Array[PlaceRow] = _shown_rows
	for at in offered.size():
		if offered[at].row_id() == id:
			return at
	return -1


## The rows offered at the place shown with the hub's meta now (`PlaceRow.shown`: a blueprint once
## found and until built, MP9), those that can be acted on now first, in their order, then the rest.
func _gather() -> void:
	var meta: RunMeta = _meta if _meta != null else RunMeta.new()
	_shown_rows.clear()
	var later: Array[PlaceRow] = []
	for row: PlaceRow in _rows_of(_place):
		if not row.shown(meta):
			continue
		if row.view(meta).enabled:
			_shown_rows.append(row)
		else:
			later.append(row)
	_shown_rows.append_array(later)


## The list's rows and height for the rows shown with the hub's meta now.
func _fill() -> void:
	_gather()
	_window.set_rows(_shown_rows.size(), _rows_fit())
	_first = -1
	_place_rows()
	_fill_height()
	_show_actions(_open and _shown_height > 0.0)


## The rows at the list's drawn scroll: each its view of the hub's meta now, at its place, those past
## the list hidden.
func _place_rows() -> void:
	if _rows.is_empty():
		return
	var drawn: Vector2i = _window.drawn_range()
	var pitch: float = _pitch()
	if drawn.x != _first:
		_first = drawn.x
		var offered: Array[PlaceRow] = _shown_rows
		var meta: RunMeta = _meta if _meta != null else RunMeta.new()
		for at in _rows.size():
			var row: int = _first + at
			_rows[at].show_view(offered[row].view(meta) if row < drawn.y and row < offered.size() else null)
	for at in _rows.size():
		_rows[at].position = Vector2(0.0, roundf(_window.row_y(_first + at, pitch)))
		_rows[at].visible = _first + at < drawn.y


func _fill_height() -> void:
	var shown: int = mini(_window.rows(), _window.visible())
	_full_height = _list.position.y + _window_height(shown) + _actions_room() + EDGE


## The room the action row takes along its bottom, its gap over it included.
static func _actions_room() -> float:
	return ACTIONS_GAP + ActionRowScript.height()


## The action row: A acts, B closes, and LT and RT page while the list is longer than its window.
func _show_actions(fade: bool) -> void:
	var entries: Array[Dictionary] = [ActionRowScript.entry(ACT_ACTION, act_word()), ActionRowScript.entry(CLOSE_ACTION, CLOSE_WORD)]
	if _window.scrolls():
		entries.append(ActionRowScript.entry(PAGE_BACK, PAGE_WORD, ActionRowScript.Icon.NONE, PAGE_ON))
	_actions.show_entries(index, entries, fade)


## What A does on the focused row, as the action row says it: the row's own word (`RowView.act_word`:
## a pact's "Turn on"), else ACT_WORD.
func act_word() -> String:
	var at: int = _window.focus()
	if at < 0 or at >= _shown_rows.size():
		return ACT_WORD
	var view: RowView = _shown_rows[at].view(_meta if _meta != null else RunMeta.new())
	return view.act_word if view.act_word != "" else ACT_WORD


## Put it in its room's lower part, kept inside it (the place and its keeper stay in sight over it).
func _place_in_room() -> void:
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


func _say(words: String, warns: bool) -> void:
	_title = words
	_title_warns = warns
	queue_redraw()


func _draw() -> void:
	var seat: int = index % HudArt.PLAYERS.size()
	var ramp: PackedColorArray = HudArt.player_ramp(seat)
	HudArt.glass(self, Rect2(Vector2.ZERO, Vector2(size.x, minf(size.y, _full_height) if _open else _full_height)), HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, MARK_AT, Vector2.ONE, seat, ramp[HudArt.LIGHT])
	var font: Font = UiText.font()
	var title_size: int = UiText.size_of(TITLE_ROLE)
	var balance_size: int = UiText.size_of(BALANCE_ROLE)
	# The hub's Runedust at the right: its number, then its icon.
	var number: String = str(balance())
	var number_width: float = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, balance_size).x
	var icon_at := Vector2(size.x - EDGE - DUST_ICON, EDGE + floorf((font.get_height(title_size) - DUST_ICON) * 0.5))
	draw_texture_rect(RunedustLook.ICON, Rect2(icon_at.round(), Vector2(DUST_ICON, DUST_ICON)), false)
	draw_string(font, Vector2(icon_at.x - DUST_GAP - number_width, EDGE + font.get_ascent(title_size)).round(), number, HORIZONTAL_ALIGNMENT_LEFT, -1, balance_size, GOLD)
	var x: float = MARK_AT.x + HudArt.MARK_ARM + HudArt.PIP_GAP + HudArt.PIP_STEP * float(seat) + HudArt.PIP + MARK_GAP
	var room_for_title: float = maxf(icon_at.x - DUST_GAP - number_width - 4.0 - x, 1.0)
	draw_string(font, Vector2(x, EDGE + font.get_ascent(title_size)).round(), _title, HORIZONTAL_ALIGNMENT_LEFT, room_for_title, title_size, RED if _title_warns else TITLE)
	# The scroll cue at the rows' right, and a hairline over the action row.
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
	if _open:
		# The focused row's own word for A (a pact's "Turn on"), cross-fading.
		_show_actions(true)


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


## Move the window's focus by `moving`; the rows and the rim follow, and the move is felt.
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


func _on_place_near_changed(player: int, place: StringName, _at: Vector2) -> void:
	if player != index:
		return
	_place = place
	if _open and place != _offered_at:
		# Out of the place's reach (or at another's): it goes.
		close_menu()


func _on_hub_meta_told(meta: RunMeta) -> void:
	_meta = meta
	if _open:
		# The rows may reorder (one bought can no longer be acted on) or go (built): the focus stays on
		# its row where it still is, else on its place in the list; a list that had none takes its first.
		var at: int = _window.focus()
		var id: StringName = _shown_rows[at].row_id() if at >= 0 and at < _shown_rows.size() else &""
		_fill()
		var again: int = _find(id)
		if again >= 0:
			_window.focus_to(again)
			_first = -1
			_place_rows()
		if _window.focus() != roundi(_rim_to) and _window.focus() >= 0:
			_slide_rim()
		if _title == EMPTY_TEXT and not _shown_rows.is_empty():
			_say(_place_name(), false)
		elif _shown_rows.is_empty():
			_say(EMPTY_TEXT, false)
		_cursor.queue_redraw()
		queue_redraw()
		# The focused row's word for A may have changed with it (a pact turned on: "Turn off").
		_show_actions(true)


func _on_place_act_done(player: int, _place_id: StringName, row: StringName, why: String) -> void:
	if player != index:
		return
	_pending = false
	if not _open:
		return
	if why != "":
		_say(why, true)
		return
	var name_now: String = String(row).capitalize()
	var verb: String = RowView.new().done_verb
	var found: PlaceRow = PlaceRow.find(_registry, _offered_at, row)
	if found != null:
		var view: RowView = found.view(_meta if _meta != null else RunMeta.new())
		name_now = view.title
		verb = view.done_verb
	_say(DONE_TEXT % [verb, name_now], false)


## A run's start or end: the rows it remembers are forgotten (the owner, 2026-12-16).
func _on_run_started(_players: int) -> void:
	_forget()


func _on_run_ended(_victory: bool) -> void:
	_forget()


## Forget the rows it remembers; open, it forgets as it closes too.
func _forget() -> void:
	_remembered.clear()
	_window.forget()
	_forgotten = _open


func _on_closed(player: int) -> void:
	if player != index or not _open:
		return
	_open = false
	# The row focused on the list it was open on (`_shown_rows`: the seat may stand at another place now).
	var at: int = _window.focus()
	if _forgotten:
		_forgotten = false
	elif at >= 0 and at < _shown_rows.size():
		_remembered[_offered_at] = _shown_rows[at].row_id()
	_cursor.queue_redraw()


func _on_activated(player: int, control: Control) -> void:
	if player != index or not _open or _pending or control != _list:
		return
	var at: int = _window.focus()
	var offered: Array[PlaceRow] = _shown_rows
	if at < 0 or at >= offered.size():
		return
	var view: RowView = offered[at].view(_meta if _meta != null else RunMeta.new())
	if not view.enabled:
		# Nothing is sent: the title says why.
		UiSounds.send(_events, UiSounds.DENY)
		_say(view.why_not, true)
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	if _events != null:
		_pending = true
		_events.place_act_requested.emit(index, _offered_at, view.id, 0)


func _on_cancelled(player: int) -> void:
	if player == index and _open:
		close_menu()

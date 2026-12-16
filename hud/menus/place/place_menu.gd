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
## 1 and 2), so four players shop at once, each from their own. Up and down move the focus (UIFocus);
## `accept` on a row sends the one place command `place_act_requested(seat, place, row, 0)` and waits
## for its answer (`place_act_done`) before another, so a double press never buys twice: done, the
## title says so ("Bought: Full Purse") and the rows follow the hub's meta as Progression tells it;
## refused, the title says why. A row that cannot be acted on now says why in the title and sends
## nothing. `back` closes it; it closes by itself when the seat's wizard leaves the place.
##
## It lists only the rows shown with the hub's meta now (`PlaceRow.shown`: a blueprint once found and
## until built, MP9), filled again as the meta changes; a place with rows but none shown opens saying so
## (EMPTY_TEXT). A done act's title takes the row's own verb (`RowView.done_verb`: "Built" for a
## blueprint).
##
## It has MOST_ROWS rows, made once; those past the place's rows are hidden (UIFocus skips them). The rows
## that can be acted on now come first, so past MOST_ROWS what is cut off is what cannot be done yet.
## Smooth (docs/STYLE.md): it unrolls from its top a step a frame (OPEN_FRAMES steps of its height) as
## it opens and rolls up as it closes; the gold rim slides from row to row over MOVE_FRAMES frames;
## everything by whole pixels, one step a drawn frame (`step`, called by `panels.gd` each frame). In
## the flat look of the merge menu (`merge_menu.gd`): a glass card with the seat's colour along its top
## and its seat mark, the title in the thin face's sub-title role. Display and intent only: what an act
## does is Progression's.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const RowScript := preload("res://hud/menus/place/row_tile.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const RunedustLook := preload("res://hud/widgets/runedust_look.gd")

const TITLE_ROLE: UiText.Role = UiText.Role.SUB
const BALANCE_ROLE: UiText.Role = UiText.Role.NUMBER
## The most rows it shows at once (a place offering more shows its first).
const MOST_ROWS: int = 8
## The title after a done act (the row's verb and name), and with no row shown.
const DONE_TEXT: String = "%s: %s"
const EMPTY_TEXT: String = "Nothing here yet"
const EDGE: float = 5.0
const TITLE_LEADING: float = 3.0
const ROW_GAP: float = 2.0
const OPEN_FRAMES: int = 4
const MOVE_FRAMES: int = 4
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

## The seat it belongs to (0-3), set before it enters the tree.
var index: int = 0
## The room it is centred in (view pixels; `panels.gd` sets it before opening it).
var room: Rect2 = Rect2()

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
## Finds the place's rows (the HUD's registry; anything with `get_folders` and `get_all`).
var _registry: Object = null
var _rows: Array[RowScript] = []
var _cursor: Control = null
var _open: bool = false
## The place its seat stands at (`&""`: none), the rows offered there (found as it opens) and the hub's
## meta as last told.
var _place: StringName = &""
var _offered: Array[PlaceRow] = []
var _offered_at: StringName = &""
## The rows offered there shown with the hub's meta now, in order (`_fill`).
var _shown_rows: Array[PlaceRow] = []
var _meta: RunMeta = null
var _title: String = ""
var _title_warns: bool = false
var _focused: int = -1
## An act sent and not yet answered: A waits.
var _pending: bool = false
var _full_height: float = 0.0
var _shown_height: float = 0.0
var _rim_from: Rect2 = Rect2()
var _rim_to: Rect2 = Rect2()
var _rim_frame: int = MOVE_FRAMES
var _ring: float = 0.0
var _title_height: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	for at in MOST_ROWS:
		var row := RowScript.new()
		row.name = "Row%d" % at
		row.show_view(null)
		add_child(row)
		_rows.append(row)
	_cursor = Control.new()
	_cursor.name = "Rim"
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.draw.connect(_draw_rim)
	add_child(_cursor)
	size = Vector2(RowScript.WIDTH + EDGE * 2.0, 0.0)
	_lay_rows()


func _lay_rows() -> void:
	_title_height = ceilf(UiText.font().get_height(UiText.size_of(TITLE_ROLE))) + TITLE_LEADING
	var pitch: float = RowScript.row_height() + ROW_GAP
	for at in _rows.size():
		_rows[at].position = Vector2(EDGE, EDGE + _title_height + float(at) * pitch)
	_cursor.size = Vector2(size.x, EDGE * 2.0 + _title_height + float(MOST_ROWS) * pitch)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _cursor != null:
		_lay_rows()
		_fill_height()
		if visible:
			_place_in_room()
		if _focused >= 0:
			_rim_to = _row_rect(_focused)
			_rim_from = _rim_to
			_rim_frame = MOVE_FRAMES
		queue_redraw()
		_cursor.queue_redraw()


## Connect to the event bus, the focus service and the registry the rows are found in (called once by
## `panels.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript, registry: Object) -> void:
	_events = events
	_ui_focus = ui_focus
	_registry = registry
	if _events != null:
		ViewLater.hear(_events.place_near_changed, _on_place_near_changed)
		ViewLater.hear(_events.hub_meta_told, _on_hub_meta_told)
		ViewLater.hear(_events.place_act_done, _on_place_act_done)
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.focus_changed.connect(_on_focus_changed)


func is_open() -> bool:
	return _open


## True when its seat stands at a place with rows (A there would open it).
func can_open() -> bool:
	return _place != &"" and not _rows_of(_place).is_empty()


## Open it for its seat (closing any other panel of theirs), centred in `room`. False with no place or
## no rows, already open, or the seat has no device.
func open_menu() -> bool:
	if _open or _ui_focus == null or not can_open():
		return false
	_ui_focus.close(index)
	_fill()
	visible = true
	var controls: Array[Control] = []
	for row: RowScript in _rows:
		controls.append(row)
	if not _ui_focus.open(index, controls):
		visible = false
		return false
	_open = true
	_pending = false
	_say(_place_name() if not _shown_rows.is_empty() else EMPTY_TEXT, false)
	_shown_height = 0.0
	_place_in_room()
	_focused = -1 if _shown_rows.is_empty() else maxi(_ui_focus.focus_index(index), 0)
	_rim_to = _row_rect(_focused)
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


## True while any of its looks is still changing (for tests and screenshots).
func is_moving() -> bool:
	return visible and (_shown_height != (_full_height if _open else 0.0) or _rim_frame < MOVE_FRAMES or _ring != (1.0 if _open else 0.0))


## Its rows (for tests and screenshots), the title shown, the row focused (-1: none) and the place.
func rows() -> Array[RowScript]:
	return _rows.duplicate()


func title_text() -> String:
	return _title


func focused_row() -> int:
	return _focused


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


## The rows offered at `place` (found once a place, in their order).
func _rows_of(place: StringName) -> Array[PlaceRow]:
	if place != _offered_at:
		_offered_at = place
		_offered = PlaceRow.rows_at(_registry, place)
	return _offered


func _place_name() -> String:
	return String(_place).capitalize()


## Each row shown with the hub's meta now its view (the first MOST_ROWS), the rest hidden.
func _fill() -> void:
	var meta: RunMeta = _meta if _meta != null else RunMeta.new()
	_shown_rows.clear()
	# Those that can be acted on now first (in their order), then the rest: past MOST_ROWS, what can be
	# done is never the part cut off (a table of many blueprints found).
	var later: Array[PlaceRow] = []
	for row: PlaceRow in _rows_of(_place):
		if not row.shown(meta):
			continue
		if row.view(meta).enabled:
			_shown_rows.append(row)
		else:
			later.append(row)
	_shown_rows.append_array(later)
	for at in MOST_ROWS:
		_rows[at].show_view(_shown_rows[at].view(meta) if at < _shown_rows.size() else null)
	_fill_height()


func _fill_height() -> void:
	var shown: int = mini(_shown_rows.size(), MOST_ROWS)
	_full_height = EDGE * 2.0 + _title_height + float(shown) * (RowScript.row_height() + ROW_GAP) - ROW_GAP


## Put it in its room's lower part, kept inside it (the place and its keeper stay in sight over it).
func _place_in_room() -> void:
	var space: Rect2 = room
	if not space.has_area():
		space = Rect2(Vector2.ZERO, PictureGrid.layout_of(get_viewport() if is_inside_tree() else null))
	var whole := Vector2(size.x, _full_height)
	var at: Vector2 = Vector2(space.get_center().x - whole.x * 0.5, space.get_center().y + space.size.y * BELOW_MIDDLE).round()
	position = at.min(space.end - whole).max(space.position)


func _apply_height() -> void:
	size = Vector2(size.x, roundf(_shown_height))
	queue_redraw()


func _row_rect(at: int) -> Rect2:
	if at < 0 or at >= _rows.size():
		return Rect2()
	return Rect2(_rows[at].position, Vector2(RowScript.WIDTH, RowScript.row_height()))


func _rim_now() -> Rect2:
	var t: float = float(_rim_frame) / float(MOVE_FRAMES)
	return Rect2(_rim_from.position.lerp(_rim_to.position, t).round(), _rim_from.size.lerp(_rim_to.size, t).round())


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


func _draw_rim() -> void:
	if _focused < 0:
		return
	HudArt.focus_ring(_cursor, _rim_now(), _ring)


func _focus_on(at: int) -> void:
	if at == _focused or at < 0:
		return
	_rim_from = _rim_now() if _focused >= 0 else _row_rect(at)
	_rim_to = _row_rect(at)
	_rim_frame = 0 if _focused >= 0 else MOVE_FRAMES
	_focused = at
	_cursor.queue_redraw()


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
		_fill()
		# A row shown where none was (a menu opened empty): focused, so A acts on it.
		if _ui_focus != null and not _shown_rows.is_empty() and (_ui_focus.focus_index(index) < 0 or _ui_focus.focus_index(index) >= _shown_rows.size()):
			# None focused, or the focused row gone (built): the nearest shown one is.
			_ui_focus.focus(index, _rows[mini(maxi(_focused, 0), _shown_rows.size() - 1)])
		elif _shown_rows.is_empty():
			_focused = -1
			_cursor.queue_redraw()
		if _title == EMPTY_TEXT and not _shown_rows.is_empty():
			_say(_place_name(), false)
		queue_redraw()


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
	for tile: RowScript in _rows:
		if tile.view != null and tile.view.id == row:
			name_now = tile.words()
			verb = tile.view.done_verb
	_say(DONE_TEXT % [verb, name_now], false)


func _on_closed(player: int) -> void:
	if player != index or not _open:
		return
	_open = false
	_cursor.queue_redraw()


func _on_focus_changed(player: int, control: Control) -> void:
	if player == index and _open:
		_focus_on(_rows.find(control as RowScript))


func _on_activated(player: int, control: Control) -> void:
	if player != index or not _open or _pending:
		return
	var at: int = _rows.find(control as RowScript)
	if at < 0 or _rows[at].view == null:
		return
	var view: RowView = _rows[at].view
	if not view.enabled:
		# Nothing is sent: the title says why.
		UiSounds.send(_events, UiSounds.DENY)
		_say(view.why_not, true)
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	if _events != null:
		_pending = true
		_events.place_act_requested.emit(index, _place, view.id, 0)


func _on_cancelled(player: int) -> void:
	if player == index and _open:
		close_menu()

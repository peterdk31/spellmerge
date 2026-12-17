extends Control
## A seat's reader of a codex page (meta progression MP12; docs/milestones/meta-progression.md, "The
## codex"): the page's entries, one a row, each seen one with its look, its name and what it is, each
## unknown one as its silhouette and "Not yet found"; above them the page's name, how many are found of
## how many, and its next milestone's Runedust. Opened by the codex keeper (`hud/panels/codex_keeper.gd`)
## for its seat when the seat reads a page at the codex place (the generic place menu lists the pages);
## it is that seat's alone and pauses nothing (pillar 2; no-waiting rules 1 and 2).
##
## A long page scrolls through the shared list window (`hud/widgets/list_window.gd`): up and down (the
## shared menu stepper, through UIFocus's navigator) move the pick, past an end round to the other on a
## fresh press, a held repeat stopping there; LT and RT a screen of rows; the scroll cue beside the
## rows. `back` closes it (A at the place opens the place's pages again); it reads, so it sends nothing.
##
## Smooth (docs/STYLE.md): it unrolls from its top a step a frame as it opens and rolls up as it
## closes; the scroll eases (the list window), and the gold rim slides to the picked row. Display only:
## what is seen is the codex keeper's.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const ListWindow := preload("res://hud/widgets/list_window.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const RunedustLook := preload("res://hud/widgets/runedust_look.gd")

const TITLE_ROLE: UiText.Role = UiText.Role.SUB
const COUNT_ROLE: UiText.Role = UiText.Role.NUMBER
const NAME_ROLE: UiText.Role = UiText.Role.BODY
const LINE_ROLE: UiText.Role = UiText.Role.LABEL
## Its width, the rows shown at once and a row's height (layout pixels).
const WIDTH: float = 200.0
const ROWS_SHOWN: int = 7
const ROW_HEIGHT: float = 22.0
const LOOK: float = 18.0
const EDGE: float = 5.0
const GAP: float = 4.0
const LINE_GAP: float = 2.0
const MARK_AT: Vector2 = Vector2(3.0, 4.0)
const MARK_GAP: float = 4.0
const DUST_ICON: float = 8.0
const OPEN_FRAMES: int = 4
## How fast the rim closes on its row (a share of the gap a frame of 1/60 s, as `ListWindow`'s ease).
const RIM_RATE: float = 18.0
## What an unknown entry says, and the line when every milestone is reached.
const UNKNOWN: String = "???"
const UNKNOWN_LINE: String = "Not yet found"
const NEXT_TEXT: String = "Next at %d found:"
const ALL_TEXT: String = "Every one found"
## An unknown entry's silhouette, and a look's tile.
const SILHOUETTE: Color = Color(0.0, 0.0, 0.0, 0.9)

## The seat it belongs to (0-3), set before it enters the tree.
var index: int = 0
## The part of the screen it is centred in (layout pixels; its keeper sets it before opening).
var room: Rect2 = Rect2()

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
## What is seen (the codex keeper: `entries_of`, `is_seen`, `seen_on`).
var _keeper: Object = null
var _window: ListWindow = ListWindow.new()
var _list: Control = null
var _open: bool = false
var _page: CodexPage = null
var _entries: Array[CodexEntry] = []
var _seen: Array[bool] = []
var _found: int = 0
var _full_height: float = 0.0
var _shown_height: float = 0.0
var _head_height: float = 0.0
var _rim_y: float = 0.0
var _ring: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	_list = Control.new()
	_list.name = "List"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.clip_contents = true
	_list.draw.connect(_draw_list)
	add_child(_list)
	_lay()


## Connect to the event bus, the focus service and its keeper (what is seen).
func bind(events: EventsScript, ui_focus: UIFocusScript, keeper: Object) -> void:
	if _ui_focus != null and _ui_focus != ui_focus and _ui_focus.cancelled.is_connected(_on_cancelled):
		_ui_focus.closed.disconnect(_on_closed)
		_ui_focus.cancelled.disconnect(_on_cancelled)
		_ui_focus.jumped.disconnect(_on_jumped)
	_events = events
	_ui_focus = ui_focus
	_keeper = keeper
	if _ui_focus != null and not _ui_focus.cancelled.is_connected(_on_cancelled):
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.jumped.connect(_on_jumped)


func _lay() -> void:
	var font: Font = UiText.font()
	_head_height = ceilf(font.get_height(UiText.size_of(TITLE_ROLE))) + LINE_GAP + ceilf(font.get_height(UiText.size_of(LINE_ROLE))) + GAP
	_list.position = Vector2(EDGE, EDGE + _head_height)
	_list.size = Vector2(WIDTH - EDGE * 2.0, ROW_HEIGHT * float(ROWS_SHOWN))
	_full_height = EDGE * 2.0 + _head_height + ROW_HEIGHT * float(mini(maxi(_entries.size(), 1), ROWS_SHOWN))
	size.x = WIDTH


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _list != null:
		_lay()
		queue_redraw()


func is_open() -> bool:
	return _open


## The page it shows (null: none), its entries' count, how many are found, and the picked row.
func page() -> CodexPage:
	return _page


func entry_count() -> int:
	return _entries.size()


func found() -> int:
	return _found


func picked() -> int:
	return _window.focus()


## Whether entry `at` shows as seen (its name and look) or unknown (its silhouette).
func shows_seen(at: int) -> bool:
	return at >= 0 and at < _seen.size() and _seen[at]


## The words entry `at` shows: its name, or UNKNOWN.
func words_of(at: int) -> String:
	if at < 0 or at >= _entries.size():
		return ""
	return _entries[at].title if _seen[at] else UNKNOWN


## Open it on `page` for its seat (closing any other panel of theirs). False with no page or no device.
func open_page(page: CodexPage) -> bool:
	if page == null or _ui_focus == null:
		return false
	_ui_focus.close(index)
	_page = page
	_fill()
	visible = true
	if not _ui_focus.open(index, [self] as Array[Control], UIFocusScript.Axis.VERTICAL):
		visible = false
		_page = null
		return false
	_ui_focus.set_navigator(index, _navigate)
	_open = true
	_window.set_rows(_entries.size(), ROWS_SHOWN)
	_window.focus_to(0)
	_window.snap()
	_rim_y = _window.row_y(_window.focus(), ROW_HEIGHT)
	_ring = 0.0
	_shown_height = 0.0
	_place_in_room()
	_apply_height()
	return true


func close_menu() -> bool:
	if not _open or _ui_focus == null:
		return false
	return _ui_focus.close(index)


## Move the pick `way` rows (a held repeat stops at an end; a fresh press goes round).
func move(way: int, held: bool = false) -> void:
	if not _open or way == 0 or _entries.is_empty():
		return
	_window.step_by(signi(way), not held)
	_list.queue_redraw()


## A screen of rows on (`way` above 0) or back.
func page_by(way: int) -> void:
	if not _open or way == 0 or _entries.is_empty():
		return
	_window.page(way)
	_list.queue_redraw()


## True while any of its looks is still changing (for tests and screenshots).
func is_moving() -> bool:
	return visible and (_shown_height != (_full_height if _open else 0.0) or _window.moving() or absf(_rim_y - _rim_target()) > 0.01 or _ring != (1.0 if _open else 0.0))


## One frame of `delta` seconds (its keeper calls it every frame; tests call it directly).
func step(delta: float) -> void:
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
	_window.step(delta)
	var rim_to: float = _rim_target()
	if _rim_y != rim_to:
		_rim_y = lerpf(_rim_y, rim_to, 1.0 - exp(-RIM_RATE * maxf(delta, 0.0)))
		if absf(_rim_y - rim_to) < 0.25:
			_rim_y = rim_to
	_ring = HudArt.focus_ease(_ring, _open, maxf(delta, 0.0))
	_list.queue_redraw()
	queue_redraw()


## Its room moved to `next`: while shown it moves with it by as much.
func move_room(next: Rect2) -> void:
	if visible and room.has_area():
		position += next.position - room.position
	room = next


func _rim_target() -> float:
	return _window.row_y(_window.focus(), ROW_HEIGHT)


## The page's entries and what of them is seen now.
func _fill() -> void:
	_entries.clear()
	_seen.clear()
	_found = 0
	if _page == null or _keeper == null:
		_lay()
		return
	_entries.assign(_keeper.call(&"entries_of", _page))
	for entry: CodexEntry in _entries:
		var seen: bool = bool(_keeper.call(&"is_seen", _page.kind(), entry.id))
		_seen.append(seen)
		if seen:
			_found += 1
	_lay()


func _place_in_room() -> void:
	var space: Rect2 = room
	if not space.has_area():
		space = Rect2(Vector2.ZERO, PictureGrid.layout_of(get_viewport() if is_inside_tree() else null))
	var whole := Vector2(size.x, _full_height)
	var at: Vector2 = (space.get_center() - whole * 0.5).round()
	position = at.min(space.end - whole).max(space.position)


func _apply_height() -> void:
	size = Vector2(WIDTH, roundf(_shown_height))
	queue_redraw()


func _draw() -> void:
	var seat: int = index % HudArt.PLAYERS.size()
	var ramp: PackedColorArray = HudArt.player_ramp(seat)
	HudArt.glass(self, Rect2(Vector2.ZERO, Vector2(size.x, _full_height)), HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, MARK_AT, Vector2.ONE, seat, ramp[HudArt.LIGHT])
	if _page == null:
		return
	var font: Font = UiText.font()
	var title_size: int = UiText.size_of(TITLE_ROLE)
	var count_size: int = UiText.size_of(COUNT_ROLE)
	var line_size: int = UiText.size_of(LINE_ROLE)
	var count: String = "%d / %d" % [_found, _entries.size()]
	var count_width: float = font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size).x
	var title_base: float = EDGE + font.get_ascent(title_size)
	draw_string(font, Vector2(size.x - EDGE - count_width, title_base).round(), count, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size, HudArt.GOLD)
	var x: float = MARK_AT.x + HudArt.MARK_ARM + HudArt.PIP_GAP + HudArt.PIP_STEP * float(seat) + HudArt.PIP + MARK_GAP
	draw_string(font, Vector2(x, title_base).round(), _page.named(), HORIZONTAL_ALIGNMENT_LEFT, maxf(size.x - EDGE - count_width - 4.0 - x, 1.0), title_size, HudArt.TEXT)
	# The next milestone: at how many found, and its Runedust.
	var line_top: float = EDGE + ceilf(font.get_height(title_size)) + LINE_GAP
	var line_base: float = line_top + font.get_ascent(line_size)
	var next: Dictionary = _page.next_milestone(_found, _entries.size())
	if next.is_empty():
		draw_string(font, Vector2(EDGE, line_base).round(), ALL_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size, HudArt.TEXT_MUTED)
		return
	var words: String = NEXT_TEXT % int(next["at"])
	draw_string(font, Vector2(EDGE, line_base).round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size, HudArt.TEXT_MUTED)
	var after: float = EDGE + font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size).x + 3.0
	var dust: String = str(int(next["runedust"]))
	draw_string(font, Vector2(after, line_base).round(), dust, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size, HudArt.GOLD)
	var icon_x: float = after + font.get_string_size(dust, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size).x + 2.0
	var icon_y: float = line_top + floorf((font.get_height(line_size) - DUST_ICON) * 0.5)
	draw_texture_rect(RunedustLook.ICON, Rect2(Vector2(icon_x, icon_y).round(), Vector2(DUST_ICON, DUST_ICON)), false)


func _draw_list() -> void:
	if _entries.is_empty():
		return
	var font: Font = UiText.font()
	var name_size: int = UiText.size_of(NAME_ROLE)
	var line_size: int = UiText.size_of(LINE_ROLE)
	var width: float = _list.size.x - ListWindow.CUE_WIDTH - 3.0
	var drawn: Vector2i = _window.drawn_range()
	for at in range(drawn.x, drawn.y):
		var y: float = roundf(_window.row_y(at, ROW_HEIGHT))
		var entry: CodexEntry = _entries[at]
		var seen: bool = _seen[at]
		var tile := Rect2(Vector2(1.0, y + floorf((ROW_HEIGHT - LOOK) * 0.5)), Vector2(LOOK, LOOK))
		HudArt.flat_tile(_list, tile, HudArt.TILE_FILL if seen else HudArt.TILE_EMPTY)
		_draw_look(entry, tile.grow(-1.0), seen)
		var text_x: float = tile.end.x + GAP
		var name_base: float = y + 2.0 + font.get_ascent(name_size)
		draw_text_at(font, Vector2(text_x, name_base), entry.title if seen else UNKNOWN, name_size, HudArt.TEXT if seen else HudArt.TEXT_DIM, width - text_x)
		var line_base: float = name_base + LINE_GAP + font.get_ascent(line_size) + 1.0
		draw_text_at(font, Vector2(text_x, line_base), entry.detail if seen else UNKNOWN_LINE, line_size, HudArt.TEXT_MUTED if seen else HudArt.TEXT_DIM, width - text_x)
	var rim := Rect2(Vector2(0.0, roundf(_rim_y)), Vector2(width, ROW_HEIGHT))
	HudArt.focus_ring(_list, rim.grow(-1.0), _ring)
	_window.draw_cue(_list, Rect2(_list.size.x - ListWindow.CUE_WIDTH, 0.0, ListWindow.CUE_WIDTH, _list.size.y))


func draw_text_at(font: Font, at: Vector2, words: String, font_size: int, color: Color, room_for: float) -> void:
	_list.draw_string(font, at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, maxf(room_for, 1.0), font_size, color)


## Entry `entry`'s look fitted in `box` (whole steps of its size): itself once seen, its silhouette
## while unknown; a look of none shows nothing more than its tile. A look of several (`looks`, a
## combo's cards) is drawn as a grid of them in the box, in order, a row at a time.
func _draw_look(entry: CodexEntry, box: Rect2, seen: bool) -> void:
	if not entry.looks.is_empty():
		var count: int = entry.looks.size()
		var across: int = ceili(sqrt(float(count)))
		var down: int = ceili(float(count) / float(across))
		var cell: Vector2 = (box.size / Vector2(across, down)).floor()
		var start: Vector2 = box.position + ((box.size - cell * Vector2(across, down)) * 0.5).floor()
		for at in count:
			_draw_texture_in(entry.looks[at], Rect2(), Rect2(start + cell * Vector2(at % across, floorf(float(at) / float(across))), cell), seen)
		return
	if entry.look != null:
		_draw_texture_in(entry.look, entry.region, box, seen)


## `texture`'s part `region` (an empty rect: all of it) fitted in `box`, centred: itself once seen, its
## silhouette while unknown.
func _draw_texture_in(texture: Texture2D, region: Rect2, box: Rect2, seen: bool) -> void:
	var part: Rect2 = region if region.has_area() else Rect2(Vector2.ZERO, Vector2(texture.get_size()))
	var fit: float = minf(box.size.x / part.size.x, box.size.y / part.size.y)
	var drawn: Vector2 = (part.size * fit).floor()
	var at: Vector2 = (box.position + (box.size - drawn) * 0.5).round()
	_list.draw_texture_rect_region(texture, Rect2(at, drawn), part, Color.WHITE if seen else SILHOUETTE)


func _navigate(_control: Control, direction: Vector2i) -> Control:
	if direction.y != 0:
		move(direction.y, _ui_focus != null and _ui_focus.is_repeating(index))
	return self


func _on_jumped(player: int, way: int) -> void:
	if player == index and _open:
		page_by(way)


func _on_closed(player: int) -> void:
	if player != index or not _open:
		return
	_open = false
	queue_redraw()


func _on_cancelled(player: int) -> void:
	if player == index and _open:
		UiSounds.send(_events, UiSounds.BACK)
		close_menu()

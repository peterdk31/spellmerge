extends Control
## A seat's merge menu at a Spellmerger's stone (docs/milestones/run-loop.md, RL6b, "Card levels and the
## Spellmerger"): what the seat may merge there (`merger_near_changed`'s pairs, the staff's cards
## first), one row a pair (`merge_row.gd`: the two copies, the card a level up, its price), under the
## title "Spellmerger", in its seat's room under the middle, so the stone and its merge look stay in
## sight. `hud/panels/panels.gd` opens it for its seat (nodes Root/Merge1 to Root/Merge4)
## on the seat's A at the stone (`ItemHints.merger_of`); it is that seat's alone and pauses nothing
## (pillar 2; no-waiting rule 2), so four players merge at once, each from their own. Up and down move
## the focus (UIFocus); `accept` on a row sends the command `card_merge_requested(seat, card, level)`
## and waits for the answer before another (A does nothing meanwhile): a merge (`card_merged`) says
## so in the title and the rows follow what the seat now holds (said again by the Rewards area), a
## refusal (`card_merge_refused`) says why. `back` closes it; it closes by itself when the seat's body
## leaves the stone's reach or has nothing left to merge. Display and intent only: what a merge does is
## the Rewards area's.
##
## It has MOST_ROWS rows, made once; those past the seat's pairs are hidden (UIFocus skips them), so its
## controls never change while it is open. Smooth (docs/STYLE.md): it unrolls from its top a step a
## frame (OPEN_FRAMES steps of its height) as it opens and rolls up as it closes; when its pairs change
## while open, its height steps to the new one the same way; the gold rim slides from row to row over
## MOVE_FRAMES frames; everything by whole pixels, one step a drawn frame (`step`, called by
## `panels.gd` each frame).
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

## Its title's role in the thin face.
const TITLE_ROLE: UiText.Role = UiText.Role.SUB
## The most pairs it shows at once (a seat holding more sees the first, the staff's cards first).
const MOST_ROWS: int = 6
const TITLE_TEXT: String = "Spellmerger"
const MERGED_TEXT: String = "Merged: %s"
## The title after a refusal (`card_merge_refused`), by its reason (gameplay/rewards/merger.gd).
const REFUSED_TEXTS: Dictionary = {
	&"reach": "Too far from the stone",
	&"no_card": "Those copies are gone",
	&"no_coins": "Not enough coins",
	&"no_room": "No room in the card bag",
}
const EDGE: float = 5.0
## The title's line: its face's height and the air under it.
const TITLE_LEADING: float = 3.0
const ROW_GAP: float = 2.0
## Frames to unroll (or roll up), and to slide the rim to the next row.
const OPEN_FRAMES: int = 4
const MOVE_FRAMES: int = 4
## Where the seat's mark sits in the glass's top left, and the air between it and the title.
const MARK_AT: Vector2 = Vector2(3.0, 4.0)
const MARK_GAP: float = 4.0
## How far under its room's middle its top sits, as a share of the room's height.
const BELOW_MIDDLE: float = 0.12
const TITLE: Color = HudArt.TEXT

## The seat it belongs to (0-3), set before it enters the tree.
var index: int = 0
## The room it is centred in (view pixels; `panels.gd` sets it before opening it). With no area, the
## viewport's.
var room: Rect2 = Rect2()

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
var _rows: Array[RowScript] = []
var _cursor: Control = null
var _open: bool = false
## What the seat may merge at the stone in reach (`merger_near_changed`), and whether one is.
var _near: bool = false
var _pairs: Array[Dictionary] = []
var _title: String = TITLE_TEXT
var _focused: int = -1
## A merge sent and not yet answered: A waits, so a double press never merges twice.
var _pending: bool = false
## Its whole height now (for the rows it shows) and the height shown, stepping toward it.
var _full_height: float = 0.0
var _shown_height: float = 0.0
var _rim_from: Rect2 = Rect2()
var _rim_to: Rect2 = Rect2()
var _rim_frame: int = MOVE_FRAMES
## The focus ring's strength (0 to 1), easing in as it opens and out as it closes, a step a frame.
var _ring: float = 0.0
## The title's line, measured from the text size.
var _title_height: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	for at in MOST_ROWS:
		var row := RowScript.new()
		row.name = "Pair%d" % at
		row.show_pair({})
		add_child(row)
		_rows.append(row)
	_cursor = Control.new()
	_cursor.name = "Rim"
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.draw.connect(_draw_rim)
	add_child(_cursor)
	size = Vector2(RowScript.WIDTH + EDGE * 2.0, 0.0)
	_lay_rows()


## Its rows put under its title at the text size now.
func _lay_rows() -> void:
	_title_height = ceilf(UiText.font().get_height(UiText.size_of(TITLE_ROLE))) + TITLE_LEADING
	var pitch: float = RowScript.row_height() + ROW_GAP
	for at in _rows.size():
		_rows[at].position = Vector2(EDGE, EDGE + _title_height + float(at) * pitch)
	_cursor.size = Vector2(size.x, EDGE * 2.0 + _title_height + float(MOST_ROWS) * pitch)


func _notification(what: int) -> void:
	# The text size changed: the rows laid out again, the height stepping to the new one (`step`).
	if what == NOTIFICATION_THEME_CHANGED and _cursor != null:
		_lay_rows()
		_fill_height()
		if visible:
			# Kept inside its room at the new height.
			_place()
		if _focused >= 0:
			_rim_to = _row_rect(_focused)
			_rim_from = _rim_to
			_rim_frame = MOVE_FRAMES
		queue_redraw()
		_cursor.queue_redraw()


## Connect to the event bus and the focus service (called once by `panels.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript) -> void:
	_events = events
	_ui_focus = ui_focus
	if _events != null:
		ViewLater.hear(_events.merger_near_changed, _on_merger_near_changed)
		ViewLater.hear(_events.card_merged, _on_card_merged)
		ViewLater.hear(_events.card_merge_refused, _on_card_merge_refused)
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.focus_changed.connect(_on_focus_changed)


func is_open() -> bool:
	return _open


## True when its seat stands at a stone with something to merge (A there would open it).
func can_open() -> bool:
	return _near and not _pairs.is_empty()


## Open it for its seat (closing any other panel of theirs), centred in `room`. False with nothing to
## merge, already open, or the seat has no device.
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
	_title = TITLE_TEXT
	_shown_height = 0.0
	_place()
	_focused = maxi(_ui_focus.focus_index(index), 0)
	_rim_to = _row_rect(_focused)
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


## One frame of its looks: unrolling, rolling up or stepping to a new height, the rim sliding
## (`panels.gd` calls it every frame; tests call it directly).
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


## Its rows (for tests and screenshots), the title shown, and the row focused (-1: none).
func rows() -> Array[RowScript]:
	return _rows.duplicate()


func title_text() -> String:
	return _title


func focused_row() -> int:
	return _focused


## Its room moved to `next` (its seat's quarter sliding): while open it moves with it by as much.
func move_room(next: Rect2) -> void:
	if visible and room.has_area():
		position += next.position - room.position
	room = next


## Each row its pair (the first MOST_ROWS), the rest hidden; its height for the rows shown.
func _fill() -> void:
	for at in MOST_ROWS:
		_rows[at].show_pair(_pairs[at] if at < _pairs.size() else {})
	_fill_height()


## Its height for the rows it shows.
func _fill_height() -> void:
	var shown: int = mini(_pairs.size(), MOST_ROWS)
	_full_height = EDGE * 2.0 + _title_height + float(shown) * (RowScript.row_height() + ROW_GAP) - ROW_GAP


## Put it in its room's lower part (under the middle by BELOW_MIDDLE of the room's height, where the
## stone and the merge look over it stay in sight: the camera keeps the party near the middle), kept
## inside it.
func _place() -> void:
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


func _draw() -> void:
	# The glass, the seat's colour along its top and its mark at the top left, then the title after it.
	var seat: int = index % HudArt.PLAYERS.size()
	var ramp: PackedColorArray = HudArt.player_ramp(seat)
	# As tall as it stands now while it steps to a lower height (never a jump), else its whole height.
	HudArt.glass(self, Rect2(Vector2.ZERO, Vector2(size.x, minf(size.y, _full_height) if _open else _full_height)), HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, MARK_AT, Vector2.ONE, seat, ramp[HudArt.LIGHT])
	var font: Font = UiText.font()
	var title_size: int = UiText.size_of(TITLE_ROLE)
	var x: float = MARK_AT.x + HudArt.MARK_ARM + HudArt.PIP_GAP + HudArt.PIP_STEP * float(seat) + HudArt.PIP + MARK_GAP
	draw_string(font, Vector2(x, EDGE + font.get_ascent(title_size)).round(), _title, HORIZONTAL_ALIGNMENT_LEFT, maxf(size.x - x - EDGE, 1.0), title_size, TITLE)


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


func _on_merger_near_changed(player: int, near: bool, _at: Vector2, pairs: Array[Dictionary]) -> void:
	if player != index:
		return
	_near = near
	_pairs = pairs.duplicate()
	if not _open:
		return
	if not can_open():
		# Out of the stone's reach, or nothing left to merge: it goes.
		close_menu()
		return
	_fill()
	if _ui_focus != null and _focused >= 0 and not _rows[_focused].visible:
		# The pair focused went: the focus moves to the last one shown (UIFocus moves it on otherwise).
		_ui_focus.focus(index, _rows[mini(_pairs.size(), MOST_ROWS) - 1])
	queue_redraw()


func _on_card_merged(player: int, _card: StringName, _level: int, _coins: int, _at: Vector2) -> void:
	if player != index:
		return
	_pending = false
	if _open and _focused >= 0:
		_title = MERGED_TEXT % _rows[_focused].words() if _rows[_focused].visible else TITLE_TEXT
		queue_redraw()


func _on_card_merge_refused(player: int, reason: StringName) -> void:
	if player != index:
		return
	_pending = false
	if _open:
		_title = String(REFUSED_TEXTS.get(reason, TITLE_TEXT))
		queue_redraw()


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

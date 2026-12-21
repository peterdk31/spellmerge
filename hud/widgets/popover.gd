extends Control
## A popover (the owner, 2026-12-21: "to make the menus easier, popovers should be added as a ui
## element"): a small glass card beside the thing focused (a list's row, a slot, the item hint), with
## that thing's details, its base stats compared with what it would replace, and its actions listed
## below (Equip, Equip + move cards, Swap hands, Drop...); its owner moves the focused action and A
## picks it, B closes it. One shared widget: it knows nothing of gameplay, items or input. It is told
## what to show as a plain dictionary (`show_popover`), where its anchor is and the room it may use,
## and draws that.
##
##     popover.fit_width(180.0)
##     popover.show_popover({"title": "Keen Crystal staff", "rows": rows, "actions": [{"word": "Equip"}]}, anchor, room)
##     popover.focus_action(1)
##     popover.step(delta)      # each frame, its owner's
##
## What it is told (every key optional but `title`):
## - `title` (String) in `title_colour` (Color, default TEXT), `tag` (String: the tier's word, right).
## - `note` (String): one quiet line under the title ("vs Maul staff on RB").
## - `rows_header` (String, small capitals) over `rows` (Array[Dictionary]: `ItemStats.row`'s shape,
##   e.g. `StaffBaseStats.compare`'s): label, value, and for a compared row an arrow and its words,
##   never colour alone (▲ better, ▼ worse, = same).
## - `strips` (Array[Dictionary]): rows of icons, each {"label": String, "icons": Array (Texture2D or
##   null), "marks": PackedInt32Array (MARK_*)}: a staff's cards, or where they go.
## - `summary` (String): one line under the strips.
## - `actions` (Array[Dictionary]): {"word": String, "enabled": bool (default true), "note": String
##   (quiet, right)}; `focus` (int) the one focused.
## - `keys` (Dictionary): the glyphs on the chips in its foot, {"pick": "A", "close": "B"} (its words
##   "Pick" and "Close" are its own); a disabled action is struck through and quiet, with its `note`
##   saying why, never by colour alone.
## - `seat` (int, 0-3; -1 none): its owner's colour along its top.
##
## Placed beside its anchor (`placed`): to its right, else its left, its top level with the anchor's
## and kept inside the room, so it never leaves the screen (with no room on either side it overlaps
## the anchor, on the side with more room); a notch on that side points toward the anchor. Narrower than
## COMPACT_BELOW it labels its stats short ("DMG"): a 4-player quarter's form.
##
## Smooth (docs/STYLE.md): it unrolls from its top and fades in over UNROLL_SECONDS as it shows, rolls
## up and fades as it hides, and its focus ring slides from action to action and eases in and out
## (`HudArt.focus_ease`); told something new while open, its height and place ease to the new ones;
## the view's own time, never the simulation. Drawn in the flat look (`HudArt`:
## glass, hairlines, chips, the gold focus ring) and the thin face's roles (`UiText`: the body role,
## small capitals in the label role), following the Text size (laid out again on
## NOTIFICATION_THEME_CHANGED). Shapes and icons, then text.

const HudArt := preload("res://hud/widgets/hud_art.gd")
const ItemStatsScript := preload("res://hud/widgets/item_stats.gd")
const ItemCardScript := preload("res://hud/widgets/item_card.gd")

const ROLE: UiText.Role = UiText.Role.BODY
const LABEL_ROLE: UiText.Role = UiText.Role.LABEL
## An icon's mark in a strip: as it is, moving (an arrow under it), going to the bag (on a dashed tile,
## dimmed, a line under it) and an empty slot (an empty tile).
const MARK_PLAIN: int = 0
const MARK_MOVES: int = 1
const MARK_TO_BAG: int = 2
const MARK_EMPTY: int = 3
## Which side of its anchor it sits on.
const RIGHT: int = 0
const LEFT: int = 1

## The air inside it, under each line, between sections and columns, and between it and its anchor.
const PAD: float = 5.0
const LEADING: float = 2.0
const SECTION_GAP: float = 3.0
const COLUMN_GAP: float = 4.0
const GAP: float = 4.0
## A strip's icon, the gap between two and the room under it for its mark.
const ICON: float = 10.0
const ICON_GAP: float = 2.0
const MARK_ROOM: float = 3.0
## The notch pointing at the anchor: its depth (in art pixels; as tall again either side).
const NOTCH_ROWS: int = 4
## The ▲/▼ arrow, in art pixels (the item card's).
const ARROW_ROWS: int = 4
const ARROW: float = float(ARROW_ROWS * 2 - 1) * HudArt.A
## Its widths: the least and the most; short labels under COMPACT_BELOW.
const MIN_WIDTH: float = 96.0
const MAX_WIDTH: float = 220.0
const COMPACT_BELOW: float = 150.0
## Seconds to unroll (and roll up), and the share of the way the ring slides a sixtieth of a second.
const UNROLL_SECONDS: float = 0.12
const RING_FOLLOW: float = 0.45
## The share of the way its height and place ease a sixtieth of a second, told something new while open.
const SHAPE_FOLLOW: float = 0.35
## Its glass, a little denser than a menu card's: it sits over a menu's own rows.
const OPACITY: float = 0.96

const TEXT: Color = HudArt.TEXT
const MUTED: Color = HudArt.TEXT_MUTED
const LABEL: Color = HudArt.TEXT_DIM
const RULE: Color = HudArt.EDGE_SIDE
const ROW_FILL: Color = HudArt.SEGMENT_CHOSEN
## A stat better, worse, the same: the item card's.
const BETTER_COLOUR: Color = ItemCardScript.BETTER_COLOUR
const WORSE_COLOUR: Color = ItemCardScript.WORSE_COLOUR
const SAME_COLOUR: Color = ItemCardScript.SAME_COLOUR
const PICK_WORD: String = "Pick"
const CLOSE_WORD: String = "Close"

var _data: Dictionary = {}
var _max_width: float = MAX_WIDTH
var _compact: bool = false
var _anchor: Rect2 = Rect2()
var _room: Rect2 = Rect2()
var _side: int = RIGHT
## Laid out with what it shows (never a frame): its width and full height, each section's top.
var _width: float = MIN_WIDTH
var _full: float = 0.0
var _label_width: float = 0.0
var _value_width: float = 0.0
var _rows_top: float = 0.0
var _strips_top: float = 0.0
var _summary_top: float = 0.0
var _actions_top: float = 0.0
var _foot_top: float = 0.0
## Shown (or showing), how far it is unrolled (0 to 1), the focused action and where its ring is drawn.
var _open: bool = false
var _unroll: float = 0.0
var _focus: int = 0
var _ring_y: float = 0.0
var _ring_strength: float = 0.0
## The height its glass is drawn at and where it is placed (easing toward `_full` and `_place`).
var _height: float = 0.0
var _place: Vector2 = Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	modulate = Color(1.0, 1.0, 1.0, 0.0)


## Be at most `width` layout pixels wide (its room); narrower than COMPACT_BELOW, short labels.
func fit_width(width: float) -> void:
	_max_width = clampf(width, MIN_WIDTH, MAX_WIDTH)
	_compact = width < COMPACT_BELOW
	if not _data.is_empty():
		_lay_out()


## Show `data` (see the top) beside `anchor`, inside `room` (both in its parent's layout pixels).
func show_popover(data: Dictionary, anchor: Rect2, room: Rect2) -> void:
	# Fresh only when fully hidden: shown again while it rolls up, it eases on from where it is.
	var fresh: bool = not visible
	_data = data
	_anchor = anchor
	_room = room
	_open = true
	_focus = clampi(int(data.get("focus", 0)), 0, maxi(_actions().size() - 1, 0))
	visible = true
	_lay_out()
	if fresh:
		_unroll = 0.0
		_ring_y = _action_y(_focus)
		_ring_strength = 0.0
		_height = _full
		position = _place
	queue_redraw()


## Roll up and fade out (it hides once rolled up).
func hide_popover() -> void:
	_open = false


## Focus action `at` (its ring slides there).
func focus_action(at: int) -> void:
	_focus = clampi(at, 0, maxi(_actions().size() - 1, 0))
	queue_redraw()


func focused_action() -> int:
	return _focus


func is_open() -> bool:
	return _open


func side() -> int:
	return _side


func compact() -> bool:
	return _compact


func full_height() -> float:
	return _full


func popover_width() -> float:
	return _width


## True while it unrolls, rolls up or its ring slides or fades.
func is_moving() -> bool:
	return _unroll != (1.0 if _open else 0.0) or absf(_ring_y - _action_y(_focus)) > 0.0 or _ring_strength != (1.0 if _open else 0.0) or _height != _full or position != _place


## One frame on, `delta` seconds (the view's own time).
func step(delta: float) -> void:
	if _data.is_empty():
		return
	_unroll = move_toward(_unroll, 1.0 if _open else 0.0, delta / UNROLL_SECONDS)
	var target: float = _action_y(_focus)
	_ring_y = lerpf(_ring_y, target, 1.0 - pow(1.0 - RING_FOLLOW, delta * 60.0))
	if absf(_ring_y - target) < 0.25:
		_ring_y = target
	_ring_strength = HudArt.focus_ease(_ring_strength, _open, delta)
	var follow: float = 1.0 - pow(1.0 - SHAPE_FOLLOW, delta * 60.0)
	_height = lerpf(_height, _full, follow)
	if absf(_height - _full) < 0.25:
		_height = _full
	position = position.lerp(_place, follow)
	if position.distance_to(_place) < 0.25:
		position = _place
	size.y = maxf(_full, _height)
	var eased: float = _unroll * _unroll * (3.0 - 2.0 * _unroll)
	modulate = Color(1.0, 1.0, 1.0, eased)
	visible = _open or _unroll > 0.0
	queue_redraw()


## Where a popover `size` big goes beside `anchor` within `room`, `gap` apart, and which side: to the
## anchor's right where it fits, else its left where it fits, else the side with more room; its top
## level with the anchor's, moved up or down to stay inside the room. Whole layout pixels.
static func placed(size_of: Vector2, anchor: Rect2, room: Rect2, gap: float) -> Dictionary:
	var right_x: float = anchor.end.x + gap
	var left_x: float = anchor.position.x - gap - size_of.x
	var side_now: int = RIGHT
	var x: float = right_x
	if right_x + size_of.x > room.end.x:
		if left_x >= room.position.x:
			side_now = LEFT
			x = left_x
		elif anchor.position.x - room.position.x > room.end.x - anchor.end.x:
			# No room either side: over the anchor, on the side with more room.
			side_now = LEFT
			x = room.position.x
		else:
			x = room.end.x - size_of.x
	x = clampf(x, room.position.x, maxf(room.end.x - size_of.x, room.position.x))
	var y: float = clampf(anchor.position.y, room.position.y, maxf(room.end.y - size_of.y, room.position.y))
	return {"rect": Rect2(Vector2(x, y).floor(), size_of), "side": side_now}


func _actions() -> Array:
	return _data.get("actions", []) as Array


func _rows() -> Array:
	return _data.get("rows", []) as Array


func _strips() -> Array:
	return _data.get("strips", []) as Array


func _line() -> float:
	return ceilf(_font().get_height(UiText.size_of(ROLE))) + LEADING


## The top of action `at`'s line.
func _action_y(at: int) -> float:
	return _actions_top + _line() * float(at)


func _label_of(row: Dictionary) -> String:
	return String(row["short"] if _compact else row["label"]).to_upper()


func _lay_out() -> void:
	var font: Font = _font()
	var line: float = _line()
	var widest: float = 0.0
	widest = maxf(widest, _text_width(font, String(_data.get("title", ""))) + COLUMN_GAP + _text_width(font, String(_data.get("tag", "")), LABEL_ROLE))
	widest = maxf(widest, _text_width(font, String(_data.get("note", ""))))
	_label_width = 0.0
	_value_width = 0.0
	var words_width: float = 0.0
	for row: Dictionary in _rows():
		_label_width = maxf(_label_width, _text_width(font, _label_of(row), LABEL_ROLE))
		_value_width = maxf(_value_width, _text_width(font, String(row["value"])))
		words_width = maxf(words_width, ARROW + 2.0 + _text_width(font, String(row["words"])))
	if not _rows().is_empty():
		widest = maxf(widest, _label_width + COLUMN_GAP + _value_width + COLUMN_GAP + words_width)
	for strip: Dictionary in _strips():
		var icons: int = (strip.get("icons", []) as Array).size()
		widest = maxf(widest, _text_width(font, String(strip.get("label", "")).to_upper(), LABEL_ROLE))
		widest = maxf(widest, float(icons) * (ICON + ICON_GAP))
	widest = maxf(widest, _text_width(font, String(_data.get("summary", ""))))
	for action: Dictionary in _actions():
		widest = maxf(widest, _text_width(font, String(action.get("word", ""))) + COLUMN_GAP + _text_width(font, String(action.get("note", ""))) + 4.0)
	_width = ceilf(clampf(widest + PAD * 2.0, MIN_WIDTH, _max_width))
	# The sections, top to bottom.
	var y: float = PAD + HudArt.ACCENT
	y += line
	if String(_data.get("note", "")) != "":
		y += line
	y += SECTION_GAP
	_rows_top = y
	if not _rows().is_empty():
		if String(_data.get("rows_header", "")) != "":
			y += line
		y += line * float(_rows().size()) + SECTION_GAP
	_strips_top = y
	y += (line + ICON + MARK_ROOM + LEADING) * float(_strips().size())
	_summary_top = y
	if String(_data.get("summary", "")) != "":
		y += line
	if not _strips().is_empty() or String(_data.get("summary", "")) != "":
		y += SECTION_GAP
	_actions_top = y + 1.0
	y = _actions_top + line * float(_actions().size()) + SECTION_GAP
	_foot_top = y
	_full = ceilf(y + line + PAD - LEADING)
	var at: Dictionary = placed(Vector2(_width, _full), _anchor, _room, GAP)
	var rect: Rect2 = at["rect"]
	_side = int(at["side"])
	_place = rect.position
	size = Vector2(rect.size.x, maxf(rect.size.y, _height))


func _draw() -> void:
	if _data.is_empty():
		return
	var font: Font = _font()
	var size_now: int = UiText.size_of(ROLE)
	var label_size: int = UiText.size_of(LABEL_ROLE)
	var line: float = _line()
	var ascent: float = font.get_ascent(size_now)
	var inner: float = _width - PAD * 2.0
	var eased: float = _unroll * _unroll * (3.0 - 2.0 * _unroll)
	var shown: float = maxf(floorf(minf(_height, _full) * eased), HudArt.A * 4.0)
	var glass_height: float = maxf(floorf(_height * eased), HudArt.A * 4.0)
	var seat: int = int(_data.get("seat", -1))
	var owner: Color = HudArt.player_ramp(seat)[HudArt.LIGHT] if seat >= 0 else HudArt.GOLD
	# Shapes: the glass (its owner's colour along the whole top), the notch, the hairlines, the
	# focused action's fill and ring, the arrows, the strips' tiles and marks, the foot's chips.
	HudArt.glass(self, Rect2(Vector2.ZERO, Vector2(_width, glass_height)), OPACITY, 0, owner, _width)
	_draw_notch(glass_height)
	if shown > _rows_top:
		HudArt.hairline(self, Vector2(PAD, _rows_top - SECTION_GAP * 0.5), inner, RULE)
	if shown > _actions_top and not _actions().is_empty():
		HudArt.hairline(self, Vector2(PAD, _actions_top - SECTION_GAP * 0.5 - 1.0), inner, RULE)
		var ring := Rect2(Vector2(PAD - 2.0, _ring_y), Vector2(inner + 4.0, line))
		if _ring_y + line <= shown:
			draw_rect(ring, Color(ROW_FILL, ROW_FILL.a * _ring_strength))
			HudArt.focus_ring(self, ring, _ring_strength)
	var header: bool = String(_data.get("rows_header", "")) != ""
	var first_row: float = _rows_top + (line if header else 0.0)
	var words_at: float = PAD + _label_width + COLUMN_GAP + _value_width + COLUMN_GAP
	for at in _rows().size():
		var row: Dictionary = _rows()[at]
		var top: float = first_row + line * float(at)
		var way: int = int(row["way"])
		if top + line <= shown and (way == ItemStatsScript.BETTER or way == ItemStatsScript.WORSE):
			_draw_arrow(Vector2(words_at, top + ascent - float(ARROW_ROWS) * HudArt.A), way == ItemStatsScript.BETTER, _way_colour(way))
	_draw_strips(shown, line, font, label_size)
	var foot: bool = _foot_top + line <= shown
	var keys: Dictionary = _data.get("keys", {"pick": "A", "close": "B"})
	var pick_chip := Rect2(Vector2(PAD, _foot_top), Vector2(_chip_width(font, String(keys.get("pick", "A"))), line - 1.0))
	var close_x: float = pick_chip.end.x + 2.0 + _text_width(font, PICK_WORD) + COLUMN_GAP * 2.0
	var close_chip := Rect2(Vector2(close_x, _foot_top), Vector2(_chip_width(font, String(keys.get("close", "B"))), line - 1.0))
	if foot:
		HudArt.chip(self, pick_chip)
		HudArt.chip(self, close_chip)
	# Text: the title and its tag, the note, the rows, the summary, the actions, the foot.
	var tag: String = String(_data.get("tag", ""))
	var tag_width: float = _text_width(font, tag, LABEL_ROLE)
	var top_y: float = PAD + HudArt.ACCENT
	var title_colour: Color = _data.get("title_colour", TEXT)
	if top_y + line <= shown:
		draw_string(font, Vector2(PAD, top_y + ascent).round(), String(_data.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, maxf(inner - tag_width - COLUMN_GAP, 1.0), size_now, title_colour)
	if tag != "" and top_y + line <= shown:
		draw_string(font, Vector2(PAD + inner - tag_width, top_y + ascent).round(), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, title_colour)
	if String(_data.get("note", "")) != "" and top_y + line * 2.0 <= shown:
		draw_string(font, Vector2(PAD, top_y + line + ascent).round(), String(_data["note"]), HORIZONTAL_ALIGNMENT_LEFT, inner, size_now, MUTED)
	if header and _rows_top + line <= shown:
		draw_string(font, Vector2(PAD, _rows_top + ascent).round(), String(_data["rows_header"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, inner, label_size, LABEL)
	for at in _rows().size():
		var row: Dictionary = _rows()[at]
		var top: float = first_row + line * float(at)
		if top + line > shown:
			continue
		var y: float = top + ascent
		draw_string(font, Vector2(PAD, y).round(), _label_of(row), HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, LABEL)
		draw_string(font, Vector2(PAD + _label_width + COLUMN_GAP, y).round(), String(row["value"]), HORIZONTAL_ALIGNMENT_LEFT, -1, size_now, TEXT)
		var way: int = int(row["way"])
		if way == ItemStatsScript.NONE:
			continue
		var said: String = String(row["words"]) if way != ItemStatsScript.SAME else "= " + String(row["words"])
		var said_at: float = words_at + (ARROW + 2.0 if way != ItemStatsScript.SAME else 0.0)
		draw_string(font, Vector2(said_at, y).round(), said, HORIZONTAL_ALIGNMENT_LEFT, maxf(PAD + inner - said_at, 1.0), size_now, _way_colour(way))
	if String(_data.get("summary", "")) != "" and _summary_top + line <= shown:
		draw_string(font, Vector2(PAD, _summary_top + ascent).round(), String(_data["summary"]), HORIZONTAL_ALIGNMENT_LEFT, inner, size_now, MUTED)
	for at in _actions().size():
		var action: Dictionary = _actions()[at]
		var top: float = _action_y(at)
		if top + line > shown:
			continue
		var enabled: bool = bool(action.get("enabled", true))
		var colour: Color = (TEXT if at == _focus else MUTED) if enabled else LABEL
		var word: String = String(action.get("word", ""))
		draw_string(font, Vector2(PAD, top + ascent).round(), word, HORIZONTAL_ALIGNMENT_LEFT, inner, size_now, colour)
		if not enabled:
			# Struck through: told by its shape as well as its quieter colour.
			HudArt.hairline(self, Vector2(PAD, roundf(top + ascent * 0.6)), _text_width(font, word), LABEL)
		var note: String = String(action.get("note", ""))
		if note != "":
			var note_width: float = _text_width(font, note)
			draw_string(font, Vector2(PAD + inner - note_width, top + ascent).round(), note, HORIZONTAL_ALIGNMENT_LEFT, -1, size_now, LABEL)
	if foot:
		var y: float = _foot_top + ascent
		_draw_centred(font, pick_chip, String(keys.get("pick", "A")), size_now)
		draw_string(font, Vector2(pick_chip.end.x + 2.0, y).round(), PICK_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, size_now, MUTED)
		_draw_centred(font, close_chip, String(keys.get("close", "B")), size_now)
		draw_string(font, Vector2(close_chip.end.x + 2.0, y).round(), CLOSE_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, size_now, MUTED)


## The strips: each its label, then its icons on flat tiles, each marked (an arrow over one that
## moves, a dashed tile and "BAG" under one going to the bag, an empty tile for an empty slot).
func _draw_strips(shown: float, line: float, font: Font, label_size: int) -> void:
	var ascent: float = font.get_ascent(label_size)
	var y: float = _strips_top
	for strip: Dictionary in _strips():
		if y + line + ICON > shown:
			return
		draw_string(font, Vector2(PAD, y + ascent).round(), String(strip.get("label", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, LABEL)
		var icons: Array = strip.get("icons", []) as Array
		var marks: PackedInt32Array = strip.get("marks", PackedInt32Array())
		for at in icons.size():
			var mark: int = marks[at] if at < marks.size() else MARK_PLAIN
			var cell := Rect2(Vector2(PAD + float(at) * (ICON + ICON_GAP), y + line), Vector2(ICON, ICON))
			if mark == MARK_TO_BAG:
				HudArt.dashed_tile(self, cell, HudArt.STONE[HudArt.LIGHT], HudArt.STONE[HudArt.SHADOW])
			else:
				HudArt.flat_tile(self, cell, HudArt.TILE_EMPTY if mark == MARK_EMPTY else HudArt.TILE_FILL)
			var icon: Texture2D = icons[at] as Texture2D
			if icon != null and mark != MARK_EMPTY:
				draw_texture_rect(icon, cell.grow(-1.0), false, Color(1.0, 1.0, 1.0, 0.55 if mark == MARK_TO_BAG else 1.0))
			if mark == MARK_MOVES:
				# A small arrow pointing right under the cell: it comes over from the old staff.
				_draw_side_arrow(Vector2(cell.position.x + ICON * 0.5 - 2.0, cell.end.y + 0.5))
			elif mark == MARK_TO_BAG:
				HudArt.hairline(self, Vector2(cell.position.x + 1.0, cell.end.y + 1.0), ICON - 2.0, HudArt.FIRE[HudArt.LIGHT])
		y += line + ICON + MARK_ROOM + LEADING


## The notch on the side facing the anchor, level with the anchor's middle (within its own height).
func _draw_notch(shown: float) -> void:
	var a: float = HudArt.A
	var edge: float = a * float(NOTCH_ROWS + 2)
	if shown < edge * 2.0:
		return
	var middle: float = clampf(_anchor.get_center().y - position.y, edge, shown - edge)
	var fill := Color(HudArt.INK, OPACITY)
	for depth in NOTCH_ROWS:
		var reach: float = a * float(NOTCH_ROWS - depth)
		var half: float = a * float(depth)
		var x: float = -reach if _side == RIGHT else _width + reach - a
		draw_rect(Rect2(Vector2(x, middle - half - a), Vector2(a, half * 2.0 + 2.0 * a)), fill)
		# Its light edge, one art pixel at each end of the column, as the glass's own.
		draw_rect(Rect2(Vector2(x, middle - half - 2.0 * a), Vector2(a, a)), HudArt.EDGE_SIDE)
		draw_rect(Rect2(Vector2(x, middle + half + a), Vector2(a, a)), HudArt.EDGE_SIDE)


func _draw_side_arrow(at: Vector2) -> void:
	var a: float = HudArt.A
	var colour: Color = BETTER_COLOUR
	for depth in 3:
		draw_rect(Rect2(Vector2(at.x + a * float(depth), at.y + a * float(depth)), Vector2(a, a * float(5 - depth * 2))), colour)
	draw_rect(Rect2(Vector2(at.x - a * 3.0, at.y + a * 2.0), Vector2(a * 3.0, a)), colour)


## A foot chip's width for `glyph`: square for one letter, wider for a longer glyph ("RB").
func _chip_width(font: Font, glyph: String) -> float:
	return maxf(_line(), ceilf(_text_width(font, glyph)) + 4.0)


func _draw_centred(font: Font, rect: Rect2, text: String, font_size: int) -> void:
	var width: float = _text_width(font, text)
	draw_string(font, Vector2(rect.get_center().x - width * 0.5, rect.position.y + font.get_ascent(font_size) + 0.5).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, HudArt.CHIP_TEXT)


## A small flat arrow (the item card's): pointing up (better) or down (worse), in art pixels.
func _draw_arrow(corner: Vector2, up: bool, colour: Color) -> void:
	var a: float = HudArt.A
	for depth in ARROW_ROWS:
		var y: float = corner.y + a * (float(depth) if up else float(ARROW_ROWS - 1 - depth))
		draw_rect(Rect2(Vector2(corner.x + a * float(ARROW_ROWS - 1 - depth), y), Vector2(a * float(depth * 2 + 1), a)), colour)


static func _way_colour(way: int) -> Color:
	if way == ItemStatsScript.BETTER:
		return BETTER_COLOUR
	if way == ItemStatsScript.WORSE:
		return WORSE_COLOUR
	return SAME_COLOUR


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and not _data.is_empty():
		_lay_out()


func _font() -> Font:
	return UiText.font()


static func _text_width(font: Font, text: String, role: UiText.Role = ROLE) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x

extends Control
## The popover (the owner, 2026-12-21: "to make the menus easier, popovers should be added as a ui
## element"; the mockups of #1482, approved the same day): one shared widget that shows a thing's
## details (its name and tier, its base stats compared with what it would replace, its cards, its icon
## and description) and, beside a menu's row, what its buttons do. It knows nothing of gameplay,
## items or where it is: it is told what to show as a plain dictionary (`show_popover`, made for an
## item by `item_popover_data.gd`) and draws that.
##
## Two forms, one look:
## - **Placed** (Equipment, the Inventory): a glass card beside its anchor (a list's row, a slot), its
##   actions listed under its details, one line each, the button's glyph first (`ActionRow` entries:
##   "[A] Equip [RB]", "[Y] Equip + move cards", "[B] Back"). The first is what A does; each other
##   is done by its own button (its host hears it). Placed by `placed`: to the anchor's right, else its
##   left, its top level with the anchor's and kept inside its room, so it never leaves the screen
##   (with no room on either side it overlaps the anchor, on the side with more room); a notch on that
##   side points toward the anchor.
## - **Inline** (`inline`, the item hint's and the reward menu's): no glass, notch or actions of its
##   own: its host's frame is round it and its host's row says what the buttons do; a hairline along
##   its top.
##
##     popover.bind(input)
##     popover.fit_width(180.0)
##     popover.show_popover({"title": "Keen Crystal staff", "rows": rows, "actions": [ActionRow.entry(&"accept", "Equip")]}, anchor, room)
##     popover.step(delta)      # each frame, its owner's
##
## What it is told (every key optional):
## - `title` (String) in `title_colour` (Color, default TEXT), `tag` (String: the tier's word, right);
##   `headless` (bool): neither (its host names the thing already).
## - `note` (String): one quiet line under the title (a relic's "slot free"). Never a stat's comparison.
## - `rows` (Array[Dictionary], `StaffBaseStats.compare`'s): a label and a value, and for a compared row
##   an arrow (▲ better, ▼ worse) and its signed difference in its colour; no words (the owner,
##   2026-12-21: "Don't write text in the comparison. The colors, signs and arrows says it all"). In
##   two columns where it is wide enough (COLUMN_WIDTH).
## - `icon` (Texture2D) and `description` (String): a thing that is not a staff, its icon and words.
## - `strips` (Array[Dictionary]): rows of icons, each {"label": String (may be empty), "icons": Array
##   (Texture2D or null), "marks": PackedInt32Array (MARK_*), "levels": PackedInt32Array (level pips
##   under them), "right": Array (icons at the strip's right end: a staff's sigils), "fixed": bool (a staff's
##   built-in cards, `built_in_tiles.gd`)}.
## - `actions` (Array[Dictionary], `ActionRow.entry`'s): placed only.
## - `seat` (int, 0-3; -1 none): its owner, whose colour runs along its top and whose buttons it shows.
##
## Narrower than COMPACT_BELOW it labels its stats short ("DMG"): a 4-player quarter's form.
##
## Smooth (docs/STYLE.md): it unrolls from its top and fades in over UNROLL_SECONDS as it shows, rolls
## up and fades as it hides; told something new while shown, its contents fade out and in again
## (SWAP_SECONDS each way) while its height and place ease to the new ones (the view's own time,
## never the simulation). Placed in a room too short for all of it, it leaves its strips out. Drawn in the flat look (`HudArt`: glass,
## hairlines; the actions' slim chips) and the thin face's roles (`UiText`: the body role, small
## capitals in the label role), following the Text size (laid out again on
## NOTIFICATION_THEME_CHANGED). Shapes and icons, then text.

const HudArt := preload("res://hud/widgets/hud_art.gd")
const BuiltInTiles := preload("res://hud/widgets/built_in_tiles.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const LevelPips := preload("res://hud/widgets/level_pips.gd")
const StatsScript := preload("res://hud/widgets/staff_base_stats.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")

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
## A strip's icon, the gap between two and the room under it for its mark or pips; a thing's own icon.
const ICON: float = 8.0
const ICON_GAP: float = 1.0
const MARK_ROOM: float = 4.0
const ITEM_ICON: float = 16.0
## The notch pointing at the anchor: its depth (in art pixels; as tall again either side).
const NOTCH_ROWS: int = 4
## The ▲/▼ arrow, in art pixels (the thin text's height).
const ARROW_ROWS: int = 4
const ARROW: float = float(ARROW_ROWS * 2 - 1) * HudArt.A
## Its widths: the least and the most (placed); short labels under COMPACT_BELOW; two columns of
## stats from COLUMN_WIDTH of room inside.
const MIN_WIDTH: float = 96.0
const MAX_WIDTH: float = 220.0
const COMPACT_BELOW: float = 150.0
const COLUMN_WIDTH: float = 200.0
## Seconds to unroll (and roll up), and the share of the way its height and place ease a sixtieth of
## a second when told something new while shown.
const UNROLL_SECONDS: float = 0.12
const SHAPE_FOLLOW: float = 0.35
## Seconds its contents fade out (and as long in) when told something else while shown.
const SWAP_SECONDS: float = 0.06
## Its glass, a little denser than a menu card's: it sits over a menu's own rows.
const OPACITY: float = 0.96

const TEXT: Color = HudArt.TEXT
const MUTED: Color = HudArt.TEXT_MUTED
const LABEL: Color = HudArt.TEXT_DIM
const RULE: Color = HudArt.EDGE_SIDE
## A stat better (Arc's light), worse (Fire's light).
const BETTER_COLOUR: Color = Color("#b4e82a")
const WORSE_COLOUR: Color = Color("#ffa23c")

## True: the inline form (no glass, notch, placement or actions; its host's frame is round it). Set
## before it is first shown.
var inline: bool = false

var _input: InputManagerScript = null
var _data: Dictionary = {}
var _max_width: float = MAX_WIDTH
var _compact: bool = false
var _anchor: Rect2 = Rect2()
var _room: Rect2 = Rect2()
var _side: int = RIGHT
## Laid out with what it shows (never a frame): its width and full height, its stats' columns and
## each section's top.
var _width: float = MIN_WIDTH
var _full: float = 0.0
var _columns: int = 1
var _label_width: float = 0.0
var _value_width: float = 0.0
var _lines: PackedStringArray = PackedStringArray()
var _rows_top: float = 0.0
var _item_top: float = 0.0
var _strips_top: float = 0.0
var _actions_top: float = 0.0
var _action_line: float = 0.0
## Shown (or showing), how far it is unrolled (0 to 1), the height its glass is drawn at and where it
## is placed (easing toward `_full` and `_place`).
var _open: bool = false
var _unroll: float = 0.0
var _height: float = 0.0
var _place: Vector2 = Vector2.ZERO
## One action row a line of its actions (made as they are needed, kept after).
var _action_rows: Array[ActionRowScript] = []
## True while `measure` lays out another's data (its rows and place left as they are).
var _measuring: bool = false
## Its contents (everything but its glass and notch), on a canvas of their own so a change while shown
## fades them out and in (`_swap`, 0 to 1) while the glass eases to the new height and place; what
## they change to waits in `_next` (`_pending`) till they have faded out.
var _body: Control = null
var _swap: float = 1.0
var _pending: bool = false
var _next: Dictionary = {}
## True when its last layout had to leave its strips out to fit its room.
var _strips_left_out: bool = false
## Whether the inline form draws the hairline along its top (false: its host draws one).
var own_rule: bool = true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	_body = Control.new()
	_body.name = "Body"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_body)
	_body.draw.connect(_draw_body)


## The input manager its actions' glyphs follow (its seat's device).
func bind(input: InputManagerScript) -> void:
	_input = input
	for line in _action_rows:
		line.bind(input)


## Be at most `width` layout pixels wide (placed; inline: exactly), short labels under COMPACT_BELOW.
func fit_width(width: float) -> void:
	var widest: float = maxf(width, MIN_WIDTH) if inline else clampf(width, MIN_WIDTH, MAX_WIDTH)
	var compact_now: bool = width < COMPACT_BELOW
	if widest == _max_width and compact_now == _compact:
		return
	_max_width = widest
	_compact = compact_now
	if not _data.is_empty():
		_lay_out()


## Show `data` (see the top) beside `anchor`, inside `room` (both in its parent's layout pixels; inline:
## neither is used).
func show_popover(data: Dictionary, anchor: Rect2 = Rect2(), room: Rect2 = Rect2()) -> void:
	# Fresh only when fully hidden: shown again while it rolls up, it eases on from where it is.
	var fresh: bool = not visible or _data.is_empty()
	_anchor = anchor
	_room = room
	_open = true
	visible = true
	if not fresh and data != _data and _unroll > 0.0:
		# Something else while shown: its contents fade out first (`step`), then change and fade in.
		_next = data
		_pending = true
		if not inline:
			# It sets off to its new anchor at once (its size follows once its contents change).
			var at: Dictionary = placed(Vector2(_width, _full), _anchor, _room, GAP)
			_place = (at["rect"] as Rect2).position
			_side = int(at["side"])
		return
	_pending = false
	_data = data
	_lay_out()
	if fresh:
		_unroll = 0.0
		_swap = 1.0
		_height = _full
		if not inline:
			position = _place
		size = Vector2(_width, _full)
	_redraw()


## Roll up and fade out (it hides once rolled up).
func hide_popover() -> void:
	_open = false


## Hidden at once and forgotten (its host opens anew).
func reset() -> void:
	_open = false
	_unroll = 0.0
	_data = {}
	_next = {}
	_pending = false
	_swap = 1.0
	visible = false
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	for line in _action_rows:
		line.visible = false


func is_open() -> bool:
	return _open


func side() -> int:
	return _side


func compact() -> bool:
	return _compact


func full_height() -> float:
	return _full


## Its height as drawn now (its host keeps room for it).
func height_now() -> float:
	return floorf(_height * _eased(_unroll))


func popover_width() -> float:
	return _width


## What it shows (for tests): its title, note, stat rows and actions' entries.
func title() -> String:
	return String(_told().get("title", ""))


func tag() -> String:
	return String(_told().get("tag", ""))


func is_headless() -> bool:
	return bool(_told().get("headless", false))


func description_lines() -> PackedStringArray:
	return _lines


func columns() -> int:
	return _columns


func note() -> String:
	return String(_told().get("note", ""))


func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_told().get("rows", []) as Array)
	return out


func strips() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_told().get("strips", []) as Array)
	return out


func actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_told().get("actions", []) as Array)
	return out


## What it was last told (what it shows, or fades to).
func _told() -> Dictionary:
	return _next if _pending else _data


## Whether its last layout left its strips out to fit its room.
func strips_left_out() -> bool:
	return _strips_left_out


## The full height `data` would take at its width now, without showing it (a host keeping room for
## the tallest of several).
func measure(data: Dictionary) -> float:
	var kept: Dictionary = _data
	var place: Vector2 = _place
	var kept_side: int = _side
	_measuring = true
	_data = data
	_lay_out()
	var full: float = _full
	_data = kept
	if not kept.is_empty():
		_lay_out()
	else:
		_full = 0.0
		_lines = PackedStringArray()
	_measuring = false
	_place = place
	_side = kept_side
	return full


## True while it unrolls, rolls up, or its height or place eases.
func is_moving() -> bool:
	if _data.is_empty():
		return false
	return _pending or _swap < 1.0 or _unroll != (1.0 if _open else 0.0) or _height != _full or (not inline and position != _place)


## One frame on, `delta` seconds (the view's own time).
func step(delta: float) -> void:
	if _data.is_empty():
		return
	_unroll = move_toward(_unroll, 1.0 if _open else 0.0, delta / UNROLL_SECONDS)
	if _pending:
		_swap = move_toward(_swap, 0.0, delta / SWAP_SECONDS)
		if _swap <= 0.0:
			_pending = false
			_data = _next
			_next = {}
			_lay_out()
	else:
		_swap = move_toward(_swap, 1.0, delta / SWAP_SECONDS)
	_body.modulate = Color(1.0, 1.0, 1.0, _eased(_swap))
	var follow: float = 1.0 - pow(1.0 - SHAPE_FOLLOW, delta * 60.0)
	_height = lerpf(_height, _full, follow)
	if absf(_height - _full) < 0.25:
		_height = _full
	if not inline:
		position = position.lerp(_place, follow)
		if position.distance_to(_place) < 0.25:
			position = _place
	size = Vector2(_width, maxf(_full, _height))
	_body.size = size
	modulate = Color(1.0, 1.0, 1.0, _eased(_unroll))
	visible = _open or _unroll > 0.0
	var shown: float = height_now()
	for at in _action_rows.size():
		var line: ActionRowScript = _action_rows[at]
		line.visible = at < _actions().size() and _action_y(at) + _action_line <= shown
		if line.is_moving():
			line.step()
	_redraw()


func _redraw() -> void:
	queue_redraw()
	_body.queue_redraw()


## Where a popover `size_of` big goes beside `anchor` within `room`, `gap` apart, and which side: to
## the anchor's right where it fits, else its left where it fits, else over the anchor on the side with
## more room; its top level with the anchor's, moved up or down to stay inside the room. Whole layout
## pixels.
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
			side_now = LEFT
			x = room.position.x
		else:
			x = room.end.x - size_of.x
	x = clampf(x, room.position.x, maxf(room.end.x - size_of.x, room.position.x))
	var y: float = clampf(anchor.position.y, room.position.y, maxf(room.end.y - size_of.y, room.position.y))
	return {"rect": Rect2(Vector2(x, y).floor(), size_of), "side": side_now}


func _actions() -> Array:
	return [] if inline else (_data.get("actions", []) as Array)


func _rows() -> Array:
	return _data.get("rows", []) as Array


func _strips() -> Array:
	return [] if _strips_left_out else (_data.get("strips", []) as Array)


func _note_shown() -> String:
	return String(_data.get("note", ""))


func _line() -> float:
	return ceilf(_font().get_height(UiText.size_of(ROLE))) + LEADING


func _action_y(at: int) -> float:
	return _actions_top + _action_line * float(at)


func _label_of(row: Dictionary) -> String:
	return String(row["short"] if _compact else row["label"]).to_upper()


func _has_head() -> bool:
	return not bool(_data.get("headless", false)) and String(_data.get("title", "")) != ""


## Laid out for what it shows; placed, taller than its room, again without its strips (its stats,
## words and actions matter more).
func _lay_out() -> void:
	_strips_left_out = false
	_lay_out_with()
	if not inline and not _measuring and _room.size.y > 0.0 and _full > _room.size.y and not (_data.get("strips", []) as Array).is_empty():
		_strips_left_out = true
		_lay_out_with()


func _lay_out_with() -> void:
	var font: Font = _font()
	var line: float = _line()
	var widest: float = 0.0
	if _has_head():
		widest = _text_width(font, String(_data.get("title", ""))) + COLUMN_GAP + _text_width(font, String(_data.get("tag", "")), LABEL_ROLE)
	widest = maxf(widest, _text_width(font, _note_shown()))
	_label_width = 0.0
	_value_width = 0.0
	var delta_width: float = 0.0
	for row: Dictionary in _rows():
		_label_width = maxf(_label_width, _text_width(font, _label_of(row), LABEL_ROLE))
		_value_width = maxf(_value_width, _text_width(font, String(row["value"])))
		if String(row.get("delta", "")) != "":
			delta_width = maxf(delta_width, ARROW + 2.0 + _text_width(font, String(row["delta"])))
	var column: float = _label_width + COLUMN_GAP + _value_width + (COLUMN_GAP + delta_width if delta_width > 0.0 else 0.0)
	for strip: Dictionary in _strips():
		var icons: int = (strip.get("icons", []) as Array).size() + (strip.get("right", []) as Array).size()
		widest = maxf(widest, _text_width(font, String(strip.get("label", "")).to_upper(), LABEL_ROLE))
		widest = maxf(widest, float(icons) * (ICON + _gap_of(strip)) + (ICON if not (strip.get("right", []) as Array).is_empty() else 0.0))
	_action_line = maxf(line, ActionRowScript.height() + LEADING)
	_ensure_action_rows()
	var actions: Array = _actions()
	for at in actions.size():
		widest = maxf(widest, _action_rows[at].measure(_seat(), [actions[at]] as Array[Dictionary]))
	if inline:
		_width = _max_width
	else:
		widest = maxf(widest, column)
		_width = ceilf(clampf(widest + _pad() * 2.0, MIN_WIDTH, _max_width))
	var inner: float = _width - _pad() * 2.0
	_columns = 2 if inner >= COLUMN_WIDTH and column * 2.0 + COLUMN_GAP <= inner else 1
	_lines = _wrap(font, String(_data.get("description", "")), inner - (ITEM_ICON + COLUMN_GAP if _data.get("icon") != null else 0.0))
	# The sections, top to bottom.
	var y: float = (_pad() + HudArt.ACCENT) if not inline else SECTION_GAP
	if _has_head():
		y += line
	if _note_shown() != "":
		y += line
	_rows_top = y + (SECTION_GAP if y > SECTION_GAP + 1.0 else 0.0)
	y = _rows_top
	if not _rows().is_empty():
		y += line * ceilf(float(_rows().size()) / float(_columns)) + SECTION_GAP
	_item_top = y
	if _data.get("icon") != null or not _lines.is_empty():
		y += maxf(ITEM_ICON + LEADING, line * float(_lines.size())) + SECTION_GAP
	_strips_top = y
	for strip: Dictionary in _strips():
		y += (line if String(strip.get("label", "")) != "" else 0.0) + (ICON + MARK_ROOM + LEADING) * float(_strip_rows(strip, inner))
	if not _strips().is_empty():
		y += SECTION_GAP
	_actions_top = y + (1.0 if not actions.is_empty() else 0.0)
	y = _actions_top + _action_line * float(actions.size())
	_full = ceilf(y + (_pad() - LEADING if not inline else 0.0))
	if _measuring:
		return
	for at in actions.size():
		var row: ActionRowScript = _action_rows[at]
		row.position = Vector2(_pad(), _action_y(at) + floorf((_action_line - ActionRowScript.height()) * 0.5))
		row.show_entries(_seat(), [actions[at]] as Array[Dictionary], row.visible)
	for at in range(actions.size(), _action_rows.size()):
		_action_rows[at].visible = false
	if not inline:
		var at: Dictionary = placed(Vector2(_width, _full), _anchor, _room, GAP)
		_place = (at["rect"] as Rect2).position
		_side = int(at["side"])


## How many of `strip`'s icons go on a row `inner` wide, its right-end icons' room kept free on every one.
static func _strip_columns(strip: Dictionary, inner: float) -> int:
	var right: int = (strip.get("right", []) as Array).size()
	var room: float = inner - (float(right) * (ICON + ICON_GAP) + ICON if right > 0 else 0.0)
	return maxi(floori((room + _gap_of(strip)) / (ICON + _gap_of(strip))), 1)


## The gap between the icons of `strip`: a built-in card's frame needs its own.
static func _gap_of(strip: Dictionary) -> float:
	return BuiltInTiles.GAP if bool(strip.get("fixed", false)) else ICON_GAP


## How many rows `strip`'s icons take in `inner`: a long staff's cards go on under the first ones.
static func _strip_rows(strip: Dictionary, inner: float) -> int:
	return maxi(ceili(float((strip.get("icons", []) as Array).size()) / float(_strip_columns(strip, inner))), 1)


func _ensure_action_rows() -> void:
	while _action_rows.size() < _actions().size():
		var row: ActionRowScript = ActionRowScript.new()
		row.name = "Action%d" % _action_rows.size()
		row.visible = false
		_body.add_child(row)
		row.bind(_input)
		_action_rows.append(row)


## The air inside it: none inline (its host's own is round it).
func _pad() -> float:
	return 0.0 if inline else PAD


func _seat() -> int:
	return maxi(int(_data.get("seat", 0)), 0)


func _draw() -> void:
	if _data.is_empty():
		return
	var font: Font = _font()
	var size_now: int = UiText.size_of(ROLE)
	var label_size: int = UiText.size_of(LABEL_ROLE)
	var line: float = _line()
	var ascent: float = font.get_ascent(size_now)
	var inner: float = _width - _pad() * 2.0
	var shown: float = maxf(height_now(), HudArt.A * 4.0)
	# Its frame: the glass (its owner's colour along its top) and the notch, or (inline) a hairline; the
	# hairline over the actions. Its contents are its body's (`_draw_body`).
	if inline:
		if own_rule:
			HudArt.hairline(self, Vector2.ZERO, _width, RULE)
	else:
		var seat: int = int(_data.get("seat", -1))
		var owner: Color = HudArt.player_ramp(seat)[HudArt.LIGHT] if seat >= 0 else HudArt.GOLD
		HudArt.glass(self, Rect2(Vector2.ZERO, Vector2(_width, shown)), OPACITY, 0, owner, _width)
		_draw_notch(shown)
		if not _actions().is_empty() and _actions_top < shown:
			HudArt.hairline(self, Vector2(_pad(), _actions_top - SECTION_GAP * 0.5 - 1.0), inner, RULE)


## Its contents, on its body's canvas: shapes and icons (the arrows, the thing's icon, the strips),
## then text (the title and its tag, the note, the rows, the description).
func _draw_body() -> void:
	if _data.is_empty():
		return
	var font: Font = _font()
	var size_now: int = UiText.size_of(ROLE)
	var label_size: int = UiText.size_of(LABEL_ROLE)
	var line: float = _line()
	var ascent: float = font.get_ascent(size_now)
	var inner: float = _width - _pad() * 2.0
	var shown: float = maxf(height_now(), HudArt.A * 4.0)
	var column_width: float = floorf(inner / float(_columns))
	var delta_at: float = _label_width + COLUMN_GAP + _value_width + COLUMN_GAP
	for at in _rows().size():
		var row: Dictionary = _rows()[at]
		var top: float = _row_top(at, line)
		var way: int = int(row["way"])
		if top + line <= shown and (way == StatsScript.BETTER or way == StatsScript.WORSE):
			_draw_arrow(Vector2(_row_x(at, column_width) + delta_at, top + ascent - float(ARROW_ROWS) * HudArt.A), way == StatsScript.BETTER, _way_colour(way))
	var icon: Texture2D = _data.get("icon") as Texture2D
	if icon != null and _item_top + ITEM_ICON <= shown:
		_body.draw_texture_rect(icon, Rect2(Vector2(_pad(), _item_top), Vector2(ITEM_ICON, ITEM_ICON)), false)
	_draw_strips(shown, line, font, label_size, inner)
	# Text: the title and its tag, the note, the rows, the description.
	var top_y: float = (_pad() + HudArt.ACCENT) if not inline else SECTION_GAP
	if _has_head() and top_y + line <= shown:
		var title_colour: Color = _data.get("title_colour", TEXT)
		var tag: String = String(_data.get("tag", ""))
		var tag_width: float = _text_width(font, tag, LABEL_ROLE)
		_body.draw_string(font, Vector2(_pad(), top_y + ascent).round(), String(_data.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, maxf(inner - tag_width - COLUMN_GAP, 1.0), size_now, title_colour)
		if tag != "":
			_body.draw_string(font, Vector2(_pad() + inner - tag_width, top_y + ascent).round(), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, title_colour)
		top_y += line
	if _note_shown() != "" and top_y + line <= shown:
		_body.draw_string(font, Vector2(_pad(), top_y + ascent).round(), _note_shown(), HORIZONTAL_ALIGNMENT_LEFT, inner, size_now, MUTED)
	for at in _rows().size():
		var row: Dictionary = _rows()[at]
		var top: float = _row_top(at, line)
		if top + line > shown:
			continue
		var x: float = _row_x(at, column_width)
		var y: float = top + ascent
		_body.draw_string(font, Vector2(x, y).round(), _label_of(row), HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, LABEL)
		_body.draw_string(font, Vector2(x + _label_width + COLUMN_GAP, y).round(), String(row["value"]), HORIZONTAL_ALIGNMENT_LEFT, -1, size_now, TEXT)
		var way: int = int(row["way"])
		if way == StatsScript.BETTER or way == StatsScript.WORSE:
			var said_at: float = x + delta_at + ARROW + 2.0
			_body.draw_string(font, Vector2(said_at, y).round(), String(row.get("delta", "")), HORIZONTAL_ALIGNMENT_LEFT, maxf(x + column_width - said_at, 1.0), size_now, _way_colour(way))
	var words_x: float = _pad() + (ITEM_ICON + COLUMN_GAP if icon != null else 0.0)
	for at in _lines.size():
		var top: float = _item_top + line * float(at)
		if top + line <= shown:
			_body.draw_string(font, Vector2(words_x, top + ascent).round(), _lines[at], HORIZONTAL_ALIGNMENT_LEFT, -1, size_now, TEXT)


func _row_top(at: int, line: float) -> float:
	return _rows_top + line * floorf(float(at) / float(_columns))


func _row_x(at: int, column_width: float) -> float:
	return _pad() + column_width * float(at % _columns)


## The strips: each its label, then its icons on flat tiles (in rows as wide as it is), each marked (an arrow under one that
## moves, a dashed tile and a line under one going to the bag, an empty tile for an empty slot), its
## level pips under it, and its right-end icons (a staff's sigils).
func _draw_strips(shown: float, line: float, font: Font, label_size: int, inner: float) -> void:
	var ascent: float = font.get_ascent(label_size)
	var y: float = _strips_top
	for strip: Dictionary in _strips():
		var label: String = String(strip.get("label", ""))
		var top: float = y + (line if label != "" else 0.0)
		var columns: int = _strip_columns(strip, inner)
		var rows: int = _strip_rows(strip, inner)
		if top + ICON > shown:
			return
		if label != "":
			_body.draw_string(font, Vector2(_pad(), y + ascent).round(), label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, LABEL)
		var icons: Array = strip.get("icons", []) as Array
		var marks: PackedInt32Array = strip.get("marks", PackedInt32Array())
		var levels: PackedInt32Array = strip.get("levels", PackedInt32Array())
		for at in icons.size():
			var mark: int = marks[at] if at < marks.size() else MARK_PLAIN
			var cell := Rect2(Vector2(_pad() + float(at % columns) * (ICON + _gap_of(strip)), top + float(at / columns) * (ICON + MARK_ROOM + LEADING)), Vector2(ICON, ICON))
			if cell.end.y > shown:
				break
			if mark == MARK_TO_BAG:
				HudArt.dashed_tile(_body, cell, HudArt.STONE[HudArt.LIGHT], HudArt.STONE[HudArt.SHADOW])
			elif mark == MARK_EMPTY:
				HudArt.flat_tile(_body, cell, HudArt.TILE_EMPTY)
			var icon: Texture2D = icons[at] as Texture2D
			if bool(strip.get("fixed", false)):
				BuiltInTiles.draw_one(_body, cell, icon)
				continue
			if icon != null and mark != MARK_EMPTY:
				_body.draw_texture_rect(icon, cell, false, Color(1.0, 1.0, 1.0, 0.55 if mark == MARK_TO_BAG else 1.0))
			if mark == MARK_MOVES:
				_draw_side_arrow(Vector2(cell.position.x + ICON * 0.5 - 1.0, cell.end.y + 1.0))
			elif mark == MARK_TO_BAG:
				HudArt.hairline(_body, Vector2(cell.position.x, cell.end.y + 1.0), ICON, HudArt.FIRE[HudArt.LIGHT])
			elif at < levels.size() and icon != null:
				LevelPips.draw(_body, Vector2(cell.position.x, cell.end.y + 1.0), levels[at])
		var right: Array = strip.get("right", []) as Array
		for at in right.size():
			var sigil: Texture2D = right[at] as Texture2D
			if sigil != null:
				_body.draw_texture_rect(sigil, Rect2(Vector2(_pad() + inner - float(at + 1) * (ICON + ICON_GAP) + ICON_GAP, top), Vector2(ICON, ICON)), false)
		y = top + (ICON + MARK_ROOM + LEADING) * float(rows)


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


## A small arrow pointing right, in art pixels: the card comes over from the old staff.
func _draw_side_arrow(at: Vector2) -> void:
	var a: float = HudArt.A
	for depth in 3:
		_body.draw_rect(Rect2(Vector2(at.x + a * float(depth), at.y + a * float(depth)), Vector2(a, a * float(5 - depth * 2))), BETTER_COLOUR)
	_body.draw_rect(Rect2(Vector2(at.x - a * 3.0, at.y + a * 2.0), Vector2(a * 3.0, a)), BETTER_COLOUR)


## A small flat arrow ARROW wide and ARROW_ROWS art pixels tall: pointing up (better) or down (worse).
func _draw_arrow(corner: Vector2, up: bool, colour: Color) -> void:
	var a: float = HudArt.A
	for depth in ARROW_ROWS:
		var y: float = corner.y + a * (float(depth) if up else float(ARROW_ROWS - 1 - depth))
		_body.draw_rect(Rect2(Vector2(corner.x + a * float(ARROW_ROWS - 1 - depth), y), Vector2(a * float(depth * 2 + 1), a)), colour)


static func _way_colour(way: int) -> Color:
	return BETTER_COLOUR if way == StatsScript.BETTER else WORSE_COLOUR


static func _eased(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and not _data.is_empty():
		_lay_out()


func _font() -> Font:
	return UiText.font()


static func _text_width(font: Font, text: String, role: UiText.Role = ROLE) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x


## `text` in lines no wider than `width` (a word longer than a line is cut).
static func _wrap(font: Font, text: String, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line: String = ""
	for word in text.split(" ", false):
		var tried: String = word if line == "" else line + " " + word
		if _text_width(font, tried) <= width:
			line = tried
			continue
		if line != "":
			lines.append(line)
		line = word
		while line.length() > 1 and _text_width(font, line) > width:
			var cut: int = line.length() - 1
			while cut > 1 and _text_width(font, line.left(cut)) > width:
				cut -= 1
			lines.append(line.left(cut))
			line = line.substr(cut)
	if line != "":
		lines.append(line)
	return lines

extends Control
## MOCKUP ONLY (the owner, 2026-12-21: "can we then remove (and therefore simplify) the inventory
## screens? I think the dual layout is confusing and takes too much space"; asked to choose, "Show me
## examples"). One seat's Equipment + Inventory drawn as one of three layouts, in the game's look
## (docs/STYLE.md: the flat "Rail" glass, hairlines, the thin face's roles, slim chips) with #1482's
## popover (`hud/widgets/popover.gd`, used as it is). Not wired to input: the screenshot script
## (`tests/screenshots/shot_inventory_layouts.gd`) tells it what is focused (`show_state`) and it draws
## that; nothing here is a menu.
##
## - **A, one column with a picker:** no tabs; staffs, relics, quick slots and the wizard in one
##   compact column, and a bag strip under it of what fits no slot (cards, currency). A on a slot
##   opens the picker beside it: what fits there, and the pick's details and buttons (the popover,
##   inline) under the list. Drop is one of the picker's buttons.
## - **B, merged grid:** what is worn along the top, the whole bag as an icon grid under it, filtered
##   by kind with LB / RB; the popover beside the focused cell with its buttons (Equip to..., Drop).
## - **C, two tabs, one column each:** Equipment's column, A unrolling the slot's choices in place
##   under it; the Inventory one list of every bag under its headers; the popover beside the row.
##
## State (`show_state`): `layout` ("A", "B", "C"); A: `slot` (a slot as `equipment_slots.gd` makes it),
## `picker` (bool), `pick` (int), `loose` (the bag strip's focused cell, -1 none); B: `filter` (a bag
## or &"all"), `cell` (the focused cell), `target` (the slot it would go in); C: `tab` (0, 1), `slot`,
## `listing`, `pick`, `bag` and `row` (the Inventory's focused row). Any: `drop` (true: the Drop
## button shown pressed), `stats` ({health, max_health, mana, max_mana}).

const ModelScript := preload("res://tests/screenshots/mockups/layout_model.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const MenuTabsScript := preload("res://hud/widgets/menu_tabs.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const Slots := preload("res://hud/menus/equipment/equipment_slots.gd")

const NONE: int = -1
const HANDS: int = 4
const ARMS: int = 4
const HAND_ACTIONS: Array[StringName] = [&"staff_1", &"staff_2", &"staff_3", &"staff_4"]
const ARM_LABELS: Array[String] = ["UP", "RIGHT", "DOWN", "LEFT"]
const ARM_SHORT: Array[String] = ["U", "R", "D", "L"]
const ARM_WORDS: Array[String] = ["Up", "Right", "Down", "Left"]
const QUICK_ACTIONS: Array[StringName] = [&"quick_up", &"quick_right", &"quick_down", &"quick_left"]
const FILTERS: Array[StringName] = [&"all", &"staffs", &"cards", &"relics", &"potions", &"sigils", &"currency"]
const FILTER_NAMES: Array[String] = ["All", "Staffs", "Cards", "Relics", "Potions", "Sigils", "Currency"]
const BAG_NAMES: Dictionary = {&"staffs": "STAFFS", &"cards": "CARDS", &"relics": "RELICS", &"potions": "POTIONS", &"sigils": "SIGILS", &"currency": "CURRENCY"}
const STAT_WORDS: Array[String] = ["Health", "Mana", "Coins", "Keys"]
const DROP_VERB: String = "Drop"

const HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.11)
const ROW_FILL: Color = HudArt.SEGMENT_CHOSEN
const CELL_FILL: Color = Color(1.0, 1.0, 1.0, 0.05)
const LOCK: Color = Color(1.0, 1.0, 1.0, 0.22)
const BETTER: Color = PopoverScript.BETTER_COLOUR
const WORSE: Color = PopoverScript.WORSE_COLOUR
## Below this width the room is a quarter (as the Equipment screen's).
const COMPACT_BELOW: float = 420.0
## A's and C's one column's glass width (a whole view's).
const COLUMN_GLASS: float = 292.0

@export var index: int = 0

var model: ModelScript = null
var _input: InputManagerScript = null
var _state: Dictionary = {}
var _compact: bool = false
## What `_draw` draws, made by `show_state` (never in `_draw`).
var _ops: Array[Dictionary] = []
## Each slot's rect by key ("hand0", "relic1", "quick2"), and each cell's or row's by its order.
var _slot_rects: Dictionary = {}
var _glyphs: Array[ActionGlyphScript] = []
var _glyphs_used: int = 0
var _lines: Array[ActionRowScript] = []
var _lines_used: int = 0
var _tabs: MenuTabsScript = null
var _popover: PopoverScript = null
var _inline: PopoverScript = null
## Over everything: the pressed button's ring.
var _over: Control = null
## The glyphs' and slim bars' layer, under the popovers.
var _under: Control = null
var _pressed_ring: Rect2 = Rect2()
## The column stops above this y (C: its slim bar), and shows its hands' glyphs (not under A's picker
## in a quarter, which covers it).
var _limit_y: float = INF
var _column_glyphs: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind(input: InputManagerScript, of_model: ModelScript) -> void:
	_input = input
	model = of_model
	_under = Control.new()
	_under.name = "Under"
	_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_under)
	_tabs = MenuTabsScript.new()
	_tabs.name = "Tabs"
	_tabs.visible = false
	add_child(_tabs)
	_tabs.bind(input)
	_tabs.show_for(index)
	_inline = PopoverScript.new()
	_inline.name = "PickerDetails"
	_inline.inline = true
	add_child(_inline)
	_inline.bind(input)
	_popover = PopoverScript.new()
	_popover.name = "Popover"
	add_child(_popover)
	_popover.bind(input)
	_over = Control.new()
	_over.name = "Over"
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_over)
	_over.draw.connect(_draw_over)


func _process(delta: float) -> void:
	if _popover != null:
		_popover.step(delta)
		_inline.step(delta)
		_find_pressed()


## Draw `state` (see the top) in this control's room.
func show_state(state: Dictionary) -> void:
	_state = state
	_compact = size.x < COMPACT_BELOW
	_ops.clear()
	_slot_rects.clear()
	_glyphs_used = 0
	_lines_used = 0
	_tabs.visible = false
	_limit_y = INF
	_column_glyphs = true
	var popped: bool = false
	var picked: bool = false
	match String(state.get("layout", "A")):
		"A":
			var made: Vector2i = _layout_a()
			popped = made.x == 1
			picked = made.y == 1
		"B":
			popped = _layout_b()
		"C":
			popped = _layout_c()
		_:
			popped = _layout_more()
	if not popped:
		_popover.hide_popover()
	if not picked:
		_inline.hide_popover()
	for at in range(_glyphs_used, _glyphs.size()):
		_glyphs[at].visible = false
	for at in range(_lines_used, _lines.size()):
		_lines[at].visible = false
	move_child(_over, get_child_count() - 1)
	queue_redraw()


# --- Metrics ------------------------------------------------------------------------------

func _font() -> Font:
	return UiText.font()


func _line(role: UiText.Role) -> float:
	return ceilf(_font().get_height(UiText.size_of(role)))


func _width_of(text: String, role: UiText.Role) -> float:
	return ceilf(_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x)


func _fit(text: String, width: float, role: UiText.Role) -> String:
	if _width_of(text, role) <= width:
		return text
	var cut: String = text
	while cut.length() > 1 and _width_of(cut + "…", role) > width:
		cut = cut.left(cut.length() - 1)
	return cut + "…"


func _margin() -> float:
	return 2.0 if _compact else 10.0


func _pad() -> float:
	return 5.0 if _compact else 8.0


func _head() -> float:
	return 12.0 if _compact else 16.0


func _cell() -> float:
	return 11.0 if _compact else 14.0


func _list_icon() -> float:
	return 10.0 if _compact else 14.0


# --- Ops ----------------------------------------------------------------------------------

func _op(kind: String, fields: Dictionary) -> void:
	fields["op"] = kind
	_ops.append(fields)


func _rect(rect: Rect2, color: Color) -> void:
	_op("rect", {"rect": rect, "color": color})


func _text(at: Vector2, words: String, role: UiText.Role, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	_op("text", {"at": at, "words": words, "role": role, "color": color, "align": align, "width": width})


func _tex(texture: Texture2D, rect: Rect2) -> void:
	if texture != null:
		_op("tex", {"tex": texture, "rect": rect})


func _staff_head(texture: Texture2D, rect: Rect2) -> void:
	if texture != null:
		_op("head", {"tex": texture, "rect": rect})


func _hair(at: Vector2, width: float, color: Color = HAIRLINE) -> void:
	_op("hair", {"at": at, "width": width, "color": color})


func _accent(rect: Rect2) -> void:
	_rect(rect, ROW_FILL)
	_op("accent", {"rect": rect})


func _ring(rect: Rect2) -> void:
	_op("ring", {"rect": rect})


func _glass(rect: Rect2, opacity: float = HudArt.GLASS_MENU) -> void:
	_op("glass", {"rect": rect, "opacity": opacity})


func _header(words: String, x: float, y: float, width: float) -> float:
	_text(Vector2(x, y), words, UiText.Role.LABEL, HudArt.TEXT_DIM)
	_hair(Vector2(x, y + _line(UiText.Role.LABEL) + 1.0), width)
	return y + _line(UiText.Role.LABEL) + 3.0


## A glyph of `action` at `at`; its width.
func _glyph(action: StringName, at: Vector2) -> float:
	if _glyphs_used >= _glyphs.size():
		var glyph: ActionGlyphScript = ActionGlyphScript.new()
		glyph.name = "Glyph%d" % _glyphs.size()
		_under.add_child(glyph)
		glyph.bind(_input)
		_glyphs.append(glyph)
	var glyph: ActionGlyphScript = _glyphs[_glyphs_used]
	_glyphs_used += 1
	glyph.visible = true
	glyph.show_action(index, action)
	glyph.position = at
	return glyph.custom_minimum_size.x


## A slim bar of `entries` (`ActionRow.entry`'s) at `at`.
func _action_line(entries: Array[Dictionary], at: Vector2) -> void:
	if _lines_used >= _lines.size():
		var line: ActionRowScript = ActionRowScript.new()
		line.name = "Line%d" % _lines.size()
		_under.add_child(line)
		line.bind(_input)
		_lines.append(line)
	var line: ActionRowScript = _lines[_lines_used]
	_lines_used += 1
	line.visible = true
	line.position = at
	line.show_entries(index, entries, false)


func _drawn_glass(rect: Rect2, opacity: float) -> void:
	var ramp: PackedColorArray = HudArt.player_ramp(index)
	HudArt.glass(self, rect, opacity, 0, ramp[HudArt.LIGHT])


func _draw() -> void:
	var font: Font = _font()
	for op: Dictionary in _ops:
		match String(op["op"]):
			"glass":
				_drawn_glass(op["rect"], float(op["opacity"]))
			"seat":
				var ramp: PackedColorArray = HudArt.player_ramp(index)
				HudArt.seat_mark(self, op["at"], Vector2(1.0, 1.0), index, ramp[HudArt.LIGHT])
			"rect":
				draw_rect(op["rect"], op["color"])
			"hair":
				HudArt.hairline(self, op["at"], float(op["width"]), op["color"])
			"accent":
				var rect: Rect2 = op["rect"]
				HudArt.accent_bar(self, rect.position, rect.size.y, HudArt.GOLD, true)
			"ring":
				HudArt.focus_ring(self, op["rect"], 1.0)
			"target":
				HudArt.dashed_tile(self, op["rect"], HudArt.GOLD, Color(HudArt.GOLD, 0.12))
			"socket":
				_draw_socket(op["rect"], bool(op["filled"]))
			"lock":
				_draw_lock(op["rect"])
			"arrow":
				_draw_arrow(op["at"], bool(op["up"]), op["color"])
			"tex":
				draw_texture_rect(op["tex"], op["rect"], false)
			"head":
				StaffHeadScript.draw(self, op["tex"], op["rect"], index)
			"more":
				_draw_more(op)
			"text":
				var size_of: int = UiText.size_of(op["role"] as UiText.Role)
				var at: Vector2 = op["at"]
				draw_string(font, Vector2(at.x, at.y + font.get_ascent(size_of)), String(op["words"]), op["align"] as HorizontalAlignment, float(op["width"]), size_of, op["color"])


## A layout a script that extends this one adds (`layout_b2.gd`); whether its popover is shown.
func _layout_more() -> bool:
	return false


## An op of kind "more" (a layout's own shape), drawn by the script that made it.
func _draw_more(_op_made: Dictionary) -> void:
	pass


func _draw_socket(rect: Rect2, filled: bool) -> void:
	var middle: Vector2 = rect.get_center()
	var half: float = floorf(rect.size.x * 0.5)
	var step: float = HudArt.A
	var y: float = -half
	while y < half:
		var reach: float = half - absf(y + step * 0.5)
		if filled:
			draw_rect(Rect2(middle.x - reach, middle.y + y, reach * 2.0, step), Color(HudArt.GOLD, 0.35))
		else:
			draw_rect(Rect2(middle.x - reach, middle.y + y, step, step), HudArt.TEXT_MUTED)
			draw_rect(Rect2(middle.x + reach - step, middle.y + y, step, step), HudArt.TEXT_MUTED)
		y += step


func _draw_lock(cell: Rect2) -> void:
	var middle: Vector2 = cell.get_center().floor()
	draw_rect(Rect2(middle.x - 2.0, middle.y - 0.5, 4.0, 3.0), LOCK)
	draw_rect(Rect2(middle.x - 1.5, middle.y - 3.0, HudArt.A, 2.5), LOCK)
	draw_rect(Rect2(middle.x + 1.0, middle.y - 3.0, HudArt.A, 2.5), LOCK)
	draw_rect(Rect2(middle.x - 1.5, middle.y - 3.0, 3.0, HudArt.A), LOCK)


func _draw_arrow(at: Vector2, up: bool, color: Color) -> void:
	for row in 3:
		var width: float = 1.0 + float(row) * 2.0
		var y: float = at.y - 1.5 + (float(row) if up else float(2 - row))
		draw_rect(Rect2(at.x + 2.0 - float(row), y, width, 1.0), color)


## The pressed button (`drop`): a ring round the popover's line whose action is X's.
func _find_pressed() -> void:
	var ring := Rect2()
	if bool(_state.get("drop", false)):
		for host: PopoverScript in [_popover, _inline]:
			if not host.visible:
				continue
			for child in host.find_children("*", "Control", true, false):
				if child is ActionRowScript and (child as ActionRowScript).visible and (child as ActionRowScript).words() == DROP_VERB:
					var row: ActionRowScript = child as ActionRowScript
					ring = Rect2(row.global_position - global_position, Vector2(row.width_now(), ActionRowScript.height())).grow(1.5)
		for line in _lines.slice(0, _lines_used):
			if line.words() == DROP_VERB:
				ring = Rect2(line.position, Vector2(line.width_now(), ActionRowScript.height())).grow(1.5)
	if ring != _pressed_ring:
		_pressed_ring = ring
		_over.queue_redraw()


func _draw_over() -> void:
	if _pressed_ring.size.x > 0.0:
		_over.draw_rect(_pressed_ring, Color(HudArt.GOLD, 0.16))
		HudArt.focus_ring(_over, _pressed_ring, 1.0)


# --- The column (A and C) -----------------------------------------------------------------

## The column of what is worn from `y` at `x`, `width` wide: Staffs, Relics, Quick slots and (with
## `stats`) the wizard; `focus` the focused slot's key; under the slot `unroll` (its key), its choices
## `choices` with `pick` lit. The y under it.
func _column(x: float, y: float, width: float, focus: String, stats: bool, unroll: String = "", choices: Array[Dictionary] = [], pick: int = NONE) -> float:
	var label: float = _line(UiText.Role.LABEL)
	var body: float = _line(UiText.Role.BODY)
	var head: float = _head()
	var cell: float = _cell()
	var mirror_rows: Array[Array] = Slots.rows(model.mirror)
	y = _header("STAFFS", x, y, width)
	var hand_row: float = maxf(head, body + label) + 3.0
	for hand in HANDS:
		if y + hand_row > _limit_y:
			return y
		var key: String = "hand%d" % hand
		var row := Rect2(x, y, width, hand_row)
		_slot_rects[key] = row
		if focus == key:
			_accent(row)
			_ring(row)
		var shown: Dictionary = model.hand_row(hand)
		if _column_glyphs:
			_glyph(HAND_ACTIONS[hand], Vector2(x + 3.0, y + floorf((hand_row - ActionGlyphScript.GLYPH_HEIGHT) * 0.5)))
		var head_box := Rect2(x + 18.0, y + floorf((hand_row - head) * 0.5), head, head)
		_rect(head_box, CELL_FILL)
		_staff_head(shown["head"] as Texture2D, head_box)
		var sockets: int = (mirror_rows[1 + hand] as Array).size() - 1 if mirror_rows.size() > 1 + hand else 0
		var socket: float = 7.0 if _compact else 9.0
		var sockets_from: float = row.end.x - 3.0 - float(sockets) * (socket + 2.0)
		var sigils: Array = shown["sigils"]
		for at in sockets:
			var box := Rect2(sockets_from + float(at) * (socket + 2.0), y + floorf((hand_row - socket) * 0.5), socket, socket)
			_op("socket", {"rect": box, "filled": at < sigils.size()})
			if at < sigils.size():
				_tex(sigils[at] as Texture2D, Rect2(box.get_center() - Vector2(4.0, 4.0), Vector2(8.0, 8.0)))
		var words_x: float = head_box.end.x + 4.0
		var room: float = sockets_from - 4.0 - words_x
		var name_words: String = _fit(String(shown["name"]), room, UiText.Role.BODY)
		var numbers: String = _fit(String(shown["numbers"]), room, UiText.Role.LABEL)
		var top: float = y + floorf((hand_row - body - label) * 0.5)
		var empty: bool = int(shown["number"]) == NONE
		_text(Vector2(words_x, top), name_words, UiText.Role.BODY, HudArt.TEXT_DIM if empty else HudArt.TEXT)
		_text(Vector2(words_x, top + body), numbers, UiText.Role.LABEL, HudArt.TEXT_DIM if empty else HudArt.TEXT_MUTED)
		if not _compact:
			var cards: Array = shown["cards"]
			var words: float = maxf(_width_of(name_words, UiText.Role.BODY), _width_of(numbers, UiText.Role.LABEL))
			var fits: int = clampi(int(floorf((room - words - 8.0) / 9.0)), 0, cards.size())
			var cx: float = sockets_from - 4.0 - float(fits) * 9.0
			for at in fits:
				_tex(cards[at] as Texture2D, Rect2(cx + float(at) * 9.0, y + 2.0, 8.0, 8.0))
		y += hand_row + 1.0
		if unroll == key:
			y = _unrolled(x, y, width, choices, pick)
	# Relics.
	var relics: Array = model.relics()
	if y + label + 3.0 + cell + 4.0 > _limit_y:
		return y
	if not relics.is_empty():
		y = _header("RELICS %d/%d" % [relics.size(), model.most_relics()], x, y + 2.0, width)
		var fits: int = int(floorf((width + 2.0) / (cell + 2.0)))
		for at in mini(model.most_relics(), fits):
			var box := Rect2(x + float(at) * (cell + 2.0), y, cell, cell)
			_rect(box, CELL_FILL)
			if at < relics.size():
				_slot_rects["relic%d" % at] = box
				_tex(relics[at] as Texture2D, box.grow(-1.0))
				if focus == "relic%d" % at:
					_ring(box)
			else:
				_op("lock", {"rect": box})
		y += cell + 2.0
		if unroll.begins_with("relic"):
			y = _unrolled(x, y + 1.0, width, choices, pick)
	# Quick slots.
	var quick_width: float = floorf(width / float(ARMS))
	var quick_height: float = maxf(cell, ActionGlyphScript.GLYPH_HEIGHT + (0.0 if _compact else body + 1.0))
	if y + label + 5.0 + quick_height > _limit_y:
		return y
	y = _header("QUICK SLOTS", x, y + 2.0, width)
	for arm in ARMS:
		var box := Rect2(x + float(arm) * quick_width, y, cell, cell)
		var slot := Rect2(box.position, Vector2(quick_width - 2.0, quick_height))
		_slot_rects["quick%d" % arm] = slot
		if focus == "quick%d" % arm:
			_ring(slot)
		_rect(box, CELL_FILL)
		var shown: Dictionary = model.quick(arm)
		_tex(shown["icon"] as Texture2D, box.grow(-1.0))
		var first: float = y + floorf((ActionGlyphScript.GLYPH_HEIGHT - label) * 0.5)
		var arm_label: String = ARM_SHORT[arm] if _compact else ARM_LABELS[arm]
		_text(Vector2(box.end.x + 3.0, first), arm_label, UiText.Role.LABEL, HudArt.TEXT_DIM)
		if int(shown["count"]) > 0:
			_text(Vector2(box.end.x + 6.0 + _width_of(arm_label, UiText.Role.LABEL), first), "x%d" % int(shown["count"]), UiText.Role.LABEL, HudArt.TEXT)
		if not _compact:
			_text(Vector2(box.end.x + 2.0, y + ActionGlyphScript.GLYPH_HEIGHT + 1.0), _fit(String(shown["name"]), quick_width - cell - 6.0, UiText.Role.BODY), UiText.Role.BODY, HudArt.TEXT if shown["icon"] != null else HudArt.TEXT_DIM)
	y += quick_height + 2.0
	if unroll.begins_with("quick"):
		y = _unrolled(x, y + 1.0, width, choices, pick)
	if stats:
		y = _header("WIZARD", x, y + 2.0, width)
		y = _stats(x, y, width, true)
	return y


## The wizard's numbers in two columns (`currency`: with the coins and keys).
func _stats(x: float, y: float, width: float, currency: bool) -> float:
	var body: float = _line(UiText.Role.BODY)
	var told: Dictionary = _state.get("stats", {})
	var values: Array[String] = [
		"%d/%d" % [int(told.get("health", 100.0)), int(told.get("max_health", 100.0))],
		"%d/%d" % [int(told.get("mana", 100.0)), int(told.get("max_mana", 100.0))],
		str(model.coins()), str(model.keys())]
	var half: float = floorf(width * 0.5)
	for stat in (4 if currency else 2):
		var at := Vector2(x + half * float(stat % 2), y + body * float(stat >> 1))
		_text(at, STAT_WORDS[stat], UiText.Role.BODY, HudArt.TEXT_MUTED)
		_text(at, values[stat], UiText.Role.BODY, HudArt.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, half - 8.0)
	return y + body * float(2 if currency else 1) + 2.0


## A list of choices unrolled under a slot (C): one row each, the pick lit. The y under it.
func _unrolled(x: float, y: float, width: float, choices: Array[Dictionary], pick: int) -> float:
	var row_height: float = maxf(_list_icon(), _line(UiText.Role.BODY)) + 4.0
	var inset: float = 10.0
	var most: int = mini(3 if _compact else 6, maxi(int(floorf((_limit_y - y - 3.0) / row_height)), 1))
	var first: int = clampi(pick - most + 1, 0, maxi(choices.size() - most, 0))
	var shown: int = mini(choices.size(), most)
	_rect(Rect2(x, y, width, row_height * float(shown) + 2.0), Color(0.0, 0.0, 0.0, 0.25))
	_op("rect", {"rect": Rect2(x + 4.0, y + 1.0, HudArt.A, row_height * float(shown)), "color": HudArt.EDGE_SIDE})
	y += 1.0
	for at in range(first, first + shown):
		var row := Rect2(x + inset, y, width - inset, row_height)
		_slot_rects["choice%d" % at] = row
		_choice_row(row, choices[at], at == pick)
		y += row_height
	if shown < choices.size():
		_op("arrow", {"at": Vector2(x + width - 6.0, y - 2.0), "up": false, "color": HudArt.TEXT_DIM})
	return y + 2.0


## A choice's row (A's picker, C's unrolled list): icon, name, a staff's tally or another hand's
## glyph, an item's count.
func _choice_row(row: Rect2, choice: Dictionary, lit: bool) -> void:
	var icon_size: float = _list_icon()
	var body: float = _line(UiText.Role.BODY)
	var label: float = _line(UiText.Role.LABEL)
	if lit:
		_accent(row)
	var box := Rect2(row.position + Vector2(4.0, floorf((row.size.y - icon_size) * 0.5)), Vector2(icon_size, icon_size))
	_rect(box, CELL_FILL)
	if choice.get("head") != null:
		_staff_head(choice["head"] as Texture2D, box)
	else:
		_tex(choice.get("icon") as Texture2D, box.grow(-1.0))
	var right: float = row.end.x - 4.0
	var label_y: float = row.position.y + floorf((row.size.y - label) * 0.5)
	if int(choice["what"]) == Slots.What.STAFF:
		var worse: String = str(int(choice["worse"]))
		var better: String = str(int(choice["better"]))
		var worse_x: float = right - 6.0 - _width_of(worse, UiText.Role.LABEL)
		_op("arrow", {"at": Vector2(worse_x, row.position.y + floorf(row.size.y * 0.5)), "up": false, "color": WORSE})
		_text(Vector2(worse_x + 6.0, label_y), worse, UiText.Role.LABEL, WORSE)
		var better_x: float = worse_x - 6.0 - 6.0 - _width_of(better, UiText.Role.LABEL)
		_op("arrow", {"at": Vector2(better_x, row.position.y + floorf(row.size.y * 0.5)), "up": true, "color": BETTER})
		_text(Vector2(better_x + 6.0, label_y), better, UiText.Role.LABEL, BETTER)
		right = better_x - 4.0
		var from_hand: int = int(choice.get("from_hand", NONE))
		if from_hand != NONE:
			_glyph(HAND_ACTIONS[from_hand], Vector2(right - 16.0, row.position.y + floorf((row.size.y - ActionGlyphScript.GLYPH_HEIGHT) * 0.5)))
			right -= 20.0
	elif int(choice.get("count", 0)) > 1:
		var count: String = "x%d" % int(choice["count"])
		_text(Vector2(right - _width_of(count, UiText.Role.LABEL), label_y), count, UiText.Role.LABEL, HudArt.TEXT_MUTED)
		right -= _width_of(count, UiText.Role.LABEL) + 4.0
	var empty: bool = int(choice["what"]) == Slots.What.EMPTY
	var name_x: float = box.end.x + 4.0
	_text(Vector2(name_x, row.position.y + floorf((row.size.y - body) * 0.5)), _fit(String(choice["name"]), right - name_x, UiText.Role.BODY), UiText.Role.BODY, HudArt.TEXT_MUTED if empty else HudArt.TEXT)


## Slot `at`'s key ("hand0", "relic1", "quick2").
static func key_of(at: Dictionary) -> String:
	match int(at.get("kind", Slots.Kind.TABS)):
		Slots.Kind.HAND:
			return "hand%d" % int(at["at"])
		Slots.Kind.RELIC:
			return "relic%d" % int(at["at"])
		Slots.Kind.QUICK:
			return "quick%d" % int(at["at"])
	return ""


## What a choice's buttons do in slot `at`: A's verb (a hand's glyph after it), Y's "Equip + move
## cards" for a bag staff on a hand with cards, X's Drop where the choice is in the bag, B's.
func _choice_actions(at: Dictionary, choice: Dictionary, back: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var hand_glyph: StringName = HAND_ACTIONS[int(at["at"])] if int(at["kind"]) == Slots.Kind.HAND else &""
	match int(choice["what"]):
		Slots.What.EMPTY:
			entries.append(ActionRowScript.entry(&"accept", "Unequip"))
		Slots.What.STAFF:
			var swap: bool = int(choice.get("from_hand", NONE)) != NONE
			entries.append(ActionRowScript.entry(&"accept", "Swap" if swap else "Equip", ActionRowScript.Icon.NONE, hand_glyph))
			var there: Array = model.hand_row(int(at["at"]))["cards"]
			var theirs: Array = model.mirror.cards_of(int(choice["number"]))
			if model.mirror.on_hand(int(at["at"])) != NONE and (not there.is_empty() or (swap and not theirs.is_empty())):
				entries.append(ActionRowScript.entry(&"extra", "Swap + move cards" if swap else "Equip + move cards", ActionRowScript.Icon.NONE, hand_glyph))
		_:
			entries.append(ActionRowScript.entry(&"accept", "Equip"))
	if int(choice["what"]) != Slots.What.EMPTY and int(choice.get("from_hand", NONE)) == NONE and model.mirror.worn_count(StringName(choice["id"])) == 0:
		entries.append(ActionRowScript.entry(&"alternate", DROP_VERB))
	entries.append(ActionRowScript.entry(&"back", back))
	return entries


func _slot_title(at: Dictionary) -> String:
	match int(at["kind"]):
		Slots.Kind.HAND:
			return "Choose a staff for"
		Slots.Kind.RELIC:
			return "Choose a relic for slot %d" % (int(at["at"]) + 1)
		Slots.Kind.QUICK:
			return "Choose an item for %s" % ARM_WORDS[int(at["at"])]
	return "Choose"


# --- A: one column with a picker ----------------------------------------------------------

## Layout A; (popover shown, picker shown) as 1s.
func _layout_a() -> Vector2i:
	var margin: float = _margin()
	var pad: float = _pad()
	var label: float = _line(UiText.Role.LABEL)
	var glass_width: float = size.x - margin * 2.0 if _compact else COLUMN_GLASS
	var glass := Rect2(margin, margin, glass_width, 0.0)
	_glass(glass)
	var glass_at: int = _ops.size() - 1
	_op("seat", {"at": glass.position + Vector2(3.0, 4.0)})
	var x: float = glass.position.x + pad
	var width: float = glass.size.x - pad * 2.0
	var y: float = glass.position.y + pad
	_text(Vector2(x + 8.0, y), "EQUIPMENT", UiText.Role.LABEL, HudArt.TEXT)
	y += label + 4.0
	var slot: Dictionary = _state.get("slot", {})
	var picker: bool = bool(_state.get("picker", false))
	var loose_at: int = int(_state.get("loose", NONE))
	var focus: String = key_of(slot) if loose_at == NONE else ""
	_column_glyphs = not (_compact and picker)
	y = _column(x, y, width, focus, not _compact)
	# The bag strip: what fits no slot.
	var loose: Array[Dictionary] = model.loose_items()
	var cards: int = 0
	for row in loose:
		if StringName(row["bag"]) == &"cards":
			cards += int(row["count"])
	y = _header("BAG: %d CARDS, COINS, KEYS" % cards if not _compact else "BAG", x, y + 2.0, width)
	var cell: float = _cell()
	var lines: int = 0
	var most_lines: int = 1 if _compact else 2
	var count_width: float = _width_of("x00", UiText.Role.LABEL)
	var step: float = cell + count_width + 3.0
	var per_line: int = int(floorf((width + 3.0) / step))
	var shown: int = mini(loose.size(), per_line * most_lines)
	if shown < loose.size():
		shown -= 1
	for at in shown:
		var row: Dictionary = loose[at]
		var col: int = at % per_line
		var line: int = at / per_line
		lines = line + 1
		var box := Rect2(x + float(col) * step, y + float(line) * (cell + 2.0), cell, cell)
		_rect(box, CELL_FILL)
		_tex(row["icon"] as Texture2D, box.grow(-1.0))
		_text(Vector2(box.end.x + 1.0, box.position.y + floorf((cell - label) * 0.5)), "x%d" % int(row["count"]), UiText.Role.LABEL, HudArt.TEXT_MUTED)
		_slot_rects["loose%d" % at] = box
		if at == loose_at:
			_ring(box.grow(1.0))
	if shown < loose.size():
		var col: int = shown % per_line
		var line: int = shown / per_line
		lines = line + 1
		_text(Vector2(x + float(col) * step + 2.0, y + float(line) * (cell + 2.0) + floorf((cell - label) * 0.5)), "+%d" % (loose.size() - shown), UiText.Role.LABEL, HudArt.TEXT_DIM)
	y += float(maxi(lines, 1)) * (cell + 2.0) + 3.0
	# The slim bar: the column-level buttons.
	var bar: Array[Dictionary] = [ActionRowScript.entry(&"staff_4"), ActionRowScript.entry(&"staff_2", "Staffs"), ActionRowScript.entry(&"extra", "Bag")]
	if _column_glyphs:
		_action_line(bar, Vector2(x, y))
	y += ActionRowScript.height() + pad
	glass.size.y = y - glass.position.y
	_ops[glass_at]["rect"] = glass
	var room := Rect2(Vector2(margin, margin), size - Vector2(margin, margin) * 2.0)
	if loose_at != NONE and loose_at < loose.size():
		var row: Dictionary = loose[loose_at]
		var data: Dictionary = model.popover_of_row(row)
		var entries: Array[Dictionary] = []
		entries.append(ActionRowScript.entry(&"accept", DROP_VERB))
		entries.append(ActionRowScript.entry(&"back", "Back"))
		data["actions"] = entries
		_popover.fit_width(PopoverScript.MAX_WIDTH if not _compact else floorf(size.x * 0.55))
		_popover.show_popover(data, _slot_rects["loose%d" % loose_at], room)
		return Vector2i(1, 0)
	if not picker or slot.is_empty():
		return Vector2i.ZERO
	_picker(slot, glass, room)
	return Vector2i(0, 1)


## A's picker beside slot `at` (outside the column's glass where there is room): its title, the
## slot's choices (the pick lit), the pick's details (the popover, inline) and its buttons. In a
## quarter it is as wide as the quarter, the list and buttons left and the details right of them.
func _picker(at: Dictionary, glass: Rect2, room: Rect2) -> void:
	var pad: float = _pad()
	var body: float = _line(UiText.Role.BODY)
	var anchor: Rect2 = _slot_rects.get(key_of(at), Rect2())
	var choices: Array[Dictionary] = model.candidates(at)
	var pick: int = clampi(int(_state.get("pick", 0)), 0, maxi(choices.size() - 1, 0))
	var split: bool = _compact
	var width: float = room.size.x if split else 214.0
	var inner: float = width - pad * 2.0
	var list_width: float = floorf(inner * 0.46) if split else inner
	var details_width: float = inner - list_width - 6.0 if split else inner
	var row_height: float = maxf(_list_icon(), body) + 4.0
	var most_rows: int = 4 if split else 6
	var first: int = clampi(pick - most_rows + 1, 0, maxi(choices.size() - most_rows, 0))
	var rows: int = mini(choices.size(), most_rows)
	var data: Dictionary = model.popover_of_choice(at, choices[pick]) if not choices.is_empty() else {"title": "Nothing in the bag fits"}
	_inline.fit_width(details_width)
	var details: float = _inline.measure(data)
	var actions: Array[Dictionary] = _choice_actions(at, choices[pick], "Back") if not choices.is_empty() else [ActionRowScript.entry(&"back", "Back")]
	var line: float = ActionRowScript.height() + 2.0
	var list_part: float = body + 3.0 + row_height * float(rows) + 4.0
	var actions_part: float = line * float(actions.size())
	var height: float = pad + (maxf(list_part + actions_part, details) if split else list_part + details + 4.0 + actions_part) + pad
	var x: float = room.position.x if split else glass.end.x + 4.0
	if x + width > room.end.x:
		x = maxf(room.end.x - width, room.position.x)
	var y: float = clampf(anchor.position.y - pad, room.position.y, maxf(room.end.y - height, room.position.y))
	var card := Rect2(x, y, width, height)
	_glass(card, PopoverScript.OPACITY)
	var top: float = y + pad
	var title: String = _slot_title(at)
	if split:
		title = title.replace("Choose a staff for", "Staff for").replace("Choose a relic for slot", "Relic slot").replace("Choose an item for", "Item for")
	_text(Vector2(x + pad, top), title, UiText.Role.BODY, HudArt.TEXT)
	if int(at["kind"]) == Slots.Kind.HAND:
		_glyph(HAND_ACTIONS[int(at["at"])], Vector2(x + pad + _width_of(title, UiText.Role.BODY) + 4.0, top + floorf((body - ActionGlyphScript.GLYPH_HEIGHT) * 0.5)))
	top += body + 3.0
	_hair(Vector2(x + pad, top - 1.0), list_width)
	for at_row in rows:
		var shown: int = first + at_row
		_choice_row(Rect2(x + pad, top, list_width, row_height), choices[shown], shown == pick)
		top += row_height
	top += 4.0
	if split:
		_op("rect", {"rect": Rect2(x + pad + list_width + 3.0, y + pad, HudArt.A, height - pad * 2.0), "color": HAIRLINE})
		_inline.position = Vector2(x + pad + list_width + 6.0, y + pad)
	else:
		_hair(Vector2(x + pad, top - 2.0), inner)
		_inline.position = Vector2(x + pad, top)
		top += details + 4.0
	_inline.show_popover(data)
	for entry: Dictionary in actions:
		_action_line([entry], Vector2(x + pad, top))
		top += line


# --- B: merged grid -----------------------------------------------------------------------

## Layout B; whether the popover is shown.
func _layout_b() -> bool:
	var margin: float = _margin()
	var pad: float = _pad()
	var label: float = _line(UiText.Role.LABEL)
	var body: float = _line(UiText.Role.BODY)
	var head: float = _head()
	var cell: float = _cell()
	var glass := Rect2(margin, margin, size.x - margin * 2.0, 0.0)
	_glass(glass)
	var glass_at: int = _ops.size() - 1
	_op("seat", {"at": glass.position + Vector2(3.0, 4.0)})
	var x: float = glass.position.x + pad
	var width: float = glass.size.x - pad * 2.0
	var y: float = glass.position.y + pad
	var target: Dictionary = _state.get("target", {})
	var target_key: String = key_of(target)
	# What is worn: the four staffs across, then the relics and quick slots side by side.
	_text(Vector2(x + 8.0, y), "EQUIPPED", UiText.Role.LABEL, HudArt.TEXT)
	if not _compact:
		var told: Dictionary = _state.get("stats", {})
		var said: String = "HEALTH %d/%d   MANA %d/%d" % [int(told.get("health", 100.0)), int(told.get("max_health", 100.0)), int(told.get("mana", 100.0)), int(told.get("max_mana", 100.0))]
		_text(Vector2(x, y), said, UiText.Role.LABEL, HudArt.TEXT_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, width)
	y += label + 1.0
	_hair(Vector2(x, y), width)
	y += 3.0
	var tile_width: float = floorf((width - 6.0) / 4.0)
	var tile_height: float = (head + 3.0) if _compact else (body + label + 9.0 + 3.0)
	for hand in HANDS:
		var tile := Rect2(x + float(hand) * (tile_width + 2.0), y, tile_width, tile_height)
		var key: String = "hand%d" % hand
		_slot_rects[key] = tile
		_rect(tile, Color(1.0, 1.0, 1.0, 0.03))
		if key == target_key:
			_op("target", {"rect": tile})
		var shown: Dictionary = model.hand_row(hand)
		var glyph_y: float = y + 2.0
		_glyph(HAND_ACTIONS[hand], Vector2(tile.position.x + 2.0, glyph_y))
		var head_box := Rect2(tile.position.x + 17.0, y + 1.0, head, head)
		_rect(head_box, CELL_FILL)
		_staff_head(shown["head"] as Texture2D, head_box)
		var words_x: float = head_box.end.x + 3.0
		var room: float = tile.end.x - 2.0 - words_x
		var empty: bool = int(shown["number"]) == NONE
		if _compact:
			continue
		_text(Vector2(words_x, y + 1.0), _fit(String(shown["name"]), room, UiText.Role.BODY), UiText.Role.BODY, HudArt.TEXT_DIM if empty else HudArt.TEXT)
		_text(Vector2(words_x, y + 1.0 + body), _fit(String(shown["numbers"]).replace("  ", " "), room, UiText.Role.LABEL), UiText.Role.LABEL, HudArt.TEXT_MUTED)
		var cards: Array = shown["cards"]
		var cy: float = tile.end.y - 10.0
		var fits: int = mini(cards.size(), int(floorf((tile_width - 4.0) / 9.0)))
		for at in fits:
			_tex(cards[at] as Texture2D, Rect2(tile.position.x + 2.0 + float(at) * 9.0, cy, 8.0, 8.0))
	y += tile_height + 4.0
	var relics: Array = model.relics()
	var half: float = floorf(width * (0.42 if not _compact else 0.5))
	var relic_x: float = x
	var row_top: float = y
	_text(Vector2(relic_x, y), "RELICS %d/%d" % [relics.size(), model.most_relics()], UiText.Role.LABEL, HudArt.TEXT_DIM)
	var quick_x: float = x + half + 6.0
	_text(Vector2(quick_x, y), "QUICK SLOTS", UiText.Role.LABEL, HudArt.TEXT_DIM)
	y += label + 2.0
	var fits_relics: int = mini(model.most_relics(), int(floorf((half + 2.0) / (cell + 2.0))))
	for at in fits_relics:
		var box := Rect2(relic_x + float(at) * (cell + 2.0), y, cell, cell)
		_rect(box, CELL_FILL)
		if at < relics.size():
			_slot_rects["relic%d" % at] = box
			_tex(relics[at] as Texture2D, box.grow(-1.0))
			if "relic%d" % at == target_key:
				_op("target", {"rect": box.grow(1.0)})
		else:
			_op("lock", {"rect": box})
	var quick_width: float = floorf((x + width - quick_x) / float(ARMS))
	for arm in ARMS:
		var box := Rect2(quick_x + float(arm) * quick_width, y, cell, cell)
		_slot_rects["quick%d" % arm] = box
		_rect(box, CELL_FILL)
		var shown: Dictionary = model.quick(arm)
		_tex(shown["icon"] as Texture2D, box.grow(-1.0))
		if "quick%d" % arm == target_key:
			_op("target", {"rect": box.grow(1.0)})
		var said: String = (ARM_SHORT[arm] if _compact else ARM_LABELS[arm]) + ("  x%d" % int(shown["count"]) if int(shown["count"]) > 0 else "")
		_text(Vector2(box.end.x + 3.0, y + floorf((cell - label) * 0.5)), said, UiText.Role.LABEL, HudArt.TEXT_MUTED)
	_op("rect", {"rect": Rect2(quick_x - 4.0, row_top, HudArt.A, y + cell - row_top), "color": HAIRLINE})
	y += cell + 5.0
	# The bag: the filter's tabs (LB / RB), then the grid.
	var filter: StringName = StringName(_state.get("filter", &"all"))
	_tabs.visible = true
	var names: Array[String] = FILTER_NAMES.duplicate()
	if _compact:
		names = ["All", "Stf", "Crd", "Rel", "Pot", "Sig", "$"]
	_tabs.set_tabs(names)
	_tabs.select(maxi(FILTERS.find(filter), 0))
	_tabs.snap()
	_tabs.measure()
	_tabs.position = Vector2(x, y)
	_tabs.size = Vector2(width, _tabs.custom_minimum_size.y)
	y += _tabs.custom_minimum_size.y + 3.0
	var items: Array[Dictionary] = model.bag_items(filter)
	var grid_cell: float = 15.0 if _compact else 22.0
	var gap: float = 2.0
	var per_line: int = int(floorf((width + gap) / (grid_cell + gap)))
	var focus: int = int(_state.get("cell", NONE))
	var bottom_room: float = ActionRowScript.height() + pad + 4.0
	var lines_fit: int = maxi(int(floorf((size.y - margin - bottom_room - y + gap) / (grid_cell + gap))), 1)
	var lines: int = clampi(ceili(float(items.size()) / float(per_line)), 1, lines_fit)
	for at in mini(items.size(), lines * per_line):
		var box := Rect2(x + float(at % per_line) * (grid_cell + gap), y + float(at / per_line) * (grid_cell + gap), grid_cell, grid_cell)
		_slot_rects["cell%d" % at] = box
		var item: Dictionary = items[at]
		_rect(box, CELL_FILL)
		var inner := box.grow(-3.0 if not _compact else -1.5)
		if item.get("head") != null:
			_staff_head(item["head"] as Texture2D, inner)
		else:
			_tex(item["icon"] as Texture2D, inner)
		if int(item["count"]) > 1:
			var count: String = str(int(item["count"]))
			_text(Vector2(box.position.x, box.end.y - label + 1.0), count, UiText.Role.LABEL, HudArt.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, grid_cell - 1.0)
		if at == focus:
			_ring(box.grow(1.0))
	if items.is_empty():
		_text(Vector2(x, y), "Nothing here", UiText.Role.BODY, HudArt.TEXT_DIM)
	y += float(lines) * (grid_cell + gap) + 2.0
	var bar: Array[Dictionary] = [ActionRowScript.entry(&"page_prev"), ActionRowScript.entry(&"page_next", "Kind")]
	_action_line(bar, Vector2(x, y))
	y += ActionRowScript.height() + pad
	glass.size.y = y - glass.position.y
	_ops[glass_at]["rect"] = glass
	if focus == NONE or focus >= items.size():
		return false
	var item: Dictionary = items[focus]
	var data: Dictionary = model.popover_of_row(item, int(target.get("at", 0)) if int(target.get("kind", NONE)) == Slots.Kind.HAND else 0, int(target.get("at", NONE)) if int(target.get("kind", NONE)) == Slots.Kind.RELIC else NONE)
	data["actions"] = _grid_actions(item, target)
	_popover.fit_width(PopoverScript.MAX_WIDTH if not _compact else floorf(size.x * 0.55))
	_popover.show_popover(data, _slot_rects["cell%d" % focus], Rect2(Vector2(margin, margin), size - Vector2(margin, margin) * 2.0))
	return true


## B's buttons on a bag item: A puts it where `target` says (a staff on a hand, a relic in a slot, a
## potion on an arm; the glyph says which), Y moves a staff's cards with it, LT / RT step the target,
## X drops it, B closes.
func _grid_actions(item: Dictionary, target: Dictionary) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var kind: int = int(target.get("kind", NONE))
	var at: int = int(target.get("at", 0))
	match kind:
		Slots.Kind.HAND:
			entries.append(ActionRowScript.entry(&"accept", "Equip to", ActionRowScript.Icon.NONE, HAND_ACTIONS[at]))
			entries.append(ActionRowScript.entry(&"extra", "Equip + move cards"))
		Slots.Kind.RELIC:
			entries.append(ActionRowScript.entry(&"accept", "Wear in slot %d" % (at + 1)))
		Slots.Kind.QUICK:
			entries.append(ActionRowScript.entry(&"accept", "Put on", ActionRowScript.Icon.NONE, QUICK_ACTIONS[at]))
	if kind == NONE:
		# Nothing to put it in (a card, the currency): A drops it, as #1482's Inventory.
		entries.append(ActionRowScript.entry(&"accept", DROP_VERB))
		entries.append(ActionRowScript.entry(&"back", "Close"))
		return entries
	if kind != NONE:
		entries.append(ActionRowScript.entry(&"staff_4", "Other slot", ActionRowScript.Icon.NONE, &"staff_2"))
	if ModelScript.Rows.can_drop(item):
		entries.append(ActionRowScript.entry(&"alternate", DROP_VERB))
	entries.append(ActionRowScript.entry(&"back", "Close"))
	return entries


# --- C: two tabs, one column each ---------------------------------------------------------

## Layout C; whether the popover is shown.
func _layout_c() -> bool:
	var margin: float = _margin()
	var pad: float = _pad()
	var glass_width: float = size.x - margin * 2.0 if _compact else COLUMN_GLASS
	var glass := Rect2(margin, margin, glass_width, size.y - margin * 2.0)
	_glass(glass)
	_op("seat", {"at": glass.position + Vector2(3.0, 4.0)})
	var x: float = glass.position.x + pad
	var width: float = glass.size.x - pad * 2.0
	var y: float = glass.position.y + pad
	var tab: int = int(_state.get("tab", 0))
	_tabs.visible = true
	_tabs.set_tabs(["Equipment", "Inventory"] as Array[String])
	_tabs.select(tab)
	_tabs.snap()
	_tabs.measure()
	_tabs.position = Vector2(x + 8.0, y)
	_tabs.size = Vector2(width - 8.0, _tabs.custom_minimum_size.y)
	y += _tabs.custom_minimum_size.y + 4.0
	var bar_y: float = glass.end.y - pad - ActionRowScript.height()
	var room := Rect2(Vector2(margin, margin), size - Vector2(margin, margin) * 2.0)
	_limit_y = bar_y - 3.0
	if tab == 0:
		var slot: Dictionary = _state.get("slot", {})
		var listing: bool = bool(_state.get("listing", false))
		var choices: Array[Dictionary] = model.candidates(slot) if listing else []
		var pick: int = clampi(int(_state.get("pick", 0)), 0, maxi(choices.size() - 1, 0))
		_column(x, y, width, key_of(slot), not _compact and not listing, key_of(slot) if listing else "", choices, pick)
		_action_line([ActionRowScript.entry(&"page_prev"), ActionRowScript.entry(&"page_next", "Tabs"), ActionRowScript.entry(&"staff_4"), ActionRowScript.entry(&"staff_2", "Staffs")], Vector2(x, bar_y))
		if slot.is_empty():
			return false
		var data: Dictionary = {}
		var anchor: Rect2 = _slot_rects.get(key_of(slot), Rect2())
		if listing and not choices.is_empty():
			data = model.popover_of_choice(slot, choices[pick])
			data["actions"] = _choice_actions(slot, choices[pick], "Back")
			anchor = _slot_rects.get("choice%d" % pick, anchor)
		else:
			return false
		_popover.fit_width(PopoverScript.MAX_WIDTH if not _compact else floorf(size.x * 0.55))
		_popover.show_popover(data, anchor, room)
		return true
	# The Inventory: every bag in one list under its headers, scrolled to keep the focused row in view.
	var focus_bag: StringName = StringName(_state.get("bag", &"cards"))
	var focus_row: int = int(_state.get("row", 0))
	var row_height: float = maxf(_list_icon(), _line(UiText.Role.BODY)) + 4.0
	var label: float = _line(UiText.Role.LABEL)
	var entries: Array[Dictionary] = []
	var focus_at: int = NONE
	for bag in ModelScript.Rows.bags():
		var rows: Array[Dictionary] = model.inventory_rows(bag)
		var total: int = 0
		for row in rows:
			total += int(row["count"])
		entries.append({"header": "%s  %d" % [BAG_NAMES.get(bag, String(bag).to_upper()), total]})
		for at in rows.size():
			if bag == focus_bag and at == focus_row:
				focus_at = entries.size()
			entries.append(rows[at])
	var tops: PackedFloat32Array = PackedFloat32Array()
	var at_y: float = 0.0
	for entry: Dictionary in entries:
		tops.append(at_y)
		at_y += (label + 5.0) if entry.has("header") else row_height
	var view: float = bar_y - 3.0 - y
	var scroll: float = 0.0
	if focus_at != NONE:
		scroll = clampf(tops[focus_at] - view * 0.45, 0.0, maxf(at_y - view, 0.0))
	var focus_rect := Rect2()
	for at in entries.size():
		var top: float = y + tops[at] - scroll
		var entry: Dictionary = entries[at]
		var height: float = (label + 5.0) if entry.has("header") else row_height
		if top < y - 0.5 or top + height > y + view + 0.5:
			continue
		if entry.has("header"):
			_header(String(entry["header"]), x, top + 2.0, width)
			continue
		var row := Rect2(x, top, width, row_height)
		if at == focus_at:
			focus_rect = row
		_inventory_row(row, entry, at == focus_at)
	if scroll > 0.0:
		_op("arrow", {"at": Vector2(x + width - 6.0, y - 3.0), "up": true, "color": HudArt.TEXT_DIM})
	if scroll < at_y - view - 0.5:
		_op("arrow", {"at": Vector2(x + width - 6.0, bar_y - 4.0), "up": false, "color": HudArt.TEXT_DIM})
	_action_line([ActionRowScript.entry(&"page_prev"), ActionRowScript.entry(&"page_next", "Tabs"), ActionRowScript.entry(&"staff_4"), ActionRowScript.entry(&"staff_2", "Bags")], Vector2(x, bar_y))
	if focus_at == NONE:
		return false
	var picked: Dictionary = entries[focus_at]
	var compared: int = NONE
	if int(picked["number"]) != NONE and int(picked["hand"]) == NONE:
		compared = model.card_data.default_hand(index, model.card_data.subject_of_staff(index, int(picked["number"])))
	var data: Dictionary = model.popover_of_row(picked, compared)
	if StringName(picked["bag"]) == &"relics" and int(picked.get("worn", 0)) == 0:
		data["note"] = model.card_data.relic_words(index)
	var actions: Array[Dictionary] = []
	if ModelScript.Rows.can_drop(picked):
		actions.append(ActionRowScript.entry(&"accept", DROP_VERB))
	actions.append(ActionRowScript.entry(&"back", "Back"))
	data["actions"] = actions
	_popover.fit_width(PopoverScript.MAX_WIDTH if not _compact else floorf(size.x * 0.55))
	_popover.show_popover(data, focus_rect, room)
	return true


## An Inventory row (C): icon, name, its hand's glyph or WORN, its count.
func _inventory_row(row: Rect2, entry: Dictionary, lit: bool) -> void:
	var icon_size: float = _list_icon()
	var body: float = _line(UiText.Role.BODY)
	var label: float = _line(UiText.Role.LABEL)
	if lit:
		_accent(row)
	var box := Rect2(row.position + Vector2(4.0, floorf((row.size.y - icon_size) * 0.5)), Vector2(icon_size, icon_size))
	_rect(box, CELL_FILL)
	if entry.get("head") != null:
		_staff_head(entry["head"] as Texture2D, box)
	else:
		_tex(entry.get("icon") as Texture2D, box.grow(-1.0))
	var right: float = row.end.x - 4.0
	var label_y: float = row.position.y + floorf((row.size.y - label) * 0.5)
	if int(entry["count"]) > 1:
		var count: String = "x%d" % int(entry["count"])
		right -= _width_of(count, UiText.Role.LABEL)
		_text(Vector2(right, label_y), count, UiText.Role.LABEL, HudArt.TEXT_MUTED)
		right -= 4.0
	if int(entry["hand"]) != NONE:
		_glyph(HAND_ACTIONS[int(entry["hand"])], Vector2(right - 16.0, row.position.y + floorf((row.size.y - ActionGlyphScript.GLYPH_HEIGHT) * 0.5)))
		right -= 20.0
	elif int(entry.get("worn", 0)) > 0:
		right -= _width_of("WORN", UiText.Role.LABEL)
		_text(Vector2(right, label_y), "WORN", UiText.Role.LABEL, HudArt.GOLD)
		right -= 4.0
	var name_x: float = box.end.x + 4.0
	_text(Vector2(name_x, row.position.y + floorf((row.size.y - body) * 0.5)), _fit(String(entry["name"]), right - name_x, UiText.Role.BODY), UiText.Role.BODY, HudArt.TEXT)

extends Control
## One seat's developer menu (the owner, 2026-12-09: "a developer menu that I can use to give myself
## items, staffs and every other thing. And spawn enemies bosses"). Opened by the hidden combo
## (`dev_combo.gd`, `dev_menus.gd`) in the seat's own room (the whole view with one player, else its
## quarter, as the Select menu), it captures the seat's input like any menu (`core/ui_focus`), pauses
## nothing and answers only its owner.
##
## - **The column** (the left): the tab row (`MenuTabs`: Give and Spawn, LB / RB anywhere, A on the
##   row), then a row a section (`dev_rows.gd`). Up and down move; A or right enters the section.
## - **The list** (the right): the section's rows, each its icon (a staff its head), its name in its
##   tier's colour and its tier's word (or BOSS, MINI BOSS). Up and down pick; A sends the row's
##   command (`dev_give_requested`, `dev_spawn_requested`; the simulation does the rest at the next
##   tick's start, on every machine); in Cards X steps the level the cards are given at (their pips and
##   tiers follow); left or B goes back to the column.
##
## B in the column and Start close it. It never touches the simulation: it sends commands, and says
## what it sent ("Sent: Fireball") in its note. The flat look ("Rail", the Inventory's): a glass card
## in the seat's colour with its corner mark, hairlines, the thin face's roles (`UiText`, following the
## Text size), the shared action row. Smooth: it fades in and out, the focus ring slides and eases in,
## a section's list fades in.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const MenuTabsScript := preload("res://hud/widgets/menu_tabs.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const LevelPips := preload("res://hud/widgets/level_pips.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const Rows := preload("res://hud/menus/dev/dev_rows.gd")

const TAB_ROW: int = 0
const HEADER: String = "DEVELOPER"
const EMPTY: String = "Nothing here"
const GIVE_VERB: String = "Give"
const SPAWN_VERB: String = "Spawn"
const LEVEL_VERB: String = "Level %d"
const OPEN_VERB: String = "Open"
const BACK_VERB: String = "Back"
const CLOSE_VERB: String = "Close"
const SENT: String = "Sent: %s"

const HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.11)
const ROW_FILL: Color = HudArt.SEGMENT_CHOSEN
const CELL_FILL: Color = Color(1.0, 1.0, 1.0, 0.05)

const FADE_SECONDS: float = 0.1
const LIST_FADE_SECONDS: float = 0.12
const NOTE_SECONDS: float = 1.4
const RING_FOLLOW: float = 0.45
const COMPACT_BELOW: float = 420.0
const MOST_ROWS: int = 16

## The seat 0-3. Set before adding the node to the tree.
@export var index: int = 0
## The registry its rows are found in (the HUD's; tests give their own).
var registry: RegistryScript = null

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
var _input: InputManagerScript = null
var _spells: SpellsScript = null

var _open: bool = false
var _shown: float = 0.0
var _tab: int = Rows.GIVE
var _sections: Array[StringName] = []
## The column's focused row (TAB_ROW, or 1 + a section's place), the list's rows, pick and scroll.
var _row: int = 1
var _in_list: bool = false
var _rows: Array[Dictionary] = []
var _pick: int = 0
var _scroll: int = 0
var _rows_of: String = ""
## The level the cards are given at.
var _level: int = CardLevels.FIRST
var _list_alpha: float = 1.0
var _ring: Rect2 = Rect2()
var _ring_to: Rect2 = Rect2()
var _ring_strength: float = 0.0
var _note: String = ""
var _note_left: float = 0.0
var _dirty: bool = true
## Rows made, by tab, section and level (the registry's content never changes while it runs).
var _made: Dictionary = {}

# --- Laid out (`_lay_out`) ----------------------------------------------------------------
var _compact: bool = false
var _glass: Rect2 = Rect2()
var _section_rows: Array[Rect2] = []
var _header_at: Vector2 = Vector2.ZERO
var _column_width: float = 0.0
var _pane: Rect2 = Rect2()
var _list_top: float = 0.0
var _list_row: float = 0.0
var _list_max: int = 1
var _hints_y: float = 0.0
var _icon: float = 14.0
var _label_line: float = 0.0
var _body_line: float = 0.0

# --- Words made as they change (`_make_texts`) --------------------------------------------
var _section_words: PackedStringArray = PackedStringArray()
var _pane_title: String = ""
var _row_names: PackedStringArray = PackedStringArray()
var _row_rights: PackedStringArray = PackedStringArray()
var _row_pip_x: PackedFloat32Array = PackedFloat32Array()

var _tabs: MenuTabsScript = null
var _actions: ActionRowScript = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	set_process(false)


## Its parts made the first time it opens, never at the HUD's start.
func _build() -> void:
	if _tabs != null:
		return
	_tabs = MenuTabsScript.new()
	_tabs.name = "Tabs"
	add_child(_tabs)
	_tabs.set_tabs(Rows.TABS)
	_tabs.select(_tab)
	_tabs.snap()
	_tabs.bind(_input)
	_tabs.show_for(index)
	_actions = ActionRowScript.new()
	_actions.name = "Actions"
	add_child(_actions)
	_actions.bind(_input)


## Connect to the event bus, the focus service, the spell runtime (cards' names, icons, tiers) and the
## input manager (once, by `dev_menus.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript, spells: SpellsScript, input: InputManagerScript) -> void:
	_events = events
	_ui_focus = ui_focus
	_spells = spells
	_input = input
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.alternate.connect(_on_alternate)
		_ui_focus.paged.connect(_on_paged)


# --- Opening and closing ----------------------------------------------------------------

func is_open() -> bool:
	return _open


## Open it for its owner (closing any other panel of theirs), the focus on the first section. False
## when the owner has no device.
func open_menu() -> bool:
	if _open or _ui_focus == null:
		return false
	_build()
	_ui_focus.close(index)
	visible = true
	var controls: Array[Control] = [self]
	if not _ui_focus.open(index, controls):
		visible = false
		return false
	_ui_focus.set_navigator(index, _navigate)
	_open = true
	_sections = Rows.sections(_tab)
	_row = 1
	_in_list = false
	_pick = 0
	_scroll = 0
	_rows_of = ""
	_note = ""
	_note_left = 0.0
	_ring_strength = 0.0
	_refill()
	_ring = _ring_to
	set_process(true)
	return true


func close_menu() -> bool:
	if not _open or _ui_focus == null:
		return false
	return _ui_focus.close(index)


## Lay it out over `room` (its parent's pixels) from now on.
func move_room(room: Rect2) -> void:
	if Rect2(position, size) == room:
		return
	position = room.position
	size = room.size
	if _open:
		_refill()
		_ring = _ring_to


# --- What tests and screenshots read ------------------------------------------------------

func tab() -> int:
	return _tab


func sections() -> Array[StringName]:
	return _sections.duplicate()


func focused_section() -> StringName:
	return _sections[_row - 1] if _row >= 1 and _row - 1 < _sections.size() else &""


func in_list() -> bool:
	return _in_list


func rows() -> Array[Dictionary]:
	return _rows.duplicate()


func picked() -> Dictionary:
	return _rows[_pick] if _in_list and _pick >= 0 and _pick < _rows.size() else {}


func level() -> int:
	return _level


func note_text() -> String:
	return _note if _note_left > 0.0 else ""


func action_words() -> String:
	return _actions.words() if _actions != null else ""


func is_moving() -> bool:
	if _tabs == null:
		return false
	return _shown != (1.0 if _open else 0.0) or _ring != _ring_to or _ring_strength != (1.0 if _open else 0.0) or _list_alpha < 1.0 or _tabs.is_sliding()


# --- Steps --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	step(delta)


## Move the eases on. Called every frame while open or fading; tests call it.
func step(delta: float) -> void:
	if _tabs == null:
		return
	if _open and _note_left > 0.0:
		_note_left -= delta
		if _note_left <= 0.0:
			queue_redraw()
	var shown: float = move_toward(_shown, 1.0 if _open else 0.0, delta / FADE_SECONDS)
	if shown != _shown:
		_shown = shown
		modulate = Color(1.0, 1.0, 1.0, _shown)
	var strength: float = HudArt.focus_ease(_ring_strength, _open, delta)
	if strength != _ring_strength:
		_ring_strength = strength
		queue_redraw()
	if _ring != _ring_to:
		var keep: float = pow(1.0 - RING_FOLLOW, delta * 60.0)
		var at: Vector2 = _ring_to.position + (_ring.position - _ring_to.position) * keep
		var end: Vector2 = _ring_to.end + (_ring.end - _ring_to.end) * keep
		_ring = Rect2(at, end - at)
		if _ring.position.distance_to(_ring_to.position) < 0.25 and _ring.end.distance_to(_ring_to.end) < 0.25:
			_ring = _ring_to
		queue_redraw()
	if _list_alpha < 1.0:
		_list_alpha = minf(1.0, _list_alpha + delta / LIST_FADE_SECONDS)
		queue_redraw()
	if _actions.is_moving():
		_actions.step()
	if _dirty:
		_dirty = false
		queue_redraw()
	if not _open and _shown <= 0.0:
		visible = false
		set_process(false)


# --- Moving and sending ---------------------------------------------------------------------

func _navigate(_control: Control, direction: Vector2i) -> Control:
	move(direction)
	return self


## Move the focus `direction`: up and down the column or the list; right (or A) into the list, left
## back out.
func move(direction: Vector2i) -> void:
	if not _open:
		return
	if _in_list:
		if direction.y != 0 and not _rows.is_empty():
			var next: int = clampi(_pick + direction.y, 0, _rows.size() - 1)
			if next != _pick:
				_pick = next
				_keep_pick_shown()
				_rumble()
				_after_focus()
		elif direction.x < 0:
			back()
		return
	if direction.y != 0:
		var next_row: int = clampi(_row + direction.y, TAB_ROW, _sections.size())
		if next_row != _row:
			_row = next_row
			_pick = 0
			_scroll = 0
			_rumble()
			_after_focus()
	elif direction.x > 0 and _row != TAB_ROW:
		accept()


## A: on the tab row, the other tab; on a section, into its list; in the list, the row's command.
func accept() -> void:
	if not _open:
		return
	if _row == TAB_ROW:
		show_tab(Rows.SPAWN if _tab == Rows.GIVE else Rows.GIVE)
		return
	if not _in_list:
		if _rows.is_empty():
			_say(EMPTY, true)
			return
		UiSounds.send(_events, UiSounds.CHOOSE)
		_in_list = true
		_pick = clampi(_pick, 0, _rows.size() - 1)
		_keep_pick_shown()
		_after_focus()
		return
	send_picked()


## Send the picked row's command (nothing outside the list).
func send_picked() -> void:
	var row: Dictionary = picked()
	if row.is_empty() or _events == null:
		return
	if _tab == Rows.SPAWN:
		_events.dev_spawn_requested.emit(index, Rows.spawn_of(row))
	else:
		var give: Dictionary = Rows.give_of(row)
		_events.dev_give_requested.emit(index, StringName(give["kind"]), StringName(give["id"]), int(give["level"]))
	UiSounds.send(_events, UiSounds.CHOOSE)
	_say(SENT % String(row["name"]), false)


## B: out of the list, or (in the column) closed.
func back() -> void:
	if not _open:
		return
	if _in_list:
		_in_list = false
		_after_focus()
	else:
		close_menu()


## X in Cards: the next level the cards are given at (after the top, the first again).
func step_level() -> void:
	if not _open or focused_section() != ItemKinds.bag_of(ItemKinds.CARD) or _tab != Rows.GIVE:
		return
	_level = CardLevels.FIRST if _level >= CardLevels.TOP else _level + 1
	UiSounds.send(_events, UiSounds.CHOOSE)
	_after_focus()


## Show tab `tab` (Rows.GIVE, Rows.SPAWN), the focus on its tab row.
func show_tab(tab: int) -> void:
	if not _open or tab == _tab or tab < 0 or tab >= Rows.TABS.size():
		return
	_tab = tab
	_tabs.select(tab)
	_sections = Rows.sections(tab)
	_row = TAB_ROW
	_in_list = false
	_pick = 0
	_scroll = 0
	UiSounds.send(_events, UiSounds.CHOOSE)
	_refill()


func _say(words: String, refused: bool) -> void:
	_note = words
	_note_left = NOTE_SECONDS
	if refused:
		UiSounds.send(_events, UiSounds.DENY)
	_changed()


func _rumble() -> void:
	UiHaptics.pulse(_input, index, UiHaptics.POINT)


func _keep_pick_shown() -> void:
	if _pick < _scroll:
		_scroll = _pick
	elif _pick >= _scroll + _list_max:
		_scroll = _pick - _list_max + 1
	_scroll = clampi(_scroll, 0, maxi(_rows.size() - _list_max, 0))


func _changed() -> void:
	_dirty = true
	if not is_processing() and visible:
		set_process(true)


# --- What it hears ----------------------------------------------------------------------

func _on_closed(player: int) -> void:
	if player != index or not _open:
		return
	_open = false
	_in_list = false
	_changed()


func _on_activated(player: int, _control: Control) -> void:
	if player == index:
		accept()


func _on_cancelled(player: int) -> void:
	if player == index:
		back()


func _on_alternate(player: int, _control: Control) -> void:
	if player == index:
		step_level()


func _on_paged(player: int, way: int) -> void:
	if player == index and _open:
		show_tab(clampi(_tab + way, 0, Rows.TABS.size() - 1))


func _refill() -> void:
	if not _open:
		return
	_lay_out()
	_after_focus()


## The rows of a tab's section at a level, made once.
func _rows_for(section: StringName) -> Array[Dictionary]:
	var key: String = "%d/%s/%d" % [_tab, section, _level]
	if not _made.has(key):
		_made[key] = Rows.rows(_tab, section, registry, _spells, _level)
	var out: Array[Dictionary] = []
	out.assign(_made[key])
	return out


## The focus moved or the level changed: the list's rows (the pick kept on the same row), the ring
## and the words follow.
func _after_focus() -> void:
	var section: StringName = focused_section()
	var of: String = "%d/%s" % [_tab, section]
	var kept: String = Rows.key_of(_rows[_pick]) if of == _rows_of and _pick >= 0 and _pick < _rows.size() else ""
	if of != _rows_of:
		_list_alpha = 0.0
		_rows_of = of
	_rows = _rows_for(section) if section != &"" else ([] as Array[Dictionary])
	if kept != "":
		for at in _rows.size():
			if Rows.key_of(_rows[at]) == kept:
				_pick = at
				break
	_pick = clampi(_pick, 0, maxi(_rows.size() - 1, 0))
	if _in_list and _rows.is_empty():
		_in_list = false
	_keep_pick_shown()
	_ring_to = _focus_rect()
	_make_texts()
	_changed()


func _focus_rect() -> Rect2:
	if _in_list:
		return list_row_rect(_pick - _scroll)
	if _row == TAB_ROW:
		return Rect2(_tabs.position, _tabs.size)
	return _section_rows[_row - 1] if _row - 1 < _section_rows.size() else Rect2()


func list_row_rect(at: int) -> Rect2:
	return Rect2(_pane.position.x, _list_top + _list_row * at, _pane.size.x, _list_row)


# --- Layout ---------------------------------------------------------------------------------

func _font() -> Font:
	return UiText.font()


func _line(role: UiText.Role) -> float:
	return ceilf(_font().get_height(UiText.size_of(role)))


func _width_of(text: String, role: UiText.Role) -> float:
	return ceilf(_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x)


func _lay_out() -> void:
	_compact = size.x < COMPACT_BELOW
	var margin: float = 2.0 if _compact else 10.0
	var pad: float = 5.0 if _compact else 8.0
	var gap: float = 6.0 if _compact else 12.0
	_icon = 10.0 if _compact else 14.0
	_glass = Rect2(Vector2(margin, margin), size - Vector2(margin, margin) * 2.0).abs()
	var inner: Rect2 = _glass.grow(-pad)
	var label: float = _line(UiText.Role.LABEL)
	var body: float = _line(UiText.Role.BODY)
	_column_width = floorf(inner.size.x * (0.34 if _compact else 0.26))
	_tabs.measure()
	var tab_height: float = _tabs.custom_minimum_size.y
	_tabs.position = Vector2(inner.position.x + 8.0, inner.position.y)
	_tabs.size = Vector2(maxf(_column_width - 8.0, _tabs.custom_minimum_size.x), tab_height)
	_hints_y = inner.end.y - ActionRowScript.height()
	_actions.position = Vector2(inner.position.x, _hints_y)
	var y: float = inner.position.y + tab_height + 4.0
	_header_at = Vector2(inner.position.x, y)
	y += label + 3.0
	_section_rows.clear()
	var section_row: float = body + 4.0
	for _section in _sections:
		_section_rows.append(Rect2(inner.position.x, y, _column_width, section_row))
		y += section_row + 1.0
	var pane_left: float = maxf(inner.position.x + _column_width + gap, _tabs.position.x + _tabs.size.x + gap)
	_pane = Rect2(pane_left, inner.position.y + tab_height + 4.0, inner.end.x - pane_left, 0.0)
	_pane.size.y = _hints_y - 3.0 - _pane.position.y
	_list_top = _pane.position.y + label + 3.0
	_list_row = maxf(_icon, body) + 4.0
	_list_max = clampi(int(floorf((_hints_y - 3.0 - _list_top) / _list_row)), 1, MOST_ROWS)
	_label_line = label
	_body_line = body


func _make_texts() -> void:
	_section_words.resize(_sections.size())
	for at in _sections.size():
		_section_words[at] = Rows.word_of(_sections[at])
	var section: StringName = focused_section()
	_pane_title = Rows.word_of(section).to_upper() if section != &"" else ""
	if section == ItemKinds.bag_of(ItemKinds.CARD) and _tab == Rows.GIVE:
		_pane_title += "  LEVEL %d" % _level
	_row_names.resize(_rows.size())
	_row_rights.resize(_rows.size())
	_row_pip_x.resize(_rows.size())
	var right_room: float = _width_of("VERY RARE", UiText.Role.LABEL) + 8.0
	for at in _rows.size():
		var row: Dictionary = _rows[at]
		var pips: float = 4.0 * float(int(row["level"]) - 1) if StringName(row["kind"]) == ItemKinds.CARD else 0.0
		_row_names[at] = _fit(String(row["name"]), _pane.size.x - _icon - 12.0 - right_room - pips, UiText.Role.BODY)
		_row_pip_x[at] = _icon + 8.0 + _width_of(_row_names[at], UiText.Role.BODY) + 3.0
		var tag: String = String(row["tag"])
		_row_rights[at] = tag if tag != "" or _tab == Rows.SPAWN else LootTier.name_of(int(row["tier"])).to_upper()
	_show_actions()


func _show_actions() -> void:
	var entries: Array[Dictionary] = []
	if _row == TAB_ROW:
		entries.append(ActionRowScript.entry(&"accept", Rows.TABS[Rows.SPAWN if _tab == Rows.GIVE else Rows.GIVE]))
		entries.append(ActionRowScript.entry(&"back", CLOSE_VERB))
	elif _in_list:
		entries.append(ActionRowScript.entry(&"accept", SPAWN_VERB if _tab == Rows.SPAWN else GIVE_VERB))
		if _tab == Rows.GIVE and focused_section() == ItemKinds.bag_of(ItemKinds.CARD):
			entries.append(ActionRowScript.entry(&"alternate", LEVEL_VERB % (CardLevels.FIRST if _level >= CardLevels.TOP else _level + 1)))
		entries.append(ActionRowScript.entry(&"back", BACK_VERB))
	else:
		if not _rows.is_empty():
			entries.append(ActionRowScript.entry(&"accept", OPEN_VERB))
		entries.append(ActionRowScript.entry(&"back", CLOSE_VERB))
	_actions.show_entries(index, entries)


func _fit(text: String, width: float, role: UiText.Role) -> String:
	if _width_of(text, role) <= width:
		return text
	var cut: String = text
	while cut.length() > 1 and _width_of(cut + "…", role) > width:
		cut = cut.left(cut.length() - 1)
	return cut + "…"


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_inside_tree() and _open:
		_refill()
		_ring = _ring_to


# --- Drawing ----------------------------------------------------------------------------

func _draw() -> void:
	if not _open and _shown <= 0.0:
		return
	var ramp: PackedColorArray = HudArt.player_ramp(index)
	var font: Font = _font()
	var label_size: int = UiText.size_of(UiText.Role.LABEL)
	var body_size: int = UiText.size_of(UiText.Role.BODY)
	var label: float = _label_line
	var body: float = _body_line
	var shown: int = mini(_rows.size() - _scroll, _list_max)
	var fade := Color(1.0, 1.0, 1.0, _list_alpha)
	# Shapes.
	HudArt.glass(self, _glass, HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, _glass.position + Vector2(3.0, 4.0), Vector2(1.0, 1.0), index, ramp[HudArt.LIGHT])
	HudArt.hairline(self, _header_at + Vector2(0.0, label + 1.0), _column_width, HAIRLINE)
	HudArt.hairline(self, Vector2(_pane.position.x, _list_top - 2.0), _pane.size.x, HAIRLINE)
	if _row >= 1 and _row - 1 < _section_rows.size():
		var focused: Rect2 = _section_rows[_row - 1]
		draw_rect(focused, ROW_FILL)
		HudArt.accent_bar(self, focused.position, focused.size.y, HudArt.GOLD, true)
	for row in shown:
		var at: int = _scroll + row
		var rect: Rect2 = list_row_rect(row)
		if _in_list and at == _pick:
			draw_rect(rect, ROW_FILL * fade)
			HudArt.accent_bar(self, rect.position, rect.size.y, HudArt.GOLD * fade, true)
		if _rows[at]["icon"] != null or _rows[at]["head"] != null:
			draw_rect(_icon_rect(rect), CELL_FILL * fade)
		if StringName(_rows[at]["kind"]) == ItemKinds.CARD:
			LevelPips.draw(self, Vector2(rect.position.x + _row_pip_x[at], rect.position.y + floorf((rect.size.y - 3.0) * 0.5)), int(_rows[at]["level"]))
	HudArt.focus_ring(self, _ring, _ring_strength)
	# Icons.
	for row in shown:
		var at: int = _scroll + row
		var icon_rect: Rect2 = _icon_rect(list_row_rect(row))
		var head: Texture2D = _rows[at]["head"] as Texture2D
		var icon: Texture2D = _rows[at]["icon"] as Texture2D
		if head != null:
			StaffHeadScript.draw(self, head, icon_rect, index)
		elif icon != null:
			draw_texture_rect(icon, icon_rect.grow(-1.0), false, fade)
	# Text.
	draw_string(font, _header_at + Vector2(0.0, font.get_ascent(label_size)), HEADER, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	for at in _section_rows.size():
		var rect: Rect2 = _section_rows[at]
		var baseline: float = rect.position.y + floorf((rect.size.y - body) * 0.5) + font.get_ascent(body_size)
		draw_string(font, Vector2(rect.position.x + 5.0, baseline), _section_words[at], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT if at == _row - 1 else HudArt.TEXT_MUTED)
	draw_string(font, _pane.position + Vector2(0.0, font.get_ascent(label_size)), _pane_title, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	if _rows.is_empty() and focused_section() != &"":
		draw_string(font, Vector2(_pane.position.x, _list_top + font.get_ascent(body_size) + 2.0), EMPTY, HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT_DIM * fade)
	for row in shown:
		var at: int = _scroll + row
		var rect: Rect2 = list_row_rect(row)
		var tier: int = int(_rows[at]["tier"])
		var colour: Color = LootTier.colour_of(tier) if tier > LootTier.COMMON else HudArt.TEXT
		var baseline: float = rect.position.y + floorf((rect.size.y - body) * 0.5) + font.get_ascent(body_size)
		draw_string(font, Vector2(rect.position.x + _icon + 8.0, baseline), _row_names[at], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, colour * fade)
		if _row_rights[at] != "":
			var label_base: float = rect.position.y + floorf((rect.size.y - label) * 0.5) + font.get_ascent(label_size)
			var tag_colour: Color = HudArt.GOLD if String(_rows[at]["tag"]) != "" else (colour if tier > LootTier.COMMON else HudArt.TEXT_MUTED)
			draw_string(font, Vector2(rect.position.x, label_base), _row_rights[at], HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 4.0, label_size, tag_colour * fade)
	if note_text() != "":
		draw_string(font, Vector2(_pane.position.x, _hints_y + floorf((ActionRowScript.height() - body) * 0.5) + font.get_ascent(body_size)), _note, HORIZONTAL_ALIGNMENT_RIGHT, _pane.size.x, body_size, HudArt.GOLD)


func _icon_rect(row: Rect2) -> Rect2:
	return Rect2(row.position + Vector2(4.0, floorf((row.size.y - _icon) * 0.5)), Vector2(_icon, _icon))

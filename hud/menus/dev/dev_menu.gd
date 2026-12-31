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
##   tier's colour and its tier's word (or BOSS, MINI BOSS). Up and down pick (a held press repeats
##   and stops at the ends, a fresh one goes round; LT / RT page a screen; a slim cue beside a long list
##   shows where the window is: `list_window.gd`); A sends the row's
##   command (`dev_give_requested`, `dev_spawn_requested`; the simulation does the rest at the next
##   tick's start, on every machine); in Cards X steps the level the cards are given at (their pips and
##   tiers follow); left or B goes back to the column. **Tools** (the third tab) lists the developer's
##   readouts; A switches the performance overlay on or off (`perf_overlay.gd`, found by its group);
##   and the runs on trial: A sends `dev_run_requested` and closes the menu.
##
## **Sounds** (the fourth tab; the owner, 2026-12-26): every sound of the game, listed and played by Feel, which is asked
## as the tab is opened (`sounds_requested`, `sound_desk.gd`). A plays the row's sound, or stops the one that goes on; X
## steps how many of a hall's candles are lit, for the music that follows them (the line over the list shows it). Leaving
## the tab or the menu lets go: the game has its own music again.
##
## **The mouse** (the keyboard's seat alone): a click on a tab or a section opens it, one on a row of the list picks it and
## does what A does, pointing at a row picks it, the wheel moves the pick, and a click or a drag on the candles' line sets it.
##
## It remembers, per seat until the run ends (the owner, 2026-12-16): the tab, the section of each
## tab, and the row picked in each section.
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
const ListWindow := preload("res://hud/widgets/list_window.gd")
const PerfOverlayScript := preload("res://hud/menus/dev/perf_overlay.gd")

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
const TOGGLE_VERB: String = "Switch"
const START_VERB: String = "Start"
const SHOW_VERB: String = "Show"
const SWITCHED: String = "%s: %s"
const NOT_HERE: String = "Not available here"
const MEASURING: String = "Measuring: close this, stand still"
const COPIED: String = "Copied: paste it (or press F7)"
const PLAY_VERB: String = "Play"
const STOP_VERB: String = "Stop"
const CANDLES_VERB: String = "Candles %d%%"
const CANDLES: String = "CANDLES LIT %d%%"
## How much X lights, and the candles' line's size.
const CANDLES_STEP: float = 0.25
const CANDLES_LINE: Vector2 = Vector2(56.0, 4.0)
const CANDLES_TROUGH: Color = Color(1.0, 1.0, 1.0, 0.2)
const NOT_YET: String = "Still measuring: copy in a moment"

const HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.11)
const ROW_FILL: Color = HudArt.SEGMENT_CHOSEN
const CELL_FILL: Color = Color(1.0, 1.0, 1.0, 0.05)

const FADE_SECONDS: float = 0.1
const LIST_FADE_SECONDS: float = 0.12
const NOTE_SECONDS: float = 1.4
const RING_FOLLOW: float = 0.45
const COMPACT_BELOW: float = 420.0
const MOST_ROWS: int = 16
## Pixels a row's right-hand word keeps clear of the scroll cue.
const CUE_ROOM: float = 6.0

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
## The list's window (focus, scroll, cue); its focused row is the pick.
var _win: ListWindow = ListWindow.new()
var _rows_of: String = ""
## What it remembers until the run ends: by "tab/section", the row key picked; by tab, the section row.
var _picks: Dictionary = {}
var _section_of_tab: Dictionary = {}
## The level the cards are given at.
var _level: int = CardLevels.FIRST
## The sounds Feel listed, the one that goes on, and the share of the candles lit.
var _sounds: Array[Dictionary] = []
var _trying: StringName = &""
var _candles: float = 1.0
## The mouse drags the candles' line.
var _drags: bool = false
## The sounds were asked for, and are to be let go.
var _asked: bool = false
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
## The list's rows drawn clipped to its window (they scroll under it), and the focus ring over all.
var _list_layer: Control = null
var _ring_layer: Control = null


func _ready() -> void:
	# The cheat code's pad code counts only while a seat's menu is open (`widgets/cheat_code.gd`, its GROUP).
	add_to_group(&"dev_menu")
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
	_list_layer = Control.new()
	_list_layer.name = "List"
	_list_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_layer.clip_contents = true
	_list_layer.draw.connect(_draw_list)
	add_child(_list_layer)
	_ring_layer = Control.new()
	_ring_layer.name = "Ring"
	_ring_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_layer.draw.connect(_draw_ring)
	add_child(_ring_layer)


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
		_ui_focus.jumped.connect(_on_jumped)
	if _events != null:
		# A simulation event: a view hears it after the tick's steps (core/sim/view_later.gd).
		ViewLater.hear(_events.run_ended, _on_run_ended)
		ViewLater.hear(_events.sounds_listed, _on_sounds_listed)
		ViewLater.hear(_events.sound_light_requested, _on_light)
		ViewLater.hear(_events.sound_tried, _on_sound_tried)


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
	_row = clampi(int(_section_of_tab.get(_tab, 1)), 1, maxi(_sections.size(), 1))
	_in_list = false
	_rows_of = ""
	_note = ""
	_note_left = 0.0
	_ring_strength = 0.0
	_refill()
	_ring = _ring_to
	set_process(true)
	_ask_sounds()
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
	var at: int = _win.focus()
	return _rows[at] if _in_list and at >= 0 and at < _rows.size() else {}


## The list's window (tests and the screenshot read its focus and scroll).
func window() -> ListWindow:
	return _win


func level() -> int:
	return _level


## The share of the candles lit, for the Sounds.
func candles() -> float:
	return _candles


func note_text() -> String:
	return _note if _note_left > 0.0 else ""


func action_words() -> String:
	return _actions.words() if _actions != null else ""


func is_moving() -> bool:
	if _tabs == null:
		return false
	return _shown != (1.0 if _open else 0.0) or _ring != _ring_to or _ring_strength != (1.0 if _open else 0.0) or _list_alpha < 1.0 or _tabs.is_sliding() or _win.moving()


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
	if _win.moving():
		_win.step(delta)
		queue_redraw()
	if _open and _tab == Rows.TOOLS and not _rows.is_empty() and StringName(_rows[0]["kind"]) == Rows.TOOL and String(_rows[0]["tag"]) != (Rows.ON_TAG if _perf_is_on() else Rows.OFF_TAG):
		# Switched by its own key meanwhile.
		_after_focus()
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
	move(direction, not _ui_focus.is_repeating(index))
	return self


## Move the focus `direction` (one way a step: the stepper never gives a diagonal): up and down the
## column or the list; right (or A) into the list, left back out. With `wrap` (a fresh press, never a
## held repeat) a move past an end goes round to the other.
func move(direction: Vector2i, wrap: bool = false) -> void:
	if not _open:
		return
	if _in_list:
		if direction.y != 0 and not _rows.is_empty():
			var before: int = _win.focus()
			_win.step_by(direction.y, wrap)
			_picked_moved(before)
		elif direction.x < 0:
			back()
		return
	if direction.y != 0:
		var next_row: int = _row + direction.y
		var last: int = _sections.size()
		if next_row > last:
			next_row = TAB_ROW if wrap else last
		elif next_row < TAB_ROW:
			next_row = last if wrap else TAB_ROW
		elif _row == TAB_ROW and direction.y > 0:
			next_row = clampi(int(_section_of_tab.get(_tab, 1)), 1, maxi(last, 1))
		if next_row != _row:
			_row = next_row
			_rumble()
			_after_focus()
	elif direction.x > 0 and _row != TAB_ROW:
		accept()


## LT / RT: a screen on or back in the list (a fresh press, so past an end it goes round).
func page(way: int) -> void:
	if not _open or not _in_list or _rows.is_empty():
		return
	var before: int = _win.focus()
	_win.page(way, true)
	_picked_moved(before)


func _picked_moved(before: int) -> void:
	if _win.focus() != before:
		_rumble()
		_after_focus()


## A: on the tab row, the other tab; on a section, into its list; in the list, the row's command.
func accept() -> void:
	if not _open:
		return
	if _row == TAB_ROW:
		show_tab(_next_tab())
		return
	if not _in_list:
		if _rows.is_empty():
			_say(EMPTY, true)
			return
		UiSounds.send(_events, UiSounds.CHOOSE)
		_in_list = true
		_after_focus()
		return
	send_picked()


## Send the picked row's command (nothing outside the list).
func send_picked() -> void:
	var row: Dictionary = picked()
	if row.is_empty() or _events == null:
		return
	if StringName(row["kind"]) == Rows.TRIAL:
		_events.dev_run_requested.emit(index, StringName(row["id"]))
		UiSounds.send(_events, UiSounds.CHOOSE)
		# The party leaves: the menu goes with the hub.
		close_menu()
		return
	if StringName(row["kind"]) == Rows.JOURNEY:
		var journey: Node = _journey()
		UiSounds.send(_events, UiSounds.CHOOSE)
		if journey != null and bool(journey.call(&"pick", StringName(row["id"]))):
			# It shows now, over everything.
			close_menu()
		else:
			_after_focus()
		return
	if _tab == Rows.TOOLS:
		_switch_tool(row)
		return
	if _tab == Rows.SOUNDS:
		# (No sound of the menu's own over it.)
		_events.sound_try_requested.emit(index, StringName(row["id"]))
		return
	if _tab == Rows.SPAWN:
		_events.dev_spawn_requested.emit(index, Rows.spawn_of(row))
	else:
		var give: Dictionary = Rows.give_of(row)
		_events.dev_give_requested.emit(index, StringName(give["kind"]), StringName(give["id"]), int(give["level"]))
	UiSounds.send(_events, UiSounds.CHOOSE)
	_say(SENT % String(row["name"]), false)


## A tool's row: switch its readout on or off, or measure for its report or copy it (the performance
## overlay, found by its group).
func _switch_tool(row: Dictionary) -> void:
	if StringName(row["id"]) == Rows.ROW_TOOL:
		TickRow.on = not TickRow.on
		UiSounds.send(_events, UiSounds.CHOOSE)
		_say(SWITCHED % [String(row["name"]), Rows.ON_TAG if TickRow.on else Rows.OFF_TAG], false)
		_after_focus()
		return
	var overlay: Node = _perf_overlay()
	if overlay == null:
		_say(NOT_HERE, true)
		return
	if StringName(row["id"]) == Rows.MEASURE_TOOL:
		overlay.call(&"measure")
		UiSounds.send(_events, UiSounds.CHOOSE)
		_say(MEASURING, false)
		_after_focus()
		return
	if StringName(row["id"]) == Rows.COPY_TOOL:
		var copied: bool = bool(overlay.call(&"copy_report"))
		UiSounds.send(_events, UiSounds.CHOOSE)
		_say(COPIED if copied else NOT_YET, false)
		_after_focus()
		return
	overlay.call(&"set_shown", not bool(overlay.get(&"shown")))
	UiSounds.send(_events, UiSounds.CHOOSE)
	_say(SWITCHED % [String(row["name"]), Rows.ON_TAG if bool(overlay.get(&"shown")) else Rows.OFF_TAG], false)
	_after_focus()


func _perf_overlay() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(PerfOverlayScript.GROUP)


## What tries the journey (`JourneyTry`), found by its group; null with none here.
func _journey() -> Node:
	return get_tree().get_first_node_in_group(JourneyTry.GROUP) if is_inside_tree() else null


func _next_tab() -> int:
	return (_tab + 1) % Rows.TABS.size()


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


## The sounds are asked for as their tab is seen, and let go as it is left.
func _ask_sounds() -> void:
	if _events == null:
		return
	if _open and _tab == Rows.SOUNDS:
		_events.sounds_requested.emit(index, UiSounds.all())
		_events.sound_light_requested.emit(_candles)
	elif _asked:
		_events.sound_try_requested.emit(index, &"")
	_asked = _open and _tab == Rows.SOUNDS


## X in Sounds: a quarter more of the candles lit (after all of them, none).
func step_candles() -> void:
	light_candles(0.0 if _candles >= 1.0 else _candles + CANDLES_STEP)


func light_candles(share: float) -> void:
	share = clampf(share, 0.0, 1.0)
	if not _open or _tab != Rows.SOUNDS or share == _candles:
		return
	_events.sound_light_requested.emit(share)


## Set here or in another seat's menu: every one shows the same.
func _on_light(share: float) -> void:
	_candles = share
	_sounds_changed()


func _on_sounds_listed(rows: Array[Dictionary]) -> void:
	_sounds = rows
	_sounds_changed()


func _on_sound_tried(id: StringName) -> void:
	_trying = id
	_sounds_changed()


func _sounds_changed() -> void:
	if _open and _tab == Rows.SOUNDS:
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
	UiSounds.send(_events, UiSounds.CHOOSE)
	_refill()
	_ask_sounds()


func _say(words: String, refused: bool) -> void:
	_note = words
	_note_left = NOTE_SECONDS
	if refused:
		UiSounds.send(_events, UiSounds.DENY)
	_changed()


func _rumble() -> void:
	UiHaptics.pulse(_input, index, UiHaptics.POINT)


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
	# The row picked stays picked for the next time (until the run ends).
	var key: String = _picked_key()
	if key != "" and _rows_of != "":
		_picks[_rows_of] = key
	_drags = false
	_ask_sounds()
	_changed()


func _on_activated(player: int, _control: Control) -> void:
	if player == index:
		accept()


func _on_cancelled(player: int) -> void:
	if player == index:
		back()


func _on_alternate(player: int, _control: Control) -> void:
	if player == index and _tab == Rows.SOUNDS:
		step_candles()
	elif player == index:
		step_level()


func _on_paged(player: int, way: int) -> void:
	if player == index and _open:
		show_tab(clampi(_tab + way, 0, Rows.TABS.size() - 1))


## (The mouse's buttons are LT and RT's actions too, and a click is the menu's own: `press_mouse`.)
func _on_jumped(player: int, way: int) -> void:
	if player == index and not _input.pressed_by_mouse(index, UIFocusScript.JUMP_NEXT if way > 0 else UIFocusScript.JUMP_PREV):
		page(way)


## The run is over: what it remembered goes (the owner, 2026-12-16: until the run ends).
func _on_run_ended(_victory: bool) -> void:
	forget()


## Forget the tab's sections and the rows picked.
func forget() -> void:
	_picks.clear()
	_section_of_tab.clear()


func _refill() -> void:
	if not _open:
		return
	_lay_out()
	_after_focus()


func _perf_is_on() -> bool:
	var overlay: Node = _perf_overlay()
	return overlay != null and bool(overlay.get(&"shown"))


## The rows of a tab's section at a level, made once.
func _rows_for(section: StringName) -> Array[Dictionary]:
	if _tab == Rows.TOOLS:
		# What a tool shows changes as it is switched (here or by its own key): made each time.
		var journey: Node = _journey() if section == Rows.JOURNEY_SECTION else null
		return Rows.rows(_tab, section, registry, _spells, _level, {Rows.PERF_TOOL: _perf_is_on(), Rows.JOURNEY_SECTION: journey.call(&"rows") if journey != null else []})
	if _tab == Rows.SOUNDS:
		return Rows.sound_rows(section, _sounds, _trying)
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
	var changed: bool = of != _rows_of
	var kept: String = _picked_key()
	if changed:
		# Leaving a list: the row picked there is kept for when it comes back.
		if kept != "" and _rows_of != "":
			_picks[_rows_of] = kept
		_list_alpha = 0.0
		_rows_of = of
		kept = String(_picks.get(of, ""))
	if _row != TAB_ROW:
		_section_of_tab[_tab] = _row
	_rows = _rows_for(section) if section != &"" else ([] as Array[Dictionary])
	_win.set_rows(_rows.size(), _list_max)
	var at: int = _index_of(kept)
	if at >= 0:
		_win.focus_to(at)
	elif changed:
		_win.focus_to(0)
	if changed:
		_win.snap()
	if _in_list and _rows.is_empty():
		_in_list = false
	_ring_to = _focus_rect()
	_make_texts()
	_changed()


## The key of the row picked now ("" when the list has none).
func _picked_key() -> String:
	var at: int = _win.focus()
	return Rows.key_of(_rows[at]) if at >= 0 and at < _rows.size() else ""


func _index_of(key: String) -> int:
	if key == "":
		return -1
	for at in _rows.size():
		if Rows.key_of(_rows[at]) == key:
			return at
	return -1


func _focus_rect() -> Rect2:
	if _in_list:
		return list_row_rect(_win.focus() - _win.top())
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
	_list_layer.position = Vector2(_pane.position.x, _list_top)
	_list_layer.size = Vector2(_pane.size.x, _list_row * float(_list_max))
	_ring_layer.position = Vector2.ZERO
	_ring_layer.size = size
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
	var right_room: float = _width_of("VERY RARE", UiText.Role.LABEL) + 8.0 + CUE_ROOM
	for at in _rows.size():
		var row: Dictionary = _rows[at]
		var pips: float = 4.0 * float(int(row["level"]) - 1) if StringName(row["kind"]) == ItemKinds.CARD else 0.0
		_row_names[at] = _fit(String(row["name"]), _pane.size.x - _icon - 12.0 - right_room - pips, UiText.Role.BODY)
		_row_pip_x[at] = _icon + 8.0 + _width_of(_row_names[at], UiText.Role.BODY) + 3.0
		var tag: String = String(row["tag"])
		_row_rights[at] = tag if tag != "" or _tab == Rows.SPAWN or _tab == Rows.SOUNDS else LootTier.name_of(int(row["tier"])).to_upper()
	_show_actions()


## What A does with a row of the list.
func _verb() -> String:
	if _tab == Rows.SOUNDS:
		return STOP_VERB if _trying != &"" and StringName(picked().get("id", &"")) == _trying else PLAY_VERB
	if _tab == Rows.TOOLS:
		if focused_section() == Rows.JOURNEY_SECTION:
			return SHOW_VERB if String(picked().get("tag", "")) == "" else TOGGLE_VERB
		return START_VERB if focused_section() == Rows.TRIALS_SECTION else TOGGLE_VERB
	return SPAWN_VERB if _tab == Rows.SPAWN else GIVE_VERB


func _show_actions() -> void:
	var entries: Array[Dictionary] = []
	if _row == TAB_ROW:
		entries.append(ActionRowScript.entry(&"accept", Rows.TABS[_next_tab()]))
		entries.append(ActionRowScript.entry(&"back", CLOSE_VERB))
	elif _in_list:
		entries.append(ActionRowScript.entry(&"accept", _verb()))
		if _tab == Rows.GIVE and focused_section() == ItemKinds.bag_of(ItemKinds.CARD):
			entries.append(ActionRowScript.entry(&"alternate", LEVEL_VERB % (CardLevels.FIRST if _level >= CardLevels.TOP else _level + 1)))
		if _tab == Rows.SOUNDS:
			entries.append(_candles_entry())
		entries.append(ActionRowScript.entry(&"back", BACK_VERB))
	else:
		if not _rows.is_empty():
			entries.append(ActionRowScript.entry(&"accept", OPEN_VERB))
		entries.append(ActionRowScript.entry(&"back", CLOSE_VERB))
	_actions.show_entries(index, entries)


## X's: what it lights next.
func _candles_entry() -> Dictionary:
	return ActionRowScript.entry(&"alternate", CANDLES_VERB % roundi((0.0 if _candles >= 1.0 else minf(_candles + CANDLES_STEP, 1.0)) * 100.0))


func _fit(text: String, width: float, role: UiText.Role) -> String:
	if _width_of(text, role) <= width:
		return text
	var cut: String = text
	while cut.length() > 1 and _width_of(cut + "…", role) > width:
		cut = cut.left(cut.length() - 1)
	return cut + "…"


# --- The mouse ------------------------------------------------------------------------------

func uses_mouse() -> bool:
	return _input != null and _input.device_of(index) == InputManagerScript.KEYBOARD


func _unhandled_input(event: InputEvent) -> void:
	if not _open or not event is InputEventMouse or not uses_mouse():
		return
	var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * (event as InputEventMouse).position
	if event is InputEventMouseMotion:
		# (A button let go outside the window is not told.)
		_drags = _drags and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT != 0
		point(at)
	elif (event as InputEventMouseButton).pressed:
		press_mouse((event as InputEventMouseButton).button_index, at)
	elif (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drags = false


## The pointer is at `at` (this control's pixels): the row under it is picked, or the candles' line follows it.
func point(at: Vector2) -> void:
	if not _open:
		return
	if _drags:
		light_candles(_candles_at(at))
		return
	var row: int = _row_at(at)
	if row >= 0 and (not _in_list or row != _win.focus()):
		_in_list = true
		_win.focus_to(row)
		_after_focus()


func press_mouse(button: MouseButton, at: Vector2) -> void:
	if not _open:
		return
	if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
		if _in_list and not _rows.is_empty():
			var before: int = _win.focus()
			_win.step_by(-1 if button == MOUSE_BUTTON_WHEEL_UP else 1)
			_picked_moved(before)
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	if _tab == Rows.SOUNDS and candles_rect().grow(4.0).has_point(at):
		_drags = true
		light_candles(_candles_at(at))
		return
	if _row_at(at) >= 0:
		point(at)
		accept()
		return
	for tab in Rows.TABS.size():
		if _tabs.tab_rect(tab).has_point(at - _tabs.position):
			if tab != _tab or _row == TAB_ROW:
				show_tab(tab)
				# (On the tabs' own row no section is open, and the mouse has no step down from it: the
				# section left there last, as a step down gives.)
				_open_section(clampi(int(_section_of_tab.get(_tab, 1)), 1, maxi(_sections.size(), 1)) - 1)
			return
	for section in _section_rows.size():
		if _section_rows[section].has_point(at):
			_open_section(section)
			return


func _open_section(section: int) -> void:
	_in_list = false
	_row = section + 1
	_after_focus()


## The list's row under `at` (-1: none).
func _row_at(at: Vector2) -> int:
	if not Rect2(_list_layer.position, _list_layer.size).has_point(at):
		return -1
	var span: Vector2i = _win.drawn_range()
	for row in range(span.x, mini(span.y, _rows.size())):
		if row_rect(row).has_point(at):
			return row
	return -1


## The line that shows how many candles are lit, over the list's right end.
func candles_rect() -> Rect2:
	return Rect2(Vector2(_pane.end.x - CANDLES_LINE.x, _pane.position.y + floorf((_label_line - CANDLES_LINE.y) * 0.5)), CANDLES_LINE)


func _candles_at(at: Vector2) -> float:
	return snappedf(clampf((at.x - candles_rect().position.x) / CANDLES_LINE.x, 0.0, 1.0), 0.05)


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
	var fade := Color(1.0, 1.0, 1.0, _list_alpha)
	HudArt.glass(self, _glass, HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, _glass.position + Vector2(3.0, 4.0), Vector2(1.0, 1.0), index, ramp[HudArt.LIGHT])
	HudArt.hairline(self, _header_at + Vector2(0.0, label + 1.0), _column_width, HAIRLINE)
	HudArt.hairline(self, Vector2(_pane.position.x, _list_top - 2.0), _pane.size.x, HAIRLINE)
	if _row >= 1 and _row - 1 < _section_rows.size():
		var focused: Rect2 = _section_rows[_row - 1]
		draw_rect(focused, ROW_FILL)
		HudArt.accent_bar(self, focused.position, focused.size.y, HudArt.GOLD, true)
	draw_string(font, _header_at + Vector2(0.0, font.get_ascent(label_size)), HEADER, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	for at in _section_rows.size():
		var rect: Rect2 = _section_rows[at]
		var baseline: float = rect.position.y + floorf((rect.size.y - body) * 0.5) + font.get_ascent(body_size)
		draw_string(font, Vector2(rect.position.x + 5.0, baseline), _section_words[at], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT if at == _row - 1 else HudArt.TEXT_MUTED)
	draw_string(font, _pane.position + Vector2(0.0, font.get_ascent(label_size)), _pane_title, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	if _tab == Rows.SOUNDS:
		var line: Rect2 = candles_rect()
		HudArt.meter(self, line, _candles, HudArt.GOLD, HudArt.GOLD.darkened(0.4), CANDLES_TROUGH)
		draw_string(font, _pane.position + Vector2(0.0, font.get_ascent(label_size)), CANDLES % roundi(_candles * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, line.position.x - _pane.position.x - 4.0, label_size, HudArt.TEXT_DIM)
	if _rows.is_empty() and focused_section() != &"":
		draw_string(font, Vector2(_pane.position.x, _list_top + font.get_ascent(body_size) + 2.0), EMPTY, HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT_DIM * fade)
	if note_text() != "":
		draw_string(font, Vector2(_pane.position.x, _hints_y + floorf((ActionRowScript.height() - body) * 0.5) + font.get_ascent(body_size)), _note, HORIZONTAL_ALIGNMENT_RIGHT, _pane.size.x, body_size, HudArt.GOLD)
	if _list_layer != null:
		_list_layer.queue_redraw()
		_ring_layer.queue_redraw()


## The list's rows at the window's drawn scroll, clipped to the list's rectangle by its layer (a row
## half in view is half drawn), in the menu's coordinates.
func _draw_list() -> void:
	if not _open and _shown <= 0.0:
		return
	var font: Font = _font()
	var label_size: int = UiText.size_of(UiText.Role.LABEL)
	var body_size: int = UiText.size_of(UiText.Role.BODY)
	var fade := Color(1.0, 1.0, 1.0, _list_alpha)
	_list_layer.draw_set_transform(-_list_layer.position)
	var span: Vector2i = _win.drawn_range()
	var cue: Rect2 = cue_rect()
	for at in range(span.x, mini(span.y, _rows.size())):
		var rect: Rect2 = row_rect(at)
		var row: Dictionary = _rows[at]
		if _in_list and at == _win.focus():
			_list_layer.draw_rect(rect, ROW_FILL * fade)
			HudArt.accent_bar(_list_layer, rect.position, rect.size.y, HudArt.GOLD * fade, true)
		var icon_rect: Rect2 = _icon_rect(rect)
		var head: Texture2D = row["head"] as Texture2D
		var icon: Texture2D = row["icon"] as Texture2D
		if icon != null or head != null:
			_list_layer.draw_rect(icon_rect, CELL_FILL * fade)
		if StringName(row["kind"]) == ItemKinds.CARD:
			LevelPips.draw(_list_layer, Vector2(rect.position.x + _row_pip_x[at], rect.position.y + floorf((rect.size.y - 3.0) * 0.5)), int(row["level"]))
		if head != null:
			StaffHeadScript.draw(_list_layer, head, icon_rect, index)
		elif icon != null:
			_list_layer.draw_texture_rect(icon, icon_rect.grow(-1.0), false, fade)
		var tier: int = int(row["tier"])
		var colour: Color = LootTier.colour_of(tier) if tier > LootTier.COMMON else HudArt.TEXT
		var baseline: float = rect.position.y + floorf((rect.size.y - _body_line) * 0.5) + font.get_ascent(body_size)
		_list_layer.draw_string(font, Vector2(rect.position.x + _icon + 8.0, baseline), _row_names[at], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, colour * fade)
		if _row_rights[at] != "":
			var label_base: float = rect.position.y + floorf((rect.size.y - _label_line) * 0.5) + font.get_ascent(label_size)
			var tag_colour: Color = HudArt.GOLD if String(row["tag"]) != "" else (colour if tier > LootTier.COMMON else HudArt.TEXT_MUTED)
			_list_layer.draw_string(font, Vector2(rect.position.x, label_base), _row_rights[at], HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - CUE_ROOM, label_size, tag_colour * fade)
	# The scroll cue beside a list longer than its window, over the rows.
	_win.draw_cue(_list_layer, cue)


func _draw_ring() -> void:
	if _open or _shown > 0.0:
		HudArt.focus_ring(_ring_layer, _ring, _ring_strength)


## Row `at`'s rectangle at the window's drawn scroll (the menu's coordinates).
func row_rect(at: int) -> Rect2:
	return Rect2(_pane.position.x, _list_top + _win.row_y(at, _list_row), _pane.size.x, _list_row)


## The scroll cue's track, along the list's right edge.
func cue_rect() -> Rect2:
	return Rect2(_pane.end.x - ListWindow.CUE_WIDTH, _list_top, ListWindow.CUE_WIDTH, _list_row * float(_list_max))


func _icon_rect(row: Rect2) -> Rect2:
	return Rect2(row.position + Vector2(4.0, floorf((row.size.y - _icon) * 0.5)), Vector2(_icon, _icon))

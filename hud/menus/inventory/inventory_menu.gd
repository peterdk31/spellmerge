extends Control
## One player's Inventory, the Select menu's second tab (the owner, 2026-12-07: "So the inventory is
## just to view and drop items. Also stats (and comparisons) should be clearly visible for every
## item"). Everything held, by bag, to look at and to drop; equipping, binding, wearing and sigils are
## the Equipment tab's (`hud/menus/equipment/`). It never pauses, sits in its seat's room (the whole
## view with one player, else its quarter: `move_room`) and answers only its owner.
##
## - **The column** (the left): the tab row (the pause menu's `MenuTabs`: LB / RB at its ends; LB or
##   RB, from anywhere, go back to Equipment, `tab_wanted`), then one row a bag (`ItemKinds.BAGS`)
##   with how full it is ("3/∞"). Up and down move (round past the ends on a fresh press, held at
##   them on a held repeat); A or right enters the bag's list.
## - **The list** (the right): the focused bag's things (`inventory_rows.gd`): every staff owned (a
##   hand's marked with its button), a card at each level (its pips), the sigils (those on a hand's
##   staff marked with the hand), the relics (WORN on those worn), the potions and the currency, each
##   with its count. Up and down pick (as the column does), LT / RT page it a screen (UIFocus `jumped`, `page`); A drops
##   the pick (`bag_drop_requested`: a staff by its number, one card of its level, one item) where it
##   can be dropped; left or B goes back to the column.
## - **Where it was** is kept for its seat until the run ends: the bag focused and each bag's pick.
## - **The popover** (`widgets/popover.gd`, `ItemPopoverData`; the owner's answers of 2026-12-21)
##   beside the pick as the focus lands on it: a bag staff's base stats compared with the hand it would
##   go on (signs, arrows and colours, no words), a relic's words on what is worn, anything else its
##   icon and words; and what the buttons do there (A Drop where it can be dropped, B Back; the owner, 2026-12-21: A does the top action everywhere). Under it,
##   a slim bar keeps the column-level buttons (LB / RB the tabs; in the column A Open, B Close).
##
## B in the column, Select and Start close it. A refusal (`inventory_refused`) shows its words. Why a
## list, not the ring it was: a list names every thing with its count, marks and card at once, reads
## the same as the Equipment tab beside it, and is worked with the d-pad alone.
##
## The flat look ("Rail"): a glass card in the seat's colour with its corner mark and pips, hairlines,
## the thin face in its roles (`UiText`, following the Text size), slim chips. Smooth: the screen fades
## in and out, the focus ring slides and eases in (`HudArt.focus_ease`), a bag's list fades in as the
## focus comes to it, the popover unrolls and eases to its next place and height. Shapes, then icons, then text; its words are made as what
## they say changes, never a frame.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const InputGlyphs := preload("res://core/input/input_glyphs.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const MenuTabsScript := preload("res://hud/widgets/menu_tabs.gd")
const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")
const ItemPopoverData := preload("res://hud/widgets/item_popover_data.gd")
const ItemCardDataScript := preload("res://hud/widgets/item_card_data.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const LevelPips := preload("res://hud/widgets/level_pips.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const ListWindow := preload("res://hud/widgets/list_window.gd")
const Rows := preload("res://hud/menus/inventory/inventory_rows.gd")

const NONE: int = -1
const HANDS: int = 4
const HAND_ACTIONS: Array[StringName] = [&"staff_1", &"staff_2", &"staff_3", &"staff_4"]
## Select closes it.
const TOGGLE_ACTION: StringName = &"inventory"
## The buttons it reads itself (LB / RB only to tell a fresh press from the one that opened it).
const READ_ACTIONS: Array[StringName] = [TOGGLE_ACTION, &"page_prev", &"page_next"]
## The Select menu's tabs, this second (as the Equipment tab names them).
const TABS: Array[String] = ["Equipment", "Inventory"]
const EQUIPMENT_TAB: int = 0
const INVENTORY_TAB: int = 1
## The column's first row: the tabs (no stop: LB / RB work them from anywhere); a bag's row is 1 + its
## place in `Rows.bags()`.
const TAB_ROW: int = 0
const FIRST_ROW: int = 1
## Each bag's word.
const BAG_WORDS: Dictionary = {&"staffs": "Staffs", &"cards": "Cards", &"relics": "Relics", &"potions": "Potions", &"sigils": "Sigils", &"currency": "Currency"}
const BAGS_HEADER: String = "BAGS"
const EMPTY_BAG: String = "Nothing here"
const WORN_WORD: String = "WORN"
const CANNOT_DROP: String = "This can't be dropped"
const TAKE_OFF_FIRST: String = "Take it off in Equipment first"
const TABS_VERB: String = "Tabs"
## The popover's widest share of the glass.
const POPOVER_SHARE: float = 0.45
## Each hand's button's name where no input says the device's (`_hand_word`).
const HAND_NAMES: Array[String] = ["RB", "RT", "LB", "LT"]
const DROP_VERB: String = "Drop"
const OPEN_VERB: String = "Open"
const BACK_VERB: String = "Back"
const CLOSE_VERB: String = "Close"

const HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.11)
const ROW_FILL: Color = HudArt.SEGMENT_CHOSEN
const CELL_FILL: Color = Color(1.0, 1.0, 1.0, 0.05)
const WARN: Color = Color("#ffa23c")

## Seconds: the screen's fade, a bag's list fading in, a refusal's note.
const FADE_SECONDS: float = 0.1
const LIST_FADE_SECONDS: float = 0.12
const NOTE_SECONDS: float = 1.4
const RING_FOLLOW: float = 0.45
const COMPACT_BELOW: float = 420.0
## The most rows its list shows at once, and how many of them the marks (a hand's button) can cover.
const MOST_ROWS: int = 12

## The player index 0-3. Set before adding the node to the tree.
@export var index: int = 0
## The item card's data (the HUD's one, `panels.gd`).
var card_data: ItemCardDataScript = null

## Sent when its owner asks for another tab of the Select menu (`EQUIPMENT_TAB`).
signal tab_wanted(player: int, tab: int)

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
var _input: InputManagerScript = null
var _mirror: MirrorScript = MirrorScript.new()

var _open: bool = false
var _shown: float = 0.0
## The focused row of the column (1 + a bag's place; kept while it is closed, so it opens where it
## was until the run ends), whether the focus is in the list, the list's rows, its pick and its first
## row shown.
var _row: int = FIRST_ROW
var _in_list: bool = false
var _rows: Array[Dictionary] = []
var _pick: int = 0
var _scroll: int = 0
## The list's window (`list_window.gd`): the pick's moves, pages and wraps, and the scroll that keeps
## it in view (`_pick` and `_scroll` follow it), with its scroll cue.
var _window: ListWindow = ListWindow.new()
## The bag whose rows `_rows` are, and the list's fade (0 to 1) since it came to that bag.
var _rows_bag: StringName = &""
var _list_alpha: float = 1.0
## Each bag's last pick (`Rows.key_of`), kept until the run ends (`forget`).
var _picks: Dictionary = {}
var _ring: Rect2 = Rect2()
var _ring_to: Rect2 = Rect2()
var _ring_strength: float = 0.0
var _note: String = ""
var _note_left: float = 0.0
var _seen: Dictionary = {}
var _dirty: bool = true
var _card_seen: int = -1

# --- Laid out (`_lay_out`) ----------------------------------------------------------------
var _compact: bool = false
var _glass: Rect2 = Rect2()
var _bag_rows: Array[Rect2] = []
var _header_at: Vector2 = Vector2.ZERO
var _column_width: float = 0.0
var _pane: Rect2 = Rect2()
var _list_top: float = 0.0
var _list_row: float = 0.0
var _list_max: int = 1
var _hints_y: float = 0.0
var _icon: float = 14.0
## The label's and body's line heights at the text size now (`_lay_out`), for `_draw`.
var _label_line: float = 0.0
var _body_line: float = 0.0

# --- Words and looks made as they change (`_make_texts`) ----------------------------------
var _bag_words: PackedStringArray = PackedStringArray()
var _bag_fills: PackedStringArray = PackedStringArray()
var _pane_title: String = ""
var _row_names: PackedStringArray = PackedStringArray()
var _row_rights: PackedStringArray = PackedStringArray()
var _row_icons: Array[Texture2D] = []
var _row_heads: Array[Texture2D] = []
## Where a card row's level pips start (after its name), made with its words.
var _row_pip_x: PackedFloat32Array = PackedFloat32Array()
var _looks: Dictionary = {}

var _tabs: MenuTabsScript = null
var _actions: ActionRowScript = null
var _marks: Array[ActionGlyphScript] = []
## The list's clip (the window's room) and the canvas its rows (and their marks) are drawn on.
var _list_clip: Control = null
var _list_canvas: Control = null
var _popover: PopoverScript = null
var _spells: SpellsScript = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	set_process(false)
	for action in READ_ACTIONS:
		_seen[action] = 0


## Its parts (the tabs, the action row, the card) made and bound the first time it opens, never at
## the HUD's start: four a HUD, most never opened in a run (tests/hud/test_hud_start_speed.gd).
func _build() -> void:
	if _popover != null:
		return
	_tabs = MenuTabsScript.new()
	_tabs.name = "Tabs"
	add_child(_tabs)
	_tabs.set_tabs(TABS)
	_tabs.select(INVENTORY_TAB)
	_tabs.snap()
	_actions = ActionRowScript.new()
	_actions.name = "Actions"
	add_child(_actions)
	# The list's rows, drawn on their own canvas inside a clip: they glide as the list scrolls
	# (`ListWindow.offset`), a row partly out of the window cut at its edge.
	_list_clip = Control.new()
	_list_clip.name = "ListClip"
	_list_clip.clip_contents = true
	_list_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list_clip)
	_list_canvas = Control.new()
	_list_canvas.name = "List"
	_list_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_list_clip.add_child(_list_canvas)
	_list_canvas.draw.connect(_draw_list)
	_popover = PopoverScript.new()
	_popover.name = "Popover"
	add_child(_popover)
	_tabs.bind(_input)
	_tabs.show_for(index)
	_actions.bind(_input)
	_popover.bind(_input)


## Connect to the event bus, the focus service, the spell runtime (cards' names and icons) and the
## input manager (once, by `panels.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript, spells: SpellsScript, input: InputManagerScript = null) -> void:
	_events = events
	_ui_focus = ui_focus
	_spells = spells
	_input = input
	if _events != null:
		ViewLater.hear(_events.inventory_announced, _on_inventory_announced)
		ViewLater.hear(_events.bag_changed, _on_bag_changed)
		ViewLater.hear(_events.owned_staff_changed, _on_owned_staff_changed)
		ViewLater.hear(_events.hands_changed, _on_hands_changed)
		ViewLater.hear(_events.relics_worn_changed, _on_relics_worn_changed)
		ViewLater.hear(_events.inventory_refused, _on_inventory_refused)
		ViewLater.hear(_events.run_started, _on_run_started)
		ViewLater.hear(_events.run_ended, _on_run_ended)
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.alternate.connect(_on_alternate)
		_ui_focus.paged.connect(_on_paged)
		_ui_focus.jumped.connect(_on_jumped)


# --- Opening and closing ----------------------------------------------------------------

func is_open() -> bool:
	return _open


## Open it for its owner, the focus on the bag it was on when it last closed (the first bag the first
## time in a run), out of the list (closing any other panel of theirs). False if the owner has no
## device.
func open_inventory() -> bool:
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
	_make_marks()
	_open = true
	_in_list = false
	_pick = _kept_pick(focused_bag())
	_scroll = 0
	_rows_bag = &""
	_note = ""
	_note_left = 0.0
	_ring_strength = 0.0
	_popover.reset()
	_prime()
	_refill()
	_ring = _ring_to
	set_process(true)
	return true


## The list rows' marks, made as it first opens (four HUDs' worth would slow the HUD's start).
func _make_marks() -> void:
	if not _marks.is_empty():
		return
	# A mark a row the window can draw, a row partly in view included, on the list's canvas.
	for row in MOST_ROWS + 1:
		var made: ActionGlyphScript = ActionGlyphScript.new()
		made.name = "Mark%d" % row
		made.visible = false
		made.bind(_input)
		_list_canvas.add_child(made)
		_marks.append(made)


## Close it if it is open.
func close_inventory() -> bool:
	if not _open or _ui_focus == null:
		return false
	return _ui_focus.close(index)


## Forget where it was (the run is over): the next opening starts on the first bag.
func forget() -> void:
	_row = FIRST_ROW
	_pick = 0
	_picks.clear()


## Lay it out over `room` (its parent's pixels: the whole view, or its seat's quarter) from now on.
func move_room(room: Rect2) -> void:
	if Rect2(position, size) == room:
		return
	position = room.position
	size = room.size
	if _open:
		_lay_out()
		_after_focus()
		_ring = _ring_to


# --- What tests and screenshots read ------------------------------------------------------

func mirror() -> MirrorScript:
	return _mirror


## The bag in focus (`&""` on the tab row), whether the focus is in its list, its rows and the pick.
func focused_bag() -> StringName:
	return _bag_at(_row)


func in_list() -> bool:
	return _in_list


func rows() -> Array[Dictionary]:
	return _rows.duplicate(true)


func pick() -> int:
	return _pick


## The row picked ({} outside the list).
func picked() -> Dictionary:
	return _rows[_pick].duplicate() if _in_list and _pick >= 0 and _pick < _rows.size() else {}


func popover() -> PopoverScript:
	return _popover


func note_text() -> String:
	return _note if _note_left > 0.0 else ""


func is_compact() -> bool:
	return _compact


func glass_rect() -> Rect2:
	return _glass


## Each bag's row's rect, a list row's (`at`: 0 the first shown), and the top of the action row.
func bag_rects() -> Array[Rect2]:
	return _bag_rows.duplicate()


func list_row_rect(at: int) -> Rect2:
	return Rect2(_pane.position.x, _list_top + _list_row * at, _pane.size.x, _list_row)


## How many of a list's rows it shows at once (a page).
func list_rows() -> int:
	return _list_max


func hints_top() -> float:
	return _hints_y


## The action row's words (for tests).
func action_words() -> String:
	return _actions.words() if _actions != null else ""


## The mark (a hand's button) on list row `at` shown (for tests and screenshots).
func mark(at: int) -> ActionGlyphScript:
	return _marks[at] if at >= 0 and at < _marks.size() else null


func is_moving() -> bool:
	if _popover == null:
		return false
	return _shown != (1.0 if _open else 0.0) or _ring != _ring_to or _ring_strength != (1.0 if _open else 0.0) or _list_alpha < 1.0 or _window.moving() or _popover.is_moving()


# --- Steps --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	step(delta)


## Read Select and move the eases on. Called every frame while open or fading; tests call it.
func step(delta: float) -> void:
	if _popover == null:
		# Never opened: nothing made, nothing to move.
		return
	if _open:
		if _presses(TOGGLE_ACTION) > 0:
			close_inventory()
			return
		if card_data != null and card_data.version_of(index) != _card_seen:
			_refill()
		if _note_left > 0.0:
			_note_left -= delta
			if _note_left <= 0.0:
				queue_redraw()
	_step_eases(delta)
	if _window.moving():
		_window.step(delta)
		_place_marks()
		_list_canvas.queue_redraw()
	_popover.step(delta)
	if _actions.is_moving():
		_actions.step()
	if _dirty:
		_dirty = false
		_place_marks()
		queue_redraw()
	if not _open and _shown <= 0.0:
		visible = false
		set_process(false)


func _step_eases(delta: float) -> void:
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
		_place_marks()
		queue_redraw()


func _prime() -> void:
	if _input == null:
		return
	for action in READ_ACTIONS:
		_seen[action] = _input.get_press_count(index, action)


func _presses(action: StringName) -> int:
	if _input == null:
		return 0
	var count: int = _input.get_press_count(index, action)
	var fresh: int = count - int(_seen[action])
	_seen[action] = count
	return maxi(fresh, 0)


func _changed() -> void:
	_dirty = true
	if not is_processing() and visible:
		set_process(true)


# --- Moving and dropping -------------------------------------------------------------------

func _navigate(_control: Control, direction: Vector2i) -> Control:
	move(direction, _ui_focus != null and _ui_focus.is_repeating(index))
	return self


## Move the focus `direction`: up and down the column or the list (past an end round to the other on
## a fresh press; a held repeat, `held`, stops there); right (or A) into the list, left back out.
func move(direction: Vector2i, held: bool = false) -> void:
	if not _open:
		return
	if _in_list:
		if direction.y != 0 and not _rows.is_empty():
			_move_pick(_window.step_by(signi(direction.y), not held))
		elif direction.x < 0:
			back()
		return
	if direction.y != 0:
		var next_row: int = _stepped(_row, direction.y, FIRST_ROW, Rows.bags().size(), held)
		if next_row != _row:
			_remember_pick()
			_row = next_row
			_pick = _kept_pick(focused_bag())
			_scroll = 0
			_rumble()
			_after_focus()
	elif direction.x > 0:
		accept()


## LT / RT's page (the shared menu stepper's): the list's pick moves a screen of rows, stopping at its
## ends. Nothing in the column (its bags fit).
func page(way: int) -> void:
	if not _open or not _in_list or _rows.is_empty() or way == 0:
		return
	_move_pick(_window.page(way))


## `at` moved one `way` within `first`..`last`: past an end round to the other on a fresh press, held
## there on a held repeat.
static func _stepped(at: int, way: int, first: int, last: int, held: bool) -> int:
	var next: int = at + signi(way)
	if next < first:
		return first if held else last
	if next > last:
		return last if held else first
	return next


func _move_pick(next: int) -> void:
	if next == _pick:
		return
	_pick = next
	_keep_pick_shown()
	_rumble()
	_after_focus()


## The focused bag's pick kept for it (`_picks`), and where bag `bag`'s list starts: its kept pick
## where it still is, else its first row.
func _remember_pick() -> void:
	var bag: StringName = focused_bag()
	if bag != &"" and bag == _rows_bag and _pick >= 0 and _pick < _rows.size():
		_picks[bag] = Rows.key_of(_rows[_pick])


func _kept_pick(bag: StringName) -> int:
	var kept: String = String(_picks.get(bag, ""))
	if kept == "" or bag == &"":
		return 0
	var rows: Array[Dictionary] = Rows.rows(_mirror, bag)
	for at in rows.size():
		if Rows.key_of(rows[at]) == kept:
			return at
	return 0


## A on a bag: into its list.
func accept() -> void:
	if not _open or _row == TAB_ROW:
		return
	if _in_list:
		# A does the popover's top action (the owner, 2026-12-21): here Drop, where it can be dropped.
		drop_picked()
		return
	if _rows.is_empty():
		_say(EMPTY_BAG)
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	_in_list = true
	_pick = clampi(_pick, 0, _rows.size() - 1)
	_keep_pick_shown()
	_after_focus()


## B: out of the list, or (in the column) closed.
func back() -> void:
	if not _open:
		return
	if _in_list:
		_in_list = false
		_after_focus()
	else:
		close_inventory()


## X: drop the pick (one copy; a staff; a card of its level), where it can be dropped.
func drop_picked() -> void:
	if not _open or not _in_list or _events == null:
		return
	var row: Dictionary = picked()
	var drop: Dictionary = Rows.drop_of(row)
	if drop.is_empty():
		_say(CANNOT_DROP if row.is_empty() or (int(row["hand"]) == NONE and int(row["worn"]) == 0) else TAKE_OFF_FIRST)
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	_events.bag_drop_requested.emit(index, StringName(drop["bag"]), StringName(drop["id"]), int(drop["staff"]), _mirror.body, int(drop["level"]))


func want_tab(tab: int) -> void:
	if _open and tab != INVENTORY_TAB:
		_remember_pick()
		tab_wanted.emit(index, tab)


func _say(words: String) -> void:
	_note = words
	_note_left = NOTE_SECONDS
	if _open:
		UiSounds.send(_events, UiSounds.DENY)
	_changed()


func _rumble() -> void:
	UiHaptics.pulse(_input, index, UiHaptics.POINT)


## The window over the bag's rows, on the pick: `_scroll` is the first row it goes to show; the rows
## glide there (`step`).
func _keep_pick_shown() -> void:
	_window.set_rows(_rows.size(), _list_max)
	_window.focus_to(_pick)
	_scroll = _window.top()


func _bag_at(row: int) -> StringName:
	var bags: Array[StringName] = Rows.bags()
	return bags[row - 1] if row >= 1 and row <= bags.size() else &""


# --- What it hears ----------------------------------------------------------------------

func _on_inventory_announced(player: int, body: int) -> void:
	if player != index:
		return
	_mirror.clear(body)
	_refill()


func _on_bag_changed(player: int, bag: StringName, ids: Array[StringName], counts: PackedInt32Array, capacity: int, levels: PackedInt32Array) -> void:
	if player != index:
		return
	_mirror.hear_bag(bag, ids, counts, capacity, levels)
	_refill()


func _on_owned_staff_changed(player: int, staff: int, plan: Dictionary) -> void:
	if player != index:
		return
	_mirror.hear_staff(staff, plan)
	_refill()


func _on_hands_changed(player: int, hands: PackedInt32Array) -> void:
	if player != index:
		return
	_mirror.hear_hands(hands)
	_refill()


func _on_relics_worn_changed(player: int, worn: Array[StringName]) -> void:
	if player != index:
		return
	_mirror.hear_worn(worn)
	_refill()


func _on_inventory_refused(player: int, reason: String) -> void:
	if player == index and _open:
		_say(reason)


func _on_closed(player: int) -> void:
	if player != index or not _open:
		return
	_remember_pick()
	_open = false
	_in_list = false
	_popover.hide_popover()
	_changed()


func _on_activated(player: int, _control: Control) -> void:
	if player == index:
		accept()


func _on_cancelled(player: int) -> void:
	if player == index:
		back()


func _on_alternate(_player: int, _control: Control) -> void:
	# X does nothing here: A drops (the owner, 2026-12-21: A does the top action everywhere).
	pass


## LT / RT (UIFocus `jumped`): the list pages a screen.
func _on_jumped(player: int, way: int) -> void:
	if player == index and _open:
		page(way)


## LB / RB, from anywhere: the next or the previous tab, round past the ends (as every menu's tabs).
func _on_paged(player: int, way: int) -> void:
	if player != index or not _open or way == 0:
		return
	# The press that switched to this tab is heard here too, in the same signal, once the other tab
	# has opened this one: only a press made since it opened switches again.
	if _input != null and _presses(&"page_prev" if way < 0 else &"page_next") == 0:
		return
	want_tab(posmod(INVENTORY_TAB + signi(way), TABS.size()))


## A run starts or ends: where it was is forgotten.
func _on_run_started(_player_count: int) -> void:
	forget()


func _on_run_ended(_victory: bool) -> void:
	forget()


func _refill() -> void:
	if card_data != null:
		_card_seen = card_data.version_of(index)
	if not _open:
		return
	_lay_out()
	_after_focus()


## The focus or what is held changed: the list's rows (the pick kept on the same thing where it still
## is), the ring, the words and the card follow.
func _after_focus() -> void:
	var bag: StringName = focused_bag()
	var kept: String = Rows.key_of(_rows[_pick]) if bag == _rows_bag and _pick >= 0 and _pick < _rows.size() else ""
	var anew: bool = bag != _rows_bag
	if anew:
		_list_alpha = 0.0
		_rows_bag = bag
	_rows = Rows.rows(_mirror, bag) if bag != &"" else ([] as Array[Dictionary])
	if kept != "":
		for at in _rows.size():
			if Rows.key_of(_rows[at]) == kept:
				_pick = at
				break
	_pick = clampi(_pick, 0, maxi(_rows.size() - 1, 0))
	if _in_list and _rows.is_empty():
		_in_list = false
	_keep_pick_shown()
	if anew:
		# Another bag's list fades in where it is going.
		_window.snap()
	_ring_to = _focus_rect()
	_make_texts()
	_show_popover()
	_changed()


func _focus_rect() -> Rect2:
	if _in_list:
		return list_row_rect(_pick - _scroll)
	if _row == TAB_ROW:
		return Rect2(_tabs.position, _tabs.size)
	return _bag_rows[_row - 1] if _row - 1 < _bag_rows.size() else Rect2()


# --- The popover --------------------------------------------------------------------------

## The room the popover may use: the glass over the slim bar (it never covers the tabs' buttons).
func _popover_room() -> Rect2:
	return Rect2(_glass.position, Vector2(_glass.size.x, maxf(_hints_y - 3.0 - _glass.position.y, 0.0)))


## The popover beside the pick: what it is (a bag staff's base stats against the hand it would go on,
## a relic's words on what is worn) and what the buttons do there; none in the column.
func _show_popover() -> void:
	if _popover == null:
		return
	var row: Dictionary = picked()
	if card_data == null or row.is_empty():
		_popover.hide_popover()
		return
	var data: Dictionary = {}
	var kind: StringName = StringName(row["kind"])
	if kind == ItemKinds.STAFF:
		var staff: Dictionary = card_data.subject_of_staff(index, int(row["number"]))
		# A staff on a hand is compared with nothing (its row shows its hand).
		var compared: int = card_data.default_hand(index, staff) if int(row["hand"]) == NONE else NONE
		data = ItemPopoverData.of_item(staff, card_data.against_of(index, staff, compared), "", index)
	else:
		var subject: Dictionary = card_data.subject_of(index, {"kind": kind, "id": row["id"], "count": row["count"], "level": row["level"]})
		var words: String = card_data.against_words(index, subject, NONE) if int(row["worn"]) <= 0 and int(row["hand"]) == NONE else ""
		data = ItemPopoverData.of_item(subject, {}, words, index)
	if data.is_empty():
		_popover.hide_popover()
		return
	var entries: Array[Dictionary] = []
	if Rows.can_drop(row):
		entries.append(ActionRowScript.entry(&"accept", DROP_VERB))
	entries.append(ActionRowScript.entry(&"back", BACK_VERB))
	data["actions"] = entries
	data["seat"] = index
	_popover.fit_width(floorf(minf(_glass.size.x * POPOVER_SHARE, PopoverScript.MAX_WIDTH)))
	_popover.show_popover(data, list_row_rect(clampi(_pick - _scroll, 0, maxi(_list_max - 1, 0))), _popover_room())


## The list's clip and canvas (as tall as its most rows: it never jumps as a bag's rows change).
func _place_list() -> void:
	_list_clip.position = Vector2(_pane.position.x, _list_top)
	_list_clip.size = Vector2(_pane.size.x, _list_row * float(_list_max))
	_list_canvas.position = Vector2.ZERO
	_list_canvas.size = _list_clip.size


## Hand `hand`'s button's name on its seat's device ("RB", "R1", a key...).
func _hand_word(hand: int) -> String:
	if _input == null:
		return HAND_NAMES[hand]
	var label: String = String(InputGlyphs.glyph(_input.glyph_kind(index), HAND_ACTIONS[hand]).get("label", ""))
	return label if label != "" else HAND_NAMES[hand]


# --- Layout ---------------------------------------------------------------------------------

func _font() -> Font:
	return UiText.font()


func _line(role: UiText.Role) -> float:
	return ceilf(_font().get_height(UiText.size_of(role)))


func _width_of(text: String, role: UiText.Role) -> float:
	return ceilf(_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x)


## Lay out the card, the column, the list and the action row at the text size now.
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
	_column_width = floorf(inner.size.x * (0.34 if _compact else 0.3))
	_tabs.measure()
	var tab_height: float = _tabs.custom_minimum_size.y
	_tabs.position = Vector2(inner.position.x + 8.0, inner.position.y)
	_tabs.size = Vector2(maxf(_column_width - 8.0, _tabs.custom_minimum_size.x), tab_height)
	_hints_y = inner.end.y - ActionRowScript.height()
	_actions.position = Vector2(inner.position.x, _hints_y)
	var y: float = inner.position.y + tab_height + 4.0
	_header_at = Vector2(inner.position.x, y)
	y += label + 3.0
	_bag_rows.clear()
	var bag_row: float = body + 4.0
	for _bag in Rows.bags():
		_bag_rows.append(Rect2(inner.position.x, y, _column_width, bag_row))
		y += bag_row + 1.0
	var pane_left: float = maxf(inner.position.x + _column_width + gap, _tabs.position.x + _tabs.size.x + gap)
	_pane = Rect2(pane_left, inner.position.y + tab_height + 4.0, inner.end.x - pane_left, 0.0)
	_pane.size.y = _hints_y - 3.0 - _pane.position.y
	_list_top = _pane.position.y + label + 3.0
	_list_row = maxf(_icon, body) + 4.0
	# The list keeps at least two fifths of the pane for the card.
	_list_max = clampi(int(floorf((_hints_y - 3.0 - _list_top) * 0.6 / _list_row)), 2, MOST_ROWS)
	_label_line = label
	_body_line = body
	_place_list()


## The words and looks it draws, made from the mirror and the layout (never in `_draw`).
func _make_texts() -> void:
	var bags: Array[StringName] = Rows.bags()
	_bag_words.resize(bags.size())
	_bag_fills.resize(bags.size())
	for at in bags.size():
		_bag_words[at] = String(BAG_WORDS.get(bags[at], String(bags[at]).capitalize()))
		_bag_fills[at] = _mirror.fill_text(bags[at])
	var bag: StringName = focused_bag()
	_pane_title = String(BAG_WORDS.get(bag, "")).to_upper() if bag != &"" else ""
	_row_names.resize(_rows.size())
	_row_rights.resize(_rows.size())
	_row_icons.resize(_rows.size())
	_row_heads.resize(_rows.size())
	_row_pip_x.resize(_rows.size())
	var right_room: float = _width_of("WORN 0  x00", UiText.Role.LABEL) + 22.0
	for at in _rows.size():
		var row: Dictionary = _rows[at]
		var kind: StringName = StringName(row["kind"])
		_row_icons[at] = null
		_row_heads[at] = null
		var named: String = ""
		if kind == ItemKinds.STAFF:
			var plan: Dictionary = _mirror.plan_of(int(row["number"]))
			var base: StaffBase = plan.get("staff") as StaffBase
			named = String(plan.get("name", ""))
			if named == "" and base != null:
				named = base.shown_name()
			_row_heads[at] = base.head if base != null else null
		else:
			var look: Dictionary = _look_of(kind, StringName(row["id"]))
			named = String(look["name"])
			var small: Texture2D = look.get("icon_small") as Texture2D
			_row_icons[at] = small if small != null else look.get("icon") as Texture2D
		var pips: float = 4.0 * float(int(row["level"]) - 1) if kind == ItemKinds.CARD and int(row["level"]) > 1 else 0.0
		_row_names[at] = _fit(named, _pane.size.x - _icon - 12.0 - right_room - pips, UiText.Role.BODY)
		_row_pip_x[at] = _icon + 8.0 + _width_of(_row_names[at], UiText.Role.BODY) + 3.0
		var right: String = ""
		if int(row["worn"]) > 0:
			right = "%s %d  " % [WORN_WORD, int(row["worn"])]
		if int(row["count"]) > 1 or kind != ItemKinds.STAFF and int(row["hand"]) == NONE:
			right += "x%d" % int(row["count"])
		_row_rights[at] = right
	_show_actions()


## The slim bar: the column-level buttons (the owner, 2026-12-21): LB / RB the tabs, and in the column
## A Open and B Close (in a list, what X and B do is the popover's).
func _show_actions() -> void:
	var entries: Array[Dictionary] = [ActionRowScript.entry(&"page_prev"), ActionRowScript.entry(&"page_next", TABS_VERB)]
	if not _in_list:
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


## An item's look (`ItemLooks`), kept by kind and id.
func _look_of(kind: StringName, id: StringName) -> Dictionary:
	var key: String = "%s/%s" % [kind, id]
	if not _looks.has(key):
		var registry: RegistryScript = card_data.registry as RegistryScript if card_data != null else null
		_looks[key] = ItemLooks.of(kind, id, registry, _spells)
	return _looks[key]


## Each shown list row of a thing on a hand marked with that hand's button, at its right. Allocates
## nothing (it runs each frame the list fades in).
func _place_marks() -> void:
	var drawn: Vector2i = _window.drawn_range() if _open or _shown > 0.0 else Vector2i.ZERO
	for row in _marks.size():
		var mark_glyph: ActionGlyphScript = _marks[row]
		var at: int = drawn.x + row
		var hand: int = int(_rows[at]["hand"]) if at < drawn.y and at < _rows.size() else NONE
		mark_glyph.visible = hand != NONE
		if hand == NONE:
			continue
		if mark_glyph.action() != HAND_ACTIONS[hand]:
			mark_glyph.show_action(index, HAND_ACTIONS[hand])
		var rect: Rect2 = _drawn_row(at)
		mark_glyph.position = Vector2(rect.end.x - 4.0 - mark_glyph.custom_minimum_size.x, rect.position.y + floorf((rect.size.y - ActionGlyphScript.GLYPH_HEIGHT) * 0.5))
		mark_glyph.modulate = Color(1.0, 1.0, 1.0, _list_alpha)


## Row `at` where it is drawn now, on the list's canvas.
func _drawn_row(at: int) -> Rect2:
	return Rect2(0.0, _window.row_y(at, _list_row), _pane.size.x, _list_row)


## Where the list is drawn, in rows from its top (eases to the window's top as it scrolls; for tests).
func list_offset() -> float:
	return _window.offset()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_inside_tree() and _open:
		_lay_out()
		_after_focus()
		_ring = _ring_to


# --- Drawing ----------------------------------------------------------------------------

func _draw() -> void:
	if _list_canvas != null:
		_list_canvas.queue_redraw()
	if not _open and _shown <= 0.0:
		return
	var ramp: PackedColorArray = HudArt.player_ramp(index)
	var font: Font = _font()
	var label_size: int = UiText.size_of(UiText.Role.LABEL)
	var body_size: int = UiText.size_of(UiText.Role.BODY)
	var label: float = _label_line
	var body: float = _body_line
	var shown: int = mini(_rows.size(), _list_max)
	var fade := Color(1.0, 1.0, 1.0, _list_alpha)
	# Shapes.
	HudArt.glass(self, _glass, HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, _glass.position + Vector2(3.0, 4.0), Vector2(1.0, 1.0), index, ramp[HudArt.LIGHT])
	HudArt.hairline(self, _header_at + Vector2(0.0, label + 1.0), _column_width, HAIRLINE)
	HudArt.hairline(self, Vector2(_pane.position.x, _list_top - 2.0), _pane.size.x, HAIRLINE)
	if _row >= 1 and _row - 1 < _bag_rows.size():
		var focused: Rect2 = _bag_rows[_row - 1]
		draw_rect(focused, ROW_FILL)
		HudArt.accent_bar(self, focused.position, focused.size.y, HudArt.GOLD, true)
	# The scroll cue beside the rows shown, while the bag's list is longer than its window.
	if shown > 0:
		_window.draw_cue(self, Rect2(_pane.end.x + 3.0, _list_top, ListWindow.CUE_WIDTH, _list_row * float(shown)))
	if not _in_list:
		# In the list the ring is drawn with its rows (`_draw_list`), over them.
		HudArt.focus_ring(self, _ring, _ring_strength)
	# Text.
	draw_string(font, _header_at + Vector2(0.0, font.get_ascent(label_size)), BAGS_HEADER, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	for at in _bag_rows.size():
		var rect: Rect2 = _bag_rows[at]
		var baseline: float = rect.position.y + floorf((rect.size.y - body) * 0.5) + font.get_ascent(body_size)
		draw_string(font, Vector2(rect.position.x + 5.0, baseline), _bag_words[at], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT if at == _row - 1 else HudArt.TEXT_MUTED)
		draw_string(font, Vector2(rect.position.x, baseline), _bag_fills[at], HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 4.0, label_size, HudArt.TEXT_DIM)
	draw_string(font, _pane.position + Vector2(0.0, font.get_ascent(label_size)), _pane_title, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	if _rows.is_empty() and focused_bag() != &"":
		draw_string(font, Vector2(_pane.position.x, _list_top + font.get_ascent(body_size) + 2.0), EMPTY_BAG, HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT_DIM * fade)
	if note_text() != "":
		draw_string(font, Vector2(_pane.position.x, _hints_y + floorf((ActionRowScript.height() - body) * 0.5) + font.get_ascent(body_size)), _note, HORIZONTAL_ALIGNMENT_RIGHT, _pane.size.x, body_size, WARN)


## The list's rows on its canvas, each where the window draws it now (gliding as it scrolls; the clip
## cuts a row partly out): shapes, then icons, then words, faded in as a bag's list comes.
func _draw_list() -> void:
	if (not _open and _shown <= 0.0) or _rows.is_empty():
		return
	var c: Control = _list_canvas
	var drawn: Vector2i = _window.drawn_range()
	var last: int = mini(drawn.y, _rows.size())
	var font: Font = _font()
	var label_size: int = UiText.size_of(UiText.Role.LABEL)
	var body_size: int = UiText.size_of(UiText.Role.BODY)
	var label: float = _label_line
	var body: float = _body_line
	var fade := Color(1.0, 1.0, 1.0, _list_alpha)
	for at in range(drawn.x, last):
		var rect: Rect2 = _drawn_row(at)
		if _in_list and at == _pick:
			c.draw_rect(rect, ROW_FILL * fade)
			HudArt.accent_bar(c, rect.position, rect.size.y, HudArt.GOLD * fade, true)
		c.draw_rect(_icon_rect(rect), CELL_FILL * fade)
		if StringName(_rows[at]["kind"]) == ItemKinds.CARD:
			LevelPips.draw(c, Vector2(rect.position.x + _row_pip_x[at], rect.position.y + floorf((rect.size.y - 3.0) * 0.5)), int(_rows[at]["level"]))
	if _in_list:
		HudArt.focus_ring(c, Rect2(_ring.position - _list_clip.position, _ring.size), _ring_strength)
	for at in range(drawn.x, last):
		var icon_rect: Rect2 = _icon_rect(_drawn_row(at))
		if _row_heads[at] != null:
			StaffHeadScript.draw(c, _row_heads[at], icon_rect, index)
		elif _row_icons[at] != null:
			c.draw_texture_rect(_row_icons[at], icon_rect.grow(-1.0), false, fade)
	for at in range(drawn.x, last):
		var rect: Rect2 = _drawn_row(at)
		var baseline: float = rect.position.y + floorf((rect.size.y - body) * 0.5) + font.get_ascent(body_size)
		c.draw_string(font, Vector2(rect.position.x + _icon + 8.0, baseline), _row_names[at], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT * fade)
		if _row_rights[at] != "":
			var right_end: float = rect.end.x - 4.0 - (_marks[at - drawn.x].custom_minimum_size.x + 4.0 if int(_rows[at]["hand"]) != NONE and at - drawn.x < _marks.size() else 0.0)
			var label_base: float = rect.position.y + floorf((rect.size.y - label) * 0.5) + font.get_ascent(label_size)
			c.draw_string(font, Vector2(rect.position.x, label_base), _row_rights[at], HORIZONTAL_ALIGNMENT_RIGHT, right_end - rect.position.x, label_size, (HudArt.GOLD if int(_rows[at]["worn"]) > 0 else HudArt.TEXT_MUTED) * fade)


func _icon_rect(row: Rect2) -> Rect2:
	return Rect2(row.position + Vector2(4.0, floorf((row.size.y - _icon) * 0.5)), Vector2(_icon, _icon))

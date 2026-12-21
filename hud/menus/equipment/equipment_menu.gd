extends Control
## One player's Equipment screen (HUD redesign, the owner's of 2026-12-07: "an 'equipment' screen
## which should show all equipable slots and make it easy to equip/unequip things ... Also stats (and
## comparisons) should be clearly visible for every item"). The first tab of the Select menu: Select
## opens it and closes it again; LB / RB, from any row, go on to the Inventory tab
## (`hud/menus/inventory/`): it sends `tab_wanted`, and `panels.gd` opens the other.
## It never pauses, sits in its seat's room (the whole view with one player, else its quarter:
## `move_room`) and answers only its owner.
##
## - **The column** (the left), one row of slots a line (`equipment_slots.gd`): the tabs; Staffs, one
##   row a hand (its button, its staff's head, name and numbers, its cards and, at the row's end, its
##   sigil sockets); Relics "2/10" (the run's slots, the rest locked: "unlock in the hub"); Quick slots
##   (the d-pad's four arms); the wizard's Health, Mana, Coins and Keys where there is room. The d-pad
##   and the left stick move in it (up and down a row, wrapping round on a fresh press; left and right
##   along one). The tab row is no stop: LB / RB switch tabs from anywhere.
## - **A**, or right past a row's last slot, unrolls the slot's list on the right: "Empty" first (it
##   unequips), then what the bag has for it, a staff with a tally of its base stats against the
##   hand's ("▲1 ▼2", `StaffBaseStats`, as its popover shows them); up and down pick (wrapping round
##   on a fresh press), A puts the pick in the slot, left or B rolls the list up. **X** unequips the
##   slot. **Y**, on a bag staff for a slot whose staff holds cards, puts it there and moves the old
##   staff's cards onto it ("Equip + move cards"); on a staff from another slot, swaps the two and
##   trades their cards, each slot keeping its own ("Swap + move cards"; `staff_equip_moving_requested`,
##   `CardMove`; the owner, 2026-12-21).
## - **RT and LT** (UIFocus `jumped`) jump to their hand's row from the column; in a list they page
##   it a screen (`page`, its window a `widgets/list_window.gd` with its scroll cue).
## - **Where it was** is kept for its seat until the run ends: the slot focused, each slot's last pick
##   and the tab last shown (`last_tab`).
## - **The popover** (`widgets/popover.gd`; the owner's answers of 2026-12-21) beside the focused slot,
##   or the pick as the list's focus lands on it: what it is (a staff's base stats compared with the
##   hand's staff's, `ItemPopoverData`, signs, arrows and colours, no words; its cards; with Y offered,
##   where "Equip + move cards" puts the cards: after, and to the bag; a relic, a sigil or a quick
##   item its icon, words and what it swaps out), and what the buttons do there, one a line, A's
##   first (Choose, Equip, Swap, Unequip; Y's, X's, then B's). Under it, a slim bar keeps the
##   column-level buttons: LB / RB the tabs, RT / LT the hands.
##
## Requests only, each the simulation's to apply or refuse (`inventory_refused` shows its words):
## a hand `staff_hand_requested` (with the cards moved, `staff_equip_moving_requested`), a sigil socket `sigil_put_requested` (after `sigil_take_requested`
## of the one there: a swap), a relic slot `relic_wear_requested` naming the slot (it swaps out the
## relic there when every slot is full) and `relic_off_requested`, a quick slot `quick_bind_requested`.
## It reads only what the seat's events tell (`InventoryMirror`; `player_stats_changed`), the
## popover's subjects from `ItemCardData` (Spells' `staff_view`) and items' looks (`ItemLooks`).
##
## The flat look ("Rail", HUD redesign): a glass card (`HudArt.glass`) with the seat's colour along
## its top and its corner mark and pips, small-caps headers over hairlines, the thin face in its roles
## (`UiText`, following the Text size), flat chips for the buttons. Smooth: the focus ring slides and
## eases in (`HudArt.focus_ease`), the list unrolls and rolls up a row a step, the popover unrolls and
## eases to its next place and height,
## the screen fades in and out. Drawn shapes, then icons, then text; its words are made as what they
## say changes, never a frame.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const InputGlyphs := preload("res://core/input/input_glyphs.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const MenuTabsScript := preload("res://hud/widgets/menu_tabs.gd")
const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")
const ItemPopoverData := preload("res://hud/widgets/item_popover_data.gd")
const ItemCardDataScript := preload("res://hud/widgets/item_card_data.gd")
const ItemStatsScript := preload("res://hud/widgets/item_stats.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const ListWindow := preload("res://hud/widgets/list_window.gd")
const Slots := preload("res://hud/menus/equipment/equipment_slots.gd")

const NONE: int = -1
const HANDS: int = 4
const ARMS: int = 4
## Each hand's button, by hand (0 RB, 1 RT, 2 LB, 3 LT).
const HAND_ACTIONS: Array[StringName] = [&"staff_1", &"staff_2", &"staff_3", &"staff_4"]
## The hands LT / RT (UIFocus `jumped`, -1 then +1) jump to in the column: LT's, RT's. RB and LB are
## LB / RB, the tabs' buttons.
const JUMP_HANDS: Array[int] = [3, 1]
## Select: closes it (the Select menu's button opens and closes it).
const TOGGLE_ACTION: StringName = &"inventory"
## The buttons it reads itself (LB / RB only to tell a fresh press from the one that opened it).
const READ_ACTIONS: Array[StringName] = [&"inventory", &"page_prev", &"page_next"]
## The first row the focus stops on (row 0 is the tabs, worked by LB / RB alone).
const FIRST_ROW: int = 1
## The Select menu's tabs, this first.
const TABS: Array[String] = ["Equipment", "Inventory"]
const EQUIPMENT_TAB: int = 0
const INVENTORY_TAB: int = 1
const ARM_WORDS: Array[String] = ["Up", "Right", "Down", "Left"]
## Each arm's name by its cell: words, not the d-pad's glyph (in the menu the d-pad moves the focus).
const ARM_LABELS: Array[String] = ["UP", "RIGHT", "DOWN", "LEFT"]
const ARM_SHORT: Array[String] = ["U", "R", "D", "L"]
## Each hand's button's name where no input says the device's (`_hand_word`).
const HAND_NAMES: Array[String] = ["RB", "RT", "LB", "LT"]

## Words.
const STAFFS_HEADER: String = "STAFFS"
const RELICS_HEADER: String = "RELICS %d/%d"
const QUICK_HEADER: String = "QUICK SLOTS"
const WIZARD_HEADER: String = "WIZARD"
const BAG_HEADER: String = "IN THE BAG"
const LOCKED_TEXT: String = "Locked slots: unlock in the hub"
const EMPTY_HAND: String = "Empty slot"
const EMPTY_HAND_HINT: String = "No staff"
const EMPTY_ITEM: String = "Empty"
const UNEQUIP: String = "Empty: unequip"
const NOTHING_FITS: String = "Nothing in the bag fits"
const NOTHING_ON: String = "Nothing to take off"
const TITLES: Array[String] = ["", "Choose a staff for %s", "Choose a sigil for this staff", "Choose a relic for slot %d", "Choose an item for %s"]
const CHOOSE_VERB: String = "Choose"
const EQUIP_VERB: String = "Equip"
const SWAP_VERB: String = "Swap"
const UNEQUIP_VERB: String = "Unequip"
const BACK_VERB: String = "Back"
const CLOSE_VERB: String = "Close"
const JUMP_VERB: String = "Staffs"
const TABS_VERB: String = "Tabs"
const MOVE_VERB: String = "Equip + move cards"
const SWAP_MOVE_VERB: String = "Swap + move cards"
## The popover's strips for "Equip + move cards": the new staff's cards after, and those to the bag.
const AFTER_LABEL: String = "After"
const TO_BAG_LABEL: String = "To the bag"
## On a swap, the cards the staff going to the other slot takes there.
const OTHER_LABEL: String = "Other slot"
## The popover's widest share of the glass, and its card icons' size.
const POPOVER_SHARE: float = 0.45
const CARD_ICON: float = 8.0
const STAT_WORDS: Array[String] = ["Health", "Mana", "Coins", "Keys"]
const VS_SWAP: String = "swaps out %s"
const VS_FREE: String = "into an empty slot"

## Colours: the comparison's (the item card's), and a refusal's words.
const BETTER: Color = PopoverScript.BETTER_COLOUR
const WORSE: Color = PopoverScript.WORSE_COLOUR
const WARN: Color = Color("#ffa23c")
const HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.11)
const ROW_FILL: Color = HudArt.SEGMENT_CHOSEN
const CELL_FILL: Color = Color(1.0, 1.0, 1.0, 0.05)
const LOCK: Color = Color(1.0, 1.0, 1.0, 0.22)

## Seconds: the screen's fade in and out, the list's unroll (a row a step), a refusal's note.
const FADE_SECONDS: float = 0.1
const UNROLL_SECONDS: float = 0.12
const NOTE_SECONDS: float = 1.4
## How fast the focus ring slides to its slot (the share of the way left a 60th of a second).
const RING_FOLLOW: float = 0.45
## The most rows the list shows at once (a quarter's: 3).
const MOST_LIST_ROWS: int = 6
## Below this width the room is a quarter: smaller tiles, no card strip, short words.
const COMPACT_BELOW: float = 420.0

## The player index 0-3. Set before adding the node to the tree.
@export var index: int = 0
## The item card's data (the HUD's one, `panels.gd`): a staff's preview and numbers, an item's look.
var card_data: ItemCardDataScript = null

## Sent when its owner asks for another tab of the Select menu (`INVENTORY_TAB`).
signal tab_wanted(player: int, tab: int)

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
var _input: InputManagerScript = null
var _mirror: MirrorScript = MirrorScript.new()
var _health: float = -1.0
var _max_health: float = 100.0
var _mana: float = -1.0
var _max_mana: float = 100.0

var _open: bool = false
## The screen's fade (0 hidden to 1 shown).
var _shown: float = 0.0
var _rows: Array[Array] = []
## The focused slot: kept while it is closed, so it opens where it was (until the run ends).
var _row: int = FIRST_ROW
var _col: int = 0
## Each slot's last pick (`_slot_key` to `Slots.key_of`), and the Select menu's tab last shown: kept
## for the seat until the run ends (`forget`).
var _picks: Dictionary = {}
var _last_tab: int = EQUIPMENT_TAB
## The list of the focused slot: open, its candidates, the pick, the first row shown and how far it
## is unrolled (0 to 1).
var _listing: bool = false
var _cands: Array[Dictionary] = []
var _pick: int = 0
var _scroll: int = 0
## The list's window (`list_window.gd`): the pick's moves, pages and wraps, and the scroll that keeps
## it in view (`_pick` and `_scroll` follow it), with its scroll cue.
var _window: ListWindow = ListWindow.new()
var _unroll: float = 0.0
## The focus ring: where it is drawn, where it goes, and its strength (`HudArt.focus_ease`).
var _ring: Rect2 = Rect2()
var _ring_to: Rect2 = Rect2()
var _ring_strength: float = 0.0
var _note: String = ""
var _note_left: float = 0.0
var _seen: Dictionary = {}
var _dirty: bool = true
## The slot `_cands` are of: while the list rolls up after the focus moved, its rows stay that slot's
## until it is rolled up (Smooth), then follow the focus (`_cands_stale`).
var _cands_slot: Dictionary = {}
var _cands_stale: bool = false
## The card data's version shown (a staff's stats changed: shown again).
var _card_seen: int = -1

# --- Laid out (`_lay_out`), in this control's pixels ----------------------------------------
var _compact: bool = false
var _glass: Rect2 = Rect2()
var _headers: Array[Dictionary] = []
## Which of `_headers` is the relics' (its words follow the slots told), -1 none.
var _relic_header_at: int = -1
var _slot_rects: Array[Array] = []
var _hand_rows: Array[Rect2] = []
var _relic_cells: Array[Rect2] = []
var _relic_more: int = 0
var _locked_at: Vector2 = Vector2(-1.0, -1.0)
var _quick_cells: Array[Rect2] = []
var _quick_width: float = 0.0
var _stats_at: Vector2 = Vector2(-1.0, -1.0)
var _stats_width: float = 0.0
var _pane: Rect2 = Rect2()
var _list_top: float = 0.0
var _list_row: float = 0.0
var _list_max: int = 0
var _hints_y: float = 0.0
var _head: float = 16.0
var _cell: float = 14.0
var _socket: float = 8.0
var _list_icon: float = 14.0

# --- Words and looks made as they change (`_make_texts`) -----------------------------------
var _hand_names: PackedStringArray = PackedStringArray(["", "", "", ""])
var _hand_numbers: PackedStringArray = PackedStringArray(["", "", "", ""])
var _hand_heads: Array[Texture2D] = [null, null, null, null]
var _hand_cards: Array[Array] = [[], [], [], []]
var _socket_icons: Array[Array] = [[], [], [], []]
var _relic_icons: Array[Texture2D] = []
var _relic_header: String = ""
var _quick_icons: Array[Texture2D] = [null, null, null, null]
var _quick_names: PackedStringArray = PackedStringArray(["", "", "", ""])
var _quick_counts: PackedStringArray = PackedStringArray(["", "", "", ""])
var _stat_values: PackedStringArray = PackedStringArray(["", "", "", ""])
## The numbers the stats' words were made from (`_make_stats`).
var _stats_told: PackedInt32Array = PackedInt32Array()
var _pane_title: String = ""
## The focused slot's kind, and whether it is a hand with a staff to compare a pick with.
var _focused_kind: int = Slots.Kind.TABS
var _against: bool = false
var _relic_more_text: String = ""
## Each candidate's tally words and their widths (better, then worse).
var _better_texts: PackedStringArray = PackedStringArray()
var _worse_texts: PackedStringArray = PackedStringArray()
var _better_widths: PackedFloat32Array = PackedFloat32Array()
var _worse_widths: PackedFloat32Array = PackedFloat32Array()
var _cand_name_widths: PackedFloat32Array = PackedFloat32Array()
## By hand: how many of its staff's card icons fit beside its name.
var _hand_card_room: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _cand_names: PackedStringArray = PackedStringArray()
var _cand_counts: PackedStringArray = PackedStringArray()
var _cand_icons: Array[Texture2D] = []
var _cand_heads: Array[Texture2D] = []
## The slim bar's words, in order (for tests).
var _hint_words: Array[String] = []
var _looks: Dictionary = {}

var _hand_glyphs: Array[ActionGlyphScript] = []
## The list's rows' marks (on the list's canvas): a staff on another hand shows that hand's button (a swap).
var _list_glyphs: Array[ActionGlyphScript] = []
var _pane_glyph: ActionGlyphScript = null
## The list's clip (the window's room, as far as it is unrolled) and the canvas its rows are drawn on.
var _list_clip: Control = null
var _list_canvas: Control = null
## The tabs along the top (`MenuTabs`: the Select menu's, LB / RB at its ends) and the slim bar of the
## column-level buttons.
var _tabs: MenuTabsScript = null
var _actions: ActionRowScript = null
## The popover beside the focused slot or the pick.
var _popover: PopoverScript = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	set_process(false)
	for action in READ_ACTIONS:
		_seen[action] = 0


## Its parts (the glyphs, the tabs, the bar, the popover) made and bound the first time it opens,
## never at the HUD's start: four screens a HUD, most never opened in a run (the HUD's start speed,
## tests/hud/test_hud_start_speed.gd).
func _build() -> void:
	if _popover != null:
		return
	for hand in HANDS:
		_hand_glyphs.append(_make_glyph("Hand%d" % hand))
	_pane_glyph = _make_glyph("PaneButton")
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
	# A mark a row the window can draw, a row partly in view included.
	for row in MOST_LIST_ROWS + 1:
		var mark: ActionGlyphScript = ActionGlyphScript.new()
		mark.name = "ListHand%d" % row
		mark.visible = false
		_list_canvas.add_child(mark)
		_list_glyphs.append(mark)
	_tabs = MenuTabsScript.new()
	_tabs.name = "Tabs"
	add_child(_tabs)
	_tabs.set_tabs(TABS)
	_actions = ActionRowScript.new()
	_actions.name = "Actions"
	add_child(_actions)
	_popover = PopoverScript.new()
	_popover.name = "Popover"
	add_child(_popover)
	for hand in HANDS:
		_hand_glyphs[hand].bind(_input)
		_hand_glyphs[hand].show_action(index, HAND_ACTIONS[hand])
	for mark in _list_glyphs:
		mark.bind(_input)
	_tabs.bind(_input)
	_tabs.show_for(index)
	_actions.bind(_input)
	_popover.bind(_input)
	_pane_glyph.bind(_input)


func _make_glyph(node_name: String) -> ActionGlyphScript:
	var glyph: ActionGlyphScript = ActionGlyphScript.new()
	glyph.name = node_name
	add_child(glyph)
	return glyph


## Connect to the event bus, the focus service and the input manager (once, by `panels.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript, input: InputManagerScript = null) -> void:
	_events = events
	_ui_focus = ui_focus
	_input = input
	if _events != null:
		ViewLater.hear(_events.inventory_announced, _on_inventory_announced)
		ViewLater.hear(_events.bag_changed, _on_bag_changed)
		ViewLater.hear(_events.owned_staff_changed, _on_owned_staff_changed)
		ViewLater.hear(_events.hands_changed, _on_hands_changed)
		ViewLater.hear(_events.quick_bound, _on_quick_bound)
		ViewLater.hear(_events.relics_worn_changed, _on_relics_worn_changed)
		ViewLater.hear(_events.inventory_refused, _on_inventory_refused)
		ViewLater.hear(_events.player_stats_changed, _on_stats_changed)
		ViewLater.hear(_events.run_started, _on_run_started)
		ViewLater.hear(_events.run_ended, _on_run_ended)
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.alternate.connect(_on_alternate)
		_ui_focus.extra.connect(_on_extra)
		_ui_focus.paged.connect(_on_paged)
		_ui_focus.jumped.connect(_on_jumped)


# --- Opening and closing ----------------------------------------------------------------

func is_open() -> bool:
	return _open


## Open it for its owner, the focus where it was when it last closed (RB's row the first time in a
## run), its list rolled up (closing any other panel of theirs). False if the owner has no device.
func open_equipment() -> bool:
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
	_last_tab = EQUIPMENT_TAB
	_listing = false
	_unroll = 0.0
	_note = ""
	_note_left = 0.0
	_ring_strength = 0.0
	_popover.reset()
	_cands_slot = {}
	_cands_stale = false
	_prime()
	_refill()
	_ring = _ring_to
	set_process(true)
	return true


## Close it if it is open.
func close_equipment() -> bool:
	if not _open or _ui_focus == null:
		return false
	return _ui_focus.close(index)


## The Select menu's tab its seat last had shown (`EQUIPMENT_TAB` or `INVENTORY_TAB`), for Select to
## open it there again.
func last_tab() -> int:
	return _last_tab


## Forget where it was (the run is over): the next opening starts on RB's row, on this tab.
func forget() -> void:
	_row = FIRST_ROW
	_col = 0
	_picks.clear()
	_last_tab = EQUIPMENT_TAB


## Lay it out over `room` (its parent's pixels: the whole view, or its seat's quarter) from now on.
func move_room(room: Rect2) -> void:
	if Rect2(position, size) == room:
		return
	position = room.position
	size = room.size
	if _open:
		_relaid()


# --- What tests and screenshots read ------------------------------------------------------

func mirror() -> MirrorScript:
	return _mirror


## The column's rows of slots (copies).
func rows() -> Array[Array]:
	return _rows.duplicate(true)


## The focused slot (`equipment_slots.gd`'s), and whether its list is open.
func focused_slot() -> Dictionary:
	return _slot_at(_row, _col)


func is_listing() -> bool:
	return _listing


func candidates() -> Array[Dictionary]:
	return _cands.duplicate(true)


func pick() -> int:
	return _pick


## The popover (for tests and screenshots).
func popover() -> PopoverScript:
	return _popover


func note_text() -> String:
	return _note if _note_left > 0.0 else ""


func hint_words() -> Array[String]:
	return _hint_words.duplicate()


## The list's title over the pane ("Choose a staff for RB"), and each staff row's name ("Empty slot").
func pane_title() -> String:
	return _pane_title


func staff_row_names() -> Array[String]:
	var out: Array[String] = []
	out.assign(_hand_names)
	return out


## Whether the room is a quarter's (small tiles, short words).
func is_compact() -> bool:
	return _compact


## The glass card's rect and every slot's rect, in this control's pixels (for the layout tests).
func glass_rect() -> Rect2:
	return _glass


func slot_rects() -> Array[Array]:
	return _slot_rects.duplicate(true)


## The list's rows' rect `at` (0 the first shown), and the bottom of everything the column draws.
func list_row_rect(at: int) -> Rect2:
	return Rect2(_pane.position.x, _list_top + _list_row * at, _pane.size.x, _list_row)


func column_bottom() -> float:
	var bottom: float = 0.0
	for row: Array in _slot_rects:
		for rect: Rect2 in row:
			bottom = maxf(bottom, rect.end.y)
	if _stats_at.y >= 0.0:
		bottom = maxf(bottom, _stats_at.y + 2.0 * _line(UiText.Role.BODY))
	return bottom


func hints_top() -> float:
	return _hints_y


## Whether the eases (fade, ring, unroll, popover) are still moving.
func is_moving() -> bool:
	if _popover == null:
		return false
	return _shown != (1.0 if _open else 0.0) or _ring != _ring_to or _ring_strength != (1.0 if _open else 0.0) or _unroll != (1.0 if _listing else 0.0) or _window.moving() or _popover.is_moving()


# --- Steps --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	step(delta)


## Read the buttons and move the eases on. Called every frame while open or fading; tests call it.
func step(delta: float) -> void:
	if _popover == null:
		# Never opened: nothing made, nothing to move.
		return
	if _open:
		if _presses(TOGGLE_ACTION) > 0:
			close_equipment()
			return
		if card_data != null and card_data.version_of(index) != _card_seen:
			_refill()
		if _note_left > 0.0:
			_note_left -= delta
			if _note_left <= 0.0:
				_dirty = true
	_step_eases(delta)
	if _window.moving():
		_window.step(delta)
		_place_list_glyphs()
		_list_canvas.queue_redraw()
	_popover.step(delta)
	if _actions.is_moving():
		_actions.step()
	if _dirty:
		_dirty = false
		_place_glyphs()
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
	var unroll: float = move_toward(_unroll, 1.0 if _listing else 0.0, delta / UNROLL_SECONDS)
	if unroll != _unroll:
		_unroll = unroll
		_place_list_glyphs()
		_place_list()
		queue_redraw()
		if _unroll <= 0.0 and _cands_stale:
			# Rolled up: the list is the focused slot's again.
			_after_focus()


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


# --- Moving and choosing -----------------------------------------------------------------

## UIFocus's navigator (the d-pad and the left stick): moves in the column, or the list's pick.
func _navigate(_control: Control, direction: Vector2i) -> Control:
	move(direction, _ui_focus != null and _ui_focus.is_repeating(index))
	return self


## Move the focus `direction`: up and down the column (past its ends round to the other, on a fresh
## press; a held repeat, `held`, stops there), left and right along a row, and right past a row's
## last slot unrolls its list. While the list is open: up and down move its pick the same way, left
## rolls it up.
func move(direction: Vector2i, held: bool = false) -> void:
	if not _open:
		return
	if _listing:
		if direction.y != 0 and not _cands.is_empty():
			_move_pick(_window.step_by(signi(direction.y), not held))
		elif direction.x < 0:
			close_list()
		return
	if direction.y != 0:
		var row: int = _stepped(_row, direction.y, FIRST_ROW, _rows.size() - 1, held)
		_focus(row, mini(_col, (_rows[row] as Array).size() - 1))
	elif direction.x > 0 and _col >= (_rows[_row] as Array).size() - 1:
		accept()
	elif direction.x != 0:
		_focus(_row, clampi(_col + direction.x, 0, (_rows[_row] as Array).size() - 1))


## LT / RT's page (the shared menu stepper's): the open list's pick moves a screen of rows, stopping
## at its ends. Nothing in the column (its rows fit; there the triggers jump to their hands).
func page(way: int) -> void:
	if not _open or not _listing or _cands.is_empty() or way == 0:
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
	_show_popover()
	_show_hints()
	_changed()


## Focus slot `col` of row `row`.
func _focus(row: int, col: int) -> void:
	if row == _row and col == _col:
		return
	_row = row
	_col = col
	_rumble()
	_after_focus()


## A on the focused slot: its list unrolls, the pick on the slot's last pick where it is still offered
## (else the first thing past "Empty"); with the list open, the pick goes in the slot.
func accept() -> void:
	if not _open:
		return
	if _listing:
		if _pick >= 0 and _pick < _cands.size():
			equip(_cands[_pick])
		close_list()
		return
	var at: Dictionary = focused_slot()
	if int(at.get("kind", Slots.Kind.TABS)) == Slots.Kind.TABS:
		return
	if _cands_stale:
		_cands_stale = false
		_fill_cands()
	if _cands.is_empty():
		_say(NOTHING_FITS)
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	_listing = true
	_pick = _first_pick(at)
	_keep_pick_shown()
	# A list unrolled anew starts where it is going.
	_window.snap()
	_after_focus()


## Where a list unrolled on `at` starts: its last pick where it is still offered, else the first
## thing to put on, past "Empty".
func _first_pick(at: Dictionary) -> int:
	var kept: String = String(_picks.get(_slot_key(at), ""))
	if kept != "":
		for i in _cands.size():
			if Slots.key_of(_cands[i]) == kept:
				return i
	if _cands.size() > 1 and int(_cands[0]["what"]) == Slots.What.EMPTY:
		return 1
	return 0


static func _slot_key(at: Dictionary) -> String:
	return "%d:%d:%d" % [int(at.get("kind", 0)), int(at.get("at", 0)), int(at.get("socket", 0))]


## B: the list rolls up, or (none open) the screen closes.
func back() -> void:
	if not _open:
		return
	if _listing:
		close_list()
	else:
		close_equipment()


## The list rolls up, its pick kept for the slot's next list.
func close_list() -> void:
	if not _listing:
		return
	if _pick >= 0 and _pick < _cands.size():
		_picks[_slot_key(focused_slot())] = Slots.key_of(_cands[_pick])
	_listing = false
	_after_focus()


## X: what the focused slot holds is taken off.
func unequip() -> void:
	if not _open:
		return
	var at: Dictionary = focused_slot()
	if not Slots.is_filled(_mirror, at):
		_say(NOTHING_ON)
		close_list()
		return
	equip({"what": Slots.What.EMPTY})
	close_list()


## RT's or LT's button in the column: the focus jumps to that hand's row (in a list they page it).
func hand_pressed(hand: int) -> void:
	if not _open or _listing or hand < 0 or hand >= HANDS:
		return
	_focus(FIRST_ROW + hand, 0)


## Put `candidate` in the focused slot (`Slots.What.EMPTY`: take off what it holds): the requests
## `Slots.requests_for` says, each sent as its command.
func equip(candidate: Dictionary) -> void:
	if _events == null:
		return
	var asks: Array[Dictionary] = Slots.requests_for(_mirror, focused_slot(), candidate)
	if not asks.is_empty():
		UiSounds.send(_events, UiSounds.CHOOSE)
	for ask: Dictionary in asks:
		match int(ask["ask"]):
			Slots.Ask.HAND:
				_send_hand(int(ask["staff"]), int(ask["hand"]))
			Slots.Ask.SIGIL_TAKE:
				_events.sigil_take_requested.emit(index, int(ask["staff"]), StringName(ask["id"]), _mirror.body)
			Slots.Ask.SIGIL_PUT:
				_events.sigil_put_requested.emit(index, int(ask["staff"]), StringName(ask["id"]), _mirror.body)
			Slots.Ask.RELIC_WEAR:
				_events.relic_wear_requested.emit(index, int(ask["slot"]), StringName(ask["id"]), _mirror.body)
			Slots.Ask.RELIC_OFF:
				_events.relic_off_requested.emit(index, int(ask["slot"]), _mirror.body)
			Slots.Ask.QUICK_BIND:
				_events.quick_bind_requested.emit(index, int(ask["slot"]), StringName(ask["bag"]), StringName(ask["id"]), _mirror.body)


## Y on a bag staff picked for a hand holding a staff with cards: it goes on that hand and the old
## staff's cards come along ("Equip + move cards", `CardMove`; the owner, 2026-12-21).
func move_cards() -> void:
	if not _open or not _listing or _pick < 0 or _pick >= _cands.size() or _events == null:
		return
	var shown: Dictionary = _cands[_pick]
	if not _can_move_cards(shown):
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	_events.staff_equip_moving_requested.emit(index, int(shown["number"]), int(focused_slot()["at"]), _mirror.body)
	close_list()


## Whether "Equip + move cards" is offered for `candidate` in the focused slot's list: a bag staff for
## a slot whose staff holds a card, or a staff on another slot (a swap trading the cards, the owner,
## 2026-12-21) where either staff holds one.
func _can_move_cards(candidate: Dictionary) -> bool:
	var at: Dictionary = focused_slot()
	if int(at.get("kind", Slots.Kind.TABS)) != Slots.Kind.HAND or int(candidate.get("what", Slots.What.EMPTY)) != Slots.What.STAFF:
		return false
	var there: int = _mirror.on_hand(int(at["at"]))
	if there == NONE:
		# An empty slot: nothing to move or trade (A puts the staff there).
		return false
	if _has_cards(there):
		return true
	# A swap between slots trades the cards: offered while either staff holds one.
	return int(candidate.get("from_hand", NONE)) != NONE and _has_cards(int(candidate["number"]))


## Whether staff `number` (as the mirror tells it) holds a card.
func _has_cards(number: int) -> bool:
	for id: Variant in _mirror.plan_of(number).get("cards", []):
		if StringName(id) != &"":
			return true
	return false


func _send_hand(number: int, hand: int) -> void:
	if _events != null and number != NONE:
		_events.staff_hand_requested.emit(index, number, hand, _mirror.body)


## Ask for another tab of the Select menu (`panels.gd` closes this one and opens it).
func want_tab(tab: int) -> void:
	if _open and tab != EQUIPMENT_TAB:
		close_list()
		_last_tab = tab
		tab_wanted.emit(index, tab)


func _say(words: String) -> void:
	_note = words
	_note_left = NOTE_SECONDS
	if _open:
		UiSounds.send(_events, UiSounds.DENY)
	_changed()


func _rumble() -> void:
	UiHaptics.pulse(_input, index, UiHaptics.POINT)


## The focus or the list changed: its candidates, the ring, the words and the card follow.
func _after_focus() -> void:
	if not _listing and _unroll > 0.0 and not _cands_slot.is_empty() and focused_slot() != _cands_slot:
		# The list still rolls up: it keeps its slot's rows till it is rolled up.
		_cands_stale = true
	else:
		_cands_stale = false
		_fill_cands()
	_ring_to = _focus_rect()
	_make_texts()
	_show_popover()
	_changed()


## The focused slot's candidates, the pick kept on the same candidate where it still is (a bag change
## while the list is open), and the list's window round it.
func _fill_cands() -> void:
	var kept: String = Slots.key_of(_cands[_pick]) if _listing and _pick >= 0 and _pick < _cands.size() else ""
	var anew: bool = focused_slot() != _cands_slot
	_cands_slot = focused_slot()
	_cands = Slots.candidates(_mirror, _cands_slot, _registry())
	if _listing and _cands.is_empty():
		_listing = false
	if kept != "":
		for at in _cands.size():
			if Slots.key_of(_cands[at]) == kept:
				_pick = at
				break
	_pick = clampi(_pick, 0, maxi(_cands.size() - 1, 0))
	_keep_pick_shown()
	if anew:
		_window.snap()


## The window over the candidates, on the pick: `_scroll` is the first row it goes to show; the rows
## glide there (`step`).
func _keep_pick_shown() -> void:
	if _list_max <= 0:
		return
	_window.set_rows(_cands.size(), _list_max)
	_window.focus_to(_pick)
	_scroll = _window.top()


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


func _on_quick_bound(player: int, slot: int, bag: StringName, id: StringName) -> void:
	if player != index:
		return
	_mirror.hear_quick(slot, bag, id)
	_refill()


func _on_relics_worn_changed(player: int, worn: Array[StringName]) -> void:
	if player != index:
		return
	_mirror.hear_worn(worn)
	_refill()


func _on_inventory_refused(player: int, reason: String) -> void:
	if player == index and _open:
		_say(reason)


func _on_stats_changed(player: int, health: float, max_health: float, mana: float, max_mana: float) -> void:
	if player != index:
		return
	_health = health
	_max_health = maxf(max_health, 1.0)
	_mana = mana
	_max_mana = maxf(max_mana, 1.0)
	if _open and _make_stats():
		queue_redraw()


func _on_closed(player: int) -> void:
	if player != index or not _open:
		return
	if _listing and _pick >= 0 and _pick < _cands.size():
		_picks[_slot_key(focused_slot())] = Slots.key_of(_cands[_pick])
	_open = false
	_listing = false
	_popover.hide_popover()
	_changed()


func _on_activated(player: int, _control: Control) -> void:
	if player == index:
		accept()


func _on_cancelled(player: int) -> void:
	if player == index:
		back()


func _on_alternate(player: int, _control: Control) -> void:
	if player == index:
		unequip()


func _on_extra(player: int, _control: Control) -> void:
	if player == index:
		move_cards()


## LT / RT (UIFocus `jumped`): a list pages a screen; in the column, LT's and RT's hands' rows.
func _on_jumped(player: int, way: int) -> void:
	if player != index or not _open or way == 0:
		return
	if _listing:
		page(way)
	else:
		hand_pressed(JUMP_HANDS[0 if way < 0 else 1])


## LB / RB, from any row: the next or the previous tab, round past the ends (as every menu's tabs).
func _on_paged(player: int, way: int) -> void:
	if player != index or not _open or way == 0:
		return
	# The press that switched to this tab is heard here too, in the same signal, once the other tab
	# has opened this one: only a press made since it opened switches again.
	if _input != null and _presses(&"page_prev" if way < 0 else &"page_next") == 0:
		return
	want_tab(posmod(EQUIPMENT_TAB + signi(way), TABS.size()))


## A run starts or ends: where it was is forgotten.
func _on_run_started(_player_count: int) -> void:
	forget()


func _on_run_ended(_victory: bool) -> void:
	forget()


## What the seat's events said changed (or the screen opened): the rows, the focus kept where it can
## be, the list's candidates, the layout, the words and the card.
func _refill() -> void:
	if card_data != null:
		_card_seen = card_data.version_of(index)
	if not _open:
		return
	_rows = Slots.rows(_mirror)
	_row = clampi(_row, FIRST_ROW, _rows.size() - 1)
	_col = clampi(_col, 0, (_rows[_row] as Array).size() - 1)
	_lay_out()
	_after_focus()
	_keep_pick_shown()


func _slot_at(row: int, col: int) -> Dictionary:
	if row < 0 or row >= _rows.size():
		return {}
	var line: Array = _rows[row]
	return (line[col] as Dictionary).duplicate() if col >= 0 and col < line.size() else {}


func _focus_rect() -> Rect2:
	if _row < 0 or _row >= _slot_rects.size():
		return Rect2()
	var line: Array = _slot_rects[_row]
	return line[_col] if _col >= 0 and _col < line.size() else Rect2()


# --- The popover ------------------------------------------------------------------------

## The room the popover may use: the glass over the slim bar (it never covers the tabs' buttons).
func _popover_room() -> Rect2:
	return Rect2(_glass.position, Vector2(_glass.size.x, maxf(_hints_y - 3.0 - _glass.position.y, 0.0)))


## The popover beside the pick (the list open) or the focused slot: what it is, a staff's base stats
## against the hand's staff's, and what the buttons do there.
func _show_popover() -> void:
	if _popover == null:
		return
	var at: Dictionary = focused_slot()
	if at.is_empty() or int(at.get("kind", Slots.Kind.TABS)) == Slots.Kind.TABS or not Slots.has_list(at):
		_popover.hide_popover()
		return
	var data: Dictionary = _popover_data(at)
	if data.is_empty():
		data = {"title": EMPTY_ITEM}
	if not _listing and _slot_cands(at).is_empty():
		data["note"] = NOTHING_FITS
	data["actions"] = _popover_actions(at)
	data["seat"] = index
	_popover.fit_width(floorf(minf(_glass.size.x * POPOVER_SHARE, PopoverScript.MAX_WIDTH)))
	_popover.show_popover(data, _popover_anchor(), _popover_room())


## What the popover shows of the pick, or (no list, or "Empty" picked) of what the slot holds.
func _popover_data(at: Dictionary) -> Dictionary:
	if card_data == null:
		return {}
	var shown: Dictionary = _cands[_pick] if _listing and _pick >= 0 and _pick < _cands.size() else {}
	var kind: int = int(at["kind"])
	var slot_at: int = int(at["at"])
	if shown.is_empty() or int(shown["what"]) == Slots.What.EMPTY:
		return ItemPopoverData.of_item(_held_subject(at), {}, "", index)
	if int(shown["what"]) == Slots.What.STAFF:
		var staff: Dictionary = card_data.subject_of_staff(index, int(shown["number"]))
		var data: Dictionary = ItemPopoverData.of_item(staff, card_data.against_of(index, staff, slot_at), "", index)
		if _can_move_cards(shown):
			_add_move(data, staff, slot_at, int(shown.get("from_hand", NONE)) != NONE)
		return data
	var held: Variant = Slots.held(_mirror, at)
	var item: Dictionary = card_data.subject_of(index, {"kind": ItemKinds.kind_in(StringName(shown["bag"]), StringName(shown["id"])), "id": shown["id"], "count": shown["count"]})
	var swapped: String = VS_FREE
	if held is StringName and held != &"":
		swapped = VS_SWAP % String(_look_of(_bag_of_slot(kind, slot_at), StringName(held))["name"])
	return ItemPopoverData.of_item(item, {}, swapped, index)


## Where "Equip + move cards" puts the cards of the staff on hand `hand` and of `staff` (the pick's
## subject): `CardMove.plan`, the one rule the simulation moves them by, as two strips.
func _add_move(data: Dictionary, staff: Dictionary, hand: int, swap: bool) -> void:
	var old_number: int = _mirror.on_hand(hand)
	var old_plan: Dictionary = _mirror.plan_of(old_number)
	var old_cards: Array[StringName] = []
	for id: Variant in old_plan.get("cards", []):
		old_cards.append(StringName(id))
	var old_levels := PackedInt32Array(old_plan.get("levels", PackedInt32Array()))
	var new_cards: Array[StringName] = []
	new_cards.assign(staff.get("cards", []) as Array)
	var new_levels := PackedInt32Array(staff.get("levels", PackedInt32Array()))
	var slots: int = int((staff.get("stats", {}) as Dictionary).get(&"slots", float(new_cards.size())))
	var strips: Array[Dictionary] = []
	strips.assign(data.get("strips", []) as Array)
	var moved: Dictionary = CardMove.plan(old_cards, old_levels, new_cards, new_levels, slots)
	if swap:
		# Each slot keeps its cards: this one's onto the staff coming here, that one's onto this slot's
		# staff going there (`CardMove.trade`, the one rule the simulation moves by).
		# Its slots as the staff's own subject tells them (as the new staff's: its stats).
		var old_slots: int = int((card_data.subject_of_staff(index, old_number).get("stats", {}) as Dictionary).get(&"slots", float(old_cards.size())))
		var traded: Dictionary = CardMove.trade(new_cards, new_levels, slots, old_cards, old_levels, old_slots)
		moved = {"onto": traded["onto_first"], "to_bag": traded["to_bag"]}
		strips.append(_moved_strip(AFTER_LABEL, traded["onto_first"], slots))
		strips.append(_moved_strip(OTHER_LABEL, traded["onto_second"], old_slots))
	else:
		strips.append(_moved_strip(AFTER_LABEL, moved["onto"], slots))
	var to_bag: Array[StringName] = moved["to_bag"]
	if not to_bag.is_empty():
		var bag_icons: Array = []
		var bag_marks := PackedInt32Array()
		for id: StringName in to_bag:
			bag_icons.append(_card_icon(id))
			bag_marks.append(PopoverScript.MARK_TO_BAG)
		strips.append({"label": TO_BAG_LABEL, "icons": bag_icons, "marks": bag_marks})
	data["strips"] = strips


## A strip of `onto` (the cards a staff of `slots` slots holds after the move), each marked as moved, the
## rest of its slots empty.
func _moved_strip(label: String, onto: Array[StringName], slots: int) -> Dictionary:
	var icons: Array = []
	var marks := PackedInt32Array()
	for at in maxi(slots, onto.size()):
		icons.append(_card_icon(onto[at]) if at < onto.size() else null)
		marks.append(PopoverScript.MARK_MOVES if at < onto.size() else PopoverScript.MARK_EMPTY)
	return {"label": label, "icons": icons, "marks": marks}


func _card_icon(id: StringName) -> Texture2D:
	var spells: SpellsScript = card_data.spells if card_data != null else null
	return spells.component_icon_for(id, CARD_ICON) if spells != null and id != &"" else null


## What the buttons do at the focused slot, one a line, A's first: in the list the pick's verb (Equip,
## Swap, Unequip; a hand's glyph after it), Y's "Equip + move cards" where offered; in the column
## Choose; X's Unequip on a filled slot; B's Back or Close. Only what does something is listed.
func _popover_actions(at: Dictionary) -> Array[Dictionary]:
	var kind: int = int(at.get("kind", Slots.Kind.TABS))
	var hand_glyph: StringName = HAND_ACTIONS[int(at["at"])] if kind == Slots.Kind.HAND else &""
	var entries: Array[Dictionary] = []
	if _listing:
		var shown: Dictionary = _cands[_pick] if _pick >= 0 and _pick < _cands.size() else {}
		if not shown.is_empty():
			match int(shown["what"]):
				Slots.What.EMPTY:
					entries.append(ActionRowScript.entry(&"accept", UNEQUIP_VERB))
				Slots.What.STAFF:
					var swap: bool = int(shown.get("from_hand", NONE)) != NONE
					entries.append(ActionRowScript.entry(&"accept", SWAP_VERB if swap else EQUIP_VERB, ActionRowScript.Icon.NONE, hand_glyph))
					if _can_move_cards(shown):
						entries.append(ActionRowScript.entry(&"extra", SWAP_MOVE_VERB if swap else MOVE_VERB, ActionRowScript.Icon.NONE, hand_glyph))
				_:
					entries.append(ActionRowScript.entry(&"accept", EQUIP_VERB))
	elif not _slot_cands(at).is_empty():
		entries.append(ActionRowScript.entry(&"accept", CHOOSE_VERB))
	if Slots.is_filled(_mirror, at):
		entries.append(ActionRowScript.entry(&"alternate", UNEQUIP_VERB))
	entries.append(ActionRowScript.entry(&"back", BACK_VERB if _listing else CLOSE_VERB))
	return entries


## The focused slot's candidates: the list's, or (it still rolls up with another slot's) the slot's own.
func _slot_cands(at: Dictionary) -> Array[Dictionary]:
	return Slots.candidates(_mirror, at, _registry()) if _cands_stale else _cands


## The popover's anchor: the pick's row (the list open), else the focused slot.
func _popover_anchor() -> Rect2:
	if _listing and not _cands.is_empty():
		return list_row_rect(clampi(_pick - _scroll, 0, maxi(_list_max - 1, 0)))
	return _focus_rect()


func _held_subject(at: Dictionary) -> Dictionary:
	var held: Variant = Slots.held(_mirror, at)
	var kind: int = int(at["kind"])
	if kind == Slots.Kind.HAND:
		return card_data.subject_of_staff(index, int(held)) if int(held) != NONE else {}
	if not (held is StringName) or held == &"":
		return {}
	var bag: StringName = _bag_of_slot(kind, int(at["at"]))
	return card_data.subject_of(index, {"kind": ItemKinds.kind_in(bag, StringName(held)), "id": held})


## Hand `hand`'s button's name on its seat's device ("RB", "R1", a key...).
func _hand_word(hand: int) -> String:
	if _input == null:
		return HAND_NAMES[hand]
	var label: String = String(InputGlyphs.glyph(_input.glyph_kind(index), HAND_ACTIONS[hand]).get("label", ""))
	return label if label != "" else HAND_NAMES[hand]


func _bag_of_slot(kind: int, slot_at: int) -> StringName:
	match kind:
		Slots.Kind.SIGIL:
			return Slots.SIGILS
		Slots.Kind.RELIC:
			return Slots.RELICS
		Slots.Kind.QUICK:
			return Slots.quick_bag(_mirror, slot_at)
	return Slots.STAFFS


## The list's clip and canvas, as far as the list is unrolled.
func _place_list() -> void:
	var shown_rows: int = mini(_cands.size(), _list_max)
	var list_height: float = roundf(_list_row * float(shown_rows) * _eased(_unroll))
	# The list's clip: the window's room as far as the list is unrolled (it unrolls a row at a time).
	_list_clip.position = Vector2(_pane.position.x, _list_top)
	_list_clip.size = Vector2(_pane.size.x, list_height)
	_list_canvas.position = Vector2.ZERO
	_list_canvas.size = Vector2(_pane.size.x, _list_row * float(maxi(_list_max, 1)))


static func _eased(t: float) -> float:
	var left: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - left * left * left


# --- Layout -----------------------------------------------------------------------------

func _font() -> Font:
	return UiText.font()


func _line(role: UiText.Role) -> float:
	return ceilf(_font().get_height(UiText.size_of(role)))


func _width_of(text: String, role: UiText.Role) -> float:
	return ceilf(_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x)


## Lay out the card, the column's slots, the pane and the hints in this control's size, at the text
## size now (so Large text makes rows taller, and a section that no longer fits is left out).
func _lay_out() -> void:
	_compact = size.x < COMPACT_BELOW
	var margin: float = 2.0 if _compact else 10.0
	var pad: float = 5.0 if _compact else 8.0
	var gap: float = 6.0 if _compact else 12.0
	_head = 12.0 if _compact else 16.0
	_cell = 11.0 if _compact else 14.0
	_socket = 7.0 if _compact else 9.0
	_list_icon = 10.0 if _compact else 14.0
	_glass = Rect2(Vector2(margin, margin), size - Vector2(margin, margin) * 2.0).abs()
	var inner: Rect2 = _glass.grow(-pad)
	var label: float = _line(UiText.Role.LABEL)
	var body: float = _line(UiText.Role.BODY)
	var column_width: float = floorf(inner.size.x * 0.47) if _compact else floorf((inner.size.x - gap) * 0.5)
	# The tabs along the top of the column, past the seat's mark (`MenuTabs`, as the pause menu's).
	_tabs.measure()
	var tab_height: float = _tabs.custom_minimum_size.y
	_tabs.position = Vector2(inner.position.x + 8.0, inner.position.y)
	_tabs.size = Vector2(maxf(column_width - 8.0, _tabs.custom_minimum_size.x), tab_height)
	_hints_y = inner.end.y - ActionRowScript.height()
	_actions.position = Vector2(inner.position.x, _hints_y)
	var left: float = inner.position.x
	var y: float = inner.position.y + tab_height + 4.0
	var bottom: float = _hints_y - 3.0
	_headers.clear()
	_slot_rects.clear()
	_hand_rows.clear()
	_slot_rects.append([Rect2(_tabs.position, _tabs.size)])
	# Staffs.
	y = _header(STAFFS_HEADER, left, y, column_width)
	var hand_row: float = maxf(_head, body + label) + 3.0
	for hand in HANDS:
		var row_rect := Rect2(left, y, column_width, hand_row)
		_hand_rows.append(row_rect)
		var line: Array = [Rect2(row_rect.position, Vector2(column_width, hand_row))]
		var sockets: int = (_rows[1 + hand] as Array).size() - 1 if _rows.size() > 1 + hand else 0
		if sockets > 0:
			var sockets_from: float = row_rect.end.x - 3.0 - float(sockets) * (_socket + 2.0)
			line[0] = Rect2(row_rect.position, Vector2(sockets_from - 2.0 - row_rect.position.x, hand_row))
			for socket in sockets:
				line.append(Rect2(sockets_from + float(socket) * (_socket + 2.0), y + floorf((hand_row - _socket) * 0.5), _socket, _socket))
		_slot_rects.append(line)
		y += hand_row + 1.0
	# Relics: the run's slots, then the locked ones up to the most.
	_relic_cells.clear()
	_relic_header_at = -1
	_relic_more = 0
	_locked_at = Vector2(-1.0, -1.0)
	var relic_count: int = _mirror.worn_relics().size()
	if relic_count > 0:
		_relic_header_at = _headers.size()
		y = _header("", left, y + 2.0, column_width)
		var most: int = maxi(Slots.most_relic_slots(), relic_count)
		var fits: int = int(floorf((column_width + 2.0) / (_cell + 2.0)))
		var drawn: int = mini(most, fits)
		if drawn < most:
			drawn = maxi(relic_count, fits - 1)
			_relic_more = most - drawn
		var line: Array = []
		for at in drawn:
			var cell := Rect2(left + float(at) * (_cell + 2.0), y, _cell, _cell)
			_relic_cells.append(cell)
			if at < relic_count:
				line.append(cell)
		_slot_rects.append(line)
		y += _cell + 2.0
		if not _compact and relic_count < most:
			_locked_at = Vector2(left, y)
			y += label + 1.0
	# Quick slots.
	y = _header(QUICK_HEADER, left, y + 2.0, column_width)
	_quick_cells.clear()
	var quick_width: float = floorf(column_width / float(ARMS))
	_quick_width = quick_width
	# The arm's glyph, word and count on the cell's first line; its item's name under them.
	var quick_height: float = maxf(_cell, ActionGlyphScript.GLYPH_HEIGHT + (0.0 if _compact else body + 1.0))
	var quick_line: Array = []
	for arm in ARMS:
		var cell := Rect2(left + float(arm) * quick_width, y, _cell, _cell)
		_quick_cells.append(cell)
		quick_line.append(Rect2(cell.position, Vector2(quick_width - 2.0, quick_height)))
	_slot_rects.append(quick_line)
	y += quick_height + 2.0
	# The wizard's numbers, where there is room.
	_stats_at = Vector2(-1.0, -1.0)
	var stats_y: float = y + 2.0 + label + 3.0
	if stats_y + 2.0 * body <= bottom:
		y = _header(WIZARD_HEADER, left, y + 2.0, column_width)
		_stats_at = Vector2(left, y)
		_stats_width = column_width
	# The pane: what the focused slot is, its list and the card.
	var pane_left: float = left + column_width + gap
	_pane = Rect2(pane_left, inner.position.y + tab_height + 4.0, inner.end.x - pane_left, 0.0)
	_pane.size.y = bottom - _pane.position.y
	_list_top = _pane.position.y + ActionGlyphScript.GLYPH_HEIGHT + 3.0 + label + 3.0
	_list_row = maxf(_list_icon, body) + 4.0
	var room: float = bottom - _list_top
	# The list keeps at least half the pane for the card.
	_list_max = clampi(int(floorf(room * 0.5 / _list_row)), 1, 3 if _compact else MOST_LIST_ROWS)
	_place_list()


## A section's header at (`x`, `y`): its words, and a hairline under them `width` long. The y under it.
func _header(words: String, x: float, y: float, width: float) -> float:
	var label: float = _line(UiText.Role.LABEL)
	_headers.append({"words": words, "at": Vector2(x, y), "width": width})
	return y + label + 3.0


## Every word and look the screen draws, made from the mirror and the layout (never in `_draw`).
func _make_texts() -> void:
	for hand in HANDS:
		var number: int = int(Slots.held(_mirror, Slots.slot(Slots.Kind.HAND, hand)))
		_hand_cards[hand] = []
		_socket_icons[hand] = []
		if number == NONE:
			_hand_names[hand] = EMPTY_HAND
			_hand_numbers[hand] = EMPTY_HAND_HINT
			_hand_heads[hand] = null
			continue
		var plan: Dictionary = _mirror.plan_of(number)
		var base: StaffBase = _mirror.base_of(number)
		_hand_heads[hand] = base.head if base != null else null
		var slot_width: float = (_slot_rects[1 + hand][0] as Rect2).size.x if 1 + hand < _slot_rects.size() else 100.0
		var width: float = slot_width - 22.0 - _head - 4.0
		_hand_names[hand] = _fit(_staff_name(plan), width, UiText.Role.BODY)
		_hand_numbers[hand] = _fit(_numbers_line(ItemStatsScript.numbers_of_plan(plan)), width, UiText.Role.LABEL)
		_hand_card_room[hand] = 0
		if card_data != null and not _compact:
			_hand_cards[hand] = card_data.subject_of_staff(index, number).get("card_icons", []) as Array
			var words: float = maxf(_width_of(_hand_names[hand], UiText.Role.BODY), _width_of(_hand_numbers[hand], UiText.Role.LABEL))
			_hand_card_room[hand] = clampi(int(floorf((width - words - 8.0) / 9.0)), 0, _hand_cards[hand].size())
		for id in _mirror.sigils_of(number):
			_socket_icons[hand].append(_icon_of(Slots.SIGILS, id))
	var worn: Array[StringName] = _mirror.worn_relics()
	_relic_icons.clear()
	for id in worn:
		_relic_icons.append(_icon_of(Slots.RELICS, id) if id != &"" else null)
	_relic_header = RELICS_HEADER % [worn.size(), maxi(Slots.most_relic_slots(), worn.size())]
	_relic_more_text = "+%d" % _relic_more
	if _relic_header_at >= 0 and _relic_header_at < _headers.size():
		_headers[_relic_header_at]["words"] = _relic_header
	for arm in ARMS:
		var id: StringName = _mirror.quick_id(arm)
		var bag: StringName = Slots.quick_bag(_mirror, arm)
		_quick_icons[arm] = _icon_of(bag, id) if id != &"" else null
		_quick_names[arm] = _fit(String(_look_of(bag, id)["name"]) if id != &"" else EMPTY_ITEM, _quick_width - _cell - 6.0, UiText.Role.BODY)
		_quick_counts[arm] = "x%d" % _mirror.count_of(bag, id) if id != &"" else ""
	_make_stats()
	# The pane.
	var at: Dictionary = focused_slot()
	var kind: int = int(at.get("kind", Slots.Kind.TABS))
	_focused_kind = kind
	_against = kind == Slots.Kind.HAND and int(Slots.held(_mirror, at)) != NONE
	match kind:
		Slots.Kind.HAND:
			_pane_title = TITLES[kind] % _hand_word(int(at["at"]))
		Slots.Kind.RELIC:
			_pane_title = TITLES[kind] % (int(at["at"]) + 1)
		Slots.Kind.QUICK:
			_pane_title = TITLES[kind] % ARM_WORDS[int(at["at"])]
		_:
			_pane_title = TITLES[kind]
	_pane_title = _fit(_pane_title, _pane.size.x - 20.0, UiText.Role.BODY)
	_cand_names.resize(_cands.size())
	_cand_counts.resize(_cands.size())
	_cand_icons.resize(_cands.size())
	_cand_heads.resize(_cands.size())
	_cand_name_widths.resize(_cands.size())
	_better_texts.resize(_cands.size())
	_worse_texts.resize(_cands.size())
	_better_widths.resize(_cands.size())
	_worse_widths.resize(_cands.size())
	var name_room: float = _pane.size.x - _list_icon - 12.0 - _tally_width()
	for i in _cands.size():
		var candidate: Dictionary = _cands[i]
		_cand_icons[i] = null
		_cand_heads[i] = null
		_cand_counts[i] = ""
		match int(candidate["what"]):
			Slots.What.EMPTY:
				_cand_names[i] = UNEQUIP
			Slots.What.STAFF:
				var number: int = int(candidate["number"])
				var from_hand: int = int(candidate.get("from_hand", NONE))
				# A staff on another hand keeps room for its hand's button (as wide as that hand's chip).
				var mark_room: float = _hand_glyphs[from_hand].custom_minimum_size.x + 4.0 if from_hand != NONE else 0.0
				_cand_names[i] = _fit(_staff_name(_mirror.plan_of(number)), name_room - mark_room, UiText.Role.BODY)
				var base: StaffBase = _mirror.base_of(number)
				_cand_heads[i] = base.head if base != null else null
			Slots.What.ITEM:
				var bag: StringName = StringName(candidate["bag"])
				var id: StringName = StringName(candidate["id"])
				_cand_names[i] = _fit(String(_look_of(bag, id)["name"]), name_room, UiText.Role.BODY)
				_cand_icons[i] = _icon_of(bag, id)
				_cand_counts[i] = "x%d" % int(candidate["count"]) if int(candidate["count"]) > 1 else ""
		_cand_name_widths[i] = _width_of(_cand_names[i], UiText.Role.BODY)
		_better_texts[i] = _tally_text(int(candidate["better"]))
		_worse_texts[i] = _tally_text(int(candidate["worse"]))
		_better_widths[i] = 6.0 + _width_of(_better_texts[i], UiText.Role.LABEL)
		_worse_widths[i] = 6.0 + _width_of(_worse_texts[i], UiText.Role.LABEL)
	_show_hints()


## The slim bar: the column-level buttons only (the owner, 2026-12-21): LB / RB the tabs, and in the
## column RT / LT the hands (what A, X, Y and B do is the popover's).
func _show_hints() -> void:
	var entries: Array[Dictionary] = [ActionRowScript.entry(&"page_prev"), ActionRowScript.entry(&"page_next", TABS_VERB)]
	if not _listing:
		# RT and LT jump to their hands' rows (`JUMP_HANDS`).
		entries.append(ActionRowScript.entry(HAND_ACTIONS[JUMP_HANDS[0]]))
		entries.append(ActionRowScript.entry(HAND_ACTIONS[JUMP_HANDS[1]], JUMP_VERB))
	_hint_words.clear()
	for entry: Dictionary in entries:
		_hint_words.append(String(entry.get(ActionRowScript.LayerScript.ENTRY_LEAD, "")))
	# A new list each time (the row keeps the one it is shown), made only as the focus or pick changes.
	_actions.show_entries(index, entries)


## The wizard's numbers' words, as whole numbers: made again only when one shown changes (health
## and mana are told often). True when one did.
func _make_stats() -> bool:
	var told: PackedInt32Array = PackedInt32Array([roundi(maxf(_health, 0.0)), roundi(_max_health), roundi(maxf(_mana, 0.0)), roundi(_max_mana), _mirror.count_of(&"currency", &"coin"), _mirror.count_of(&"currency", &"key"), 1 if _health >= 0.0 else 0, 1 if _mana >= 0.0 else 0])
	if told == _stats_told:
		return false
	_stats_told = told
	_stat_values[0] = "%d/%d" % [told[0], told[1]] if told[6] == 1 else "-"
	_stat_values[1] = "%d/%d" % [told[2], told[3]] if told[7] == 1 else "-"
	_stat_values[2] = str(told[4])
	_stat_values[3] = str(told[5])
	return true


func _tally_width() -> float:
	return _width_of("00 00", UiText.Role.LABEL) + 16.0


func _numbers_line(numbers: Dictionary) -> String:
	if numbers.is_empty():
		return ""
	return "DMG %s  DLY %ss  MANA %s" % [ItemStatsScript.shown(float(numbers[&"damage"]), 1), ItemStatsScript.shown(float(numbers[&"delay"]), 2), ItemStatsScript.shown(float(numbers[&"mana"]), 0)]


func _staff_name(plan: Dictionary) -> String:
	var named: String = String(plan.get("name", ""))
	var base: StaffBase = plan.get("staff") as StaffBase
	if named == "" and base != null:
		named = base.shown_name()
	return named


## `text` cut with "…" to fit `width` in `role`.
func _fit(text: String, width: float, role: UiText.Role) -> String:
	if _width_of(text, role) <= width:
		return text
	var cut: String = text
	while cut.length() > 1 and _width_of(cut + "…", role) > width:
		cut = cut.left(cut.length() - 1)
	return cut + "…"


func _registry() -> RegistryScript:
	return card_data.registry as RegistryScript if card_data != null else null


## An item's look (`ItemLooks`), kept by bag and id.
func _look_of(bag: StringName, id: StringName) -> Dictionary:
	var key: String = "%s/%s" % [bag, id]
	if not _looks.has(key):
		var spells: SpellsScript = card_data.spells if card_data != null else null
		_looks[key] = ItemLooks.of(ItemKinds.kind_in(bag, id), id, _registry(), spells)
	return _looks[key]


func _icon_of(bag: StringName, id: StringName) -> Texture2D:
	var look: Dictionary = _look_of(bag, id)
	var small: Texture2D = look.get("icon_small") as Texture2D
	return small if small != null else look.get("icon") as Texture2D


## The glyphs: each hand's at its row, the pane's button (a hand's), the list's marks.
func _place_glyphs() -> void:
	var shown: bool = _open or _shown > 0.0
	for hand in HANDS:
		var glyph: ActionGlyphScript = _hand_glyphs[hand]
		glyph.visible = shown and hand < _hand_rows.size()
		if glyph.visible:
			var row: Rect2 = _hand_rows[hand]
			glyph.position = Vector2(row.position.x + 3.0, row.position.y + floorf((row.size.y - ActionGlyphScript.GLYPH_HEIGHT) * 0.5))
	var at: Dictionary = focused_slot()
	var kind: int = int(at.get("kind", Slots.Kind.TABS))
	_pane_glyph.visible = shown and (kind == Slots.Kind.HAND or kind == Slots.Kind.SIGIL)
	if _pane_glyph.visible:
		_pane_glyph.show_action(index, HAND_ACTIONS[int(at["at"])])
		_pane_glyph.position = _pane.position
	_place_list_glyphs()


## Each drawn list row of a staff on another hand marked with that hand's button, left of its tally,
## on the list's canvas where the row is drawn now. Allocates nothing (it runs each frame the list
## unrolls or scrolls).
func _place_list_glyphs() -> void:
	var drawn: Vector2i = _window.drawn_range() if (_open or _shown > 0.0) and _unroll > 0.0 else Vector2i.ZERO
	for row in _list_glyphs.size():
		var mark: ActionGlyphScript = _list_glyphs[row]
		var at: int = drawn.x + row
		var hand: int = int(_cands[at].get("from_hand", NONE)) if at < drawn.y and at < _cands.size() else NONE
		mark.visible = hand != NONE
		if hand == NONE:
			continue
		if mark.action() != HAND_ACTIONS[hand]:
			mark.show_action(index, HAND_ACTIONS[hand])
		var rect: Rect2 = _drawn_row(at)
		var right: float = rect.end.x - 4.0
		if _against:
			right -= _worse_widths[at] + 6.0 + _better_widths[at] + 4.0
		mark.position = Vector2(right - mark.custom_minimum_size.x, rect.position.y + floorf((rect.size.y - ActionGlyphScript.GLYPH_HEIGHT) * 0.5))


## Candidate `at`'s row where it is drawn now, on the list's canvas.
func _drawn_row(at: int) -> Rect2:
	return Rect2(0.0, _window.row_y(at, _list_row), _pane.size.x, _list_row)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_inside_tree() and _open:
		# The text size changed: rows and words follow.
		_relaid()


## Laid out again (a new room, a new text size): the focus ring, the list's window and the words follow.
func _relaid() -> void:
	_lay_out()
	_after_focus()
	_ring = _ring_to


# --- Drawing ----------------------------------------------------------------------------

func _draw() -> void:
	if _list_canvas != null:
		_list_canvas.queue_redraw()
	if not _open and _shown <= 0.0:
		return
	_draw_shapes()
	_draw_icons()
	_draw_words()


func _draw_shapes() -> void:
	var ramp: PackedColorArray = HudArt.player_ramp(index)
	HudArt.glass(self, _glass, HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, _glass.position + Vector2(3.0, 4.0), Vector2(1.0, 1.0), index, ramp[HudArt.LIGHT])
	for header: Dictionary in _headers:
		var at: Vector2 = header["at"]
		HudArt.hairline(self, at + Vector2(0.0, _line(UiText.Role.LABEL) + 1.0), float(header["width"]), HAIRLINE)
	# The focused hand's row: lit, with a gold bar at its left.
	if _row >= 1 and _row <= HANDS and _row - 1 < _hand_rows.size():
		var row: Rect2 = _hand_rows[_row - 1]
		draw_rect(row, ROW_FILL)
		HudArt.accent_bar(self, row.position, row.size.y, HudArt.GOLD, true)
	for hand in _hand_rows.size():
		var line: Array = _slot_rects[1 + hand] if 1 + hand < _slot_rects.size() else []
		var head_box := Rect2(_hand_rows[hand].position + Vector2(18.0, floorf((_hand_rows[hand].size.y - _head) * 0.5)), Vector2(_head, _head))
		draw_rect(head_box, CELL_FILL)
		for socket in range(1, line.size()):
			_draw_socket(line[socket], socket - 1 < (_socket_icons[hand] as Array).size())
	for at in _relic_cells.size():
		var cell: Rect2 = _relic_cells[at]
		draw_rect(cell, CELL_FILL)
		if at >= _relic_icons.size():
			_draw_lock(cell)
	for cell: Rect2 in _quick_cells:
		draw_rect(cell, CELL_FILL)
	if _stats_at.y >= 0.0:
		var body: float = _line(UiText.Role.BODY)
		for line in 2:
			HudArt.hairline(self, _stats_at + Vector2(0.0, body * float(line + 1)), _stats_width, Color(HAIRLINE, 0.06))
	_draw_list_shapes()
	HudArt.focus_ring(self, _ring, _ring_strength * (0.6 if _listing else 1.0))


func _draw_socket(rect: Rect2, filled: bool) -> void:
	# A diamond: rows of art pixels widening to the middle and back.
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


func _list_shown() -> int:
	var rows: int = mini(_cands.size() - _scroll, _list_max)
	return mini(rows, int(ceilf(float(rows) * _eased(_unroll) - 0.001)))


func _draw_list_shapes() -> void:
	HudArt.hairline(self, Vector2(_pane.position.x, _list_top - 2.0), _pane.size.x, HAIRLINE)
	# The scroll cue beside the list's room, while the list is longer than its window.
	if _list_shown() > 0:
		_window.draw_cue(self, Rect2(_pane.end.x + 3.0, _list_top, ListWindow.CUE_WIDTH, _list_clip.size.y))


## An arrow, its left at `at`'s x and its middle at `at`'s y, pointing up or down (its shape says
## which, never its colour alone).
func _draw_arrow(target: CanvasItem, at: Vector2, up: bool, color: Color) -> void:
	for row in 3:
		var width: float = 1.0 + float(row) * 2.0
		var y: float = at.y - 1.5 + (float(row) if up else float(2 - row))
		target.draw_rect(Rect2(at.x + 2.0 - float(row), y, width, 1.0), color)


func _draw_icons() -> void:
	for hand in _hand_rows.size():
		var row: Rect2 = _hand_rows[hand]
		var head_box := Rect2(row.position + Vector2(18.0, floorf((row.size.y - _head) * 0.5)), Vector2(_head, _head))
		StaffHeadScript.draw(self, _hand_heads[hand], head_box, index)
		var line: Array = _slot_rects[1 + hand] if 1 + hand < _slot_rects.size() else []
		var icons: Array = _socket_icons[hand]
		for socket in mini(icons.size(), line.size() - 1):
			var icon: Texture2D = icons[socket] as Texture2D
			if icon != null:
				var rect: Rect2 = line[socket + 1]
				draw_texture_rect(icon, Rect2(rect.get_center() - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), false)
		# The cards, left of the sockets (not in a quarter).
		var cards: Array = _hand_cards[hand]
		var shown_cards: int = mini(_hand_card_room[hand], cards.size())
		if shown_cards > 0:
			var end: float = (line[0] as Rect2).end.x - 2.0
			var x: float = end - float(shown_cards) * 9.0
			for at in shown_cards:
				var card_icon: Texture2D = cards[at] as Texture2D
				if card_icon != null:
					draw_texture_rect(card_icon, Rect2(x, row.position.y + 2.0, 8.0, 8.0), false)
				x += 9.0
	for at in mini(_relic_icons.size(), _relic_cells.size()):
		if _relic_icons[at] != null:
			draw_texture_rect(_relic_icons[at], _relic_cells[at].grow(-1.0), false)
	for arm in mini(ARMS, _quick_cells.size()):
		if _quick_icons[arm] != null:
			draw_texture_rect(_quick_icons[arm], _quick_cells[arm].grow(-1.0), false)


func _draw_words() -> void:
	var font: Font = _font()
	var label_size: int = UiText.size_of(UiText.Role.LABEL)
	var body_size: int = UiText.size_of(UiText.Role.BODY)
	var label: float = _line(UiText.Role.LABEL)
	var body: float = _line(UiText.Role.BODY)
	for header: Dictionary in _headers:
		var at: Vector2 = header["at"]
		draw_string(font, at + Vector2(0.0, font.get_ascent(label_size)), String(header["words"]), HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	for hand in _hand_rows.size():
		var row: Rect2 = _hand_rows[hand]
		var x: float = row.position.x + 18.0 + _head + 4.0
		var top: float = row.position.y + floorf((row.size.y - body - label) * 0.5)
		var empty: bool = _hand_heads[hand] == null
		draw_string(font, Vector2(x, top + font.get_ascent(body_size)), _hand_names[hand], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT_DIM if empty else HudArt.TEXT)
		draw_string(font, Vector2(x, top + body + font.get_ascent(label_size)), _hand_numbers[hand], HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM if empty else HudArt.TEXT_MUTED)
	if _relic_more > 0 and not _relic_cells.is_empty():
		var last: Rect2 = _relic_cells[_relic_cells.size() - 1]
		draw_string(font, Vector2(last.end.x + 3.0, last.position.y + font.get_ascent(label_size) + 1.0), _relic_more_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	if _locked_at.y >= 0.0:
		draw_string(font, _locked_at + Vector2(0.0, font.get_ascent(label_size)), LOCKED_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	for arm in mini(ARMS, _quick_cells.size()):
		var cell: Rect2 = _quick_cells[arm]
		var x: float = cell.end.x + 3.0
		var first: float = cell.position.y + floorf((ActionGlyphScript.GLYPH_HEIGHT - label) * 0.5) + font.get_ascent(label_size)
		var arm_label: String = ARM_SHORT[arm] if _compact else ARM_LABELS[arm]
		draw_string(font, Vector2(x, first), arm_label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
		x += _width_of(arm_label, UiText.Role.LABEL) + 3.0
		if not _compact:
			draw_string(font, Vector2(cell.end.x + 2.0, cell.position.y + ActionGlyphScript.GLYPH_HEIGHT + 1.0 + font.get_ascent(body_size)), _quick_names[arm], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT if _quick_icons[arm] != null else HudArt.TEXT_DIM)
		if _quick_counts[arm] != "":
			draw_string(font, Vector2(x, first), _quick_counts[arm], HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT)
	if _stats_at.y >= 0.0:
		var half: float = floorf(_stats_width * 0.5)
		for stat in STAT_WORDS.size():
			var at: Vector2 = _stats_at + Vector2(half * float(stat % 2), body * float(stat >> 1))
			draw_string(font, at + Vector2(0.0, font.get_ascent(body_size)), STAT_WORDS[stat], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT_MUTED)
			draw_string(font, at + Vector2(0.0, font.get_ascent(body_size)), _stat_values[stat], HORIZONTAL_ALIGNMENT_RIGHT, half - 8.0, body_size, HudArt.TEXT)
	# The pane.
	var title_x: float = _pane.position.x + (_pane_glyph.custom_minimum_size.x + 4.0 if _pane_glyph.visible else 0.0)
	draw_string(font, Vector2(title_x, _pane.position.y + font.get_ascent(body_size)), _pane_title, HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT)
	if _focused_kind != Slots.Kind.TABS:
		draw_string(font, Vector2(_pane.position.x, _list_top - 4.0 - label + font.get_ascent(label_size)), BAG_HEADER, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	# A refusal's words, at the right of the action row.
	if note_text() != "":
		draw_string(font, Vector2(_pane.position.x, _hints_y + floorf((ActionGlyphScript.GLYPH_HEIGHT - body) * 0.5) + font.get_ascent(body_size)), _note, HORIZONTAL_ALIGNMENT_RIGHT, _pane.size.x, body_size, WARN)


## The list's rows on its canvas, each where the window draws it now (gliding as it scrolls; the clip
## cuts a row partly out): shapes, then icons, then words.
func _draw_list() -> void:
	if (not _open and _shown <= 0.0) or _unroll <= 0.0 or _cands.is_empty():
		return
	var c: Control = _list_canvas
	var drawn: Vector2i = _window.drawn_range()
	var font: Font = _font()
	var label_size: int = UiText.size_of(UiText.Role.LABEL)
	var body_size: int = UiText.size_of(UiText.Role.BODY)
	var label: float = _line(UiText.Role.LABEL)
	var body: float = _line(UiText.Role.BODY)
	for at in range(drawn.x, mini(drawn.y, _cands.size())):
		var rect: Rect2 = _drawn_row(at)
		if at == _pick:
			c.draw_rect(rect, ROW_FILL)
			HudArt.accent_bar(c, rect.position, rect.size.y, HudArt.GOLD, true)
		c.draw_rect(_list_icon_rect(rect), CELL_FILL)
		if int(_cands[at]["what"]) == Slots.What.STAFF and _against:
			var middle: float = rect.position.y + floorf(rect.size.y * 0.5)
			var worse_x: float = rect.end.x - 4.0 - _worse_widths[at]
			_draw_arrow(c, Vector2(worse_x, middle), false, WORSE)
			_draw_arrow(c, Vector2(worse_x - 6.0 - _better_widths[at], middle), true, BETTER)
	for at in range(drawn.x, mini(drawn.y, _cands.size())):
		var icon: Rect2 = _list_icon_rect(_drawn_row(at))
		if _cand_heads[at] != null:
			StaffHeadScript.draw(c, _cand_heads[at], icon, index)
		elif _cand_icons[at] != null:
			c.draw_texture_rect(_cand_icons[at], icon.grow(-1.0), false)
	for at in range(drawn.x, mini(drawn.y, _cands.size())):
		var rect: Rect2 = _drawn_row(at)
		var x: float = rect.position.x + _list_icon + 8.0
		var baseline: float = rect.position.y + floorf((rect.size.y - body) * 0.5) + font.get_ascent(body_size)
		var empty: bool = int(_cands[at]["what"]) == Slots.What.EMPTY
		c.draw_string(font, Vector2(x, baseline), _cand_names[at], HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT_MUTED if empty else HudArt.TEXT)
		if _cand_counts[at] != "":
			c.draw_string(font, Vector2(x + _cand_name_widths[at] + 4.0, baseline), _cand_counts[at], HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_MUTED)
		if int(_cands[at]["what"]) == Slots.What.STAFF and _against:
			var label_base: float = rect.position.y + floorf((rect.size.y - label) * 0.5) + font.get_ascent(label_size)
			var worse_x: float = rect.end.x - 4.0 - _worse_widths[at]
			c.draw_string(font, Vector2(worse_x + 6.0, label_base), _worse_texts[at], HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, WORSE)
			var better_x: float = worse_x - 6.0 - _better_widths[at]
			c.draw_string(font, Vector2(better_x + 6.0, label_base), _better_texts[at], HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, BETTER)


func _list_icon_rect(row: Rect2) -> Rect2:
	return Rect2(row.position + Vector2(4.0, floorf((row.size.y - _list_icon) * 0.5)), Vector2(_list_icon, _list_icon))


## Where the list is drawn, in rows from its top (eases to the window's top as it scrolls; for tests).
func list_offset() -> float:
	return _window.offset()


## A tally's count: its arrow and colour say which way (the owner, 2026-12-21: no words).
func _tally_text(count: int) -> String:
	return str(count)

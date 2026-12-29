extends Control
## One player's Equipment panel (the owner's B3, approved 2026-12-21: "Build it"; it replaces the
## Equipment and Inventory tabs). Select opens and closes it. It never pauses, answers only its owner,
## and sits sized to what it holds: centred with one player, in its seat's corner with two to four
## (`panel_layout.gd`).
##
## - **What it shows:** the four staff tiles (the slot's button, its staff and a row of sigil sockets
##   along its top: the sigils on it and one free while there is room), the quick slots as a 2 x 2 block
##   (each its item, its d-pad arm's arrow and its count), the relic slots (the run's, the rest locked)
##   and under them the bag as a grid in kind order (`bag_rows.gd`, `cells`), BAG_ROWS rows shown (four
##   in a quarter), scrolled by the cursor, LT / RT and the wheel, a cue while there is more.
## - **One cursor** moves over all of it in 2D with the stick and the d-pad (`move`; `panel_layout.gd`'s
##   `neighbour` between the slots, the grid's steps in the bag, scrolling past its last row shown).
## - **Slot first:** A on a slot lights what in the bag fits it (`Slots.candidates`; a staff slot also
##   the other slots' staffs, a swap) and dims the rest; the cursor steps among those, A puts the one
##   under it in the slot, B goes back to the slot.
## - **Item first:** A on a bag item that fits a slot picks it up (it rides the cursor); A on a slot it
##   fits puts it there (what was there goes to the bag), A on the bag or B puts it back. The slots it
##   fits are outlined while it is carried.
## - **The popover** (`widgets/popover.gd`) beside the cursor: what is under it, or what is carried or
##   picked compared with the slot (a staff's base stats against the slot's staff's), and what the
##   buttons do there, A's first: Choose, Pick up, Equip / Swap / Wear, Y "Equip + move cards" / "Swap
##   + move cards" (`staff_equip_moving_requested`, `CardMove`), Y Unequip, X Drop (a bag item; a worn
##   staff or relic straight from its slot: a staff moves whole, its cards and sigils on it), B.
## - **The mouse** (the keyboard seat's, the owner's B2): pointing moves the cursor, a click picks up and
##   puts down (or chooses a slot), dragging carries and letting go puts down, a right-click opens the
##   popover's actions as a list to click, the wheel scrolls the bag.
##
## Requests only, each the simulation's to apply or refuse (`inventory_refused` shows its words at the
## bar's right): `Slots.requests_for`'s (`staff_hand_requested`, `sigil_take_requested` /
## `sigil_put_requested`, `relic_wear_requested` / `relic_off_requested`, `quick_bind_requested`),
## `staff_equip_moving_requested` and `bag_drop_requested`. It reads only what the seat's events tell
## (`InventoryMirror`; `player_stats_changed`), the popover's subjects from `ItemCardData`, items' looks
## (`ItemLooks`).
##
## The flat look ("Rail"): a glass card with the seat's colour along its top, its corner mark, small-caps
## labels over hairlines, flat cells, the gold focus ring easing to the cursor, the thin face's roles
## following the Text size. Smooth: the panel fades in and out, the ring slides, the bag's rows glide as
## it scrolls, the carried item rides the cursor, the popover unrolls and eases (docs/STYLE.md).

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")
const ItemPopoverData := preload("res://hud/widgets/item_popover_data.gd")
const ItemCardDataScript := preload("res://hud/widgets/item_card_data.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const Slots := preload("res://hud/menus/equipment/equipment_slots.gd")
const Rows := preload("res://hud/menus/equipment/bag_rows.gd")
const Layout := preload("res://hud/menus/equipment/panel_layout.gd")

const NONE: int = -1
const HANDS: int = 4
const ARMS: int = 4
## Each slot's button, by hand (0 RB, 1 RT, 2 LB, 3 LT).
const HAND_ACTIONS: Array[StringName] = [&"staff_1", &"staff_2", &"staff_3", &"staff_4"]
## Select: closes it (Select opens and closes it).
const TOGGLE_ACTION: StringName = &"inventory"
const READ_ACTIONS: Array[StringName] = [&"inventory"]
## Below this width the room is a quarter.
const COMPACT_BELOW: float = 420.0
## The popover's widest share of a quarter.
const POPOVER_SHARE: float = 0.55

## Words.
const TITLE: String = "EQUIPMENT"
const STATS_WORDS: String = "HP %d/%d   MANA %d/%d"
const STAFFS_LABEL: String = "STAFFS"
const QUICK_LABEL: String = "QUICK"
const RELICS_LABEL: String = "RELICS %d/%d"
const BAG_LABEL: String = "BAG"
const CHOOSING_LABELS: Array[String] = ["", "BAG: STAFFS FOR %s", "BAG: SIGILS FOR THIS STAFF", "BAG: RELICS FOR SLOT %d", "BAG: ITEMS FOR %s"]
const ARM_WORDS: Array[String] = ["UP", "RIGHT", "DOWN", "LEFT"]
const HAND_NAMES: Array[String] = ["RB", "RT", "LB", "LT"]
const CHOOSE_VERB: String = "Choose"
const PICK_VERB: String = "Pick up"
const EQUIP_VERB: String = "Equip"
const SWAP_VERB: String = "Swap"
const WEAR_VERB: String = "Wear"
const UNEQUIP_VERB: String = "Unequip"
const DROP_VERB: String = "Drop"
const MOVE_VERB: String = "Equip + move cards"
const SWAP_MOVE_VERB: String = "Swap + move cards"
const PUT_BACK_VERB: String = "Put back"
const BACK_VERB: String = "Back"
const CANCEL_VERB: String = "Cancel"
const CLOSE_VERB: String = "Close"
const BAR_VERB: String = "Choose / pick up"
const EMPTY_SLOT: String = "Empty slot"
const NOTHING_FITS: String = "Nothing in your bag fits here"
const NOT_THERE: String = "That doesn't fit there"
const NO_SLOT_FOR: String = "No slot for that. Press X to drop it."
const VS_SWAP: String = "swaps out %s"
const VS_FREE: String = "into an empty slot"

## Colours: a refusal's words, the cells, the dimmed and the locked.
const WARN: Color = Color("#ffa23c")
const HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.11)
const TILE_FILL: Color = Color(1.0, 1.0, 1.0, 0.04)
const CELL_FILL: Color = Color(1.0, 1.0, 1.0, 0.05)
const EMPTY_CELL: Color = Color(1.0, 1.0, 1.0, 0.025)
const DIMMED: Color = Color(0.078, 0.071, 0.122, 0.72)
const LOCK: Color = Color(1.0, 1.0, 1.0, 0.22)

## Seconds: the fade in and out, a refusal's note. The share of the way the ring and the bag's rows
## ease a 60th of a second.
const FADE_SECONDS: float = 0.1
const NOTE_SECONDS: float = 1.4
const RING_FOLLOW: float = 0.45
const SCROLL_FOLLOW: float = 0.35
## How far the carried item rides above and right of the cursor, in cells.
const LIFT: Vector2 = Vector2(0.35, -0.35)

## The player index 0-3. Set before adding the node to the tree.
@export var index: int = 0
## The item card's data (the HUD's one, `panels.gd`): a staff's preview and numbers, an item's look.
var card_data: ItemCardDataScript = null

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
var _input: InputManagerScript = null
var _mirror: MirrorScript = MirrorScript.new()
var _health: float = -1.0
var _max_health: float = 100.0
var _mana: float = -1.0
var _max_mana: float = 100.0

var _open: bool = false
var _shown: float = 0.0
## The laid-out panel (`Layout.lay_out`) and the bag's cells (`Rows.cells`).
var _layout: Dictionary = {}
var _cells: Array[Dictionary] = []
## The cursor (a key of `_layout.rects`; a bag key is a shown cell), the bag's first row shown, and
## where its rows are drawn (eases to `_scroll`).
var _cursor: String = "hand0"
var _scroll: int = 0
var _scroll_drawn: float = 0.0
## The bag cell carried (item first; {} none) and the slot chosen (slot first; {} none) with its
## candidates and the keys the cursor steps among while it is chosen.
var _carry: Dictionary = {}
var _carry_from: int = NONE
var _chosen: Dictionary = {}
var _choices: Array[Dictionary] = []
var _targets: Array[String] = []
var _note: String = ""
var _note_left: float = 0.0
var _ring: Rect2 = Rect2()
var _ring_strength: float = 0.0
var _dirty: bool = true
var _seen: Dictionary = {}
var _card_seen: int = -1
var _compact: bool = false
var _looks: Dictionary = {}
## The mouse: the key a left press was on (a drag starts there), where the pointer is (this control's
## pixels; x < 0 none) and the right-click list of actions ({} closed: {"at", "rows": [{rect, action,
## words}]}).
var _press_key: String = ""
var _pointer: Vector2 = Vector2(-1.0, -1.0)
var _context: Dictionary = {}

## The slots lit (their keys) while something is carried or a slot chosen, made as either changes.
var _fits: Dictionary = {}
## The bag cells lit while a slot is chosen (index: true), made as it changes.
var _lit: Dictionary = {}
## Words made as they change (`_make_texts`), never a frame.
var _stats_words: String = ""
var _relics_words: String = ""
var _bag_words: String = ""
var _counts: Dictionary = {}

var _hand_glyphs: Array[ActionGlyphScript] = []
var _bar: ActionRowScript = null
var _popover: PopoverScript = null
## The bag's rows, drawn on their own canvas inside a clip (they glide as it scrolls).
var _bag_clip: Control = null
var _bag_canvas: Control = null
## Over everything: the carried item and the right-click list.
var _over: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	set_process(false)
	for action in READ_ACTIONS:
		_seen[action] = 0


## Its parts made and bound the first time it opens, never at the HUD's start (four panels a HUD,
## most never opened in a run: tests/hud/test_hud_start_speed.gd).
func _build() -> void:
	if _popover != null:
		return
	for hand in HANDS:
		var glyph: ActionGlyphScript = ActionGlyphScript.new()
		glyph.name = "Hand%d" % hand
		add_child(glyph)
		glyph.bind(_input)
		glyph.show_action(index, HAND_ACTIONS[hand])
		_hand_glyphs.append(glyph)
	_bag_clip = Control.new()
	_bag_clip.name = "BagClip"
	_bag_clip.clip_contents = true
	_bag_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bag_clip)
	_bag_canvas = Control.new()
	_bag_canvas.name = "Bag"
	_bag_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bag_clip.add_child(_bag_canvas)
	_bag_canvas.draw.connect(_draw_bag)
	_bar = ActionRowScript.new()
	_bar.name = "Bar"
	add_child(_bar)
	_bar.bind(_input)
	_popover = PopoverScript.new()
	_popover.name = "Popover"
	add_child(_popover)
	_popover.bind(_input)
	_over = Control.new()
	_over.name = "Over"
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_over)
	_over.draw.connect(_draw_over)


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
		_ui_focus.jumped.connect(_on_jumped)


# --- Opening and closing ----------------------------------------------------------------

func is_open() -> bool:
	return _open


## Open it for its owner, the cursor where it was when it last closed (RB's tile the first time in a
## run), nothing carried or chosen (closing any other panel of theirs). False if the owner has no
## device.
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
	_carry = {}
	_carry_from = NONE
	_chosen = {}
	_choices = []
	_targets = []
	_fits = {}
	_context = {}
	_press_key = ""
	_note = ""
	_note_left = 0.0
	_ring_strength = 0.0
	_popover.reset()
	_prime()
	_refill()
	_ring = rect_of(_cursor)
	_scroll_drawn = float(_scroll)
	set_process(true)
	return true


## Close it if it is open.
func close_equipment() -> bool:
	if not _open or _ui_focus == null:
		return false
	return _ui_focus.close(index)


## Forget where it was (the run is over): the next opening starts on RB's tile.
func forget() -> void:
	_cursor = "hand0"
	_scroll = 0
	_scroll_drawn = 0.0


## Lay it out over `room` (its parent's pixels: the whole view, or its seat's quarter) from now on.
func move_room(room: Rect2) -> void:
	if Rect2(position, size) == room:
		return
	position = room.position
	size = room.size
	if _open:
		_refill()
		_ring = rect_of(_cursor)


# --- What tests and screenshots read ------------------------------------------------------

func mirror() -> MirrorScript:
	return _mirror


## The cursor's key (`panel_layout.gd`), the slot it is on (`equipment_slots.gd`'s; {} on the bag) and
## the bag cell it is on ({} on a slot).
func cursor() -> String:
	return _cursor


func cursor_slot() -> Dictionary:
	return slot_of(_cursor)


func cursor_cell() -> Dictionary:
	var at: int = _cell_index(_cursor)
	return _cells[at] if at >= 0 and at < _cells.size() else {}


## The cursor straight onto `key` (a slot, or a bag cell shown that holds an item): for the screenshots
## and tests that stage a moment; false, and nothing moves, for any other key.
func focus_key(key: String) -> bool:
	if not _open or rect_of(key).size.x <= 0.0 or (Layout.bag_place(key).x >= 0 and _cell_index(key) >= _cells.size()):
		return false
	_cursor = key
	_after_move()
	return true


## The cursor onto bag cell `at` (scrolled into view); false for a cell past the bag's items.
func focus_cell(at: int) -> bool:
	if not _open or at < 0 or at >= _cells.size():
		return false
	_cursor = _show_cell(at)
	_after_move()
	return true


## The bag's cells (`Rows.cells`), the first row shown, and its rows shown and columns.
func cells() -> Array[Dictionary]:
	return _cells.duplicate(true)


func scroll() -> int:
	return _scroll


func bag_columns() -> int:
	return int(_layout.get("bag_columns", 1))


func bag_rows_shown() -> int:
	return int(_layout.get("bag_rows", Layout.BAG_ROWS))


## What is carried ({} none), the slot chosen ({} none) and the keys lit while one is.
func carried() -> Dictionary:
	return _carry.duplicate()


func chosen() -> Dictionary:
	return _chosen.duplicate()


func targets() -> Array[String]:
	return _targets.duplicate()


func popover() -> PopoverScript:
	return _popover


## What the popover's buttons say now, A's first ("Equip", "Drop"...).
func action_words() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in _actions_here():
		out.append(String(entry.get(ActionRowScript.LayerScript.ENTRY_LEAD, "")))
	return out


func note_text() -> String:
	return _note if _note_left > 0.0 else ""


func is_compact() -> bool:
	return _compact


## The panel's rect and a cell's (by key), in this control's pixels.
func panel_rect() -> Rect2:
	return _layout.get("panel", Rect2())


func rect_of(key: String) -> Rect2:
	var rects: Dictionary = _layout.get("rects", {})
	return rects.get(key, Rect2())


## The keys of every cell laid out now (the bag's shown ones too).
func keys() -> Array[String]:
	var out: Array[String] = []
	for key: Variant in (_layout.get("rects", {}) as Dictionary).keys():
		out.append(String(key))
	return out


## The right-click list's words ({} closed: empty).
func context_words() -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in _context.get("rows", []):
		out.append(String(row["words"]))
	return out


## Whether the eases (fade, ring, scroll, popover) are still moving.
func is_moving() -> bool:
	if _popover == null:
		return false
	return _shown != (1.0 if _open else 0.0) or _ring != rect_of(_cursor) or _scroll_drawn != float(_scroll) or _popover.is_moving()


# --- Steps --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	step(delta)


## Read Select and move the eases on. Called every frame while open or fading; tests call it.
func step(delta: float) -> void:
	if _popover == null:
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
	_popover.step(delta)
	if _bar.is_moving():
		_bar.step()
	if _dirty:
		_dirty = false
		_place_parts()
		queue_redraw()
		_bag_canvas.queue_redraw()
		_over.queue_redraw()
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
		_dirty = true
	var to: Rect2 = rect_of(_cursor)
	if _ring != to:
		var keep: float = pow(1.0 - RING_FOLLOW, delta * 60.0)
		var at: Vector2 = to.position + (_ring.position - to.position) * keep
		var end: Vector2 = to.end + (_ring.end - to.end) * keep
		_ring = Rect2(at, end - at)
		if _ring.position.distance_to(to.position) < 0.25 and _ring.end.distance_to(to.end) < 0.25:
			_ring = to
		_dirty = true
	if _scroll_drawn != float(_scroll):
		var keep_scroll: float = pow(1.0 - SCROLL_FOLLOW, delta * 60.0)
		_scroll_drawn = float(_scroll) + (_scroll_drawn - float(_scroll)) * keep_scroll
		if absf(_scroll_drawn - float(_scroll)) < 0.01:
			_scroll_drawn = float(_scroll)
		_dirty = true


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


# --- Moving -------------------------------------------------------------------------------

## UIFocus's navigator (the d-pad and the left stick).
func _navigate(_control: Control, direction: Vector2i) -> Control:
	move(direction)
	return self


## Move the cursor `direction` (one of the four). A slot chosen: to the next lit target that way (in
## their order). In the bag: a cell a step (scrolling past the rows shown; up off its first row into
## the slots). Among the slots: the nearest that way (`Layout.neighbour`), down off them into the bag.
func move(direction: Vector2i) -> void:
	if not _open or direction == Vector2i.ZERO:
		return
	_context = {}
	if not _chosen.is_empty():
		if _targets.is_empty():
			return
		var at: int = maxi(_targets.find(_target_key(_cursor)), 0)
		var way: int = 1 if direction.x > 0 or direction.y > 0 else -1
		_go(_targets[posmod(at + way, _targets.size())])
		return
	var place: Vector2i = Layout.bag_place(_cursor)
	if place.x >= 0:
		_move_in_bag(place, direction)
		return
	_go(Layout.neighbour(_layout.get("rects", {}), _cursor, direction, _steps_from(_cursor, direction)))


## Where a step from slot `from` `direction` may land: a tile's sockets are up from it and left and
## right of each other (down from them, the tile); otherwise every slot but the sockets, and down,
## the bag's first row shown.
func _steps_from(from: String, direction: Vector2i) -> Array[String]:
	var out: Array[String] = []
	var hand: String = ""
	if from.begins_with("socket"):
		hand = from.substr(6).split("_")[0]
		if direction.y > 0:
			out.append("hand" + hand)
			return out
		if direction.x != 0:
			for key: String in _slot_keys():
				if key.begins_with("socket%s_" % hand):
					out.append(key)
			if Layout.neighbour(_layout.get("rects", {}), from, direction, out) != from:
				return out
			out.clear()
	elif from.begins_with("hand") and direction.y < 0:
		for key: String in _slot_keys():
			if key.begins_with("socket%s_" % from.substr(4)):
				out.append(key)
		if not out.is_empty():
			return out
	for key: String in _slot_keys_and_first_bag_row():
		if not key.begins_with("socket"):
			out.append(key)
	return out


## The slots' keys and the bag's first row shown (holding items), where a step from a slot may land.
func _slot_keys_and_first_bag_row() -> Array[String]:
	var out: Array[String] = []
	for key: String in keys():
		var place: Vector2i = Layout.bag_place(key)
		if place.x < 0:
			out.append(key)
		elif place.y == 0 and _cell_index(key) < _cells.size():
			out.append(key)
	return out


func _move_in_bag(place: Vector2i, direction: Vector2i) -> void:
	var columns: int = bag_columns()
	var rows_shown: int = bag_rows_shown()
	var item: int = (place.y + _scroll) * columns + place.x
	if direction.x != 0:
		var next: int = item + direction.x
		if place.x + direction.x < 0 or place.x + direction.x >= columns or next < 0 or next >= _cells.size():
			return
		_go(Layout.bag_key(place.y, place.x + direction.x))
		return
	if direction.y < 0:
		if place.y > 0:
			_go(Layout.bag_key(place.y - 1, place.x))
		elif _scroll > 0:
			_scroll -= 1
			_go(Layout.bag_key(0, place.x), true)
		else:
			var up: Array[String] = []
			for key: String in _slot_keys():
				if not key.begins_with("socket"):
					up.append(key)
			_go(Layout.neighbour(_layout.get("rects", {}), _cursor, direction, up))
		return
	var below: int = item + columns
	if below >= _cells.size():
		# No row below: the last item of the next row, if there is one.
		var last_row: int = (_cells.size() - 1) / columns
		if (place.y + _scroll) >= last_row:
			return
		below = _cells.size() - 1
	var row: int = below / columns - _scroll
	if row >= rows_shown:
		_scroll += row - rows_shown + 1
		row = rows_shown - 1
	_go(Layout.bag_key(row, below % columns), true)


func _slot_keys() -> Array[String]:
	var out: Array[String] = []
	for key: String in keys():
		if Layout.bag_place(key).x < 0:
			out.append(key)
	return out


## The cursor onto `key` (`force`: the bag scrolled under it, so the same key is a new cell).
func _go(key: String, force: bool = false) -> void:
	if key == _cursor and not force:
		return
	_cursor = key
	UiHaptics.pulse(_input, index, UiHaptics.POINT)
	_after_move()


## LT / RT: the bag scrolls a screen of rows (the keyboard's are the mouse's buttons: its wheel
## scrolls).
func page(way: int) -> void:
	if not _open or way == 0:
		return
	_scroll_by(way * bag_rows_shown())


func _scroll_by(rows: int) -> void:
	var most: int = _most_scroll()
	var next: int = clampi(_scroll + rows, 0, most)
	if next == _scroll:
		return
	_scroll = next
	_keep_cursor_on_an_item()
	_after_move()


func _most_scroll() -> int:
	var columns: int = bag_columns()
	var rows_total: int = (_cells.size() + columns - 1) / columns
	return maxi(rows_total - bag_rows_shown(), 0)


## A bag cursor past the items (the bag shrank or scrolled): onto the last item, or the slots.
func _keep_cursor_on_an_item() -> void:
	if Layout.bag_place(_cursor).x < 0:
		return
	if _cell_index(_cursor) < _cells.size():
		return
	if _cells.is_empty():
		_cursor = "hand0"
		return
	_scroll = clampi(_scroll, 0, _most_scroll())
	var last: int = _cells.size() - 1
	var columns: int = bag_columns()
	var row: int = clampi(last / columns - _scroll, 0, bag_rows_shown() - 1)
	_cursor = Layout.bag_key(row, mini(last - (row + _scroll) * columns, columns - 1))


## The bag cell's index a bag key shows now (NONE: not a bag key).
func _cell_index(key: String) -> int:
	var place: Vector2i = Layout.bag_place(key)
	if place.x < 0:
		return NONE
	return (place.y + _scroll) * bag_columns() + place.x


## The key showing bag cell `at`, scrolling it into view.
func _show_cell(at: int) -> String:
	var columns: int = bag_columns()
	var row: int = at / columns
	if row < _scroll:
		_scroll = row
	elif row >= _scroll + bag_rows_shown():
		_scroll = row - bag_rows_shown() + 1
	return Layout.bag_key(row - _scroll, at % columns)


# --- Choosing, carrying, the buttons ----------------------------------------------------------

## The slot a key names (`equipment_slots.gd`'s; {} for the bag).
static func slot_of(key: String) -> Dictionary:
	if key.begins_with("socket"):
		var parts: PackedStringArray = key.substr(6).split("_")
		if parts.size() == 2:
			return Slots.slot(Slots.Kind.SIGIL, parts[0].to_int(), parts[1].to_int())
		return {}
	for prefix: String in ["hand", "relic", "quick"]:
		if key.begins_with(prefix):
			var kind: int = Slots.Kind.HAND if prefix == "hand" else (Slots.Kind.RELIC if prefix == "relic" else Slots.Kind.QUICK)
			return Slots.slot(kind, key.substr(prefix.length()).to_int())
	return {}


## A slot's key.
static func key_of_slot(at: Dictionary) -> String:
	match int(at.get("kind", Slots.Kind.TABS)):
		Slots.Kind.HAND:
			return "hand%d" % int(at["at"])
		Slots.Kind.SIGIL:
			return "socket%d_%d" % [int(at["at"]), int(at["socket"])]
		Slots.Kind.RELIC:
			return "relic%d" % int(at["at"])
		Slots.Kind.QUICK:
			return "quick%d" % int(at["at"])
	return ""


## A: by what is under the cursor and what is carried or chosen (see the top).
func accept() -> void:
	if not _open:
		return
	_context = {}
	var slot: Dictionary = cursor_slot()
	if not _carry.is_empty():
		if slot.is_empty():
			_put_back()
			return
		var choices: Array[Dictionary] = Slots.candidates(_mirror, slot, _registry())
		var choice: int = Rows.choice_of(_carry, choices)
		if choice == NONE:
			_say(NOT_THERE)
			return
		_send(slot, choices[choice])
		_carry = {}
		_after_move()
		return
	if not _chosen.is_empty():
		var picked: Dictionary = _choice_under_cursor()
		if picked.is_empty():
			_say(NOT_THERE)
			return
		_send(_chosen, picked)
		_end_choosing()
		return
	if not slot.is_empty():
		_choose(slot)
		return
	var cell: Dictionary = cursor_cell()
	if cell.is_empty():
		return
	if not _goes_in_a_slot(cell):
		_say(NO_SLOT_FOR)
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	_carry = cell.duplicate()
	_carry_from = _cell_index(_cursor)
	_after_move()


## B: what is carried goes back, the slot chosen is let go (the cursor on it again), or it closes.
func back() -> void:
	if not _open:
		return
	if not _context.is_empty():
		_context = {}
		_changed()
		return
	if not _carry.is_empty():
		_put_back()
	elif not _chosen.is_empty():
		_end_choosing()
	else:
		close_equipment()


## X: drop what is under the cursor (a bag item; a worn staff or relic from its slot).
func drop_here() -> void:
	if not _open or _events == null or not _carry.is_empty() or not _chosen.is_empty():
		return
	_context = {}
	var slot: Dictionary = cursor_slot()
	var drop: Dictionary = {}
	if slot.is_empty():
		drop = Rows.drop_of(cursor_cell())
	else:
		drop = _slot_drop(slot)
	if drop.is_empty():
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	_events.bag_drop_requested.emit(index, StringName(drop["bag"]), StringName(drop["id"]), int(drop["staff"]), _mirror.body, int(drop["level"]))


## Y: with a staff picked for a slot holding one (chosen, or carried onto it), "Equip + move cards" (a
## swap from another slot, "Swap + move cards"); on a filled slot, Unequip.
func extra() -> void:
	if not _open or _events == null:
		return
	_context = {}
	var moving: Dictionary = _moving_choice()
	if not moving.is_empty():
		UiSounds.send(_events, UiSounds.CHOOSE)
		_events.staff_equip_moving_requested.emit(index, int(moving["choice"]["number"]), int(moving["slot"]["at"]), _mirror.body)
		if not _carry.is_empty():
			_carry = {}
			_after_move()
		else:
			_end_choosing()
		return
	if not _carry.is_empty() or not _chosen.is_empty():
		return
	var slot: Dictionary = cursor_slot()
	if not slot.is_empty() and Slots.is_filled(_mirror, slot):
		_send(slot, {"what": Slots.What.EMPTY})


## The slot and the staff choice "Equip + move cards" would move, or {}.
func _moving_choice() -> Dictionary:
	var slot: Dictionary = {}
	var choice: Dictionary = {}
	if not _carry.is_empty():
		slot = cursor_slot()
		if slot.is_empty():
			return {}
		var choices: Array[Dictionary] = Slots.candidates(_mirror, slot, _registry())
		var at: int = Rows.choice_of(_carry, choices)
		choice = choices[at] if at != NONE else {}
	elif not _chosen.is_empty():
		slot = _chosen
		choice = _choice_under_cursor()
	if choice.is_empty() or not _can_move_cards(slot, choice):
		return {}
	return {"slot": slot, "choice": choice}


## Whether "Equip + move cards" is offered for `choice` in `slot` (the rule of #1482): a staff for a slot
## whose staff holds a card, or a staff from another slot where either holds one.
func _can_move_cards(slot: Dictionary, choice: Dictionary) -> bool:
	if int(slot.get("kind", Slots.Kind.TABS)) != Slots.Kind.HAND or int(choice.get("what", Slots.What.EMPTY)) != Slots.What.STAFF:
		return false
	var there: int = _mirror.on_hand(int(slot["at"]))
	if there == NONE:
		return false
	if _has_cards(there):
		return true
	return int(choice.get("from_hand", NONE)) != NONE and _has_cards(int(choice["number"]))


func _has_cards(number: int) -> bool:
	for id: Variant in _mirror.plan_of(number).get("cards", []):
		if StringName(id) != &"":
			return true
	return false


## Slot first: `slot`'s candidates lit, the cursor on the first.
func _choose(slot: Dictionary) -> void:
	var choices: Array[Dictionary] = Slots.candidates(_mirror, slot, _registry())
	var targets: Array[String] = _targets_of(slot, choices)
	if targets.is_empty():
		_say(NOTHING_FITS)
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	_chosen = slot.duplicate()
	_choices = choices
	_targets = targets
	_cursor = _targets[0]
	_after_move()


## The keys the cursor steps among while `slot` is chosen: the bag's cells that fit, in the bag's order
## (each scrolled to as the cursor reaches it; the cursor goes into the bag first), then the other
## slots' staffs (a swap), or, for a d-pad arm, the relic slots whose relic may be put on it.
func _targets_of(slot: Dictionary, choices: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for at in _cells.size():
		if Rows.fits(_cells[at], choices):
			out.append("cell%d" % at)
	for choice: Dictionary in choices:
		var from: int = int(choice.get("from_hand", NONE))
		if int(choice["what"]) == Slots.What.STAFF and from != NONE:
			out.append("hand%d" % from)
	if int(slot["kind"]) == Slots.Kind.QUICK:
		var worn: Array[StringName] = _mirror.worn_relics()
		for at in worn.size():
			if not _relic_choice(at, choices).is_empty():
				out.append("relic%d" % at)
	return out


## Which of `choices` (a d-pad arm's) is the relic worn in relic slot `at` ({} none).
func _relic_choice(at: int, choices: Array[Dictionary]) -> Dictionary:
	var worn: Array[StringName] = _mirror.worn_relics()
	for choice: Dictionary in choices:
		if at < worn.size() and int(choice["what"]) == Slots.What.ITEM and StringName(choice["bag"]) == Slots.RELICS and StringName(choice["id"]) == worn[at]:
			return choice
	return {}


## The choice the cursor is on while a slot is chosen ({} none).
func _choice_under_cursor() -> Dictionary:
	var slot: Dictionary = cursor_slot()
	if not slot.is_empty():
		if int(slot["kind"]) == Slots.Kind.RELIC and int(_chosen["kind"]) == Slots.Kind.QUICK:
			return _relic_choice(int(slot["at"]), _choices)
		if int(slot["kind"]) != Slots.Kind.HAND:
			return {}
		for choice: Dictionary in _choices:
			if int(choice["what"]) == Slots.What.STAFF and int(choice.get("from_hand", NONE)) == int(slot["at"]):
				return choice
		return {}
	var at: int = Rows.choice_of(cursor_cell(), _choices)
	return _choices[at] if at != NONE else {}


func _end_choosing() -> void:
	var back_to: String = key_of_slot(_chosen)
	_chosen = {}
	_choices = []
	_targets = []
	_cursor = back_to if rect_of(back_to).size.x > 0.0 else "hand0"
	_after_move()


func _put_back() -> void:
	UiSounds.send(_events, UiSounds.BACK)
	_carry = {}
	if _carry_from != NONE and _carry_from < _cells.size():
		_cursor = _show_cell(_carry_from)
	_carry_from = NONE
	_after_move()


## Whether bag cell `cell` goes in some slot (so A picks it up): a staff, a relic, a potion (a usable
## item), a sigil while a staff has a free socket.
func _goes_in_a_slot(cell: Dictionary) -> bool:
	for key: String in _slot_keys():
		if Rows.fits(cell, Slots.candidates(_mirror, slot_of(key), _registry())):
			return true
	return false


## Put `choice` in `slot` (`Slots.What.EMPTY`: take off what it holds): `Slots.requests_for`'s, each
## sent as its command.
func _send(slot: Dictionary, choice: Dictionary) -> void:
	if _events == null:
		return
	var asks: Array[Dictionary] = Slots.requests_for(_mirror, slot, choice)
	if not asks.is_empty():
		UiSounds.send(_events, UiSounds.CHOOSE)
	for ask: Dictionary in asks:
		match int(ask["ask"]):
			Slots.Ask.HAND:
				if int(ask["staff"]) != NONE:
					_events.staff_hand_requested.emit(index, int(ask["staff"]), int(ask["hand"]), _mirror.body)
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


## `bag_drop_requested`'s fields for dropping what `slot` wears (a staff on a hand by its number; a worn
## relic, which comes off as it drops), or {} (a sigil on a staff, a quick slot's item: the bag's).
func _slot_drop(slot: Dictionary) -> Dictionary:
	var held: Variant = Slots.held(_mirror, slot)
	match int(slot["kind"]):
		Slots.Kind.HAND:
			if int(held) == NONE:
				return {}
			var base: StaffBase = _mirror.base_of(int(held))
			return {"bag": Slots.STAFFS, "id": base.id if base != null else &"", "staff": int(held), "level": 0}
		Slots.Kind.RELIC:
			if not (held is StringName) or held == &"":
				return {}
			return {"bag": Slots.RELICS, "id": StringName(held), "staff": NONE, "level": 0}
	return {}


func _say(words: String) -> void:
	_note = words
	_note_left = NOTE_SECONDS
	if _open:
		UiSounds.send(_events, UiSounds.DENY)
	_changed()


# --- The mouse (the keyboard seat's) -------------------------------------------------------

## Whether its owner plays with the keyboard and the mouse.
func uses_mouse() -> bool:
	return _input != null and _input.device_of(index) == InputManagerScript.KEYBOARD


## The key under `at` (this control's pixels): a slot, or a bag cell holding an item; "" none.
func key_at(at: Vector2) -> String:
	var found: String = ""
	for key: String in keys():
		if not rect_of(key).has_point(at):
			continue
		if Layout.bag_place(key).x >= 0 and _cell_index(key) >= _cells.size():
			return ""
		# A socket lies inside its tile: the smaller wins.
		if found == "" or rect_of(key).get_area() < rect_of(found).get_area():
			found = key
	return found


## The pointer moved to `at`: the cursor follows it onto a cell (a slot chosen: onto a lit one).
func point(at: Vector2) -> void:
	if not _open:
		return
	_pointer = at
	var key: String = key_at(at)
	if key != "" and key != _cursor and _context.is_empty():
		if _chosen.is_empty() or _targets.has(_target_key(key)):
			_cursor = key
			_after_move()
	_changed()


## A mouse button pressed at `at`: the left picks up, puts down or chooses (as A on the cell under it),
## the right opens the actions' list there or (on it) does the one clicked, the wheel scrolls.
func press_mouse(button: MouseButton, at: Vector2) -> void:
	if not _open:
		return
	_pointer = at
	match button:
		MOUSE_BUTTON_WHEEL_UP:
			_scroll_by(-1)
		MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_by(1)
		MOUSE_BUTTON_RIGHT:
			_open_context(at)
		MOUSE_BUTTON_LEFT:
			if not _context.is_empty():
				_click_context(at)
				return
			var key: String = key_at(at)
			if key == "":
				if not _carry.is_empty() and not panel_rect().has_point(at):
					_put_back()
				return
			if key != _cursor:
				_cursor = key
				_after_move()
			_press_key = key
			accept()


## A mouse button let go at `at`: a drag (pressed on one cell, let go on another) puts down what it
## carries there.
func release_mouse(button: MouseButton, at: Vector2) -> void:
	if not _open or button != MOUSE_BUTTON_LEFT:
		return
	var key: String = key_at(at)
	var from: String = _press_key
	_press_key = ""
	if _carry.is_empty() or from == "" or key == "" or key == from:
		return
	_cursor = key
	_after_move()
	accept()


func _unhandled_input(event: InputEvent) -> void:
	if not _open or not uses_mouse():
		return
	var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * (event as InputEventMouse).position if event is InputEventMouse else Vector2.ZERO
	if event is InputEventMouseMotion:
		point(local)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed:
			press_mouse(button.button_index, local)
		else:
			release_mouse(button.button_index, local)


## The right-click list: the popover's actions at `at`, each a row to click.
func _open_context(at: Vector2) -> void:
	var entries: Array[Dictionary] = _actions_here()
	if entries.is_empty():
		_context = {}
		_changed()
		return
	var line: float = ceilf(UiText.font().get_height(UiText.size_of(UiText.Role.BODY))) + 4.0
	var width: float = 0.0
	var rows: Array[Dictionary] = []
	for entry: Dictionary in entries:
		var words: String = String(entry.get(ActionRowScript.LayerScript.ENTRY_LEAD, ""))
		width = maxf(width, _width_of(words, UiText.Role.BODY))
		rows.append({"action": StringName(entry.get(ActionRowScript.LayerScript.ENTRY_ACTION, &"")), "words": words})
	width += 12.0
	var top_left: Vector2 = at.min(size - Vector2(width, line * float(rows.size()) + 4.0)).max(Vector2.ZERO)
	for row in rows.size():
		rows[row]["rect"] = Rect2(top_left + Vector2(2.0, 2.0 + line * float(row)), Vector2(width - 4.0, line))
	_context = {"rect": Rect2(top_left, Vector2(width, line * float(rows.size()) + 4.0)), "rows": rows}
	_changed()


func _click_context(at: Vector2) -> void:
	var action: StringName = &""
	for row: Dictionary in _context.get("rows", []):
		if (row["rect"] as Rect2).has_point(at):
			action = StringName(row["action"])
	_context = {}
	_changed()
	match action:
		&"accept":
			accept()
		&"alternate":
			drop_here()
		&"extra":
			extra()
		&"back":
			back()


## A key as the targets name it (a bag key: "cell<index>").
func _target_key(key: String) -> String:
	var at: int = _cell_index(key)
	return "cell%d" % at if at != NONE else key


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
	if _open:
		_make_texts()
		_changed()


func _on_closed(player: int) -> void:
	if player != index or not _open:
		return
	_open = false
	_carry = {}
	_carry_from = NONE
	_chosen = {}
	_choices = []
	_targets = []
	_fits = {}
	_context = {}
	_press_key = ""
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
		drop_here()


func _on_extra(player: int, _control: Control) -> void:
	if player == index:
		extra()


## LT / RT (UIFocus `jumped`): the bag scrolls a screen. Not for the keyboard seat, whose RT is the
## mouse's left button (its wheel scrolls).
func _on_jumped(player: int, way: int) -> void:
	if player == index and not uses_mouse():
		page(way)


func _on_run_started(_player_count: int) -> void:
	forget()


func _on_run_ended(_victory: bool) -> void:
	forget()


## What the seat's events said changed (or it opened): the bag, the layout, the cursor kept on a cell,
## what is carried or chosen kept while it still is, the words and the popover.
func _refill() -> void:
	if card_data != null:
		_card_seen = card_data.version_of(index)
	if not _open:
		return
	var kept: String = Rows.key_of(cursor_cell()) if Layout.bag_place(_cursor).x >= 0 else ""
	_cells = Rows.cells(_mirror)
	_lay_out()
	if kept != "":
		for at in _cells.size():
			if Rows.key_of(_cells[at]) == kept:
				_cursor = _show_cell(at)
				break
	if not _carry.is_empty():
		_carry_from = NONE
		for at in _cells.size():
			if Rows.key_of(_cells[at]) == Rows.key_of(_carry):
				_carry_from = at
		if _carry_from == NONE:
			_carry = {}
	if not _chosen.is_empty():
		_choices = Slots.candidates(_mirror, _chosen, _registry())
		_targets = _targets_of(_chosen, _choices)
		if _targets.is_empty() or rect_of(key_of_slot(_chosen)).size.x <= 0.0:
			_end_choosing()
			return
	if rect_of(_cursor).size.x <= 0.0 or (Layout.bag_place(_cursor).x >= 0 and _cell_index(_cursor) >= _cells.size()):
		_keep_cursor_on_an_item()
		if rect_of(_cursor).size.x <= 0.0:
			_cursor = "hand0"
	_after_move()


## The cursor or what is carried or chosen changed: the words, the bar and the popover follow.
func _after_move() -> void:
	if _cursor.begins_with("cell"):
		_cursor = _show_cell(_cursor.substr(4).to_int())
	_fits = _fitting_slots()
	_lit.clear()
	for key: String in _targets:
		if key.begins_with("cell"):
			_lit[key.substr(4).to_int()] = true
	_make_texts()
	_show_bar()
	_show_popover()
	_changed()


func _lay_out() -> void:
	_compact = size.x < COMPACT_BELOW
	var sockets := PackedInt32Array()
	var rows: Array[Array] = Slots.rows(_mirror)
	for hand in HANDS:
		sockets.append((rows[1 + hand] as Array).size() - 1 if rows.size() > 1 + hand else 0)
	var corner := Vector2i(1 if position.x > 0.0 else 0, 1 if position.y > 0.0 else 0)
	var label: float = _line(UiText.Role.LABEL)
	_layout = Layout.lay_out(size, _compact, corner, label, ActionRowScript.height(), sockets, _mirror.worn_relics().size(), Slots.most_relic_slots())
	_scroll = clampi(_scroll, 0, _most_scroll())
	if _targets.size() > 0 and not _chosen.is_empty():
		_targets = _targets_of(_chosen, _choices)


# --- Words, the bar, the popover ----------------------------------------------------------

func _font() -> Font:
	return UiText.font()


func _line(role: UiText.Role) -> float:
	return ceilf(_font().get_height(UiText.size_of(role)))


func _width_of(text: String, role: UiText.Role) -> float:
	return ceilf(_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x)


func _registry() -> RegistryScript:
	return card_data.registry as RegistryScript if card_data != null else null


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


func _make_texts() -> void:
	_stats_words = STATS_WORDS % [roundi(maxf(_health, 0.0)), roundi(_max_health), roundi(maxf(_mana, 0.0)), roundi(_max_mana)] if _health >= 0.0 else ""
	_relics_words = RELICS_LABEL % [_mirror.worn_relics().size(), maxi(Slots.most_relic_slots(), _mirror.worn_relics().size())]
	_bag_words = BAG_LABEL
	if not _chosen.is_empty():
		var kind: int = int(_chosen["kind"])
		match kind:
			Slots.Kind.HAND:
				_bag_words = CHOOSING_LABELS[kind] % HAND_NAMES[int(_chosen["at"])]
			Slots.Kind.RELIC:
				_bag_words = CHOOSING_LABELS[kind] % (int(_chosen["at"]) + 1)
			Slots.Kind.QUICK:
				_bag_words = CHOOSING_LABELS[kind] % ARM_WORDS[int(_chosen["at"])]
			_:
				_bag_words = CHOOSING_LABELS[kind]
	_counts.clear()
	for at in _cells.size():
		if int(_cells[at]["count"]) > 1:
			_counts[at] = str(int(_cells[at]["count"]))
	for arm in ARMS:
		var id: StringName = _mirror.quick_id(arm)
		var count: int = _mirror.count_of(Slots.quick_bag(_mirror, arm), id) if id != &"" else 0
		if count > 1:
			_counts["quick%d" % arm] = str(count)


## The slim bar: A and B, as what they do now.
func _show_bar() -> void:
	var b_words: String = CLOSE_VERB
	if not _carry.is_empty():
		b_words = CANCEL_VERB
	elif not _chosen.is_empty():
		b_words = BACK_VERB
	_bar.show_entries(index, [ActionRowScript.entry(&"accept", BAR_VERB), ActionRowScript.entry(&"back", b_words)] as Array[Dictionary])


## What the buttons do here, A's first (see the top). Only what does something is listed.
func _actions_here() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var slot: Dictionary = cursor_slot()
	if not _carry.is_empty():
		if slot.is_empty():
			entries.append(ActionRowScript.entry(&"accept", PUT_BACK_VERB))
		else:
			var choices: Array[Dictionary] = Slots.candidates(_mirror, slot, _registry())
			var at: int = Rows.choice_of(_carry, choices)
			if at != NONE:
				_put_entries(entries, slot, choices[at])
		entries.append(ActionRowScript.entry(&"back", CANCEL_VERB))
		return entries
	if not _chosen.is_empty():
		var picked: Dictionary = _choice_under_cursor()
		if not picked.is_empty():
			_put_entries(entries, _chosen, picked)
		entries.append(ActionRowScript.entry(&"back", BACK_VERB))
		return entries
	if not slot.is_empty():
		if not _targets_of(slot, Slots.candidates(_mirror, slot, _registry())).is_empty():
			entries.append(ActionRowScript.entry(&"accept", CHOOSE_VERB))
		if Slots.is_filled(_mirror, slot):
			entries.append(ActionRowScript.entry(&"extra", UNEQUIP_VERB))
		if not _slot_drop(slot).is_empty():
			entries.append(ActionRowScript.entry(&"alternate", DROP_VERB))
	else:
		var cell: Dictionary = cursor_cell()
		if not cell.is_empty():
			if _goes_in_a_slot(cell):
				entries.append(ActionRowScript.entry(&"accept", PICK_VERB))
			if Rows.can_drop(cell):
				entries.append(ActionRowScript.entry(&"alternate", DROP_VERB))
	entries.append(ActionRowScript.entry(&"back", CLOSE_VERB))
	return entries


## A's and Y's lines for putting `choice` in `slot`.
func _put_entries(entries: Array[Dictionary], slot: Dictionary, choice: Dictionary) -> void:
	var kind: int = int(slot["kind"])
	var glyph: StringName = HAND_ACTIONS[int(slot["at"])] if kind == Slots.Kind.HAND else &""
	var swap: bool = int(choice.get("from_hand", NONE)) != NONE or (kind == Slots.Kind.HAND and Slots.is_filled(_mirror, slot))
	var verb: String = EQUIP_VERB
	if kind == Slots.Kind.HAND:
		verb = SWAP_VERB if swap else EQUIP_VERB
	elif kind == Slots.Kind.RELIC:
		verb = WEAR_VERB
	entries.append(ActionRowScript.entry(&"accept", verb, ActionRowScript.Icon.NONE, glyph))
	if _can_move_cards(slot, choice):
		var from_slot: bool = int(choice.get("from_hand", NONE)) != NONE
		entries.append(ActionRowScript.entry(&"extra", SWAP_MOVE_VERB if from_slot else MOVE_VERB, ActionRowScript.Icon.NONE, glyph))


## The popover beside the cursor (or the carried item): what it is, compared with the slot it would go
## in, and the buttons' lines.
func _show_popover() -> void:
	if _popover == null:
		return
	var data: Dictionary = _popover_data()
	if data.is_empty():
		_popover.hide_popover()
		return
	data["actions"] = _actions_here()
	data["seat"] = index
	_popover.fit_width(floorf(minf(size.x * POPOVER_SHARE, PopoverScript.MAX_WIDTH)) if _compact else PopoverScript.MAX_WIDTH)
	var anchor: Rect2 = rect_of(_cursor)
	if not _carry.is_empty():
		anchor = anchor.merge(_carried_rect())
	_popover.show_popover(data, anchor, Rect2(Vector2.ZERO, size))


func _popover_data() -> Dictionary:
	if card_data == null:
		return {}
	var slot: Dictionary = cursor_slot()
	var subject: Dictionary = _carry
	var into: Dictionary = slot
	if subject.is_empty() and not _chosen.is_empty():
		into = _chosen
		var picked: Dictionary = _choice_under_cursor()
		if not picked.is_empty() and int(picked["what"]) == Slots.What.STAFF:
			var staff: Dictionary = card_data.subject_of_staff(index, int(picked["number"]))
			return ItemPopoverData.of_item(staff, card_data.against_of(index, staff, int(_chosen["at"])), "", index)
		subject = cursor_cell()
	if not subject.is_empty():
		return _row_data(subject, into)
	if slot.is_empty():
		return {}
	var held: Dictionary = _held_data(slot)
	if held.is_empty():
		return {"title": EMPTY_SLOT, "note": NOTHING_FITS if _targets_of(slot, Slots.candidates(_mirror, slot, _registry())).is_empty() else ""}
	return held


## The popover's data for bag row `row`, compared with what slot `into` holds ({}: nothing).
func _row_data(row: Dictionary, into: Dictionary) -> Dictionary:
	if int(row["number"]) != NONE:
		var staff: Dictionary = card_data.subject_of_staff(index, int(row["number"]))
		var hand: int = int(into["at"]) if not into.is_empty() and int(into["kind"]) == Slots.Kind.HAND else card_data.default_hand(index, staff)
		return ItemPopoverData.of_item(staff, card_data.against_of(index, staff, hand), "", index)
	var item: Dictionary = card_data.subject_of(index, {"kind": row["kind"], "id": row["id"], "count": row["count"], "level": row.get("level", CardLevels.FIRST)})
	var note: String = ""
	if not into.is_empty() and int(into["kind"]) != Slots.Kind.HAND:
		note = _swap_words(into)
	elif StringName(row["bag"]) == Slots.RELICS:
		note = card_data.relic_words(index)
	return ItemPopoverData.of_item(item, {}, note, index)


func _held_data(slot: Dictionary) -> Dictionary:
	var held: Variant = Slots.held(_mirror, slot)
	if int(slot["kind"]) == Slots.Kind.HAND:
		return ItemPopoverData.of_item(card_data.subject_of_staff(index, int(held)), {}, "", index) if int(held) != NONE else {}
	if not (held is StringName) or held == &"":
		return {}
	var bag: StringName = _bag_of_slot(slot)
	return ItemPopoverData.of_item(card_data.subject_of(index, {"kind": ItemKinds.kind_in(bag, StringName(held)), "id": held}), {}, "", index)


func _swap_words(slot: Dictionary) -> String:
	var held: Variant = Slots.held(_mirror, slot)
	if held is StringName and held != &"":
		return VS_SWAP % String(_look_of(_bag_of_slot(slot), StringName(held))["name"])
	return VS_FREE


func _bag_of_slot(slot: Dictionary) -> StringName:
	match int(slot["kind"]):
		Slots.Kind.SIGIL:
			return Slots.SIGILS
		Slots.Kind.RELIC:
			return Slots.RELICS
		Slots.Kind.QUICK:
			return Slots.quick_bag(_mirror, int(slot["at"]))
	return Slots.STAFFS


## Where the carried item rides: above and right of the cursor's cell (the mouse's: under its pointer).
func _carried_rect() -> Rect2:
	var c: float = float(_layout.get("cell", Layout.CELL))
	var at: Rect2 = rect_of(_cursor)
	if uses_mouse() and _pointer.x >= 0.0:
		return Rect2(_pointer - Vector2(c, c) * 0.5, Vector2(c, c))
	# Over the ring as it slides (Smooth: it rides the cursor, never jumps a cell).
	var under: Rect2 = _ring if _ring.size.x > 0.0 else at
	return Rect2(under.get_center() - Vector2(c, c) * 0.5 + LIFT * c, Vector2(c, c))


# --- Drawing ----------------------------------------------------------------------------

## The glyphs, the bar and the bag's clip where the layout puts them.
func _place_parts() -> void:
	var shown: bool = _open or _shown > 0.0
	for hand in HANDS:
		var tile: Rect2 = rect_of("hand%d" % hand)
		var glyph: ActionGlyphScript = _hand_glyphs[hand]
		glyph.visible = shown and tile.size.x > 0.0
		glyph.position = Vector2(tile.position.x + 2.0, tile.end.y - floorf(float(_layout.get("cell", Layout.CELL)) * 0.5) - 2.0 - floorf(ActionGlyphScript.GLYPH_HEIGHT * 0.5))
	_bar.position = _layout.get("bar", Vector2.ZERO)
	var origin: Vector2 = _layout.get("bag_origin", Vector2.ZERO)
	var c: float = float(_layout.get("cell", Layout.CELL))
	_bag_clip.position = origin - Vector2(2.0, 2.0)
	_bag_clip.size = Vector2(float(_layout.get("bag_width", 0.0)) + 4.0, float(bag_rows_shown()) * (c + Layout.GAP) - Layout.GAP + 4.0)
	_bag_canvas.position = Vector2(2.0, 2.0)
	_bag_canvas.size = _bag_clip.size


func _draw() -> void:
	if (not _open and _shown <= 0.0) or _layout.is_empty():
		return
	var ramp: PackedColorArray = HudArt.player_ramp(index)
	var panel: Rect2 = panel_rect()
	HudArt.glass(self, panel, HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, panel.position + Vector2(3.0, 4.0), Vector2(1.0, 1.0), index, ramp[HudArt.LIGHT])
	var width: float = float(_layout["inner_width"])
	HudArt.hairline(self, _layout["band_rule"], width, HAIRLINE)
	HudArt.hairline(self, _layout["bag_rule"], width, HAIRLINE)
	var fits: Dictionary = _fits
	for hand in HANDS:
		_draw_tile(hand, fits)
	for arm in ARMS:
		var cell: Rect2 = rect_of("quick%d" % arm)
		draw_rect(cell, CELL_FILL)
		var id: StringName = _mirror.quick_id(arm)
		if id != &"":
			var icon: Texture2D = _icon_of(Slots.quick_bag(_mirror, arm), id)
			if icon != null:
				draw_texture_rect(icon, cell.grow(-3.0), false)
		_draw_arm(cell, arm)
		if fits.has("quick%d" % arm):
			HudArt.dashed_tile(self, cell, HudArt.GOLD, Color(HudArt.GOLD, 0.12))
	var worn: Array[StringName] = _mirror.worn_relics()
	for slot in worn.size():
		var cell: Rect2 = rect_of("relic%d" % slot)
		if cell.size.x <= 0.0:
			continue
		draw_rect(cell, CELL_FILL)
		if worn[slot] != &"":
			var icon: Texture2D = _icon_of(Slots.RELICS, worn[slot])
			if icon != null:
				draw_texture_rect(icon, cell.grow(-2.0), false)
		if fits.has("relic%d" % slot):
			HudArt.dashed_tile(self, cell, HudArt.GOLD, Color(HudArt.GOLD, 0.12))
	for cell: Rect2 in _layout.get("locked", []):
		draw_rect(cell, CELL_FILL)
		_draw_lock(cell)
	if not _chosen.is_empty():
		var lit: Rect2 = rect_of(key_of_slot(_chosen))
		draw_rect(lit, Color(HudArt.GOLD, 0.14))
		HudArt.dashed_tile(self, lit.grow(1.0), HudArt.GOLD, Color(HudArt.GOLD, 0.12))
	_draw_scroll_cues()
	_draw_words()
	HudArt.focus_ring(self, _ring.grow(1.0), _ring_strength)


## The slots lit while something is carried or a slot chosen (their keys), each a gold dashed outline.
func _fitting_slots() -> Dictionary:
	var out: Dictionary = {}
	if not _carry.is_empty():
		for key: String in _slot_keys():
			if Rows.fits(_carry, Slots.candidates(_mirror, slot_of(key), _registry())):
				out[key] = true
	if not _chosen.is_empty():
		for key: String in _targets:
			if key.begins_with("hand"):
				out[key] = true
	return out


## The sigils on the staff in hand slot `hand`: none with no staff there.
func sigils_on(hand: int) -> Array[StringName]:
	var number: int = _mirror.on_hand(hand)
	return _mirror.sigils_of(number) if number != NONE else ([] as Array[StringName])


func _draw_tile(hand: int, fits: Dictionary) -> void:
	var box: Rect2 = rect_of("hand%d" % hand)
	if box.size.x <= 0.0:
		return
	var c: float = float(_layout.get("cell", Layout.CELL))
	draw_rect(box, TILE_FILL)
	if fits.has("hand%d" % hand):
		HudArt.dashed_tile(self, box, HudArt.GOLD, Color(HudArt.GOLD, 0.12))
	var number: int = _mirror.on_hand(hand)
	var sigils: Array[StringName] = sigils_on(hand)
	var socket: int = 0
	while rect_of("socket%d_%d" % [hand, socket]).size.x > 0.0:
		var at: Rect2 = rect_of("socket%d_%d" % [hand, socket])
		_draw_socket(at, socket < sigils.size())
		if socket < sigils.size():
			var icon: Texture2D = _icon_of(Slots.SIGILS, sigils[socket])
			if icon != null:
				draw_texture_rect(icon, Rect2(at.get_center() - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), false)
		if fits.has("socket%d_%d" % [hand, socket]):
			HudArt.dashed_tile(self, at.grow(1.5), HudArt.GOLD, Color(HudArt.GOLD, 0.12))
		socket += 1
	var head := Rect2(box.end.x - c - 3.0, box.end.y - c - 2.0, c, c)
	draw_rect(head, CELL_FILL)
	var base: StaffBase = _mirror.base_of(number) if number != NONE else null
	if base != null:
		StaffHeadScript.draw(self, base.still_head(), head, index)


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


## A quick cell's d-pad arm: a small arrow in its top left corner pointing that way.
func _draw_arm(cell: Rect2, arm: int) -> void:
	var at: Vector2 = cell.position + Vector2(2.5, 2.5)
	var points := PackedVector2Array()
	match arm:
		0:
			points = PackedVector2Array([at + Vector2(1.5, 0.0), at + Vector2(3.0, 2.0), at + Vector2(0.0, 2.0)])
		1:
			points = PackedVector2Array([at + Vector2(3.0, 1.5), at + Vector2(1.0, 0.0), at + Vector2(1.0, 3.0)])
		2:
			points = PackedVector2Array([at + Vector2(1.5, 2.5), at + Vector2(0.0, 0.5), at + Vector2(3.0, 0.5)])
		_:
			points = PackedVector2Array([at + Vector2(0.0, 1.5), at + Vector2(2.0, 0.0), at + Vector2(2.0, 3.0)])
	draw_colored_polygon(points, HudArt.TEXT_MUTED)


## The bag's scroll cues: an arrow at its right while rows lie above or below those shown.
func _draw_scroll_cues() -> void:
	var origin: Vector2 = _layout.get("bag_origin", Vector2.ZERO)
	var c: float = float(_layout.get("cell", Layout.CELL))
	var right: float = origin.x + float(_layout.get("bag_width", 0.0)) + 3.0
	if _scroll > 0:
		_draw_arrow(Vector2(right, origin.y + 2.0), true)
	if _scroll < _most_scroll():
		_draw_arrow(Vector2(right, origin.y + float(bag_rows_shown()) * (c + Layout.GAP) - 5.0), false)


func _draw_arrow(at: Vector2, up: bool) -> void:
	for row in 3:
		var width: float = 1.0 + float(row) * 2.0
		var y: float = at.y + (float(row) if up else float(2 - row))
		draw_rect(Rect2(at.x + 2.0 - float(row), y, width, 1.0), HudArt.TEXT_DIM)


func _draw_words() -> void:
	var font: Font = _font()
	var label_size: int = UiText.size_of(UiText.Role.LABEL)
	var body_size: int = UiText.size_of(UiText.Role.BODY)
	var width: float = float(_layout["inner_width"])
	var ascent: float = font.get_ascent(label_size)
	var title: Vector2 = _layout["title"]
	draw_string(font, title + Vector2(8.0, ascent), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT)
	draw_string(font, title + Vector2(0.0, ascent), _stats_words, HORIZONTAL_ALIGNMENT_RIGHT, width, label_size, HudArt.TEXT_MUTED)
	draw_string(font, (_layout["staffs_label"] as Vector2) + Vector2(0.0, ascent), STAFFS_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	draw_string(font, (_layout["quick_label"] as Vector2) + Vector2(0.0, ascent), QUICK_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	draw_string(font, (_layout["relics_label"] as Vector2) + Vector2(0.0, ascent), _relics_words, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.TEXT_DIM)
	draw_string(font, (_layout["bag_label"] as Vector2) + Vector2(0.0, ascent), _bag_words, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, HudArt.GOLD if not _chosen.is_empty() else HudArt.TEXT_DIM)
	for arm in ARMS:
		if _counts.has("quick%d" % arm):
			var cell: Rect2 = rect_of("quick%d" % arm)
			draw_string(font, Vector2(cell.position.x, cell.end.y - _line(UiText.Role.LABEL) + 1.0 + ascent), String(_counts["quick%d" % arm]), HORIZONTAL_ALIGNMENT_RIGHT, cell.size.x - 1.0, label_size, HudArt.TEXT)
	if note_text() != "":
		var bar: Vector2 = _layout["bar"]
		draw_string(font, Vector2(bar.x, bar.y + floorf((ActionGlyphScript.GLYPH_HEIGHT - _line(UiText.Role.BODY)) * 0.5) + font.get_ascent(body_size)), _note, HORIZONTAL_ALIGNMENT_RIGHT, width, body_size, WARN)


## The bag's cells on its canvas, each where the rows glide to (`_scroll_drawn`): shapes, then icons,
## then counts; a slot chosen dims what does not fit it and outlines what does.
func _draw_bag() -> void:
	if (not _open and _shown <= 0.0) or _layout.is_empty():
		return
	var c: float = float(_layout.get("cell", Layout.CELL))
	var columns: int = bag_columns()
	var rows_total: int = maxi((_cells.size() + columns - 1) / columns, bag_rows_shown())
	var first_row: int = maxi(int(floorf(_scroll_drawn)), 0)
	var last_row: int = mini(rows_total, int(ceilf(_scroll_drawn)) + bag_rows_shown() + 1)
	var font: Font = _font()
	var label_size: int = UiText.size_of(UiText.Role.LABEL)
	var label: float = _line(UiText.Role.LABEL)
	var canvas: Control = _bag_canvas
	for row in range(first_row, last_row):
		for column in columns:
			var at: int = row * columns + column
			var cell := Rect2(float(column) * (c + Layout.GAP), (float(row) - _scroll_drawn) * (c + Layout.GAP), c, c)
			canvas.draw_rect(cell, CELL_FILL if at < _cells.size() else EMPTY_CELL)
			if at >= _cells.size():
				continue
			if at == _carry_from and not _carry.is_empty():
				HudArt.dashed_tile(canvas, cell, HudArt.TEXT_DIM, Color(HudArt.TEXT_DIM, 0.5))
				continue
			var item: Dictionary = _cells[at]
			if int(item["number"]) != NONE:
				var base: StaffBase = _mirror.base_of(int(item["number"]))
				if base != null:
					StaffHeadScript.draw(canvas, base.still_head(), cell, index)
			else:
				var icon: Texture2D = _icon_of(StringName(item["bag"]), StringName(item["id"]))
				if icon != null:
					canvas.draw_texture_rect(icon, cell.grow(-2.0), false)
			if _counts.has(at):
				canvas.draw_string(font, Vector2(cell.position.x, cell.end.y - label + 1.0 + font.get_ascent(label_size)), String(_counts[at]), HORIZONTAL_ALIGNMENT_RIGHT, c - 1.0, label_size, HudArt.TEXT)
			if not _chosen.is_empty():
				if _lit.has(at):
					HudArt.dashed_tile(canvas, cell, HudArt.GOLD, Color(HudArt.GOLD, 0.12))
				else:
					canvas.draw_rect(cell, DIMMED)


## Over everything: the carried item (lifted, its shadow) and the right-click list.
func _draw_over() -> void:
	if not _open:
		return
	if not _carry.is_empty():
		var rect: Rect2 = _carried_rect()
		_over.draw_rect(Rect2(rect.position + Vector2(1.5, 2.0), rect.size), Color(0.0, 0.0, 0.0, 0.35))
		_over.draw_rect(rect, Color(HudArt.INK, 0.85))
		if int(_carry["number"]) != NONE:
			var base: StaffBase = _mirror.base_of(int(_carry["number"]))
			if base != null:
				StaffHeadScript.draw(_over, base.still_head(), rect, index)
		else:
			var icon: Texture2D = _icon_of(StringName(_carry["bag"]), StringName(_carry["id"]))
			if icon != null:
				_over.draw_texture_rect(icon, rect.grow(-2.0), false)
		HudArt.focus_ring(_over, rect.grow(1.0), 1.0)
	if not _context.is_empty():
		HudArt.glass(_over, _context["rect"], PopoverScript.OPACITY)
		var font: Font = _font()
		var body_size: int = UiText.size_of(UiText.Role.BODY)
		for row: Dictionary in _context["rows"]:
			var rect: Rect2 = row["rect"]
			if rect.has_point(_pointer):
				_over.draw_rect(rect, HudArt.SEGMENT_CHOSEN)
			_over.draw_string(font, rect.position + Vector2(4.0, 2.0 + font.get_ascent(body_size)), String(row["words"]), HORIZONTAL_ALIGNMENT_LEFT, -1, body_size, HudArt.TEXT)

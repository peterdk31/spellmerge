extends Control
## One player's radial staff builder (owner, 2026-10-26), the game's one builder (the older list
## builder was removed, owner 2026-11-11). It fills the player's quarter of the screen, laid out the same in every quarter (the column on
## the left, the ring on its right; owner, 2026-10-31, docs/milestones/M2-builder-tree.md), never
## pauses the game, and is drawn in code at the view's 1x pixels. While it is open the corner
## panel is hidden (`hud/panels`): thin HP and MP bars sit on top of the column instead, so health
## stays in view during a fight.
##
## - **The look** (HUD redesign H5b, the menus' "Rail" over play): a faint veil over the quarter,
##   the column a glass card (`HudArt.glass`) with the seat's colour along its top and its mark and
##   pips, flat tiles, hairlines, a gold focus ring that slides to the marked slot, the hub a glass
##   disc, the tree a glass card, the hint row slim chips (the radial menu draws these in the same look); every word
##   in the thin face's roles (`UiText`), laid out again as the Text size changes. Words over the
##   game (round the ring, the hints) are in the thin face's one-pixel outline.
## - **The ring:** every card of the bag on a circle, grouped by kind (carriers, modifiers,
##   infusions, triggers, multicasts) with a coloured arc and a gap between kinds, each kind A to Z
##   by the name shown, clockwise from the top (owner, 2026-11-11; `ring_order`); or, with the
##   layout `KIND`, one kind at a time, flipped with the d-pad (`kind_prev`, `kind_next`). Any
##   number of cards fits: the tiles shrink with the count and, below `ICON_MIN` pixels, become
##   plain marks; the card pointed at is always drawn full size. A card the player has several
##   of shows the count, and one of a higher level its level as pips (`widgets/level_pips.gd`; run
##   loop RL6a: a card at another level is a tile of its own, put in at its level; cards are counted,
##   items I3: a card with none left is not on the ring). A slot's card shows its pips too.
## - **Pointing:** the right stick (P1's mouse) points at a card: it pops out with a double gold
##   frame and the middle of the ring (the hub) shows its icon, name, kind and own numbers
##   (`Spells.component_stats`). Landing on a card rumbles the pad briefly; a gap rumbles
##   nothing. The pointed card holds on a little past its border (the radial menu's
##   `STICKY_ANGLE`), so a wobbling thumb does not flicker between two cards, and for
##   `RELEASE_HOLD` seconds after the stick is let go (or until the marker moves), so a press
##   just after letting go still lands. **The d-pad's up and down** (and the left stick's; W, S)
##   step the pointed card round the ring, one card a press with the menus' held repeat
##   (`MenuStepper`; a fresh press wraps round the ring's top, a held repeat stops there): the
##   first press points at the card picked last. A stepped card stays pointed until B lets it
##   go or the stick points elsewhere, so the stick can aim near and the d-pad finish (a card's
##   wedge is a few degrees on a big ring). With the one-kind ring, stepping past a kind's end
##   shows the next kind (on a pad: its d-pad's left and right move the marker).
## - **Ring styles** (owner, 2026-10-30): `ring_picker` swaps in another way to pick and draw the
##   ring (`rings/`: a zoom fan, a kinds-first ring), each in its own file so it is easy to drop.
## - **The strip of staffs** (items I3): every staff the player owns, by its number in the
##   inventory: the four hands first (RB, RT, LB, LT), then the staffs in the bag, each tab its
##   staff's head, a hand's with its number in its corner as the hub names it ("Staff 2"; never the
##   hand's button glyph, which in the builder means put or take; an empty hand a faint ring); it
##   scrolls to keep the shown staff in view. The builder builds any of them; a staff in the bag is only compiled for the view.
## - **The slots:** the shown staff's slots in five columns under the strip, with a gold marker
##   that the d-pad's left and right (and the left stick's; A, D; or a click on a slot) move one
##   slot along, by the menus' stepper (`MenuStepper`: one step a push, the held repeat; a fresh
##   push wraps from the last slot to the first, a held repeat stops at the end). Each staff keeps
##   its marker's slot while the run lasts (a staff first shown marks the slot after its last
##   card). The pointed card shows faded in the marked slot, so a put's result is seen before it
##   is pressed: while pointing, the slots show the staff as a put would leave it (the rest pushed
##   on, its casts and wasted cards). The casts of the cycle are framed: the cards one cast reads
##   share a frame, every other cast in the other Bone shade, so what fires together is seen while
##   building (`slot_groups`).
## - **A** (`accept`) and **RT** (`staff_2`; P1's left click) put the pointed card in the marked
##   slot and move the marker on one. With `put` PUSH (the default), a card already there and the
##   ones after it move one slot right (refused when the last slot is taken); with REPLACE it is
##   replaced. **X** (`alternate`) replaces the marked card with the pointed one, whatever `put`
##   says; with no card pointed it picks the marked card up, and A, RT or X then drops it at the
##   marker, swapping it with the card there (a move to an empty slot; dropped where it was, it is
##   put back). **LT** (`staff_4`; Q) takes the marked card out (PUSH closes the gap). On an empty
##   slot with no card after it, LT takes out the last card before it and the marker steps back to
##   it (an undo while building); with PUSH, on an empty slot with cards after it, it closes the
##   gap. **Held** for `CLEAR_HOLD` seconds, LT clears the rest of the staff: a red frame fills
##   round the slots, then every card fades out at once (the press has already taken one out, so a
##   clear ends the same). **LB, RB** (`page_prev`, `page_next`) show the previous or next staff of
##   the strip, past an empty hand. **B** backs out a step at a time: the tree, a card carried, a
##   stepped card, then the builder.
## - **The hints** (two rows of slim chips under the ring): how to move (the d-pad's arms, the right
##   stick, "hold LT: clear"), then what A, X, LT, Y and B do now, their verbs following the marked
##   slot and what is pointed or carried; a button that does nothing now is dimmed.
## - **The tree** (owner, 2026-10-31, `tree_view.gd`): **Y** (`extra`; R) swaps the ring (and its
##   kind row) for a tree of the shown staff's cycle in the same space, and back. The right
##   stick (P1's mouse wheel) scrolls it; the d-pad still moves the slot marker (up and down a row
##   of slots), whose card's row and tile are marked in the tree; A and RT have nothing to put in
##   there (X still carries a card); P1's click on a tile marks its slot.
## - **The card info panel:** under the slots, the card under the marker: its name, its kind
##   in the kind's colour (and a frame in it), its lore line wrapped (`Spells.component_description`)
##   and, under a line, its numbers (`Spells.component_stats`; none for a trigger). An empty slot
##   says so. A refusal's note shows over its top for a moment.
## - **Numbers:** the hub in the ring's middle shows the staff's cycle when no card is pointed
##   at: the mana of its dearest cast as a share of that staff's own pool (red with "!" above 100 %:
##   it cannot be cast), the damage of the cycle (every shot landing once) and the cycle's time.
##
## What it shows comes only from events, kept in the inventory menu's mirror
## (`hud/widgets/inventory_mirror.gd`, items I7b): `inventory_announced` (what follows is the
## wizard's all: forget the staffs said before), `owned_staff_changed` (every staff owned, by number: the
## plain `Spells.staff_view`), `hands_changed` (which number is on which hand), `bag_changed` (the
## card bag's ids and counts), `build_refused`, `player_stats_changed` (the wizard's health) and
## `staff_mana_changed` (each hand's own pool: the MP bar and the shares are the viewed staff's; a
## staff in the bag shows its staff's pool, full: the mana a staff keeps off a hand, items I7, is
## not told). What it asks for goes out as `staff_change_requested` (one slot) or `staff_cards_requested`
## (the whole staff: a push, a closed gap, an undo, a clear), naming the staff by its number, so
## this node never changes a staff itself.
## It opens through `core/ui_focus` with itself as the one control, so its owner's gameplay
## input is captured and `back` and the paging buttons come as UIFocus signals; the sticks, the
## triggers are read from `core/input` (press counts and the menu sticks), only for its
## own player. Hints show the buttons (`widgets/action_glyph.gd`), never action names.
## The ring, pointing at it and the hint row are the shared radial menu's (`widgets/radial_menu.gd`,
## items I5): this builder lays its cards out on it and draws them.

## Where the line of what a staff does by itself (its sigils) sits, under the ring, and its colour.
const SIGIL_LINE_Y: float = 70.0
const SIGIL_TEXT: Color = Color("#e08ad8")
const RegistryScript := preload("res://core/registry/registry.gd")
const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
const MenuStepperScript := preload("res://core/ui_focus/menu_stepper.gd")
const MeterLineScript := preload("res://hud/widgets/meter_line.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const RadialMenuScript := preload("res://hud/widgets/radial_menu.gd")
const RingPickerScript := preload("res://hud/builder/rings/ring_picker.gd")
const TreeViewScript := preload("res://hud/builder/tree_view.gd")
const CopyBadgesScript := preload("res://hud/widgets/copy_badges.gd")
const CardKindsScript := preload("res://hud/widgets/card_kinds.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const BuiltInTiles := preload("res://hud/widgets/built_in_tiles.gd")
const LevelPips := preload("res://hud/widgets/level_pips.gd")


## How the ring shows the bag: every card at once, or one kind at a time.
enum Layout { ALL, KIND }
## What RT does on a slot that has a card: push it and the rest right, or replace it.
enum Put { PUSH, REPLACE }

const PLAYER_COUNT: int = 4
const STAFF_COUNT: int = 4
## The strip of staffs: a tab (a staff's head), a tab's least height (a slim chip's and the room
## round it, when more) and the gap between tabs.
const TAB_WIDTH: float = 12.0
const TAB_HEIGHT: float = 12.0
const TAB_GAP: float = 1.0
const NO_CARD: StringName = &""
const NONE: int = -1

## The kinds in ring order, their words and colours: the HUD's one table (`widgets/card_kinds.gd`).
const KINDS: Array[StringName] = CardKindsScript.KINDS
const KIND_WORDS: Dictionary = CardKindsScript.WORDS
const KIND_COLORS: Dictionary = CardKindsScript.COLORS
const OUTLINE: Color = Color("#14121f")
const TEXT: Color = Color("#f4f1ea")
const MUTED: Color = Color("#a39fb8")
const DIM: Color = RadialMenuScript.DIM
const GOLD: Color = Color("#f2c230")
const WARN: Color = Color("#e0592f")
## The frames round the casts of the cycle in the slots, every other cast in the other shade.
const GROUP_COLORS: Array[Color] = [Color("#f4f1ea"), Color("#a39fb8")]
## The flat look: the faint veil over the quarter (the game shows through it; the column, the hub
## and the tree are glass over it), the hairlines, the empty slots' fill, the ring's tiles (dark, so
## an icon reads over a bright floor) and how fast the focus ring slides (a share of the way a
## sixtieth of a second, eased; it lands within RING_LANDED of its slot).
const VEIL: Color = Color(0.078, 0.071, 0.122, 0.3)
const HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.12)
const RING_TILE: Color = Color(0.078, 0.071, 0.122, 0.86)
const RING_SLIDE: float = 0.35
const RING_LANDED: float = 0.05
## The room inside the column's glass. The label over its lines is the shown staff's name (the owner,
## 2026-12-08), in capitals, cut with ".." to its room; a new name cross-fades in over LABEL_FADE seconds.
const PAD: float = 3.0
const LABEL_FADE: float = 0.15

## The layout, in the view's pixels from the quarter's top left, the same in every quarter.
const EDGE: float = 4.0
const COLUMN_WIDTH: float = 112.0
## The HP and MP lines under the column's label: two lines 2 px tall in their troughs (HP over MP),
## 1 px apart, 5 px in all; no frame round them (ART4).
const BARS_HEIGHT: float = 5.0
## How tall each of the two lines is.
const LINE_HEIGHT: float = 2.0
## The bars' colours, the corner panel's lines' (`meter_line.gd`); each player's colour is
## `HudArt.player_ramp`.
const HEALTH_COLOR: Color = MeterLineScript.HEALTH_COLOR
const MANA_COLOR: Color = MeterLineScript.MANA_COLOR
const SLOT_SIZE: float = 16.0
const SLOT_STEP: float = 18.0
const SLOT_COLUMNS: int = 5
const SLOT_ROWS: int = 4
## The row under the slots for what the staff has built in: its height, and its icons' side.
const BUILT_IN_ROOM: float = 14.0
const BUILT_IN_ICON: float = 10.0
## The ring's sizes are the shared radial menu's (`hud/widgets/radial_menu.gd`).
const RING_RADIUS: float = RadialMenuScript.RING_RADIUS
const HUB_RADIUS: float = RadialMenuScript.HUB_RADIUS
const ARC_OUT: float = RadialMenuScript.ARC_OUT
## The ring's middle sits this far below the quarter's top.
const RING_FROM_EDGE: float = 84.0
const TILE_MAX: float = 18.0
const TILE_PICKED: float = 20.0
## Tiles smaller than this are drawn as plain marks in the kind's colour.
const ICON_MIN: float = 10.0
const ICON_SIZE: float = 16.0
## A gap between two kinds is this many cards wide.
const GAP_WIDTH: float = 0.6

## Seconds the card the stick pointed at stays pointed after the stick is let go, so a press just
## after letting go still lands (the marker moving lets it go at once). The marker's and the
## d-pad's steps are the menus' stepper's (`MenuStepper`); pointing, its hysteresis and P1's mouse
## on the ring are the radial menu's.
const RELEASE_HOLD: float = 0.25
const MOUSE_INNER: float = RadialMenuScript.MOUSE_INNER
const CLEAR_HOLD: float = 0.6
## LT held this long before the clear's red frame shows, so a quick take-out does not flash it.
const CLEAR_SHOW: float = 0.12
const FADE_TIME: float = 0.25
const FLY_TIME: float = 0.15
const POP_TIME: float = 0.07
const NOTE_TIME: float = 1.4

const PUT_VERB: String = "Put in"
const TAKE_VERB: String = "Take out"
const UNDO_VERB: String = "Undo"
const GAP_VERB: String = "Close gap"
const CLEAR_VERB: String = "Clear"
const CLOSE_VERB: String = "Close"
const SLOT_VERB: String = "Slot"
const CARD_VERB: String = "Card"
const ROW_VERB: String = "Row"
const AIM_VERB: String = "Aim"
const SCROLL_VERB: String = "Scroll"
const HOLD_CLEAR_VERB: String = "Hold: clear"
const REPLACE_VERB: String = "Replace"
const PICK_UP_VERB: String = "Pick up"
const DROP_VERB: String = "Drop"
const BACK_VERB: String = "Back"
const CANCEL_VERB: String = "Cancel"
const LET_GO_VERB: String = "Let go"
const FULL_NOTE: String = "The staff is full"
const POINT_NOTE: String = "Point at a card first"
const EMPTY_NOTE: String = "Nothing to take out"
const NO_CARDS_TEXT: String = "No cards"
const EMPTY_SLOT_TEXT: String = "Empty slot"
const NO_COPY_TEXT: String = "Nothing to copy"
## Said of a copy card whose own level adds nothing: what it copies is at the top level already.
const TOPPED_COPY_TEXT: String = ". Already at the top level, so this card\'s level adds nothing"
const TREE_VERB: String = "Tree"
const RING_VERB: String = "Ring"
## The hints, in two rows: how to move (the marker, the card, aiming, LT held), then what A, X,
## LT, Y and B do now. `HINT_ACTIONS` are a pad's buttons (the d-pad's arm lit for each way);
## `HINT_KEYS` the keyboard's (the move keys, P1's left click), as each is really pressed.
enum Hint { SLOT, CARD, AIM, CLEAR, PUT, ALTERNATE, TAKE, TREE, BACK }
const HINT_ACTIONS: Array[StringName] = [
	&"quick_left", &"quick_up", &"right_stick", &"staff_4", &"accept", &"alternate", &"staff_4", &"extra", &"back",
]
const HINT_KEYS: Array[StringName] = [
	&"move_left", &"move_up", &"right_stick", &"staff_4", &"staff_2", &"alternate", &"staff_4", &"extra", &"back",
]
## The buttons read here by press count.
const READ_ACTIONS: Array[StringName] = [
	&"accept", &"alternate", &"staff_2", &"staff_3", &"staff_4", &"kind_prev", &"kind_next", &"extra",
]
## What LT does on the marked slot.
const LT_TAKE: StringName = &"take"
const LT_UNDO: StringName = &"undo"
const LT_GAP: StringName = &"gap"

## The player index 0-3. Set before adding the node to the tree.
@export var index: int = 0
## Set by `hud/panels` from the pause menu's Settings page.
var layout: Layout = Layout.ALL:
	set(value):
		layout = value
		_kind_page = 0
		_menu.pointed = NONE
		_build_ring()
		_changed()
var put: Put = Put.PUSH:
	set(value):
		put = value
		_refresh_preview()
		_changed()
## A ring style that picks and draws the ring its own way (`rings/`, owner 2026-10-30), or null
## for the plain ring. Set by `hud/panels` from the pause menu's Settings page.
var ring_picker: RingPickerScript = null:
	set(value):
		ring_picker = value
		_menu.pointed = NONE
		if ring_picker != null:
			ring_picker.reset()
		_changed()

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
var _spells: SpellsScript = null
var _input: InputManagerScript = null

## What the player announced, the inventory menu's mirror (`hud/widgets/inventory_mirror.gd`,
## items I7b): the bags, each staff's view by its number and which number each hand holds. The
## strip is a cache of the mirror's `staffs()`, set again on each event (never edited itself); then
## each hand's pool.
var _mirror: MirrorScript = MirrorScript.new()
var _strip: PackedInt32Array = PackedInt32Array()
var _max_mana: PackedFloat32Array = PackedFloat32Array([100.0, 100.0, 100.0, 100.0])
## The wizard's health (negative until the first `player_stats_changed`) and each staff's mana
## now, for the bars.
var _health: float = -1.0
var _max_health: float = 100.0
var _mana: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

## The ring's entries, one per card id and level in the card bag: {id, level, count, kind}.
var _entries: Array[Dictionary] = []
## The ring itself (its places, pointing, the hint row): the shared radial menu, laid out from
## the entries by `_build_ring`; its entry numbers are indices into `_entries`.
var _menu: RadialMenuScript = RadialMenuScript.new(self)
## The kinds the bag has, in ring order, and the one shown with the layout KIND.
var _kinds: Array[StringName] = []
var _kind_page: int = 0

var _open: bool = false
## The tree view (Y), drawn by its own node in the ring's place, and whether it shows.
var _tree: TreeViewScript = null
var _tree_open: bool = false
## The number of the staff shown (RT's at the start: the start staffs' numbers are their buttons).
var _viewed: int = 1
var _slot: int = 0
var _first_row: int = 0
## The staff as RT would leave it with the pointed card, and its numbers ({} when none).
var _preview: Dictionary = {}
## The staff as RT would leave it with the pointed card: its cards and its plain view (casts and
## wasted), shown in the slots while pointing ([] and {} when nothing is pointed at or RT would
## be refused).
var _preview_cards: Array[StringName] = []
## Beside `_preview_cards`: their levels by slot.
var _preview_levels: PackedInt32Array = PackedInt32Array()
var _preview_view: Dictionary = {}
## The press counts of the buttons read here, at the last poll.
var _seen: Dictionary = {}
## The marker's and the card's steps: the left stick and the d-pad (the move keys), by the menus'
## one rule (core/ui_focus/menu_stepper.gd), its own and never UIFocus's.
var _stepper: MenuStepperScript = MenuStepperScript.new()
## How the pointed card is held when nothing points at it now: by a d-pad step (it stays until B,
## the stick or a put elsewhere), or since `_released_at` (the stick let go: it stays RELEASE_HOLD).
var _stepped: bool = false
var _released_at: float = -1.0
## The entry the stick last landed on while pushed (NONE once it rests).
var _stick_pick: int = NONE
## The card pointed at last (its id and level), where the d-pad's first step starts.
var _last_id: StringName = NO_CARD
var _last_level: int = CardLevels.FIRST
## The slot of a card picked up with X (NONE: none carried), dropped at the marker by A, RT or X.
var _carry: int = NONE
## Each staff's marked slot when it was last shown, by staff number, while the run lasts.
var _marks: Dictionary = {}
## Seconds LT has been held (negative when not held), and whether this hold is done (cleared,
## or there was nothing left to clear).
var _clear_held: float = -1.0
var _clear_done: bool = false
var _note: String = ""
var _note_left: float = 0.0
var _clock: float = 0.0
var _marker_at: float = -1.0
## Cards in flight: {texture, from, to, start, fade}.
var _flyers: Array[Dictionary] = []
## The cards of a cleared staff fading out where they were, and when the fade began.
var _fading: Array[StringName] = []
var _fade_start: float = -1.0
## What the shown staff's copy cards became, on their slots.
var _badges: CopyBadgesScript = CopyBadgesScript.new()
var _dirty: bool = true

## Laid out by `_place()`: the quarter, the column on its left, the bars, the tabs and the slots'
## top left, the card info panel, the ring's side and the kind row (the ring's middle and the hint
## row are the menu's `center` and `hints_at`).
var _quarter: Rect2 = Rect2()
var _column: Rect2 = Rect2()
var _bars_at: Vector2 = Vector2.ZERO
var _tabs_at: Vector2 = Vector2.ZERO
var _slots_at: Vector2 = Vector2.ZERO
var _info: Rect2 = Rect2()
var _built_in_y: float = 0.0
var _ring_side: Rect2 = Rect2()
var _kinds_at: Vector2 = Vector2.ZERO
## The column's label's top left, and the strip's tabs' height (a slim chip's, with room round it).
var _header_at: Vector2 = Vector2.ZERO
var _tab_height: float = TAB_HEIGHT
## The focus ring round the marked slot as drawn: it slides to the slot (`_slide_ring`); a zero size
## puts it there at once (on opening).
var _ring_at: Rect2 = Rect2()
## Each text role's line (`_line`), measured at the text size `_lines_size` (-1: not yet).
var _lines: PackedFloat32Array = PackedFloat32Array()
var _lines_size: int = -1
## The column's label: the name shown, the one fading out, and when the new one began (the view's clock).
var _label_now: String = ""
var _label_before: String = ""
var _label_from: float = -INF
## The two names as drawn (in capitals, cut to the label's room: made only when a name or the room
## changes, never a frame), and whether the shown staff or its plan may have changed (`_follow_label`).
var _label_shown: String = ""
var _label_gone: String = ""
var _label_stale: bool = true

## Button glyphs: the strip's paging (LB, RB) and each hand's tab (RB, RT, LB, LT), the hints
## (`HINT_ACTIONS`) and the kind row (d-pad).
var _glyph_prev: ActionGlyphScript = null
var _glyph_next: ActionGlyphScript = null
## The strip's tabs as laid out (`_place_strip`): per tab its number (NONE: an empty hand), its
## hand (NONE: in the bag) and its rect; and the first tab shown.
var _tab_numbers: PackedInt32Array = PackedInt32Array()
var _tab_hands: PackedInt32Array = PackedInt32Array()
var _tab_rects: Array[Rect2] = []
var _strip_first: int = 0
## True when the strip must be laid out again (a staff, a hand or the shown staff changed): only
## then, never on every redraw.
var _strip_stale: bool = true
## The hand glyphs' widths the strip was laid out for (a device change resizes them).
var _strip_glyphs: float = 0.0
var _kind_glyphs: Array[ActionGlyphScript] = []


func _ready() -> void:
	# No menu sound for its back either (UiSounds): the builder is felt, not heard.
	add_to_group(UiSounds.SILENT_GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)
	for action in READ_ACTIONS:
		_seen[action] = 0


## Its parts (the glyphs, the ring's hints, the tree) made and bound the first time it opens, never
## at the HUD's start: four builders a HUD (tests/hud/test_hud_start_speed.gd).
func _build() -> void:
	if _tree != null:
		return
	_glyph_prev = _make_glyph("GlyphPrev")
	_glyph_next = _make_glyph("GlyphNext")
	_menu.make_hints(HINT_ACTIONS, Hint.PUT)
	_kind_glyphs.append(_make_glyph("KindPrev"))
	_kind_glyphs.append(_make_glyph("KindNext"))
	_tree = TreeViewScript.new()
	_tree.name = "TreeView"
	_tree.visible = false
	add_child(_tree)
	_menu.bind(_input, index)
	for glyph in [_glyph_prev, _glyph_next] + _kind_glyphs:
		(glyph as ActionGlyphScript).bind(_input)
	_tree.kind_colors = KIND_COLORS
	_tree.spells = _spells
	_glyph_prev.show_action(index, &"page_prev")
	_glyph_next.show_action(index, &"page_next")
	_show_kind_glyphs()


## Connect to the event bus, the focus service, the spell runtime and the input manager (called
## once by `panels.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript, spells: SpellsScript, input: InputManagerScript = null) -> void:
	_events = events
	_ui_focus = ui_focus
	_spells = spells
	_input = input
	if _events != null:
		ViewLater.hear(_events.inventory_announced, _on_inventory_announced)
		ViewLater.hear(_events.owned_staff_changed, _on_owned_staff_changed)
		ViewLater.hear(_events.hands_changed, _on_hands_changed)
		ViewLater.hear(_events.bag_changed, _on_bag_changed)
		ViewLater.hear(_events.build_refused, _on_build_refused)
		ViewLater.hear(_events.player_stats_changed, _on_stats_changed)
		ViewLater.hear(_events.staff_mana_changed, _on_staff_mana_changed)
		ViewLater.hear(_events.run_started, _forget_marks.unbind(1))
		ViewLater.hear(_events.run_ended, _forget_marks.unbind(1))
	if _input != null:
		_input.glyph_kind_changed.connect(_on_glyph_kind_changed)
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.paged.connect(_on_paged)


func is_open() -> bool:
	return _open


## Open the builder for its owner (closing any other panel of theirs), on the staff last shown,
## with the marker after its last card. False if the owner has no device.
func open_builder() -> bool:
	if _open or _ui_focus == null:
		return false
	_build()
	_place()
	_ui_focus.close(index)
	visible = true
	var controls: Array[Control] = [self]
	if not _ui_focus.open(index, controls):
		visible = false
		return false
	_open = true
	_menu.pointed = NONE
	if ring_picker != null:
		ring_picker.reset()
	_note = ""
	_clear_held = -1.0
	_clear_done = false
	_carry = NONE
	_stepped = false
	_released_at = -1.0
	_flyers.clear()
	_fading.clear()
	_ring_at = Rect2()
	if not holds_staff(_viewed):
		_viewed = _held_from(_viewed, 1)
	# Opening shows the shown staff's name whole: no fade, nothing fading out.
	_label_before = ""
	_label_now = staff_name(_viewed)
	_label_from = -INF
	_label_stale = false
	_fit_labels()
	_strip_first = 0
	_strip_stale = true
	_label_stale = true
	_slot = _remembered_slot()
	_first_row = 0
	_scroll_to_marker()
	_tree_open = false
	_tree.visible = false
	_prime()
	_refresh_preview()
	set_process(true)
	_changed()
	return true


## Close the builder if it is open.
func close_builder() -> bool:
	if not _open or _ui_focus == null:
		return false
	return _ui_focus.close(index)


## The number of the staff shown.
func viewed_staff() -> int:
	return _viewed


## True when the player owns staff number `staff` (it has a plan).
func holds_staff(staff: int) -> bool:
	return not _mirror.plan_of(staff).is_empty()


## The strip of staffs: every staff number owned, the hands' by button, then the bag's.
func strip() -> PackedInt32Array:
	return _strip.duplicate()


## `staff` when it is owned; else the strip's first staff from where `staff` would be, `step_by`
## at a time; `staff` when none is owned.
func _held_from(staff: int, step_by: int) -> int:
	if holds_staff(staff) or _strip.is_empty():
		return staff
	return _strip[0] if step_by >= 0 else _strip[_strip.size() - 1]


## The staff `step_by` places along the strip from staff `staff` (round), or `staff` itself.
func _along_strip(staff: int, step_by: int) -> int:
	if _strip.is_empty():
		return staff
	var at: int = _strip.find(staff)
	if at < 0:
		return _held_from(staff, step_by)
	return _strip[posmod(at + step_by, _strip.size())]


## The hand staff `staff` is on, or NONE (in the bag).
func _hand_of(staff: int) -> int:
	return _mirror.hand_of(staff)


## The mana of staff `staff` now and its pool's size: its hand's (`staff_mana_changed`), or for a
## staff in the bag its staff's pool, full.
func _mana_of(staff: int) -> float:
	var hand: int = _hand_of(staff)
	return _mana[hand] if hand != NONE else _pool_of(staff)


func _pool_of(staff: int) -> float:
	var hand: int = _hand_of(staff)
	if hand != NONE:
		return _max_mana[hand]
	var base: StaffBase = _mirror.base_of(staff)
	return base.max_mana if base != null else 100.0


## The marked slot of the shown staff.
func marked_slot() -> int:
	return _slot


## The card ids of staff number `staff` as the player announced them, by slot (a copy).
func cards_of(staff: int) -> Array[StringName]:
	return _mirror.cards_of(staff)


## The ring's entries in ring order (copies): {id, level, count, kind}.
func ring_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for at in _menu.place_entries():
		if at != NONE:
			out.append(_entries[at].duplicate())
	return out


## The id of the card pointed at, or `&""`.
func pointed_id() -> StringName:
	return _entries[_menu.pointed]["id"] if _menu.pointed != NONE else NO_CARD


## The level of the card pointed at (run loop RL6a), or 0 for none.
func pointed_level() -> int:
	return int(_entries[_menu.pointed]["level"]) if _menu.pointed != NONE else 0


## The card levels of staff number `staff` by slot, as the player announced them (a copy).
func levels_of(staff: int) -> PackedInt32Array:
	return _mirror.levels_of(staff)


## The kind the ring shows with the layout KIND.
func shown_kind() -> StringName:
	return _kinds[_kind_page] if not _kinds.is_empty() else &""


## The direction the right stick must point to land on card `id` at `level` (zero if it is not on the
## ring).
func direction_to(id: StringName, level: int = CardLevels.FIRST) -> Vector2:
	for entry in _menu.place_entries():
		if entry != NONE and _entries[entry]["id"] == id and int(_entries[entry]["level"]) == level:
			return _menu.direction_to(entry)
	return Vector2.ZERO


## Whether the tree shows in the ring's place.
func is_tree_open() -> bool:
	return _tree_open


## The tree view node (for tests and screenshots).
func tree_view() -> TreeViewScript:
	return _tree


## Y: swap the ring for the tree, or back. Pointing ends: the tree has no card to put in.
func toggle_tree() -> void:
	if _tree == null:
		# Never opened: nothing to show it on.
		return
	_tree_open = not _tree_open
	_rumble(UiHaptics.CHOOSE)
	_tree.visible = _tree_open
	_menu.pointed = NONE
	if ring_picker != null:
		ring_picker.reset()
	if _tree_open:
		_sync_tree()
		_tree.restart()
	_refresh_preview()
	_changed()


func _sync_tree() -> void:
	_tree.set_plan(_plan(_viewed), _pool_of(_viewed))
	_tree.set_marked(_slot)


## The ring's middle in view pixels (for screenshots).
func ring_center() -> Vector2:
	return _menu.center


## Where the parts sit, in view pixels (for the layout test): `quarter`, `column`, `bars`, `slots`
## (the four rows shown), `info`, `ring` (the ring with its kind arcs) and `hints`.
func layout_parts() -> Dictionary:
	var reach: float = RING_RADIUS + ARC_OUT + 2.0
	var center: Vector2 = _menu.center
	return {
		"quarter": _quarter, "column": _column,
		"bars": Rect2(_bars_at, Vector2(COLUMN_WIDTH - PAD * 2.0, BARS_HEIGHT)),
		"slots": Rect2(_slots_at - Vector2(3.0, 3.0), Vector2(SLOT_STEP * SLOT_COLUMNS + 4.0, SLOT_STEP * SLOT_ROWS + 4.0)),
		"info": _info,
		"ring": Rect2(center - Vector2(reach, reach), Vector2(reach, reach) * 2.0),
		"hints": _menu.hints_rect(),
	}


## What the card info panel shows: the card under the slot marker. `id` (`&""` for an empty
## slot), `name`, `kind` (the kind's word), `lines` (its lore line, wrapped to the panel; a copy card's with what it
## stands for now) and
## `stats` (its numbers; none for a trigger). An empty slot's `name` is "Empty slot", its `lines` the
## staff's name and its `stats` the staff's numbers (`staff_lines`; run loop RL5a: a rolled staff's
## own).
func card_info() -> Dictionary:
	var cards: Array[StringName] = cards_of(_viewed)
	var id: StringName = cards[_slot] if _slot < cards.size() else NO_CARD
	if id == NO_CARD or _spells == null:
		var base: StaffBase = _mirror.base_of(_viewed)
		var named := PackedStringArray([base.shown_name()]) if base != null else PackedStringArray()
		return {"id": NO_CARD, "name": EMPTY_SLOT_TEXT, "kind": "", "lines": named, "stats": staff_lines(_viewed)}
	var note: Dictionary = card_note(id, CardLevels.level_at(levels_of(_viewed), _slot))
	if _spells.component_kind(id) == &"copy":
		var said: PackedStringArray = note["lines"]
		said.append_array(_wrap(_copy_line(_slot), _info.size.x))
		note["lines"] = said
	return note


## What the copy card in `slot` of the shown staff stands for now, in words: "Now: Fire, Bolt".
func _copy_line(slot: int) -> String:
	var names := PackedStringArray()
	for id: StringName in (_plan(_viewed).get("copies", {}) as Dictionary).get(slot, []):
		names.append(_name_of(id))
	if names.is_empty():
		return NO_COPY_TEXT
	var topped: bool = (_plan(_viewed).get("copies_topped", {}) as Dictionary).has(slot)
	return "Now: %s%s" % [", ".join(names), TOPPED_COPY_TEXT if topped else ""]


## What the card info panel shows of card `id` at `level` (`card_info`).
func card_note(id: StringName, level: int) -> Dictionary:
	var kind: StringName = _spells.component_kind(id)
	var stats: PackedStringArray = _spells.component_stats(id, level) if kind != &"trigger" else PackedStringArray()
	var lines: PackedStringArray = _wrap(_spells.component_description(id), _info.size.x)
	if level > CardLevels.FIRST:
		# What its level does (run loop RL6a, its own rules RL6c); its numbers below are at its level.
		var leveled: PackedStringArray = _wrap(_spells.component_level_line(id, level), _info.size.x)
		leveled.append_array(lines)
		lines = leveled
	return {
		"id": id, "name": _name_of(id), "kind": String(KIND_WORDS.get(kind, "")), "level": level,
		"lines": lines, "stats": stats,
	}


## The wizard's health and the viewed staff's mana as the bars show them: shares of the
## maximum, 0 to 1.
func bar_shares() -> Vector2:
	if _health < 0.0:
		return Vector2.ZERO
	return Vector2(clampf(_health / maxf(_max_health, 1.0), 0.0, 1.0), clampf(_mana_of(_viewed) / maxf(_pool_of(_viewed), 1.0), 0.0, 1.0))


## The lines the hub shows now.
func hub_lines() -> PackedStringArray:
	var pointed: int = _menu.pointed
	if pointed != NONE:
		var id: StringName = _entries[pointed]["id"]
		var lines := PackedStringArray([_name_of(id), String(KIND_WORDS.get(_entries[pointed]["kind"], ""))])
		lines.append_array(_spells.component_stats(id, int(_entries[pointed]["level"])) if _spells != null else PackedStringArray())
		return lines
	var lines := PackedStringArray([_staff_label(_viewed)])
	lines.append_array(_number_lines(_numbers(_plan(_viewed)), {}))
	return lines


## What a staff's sigils make it do (staff-language L4), in words: "By itself when hurt, when close";
## empty for a staff with none. The words are each sigil's own (`SigilBase.shown_words`); a sigil that
## summons, copies or shapes its spells (`SigilBase.says_own_line`) says its own whole line instead ("Only its ghosts can cast it").
func sigil_line(plan: Dictionary) -> String:
	var ids: Array = plan.get("sigils", [])
	if ids.is_empty():
		return ""
	var registry: RegistryScript = get_node_or_null(^"/root/Registry") as RegistryScript
	var words := PackedStringArray()
	var own_lines := PackedStringArray()
	for id: Variant in ids:
		var sigil: SigilBase = ItemKinds.content(ItemKinds.SIGIL, StringName(id), registry) as SigilBase
		if sigil != null and sigil.says_own_line():
			own_lines.append(sigil.shown_words())
		else:
			words.append(sigil.shown_words() if sigil != null else String(id))
	if not words.is_empty():
		own_lines.append("By itself " + ", ".join(words))
	return "; ".join(own_lines)


## What the hub calls staff `staff`: "Staff 2" for the staff on RT (its hand's place, as the
## corner panel's rows), else its staff's name (one in the bag).
func _staff_label(staff: int) -> String:
	var hand: int = _hand_of(staff)
	if hand != NONE:
		return "Staff %d" % (hand + 1)
	var shown: String = str(_plan(staff).get("name", ""))
	return shown if shown != "" else "Staff"


## Staff `staff`'s own numbers in words (`StaffNumbers.lines`: its slots, pool, regen, cooldown,
## wind-up...), as its view holds them: a rolled staff's are its roll's. None for one not owned.
func staff_lines(staff: int) -> PackedStringArray:
	var base: StaffBase = _mirror.base_of(staff)
	return StaffNumbers.of_base(base).lines() if base != null else PackedStringArray()


## The numbers under the slots, with what RT would make of them.
func number_lines() -> PackedStringArray:
	return _number_lines(_numbers(_plan(_viewed)), _preview)


## The hint row's verbs, as shown (a verb whose button does nothing now is dimmed, not hidden).
func hint_verbs() -> Array[String]:
	return _menu.hint_verbs()


## The short note shown after a refusal or a press that did nothing, or "".
func note_text() -> String:
	return _note if _note_left > 0.0 else ""


## Move the marker as a click on a slot does (for P1's mouse and tests).
func mark_slot(slot: int) -> void:
	if _tree == null:
		# Never opened: nothing laid out to mark.
		return
	var count: int = cards_of(_viewed).size()
	if count == 0:
		return
	var was: int = _slot
	_slot = clampi(slot, 0, count - 1)
	if _slot != was and _menu.pointed != NONE and not _stepped and _menu.aim() == Vector2.ZERO:
		# The card the stick let go of goes with the marker (it only waits for a press there).
		_let_go()
	_marker_at = _clock
	_scroll_to_marker()
	_tree.set_marked(_slot)
	_refresh_preview()
	_changed()


## Read the buttons and sticks and act, then animate. Called every frame while open; tests call
## it with fixed steps.
func step(delta: float) -> void:
	if not _open:
		return
	_clock += delta
	# The moves first, as UIFocus has them, so a press lands where this poll moved to.
	_poll_steps(delta)
	_poll_pointer(delta)
	_poll_buttons()
	_poll_clear(delta)
	if _note_left > 0.0:
		_note_left -= delta
		_dirty = true
	if not _flyers.is_empty() or not _fading.is_empty() or _clear_held >= 0.0 or _menu.pointed_for(_clock) < POP_TIME \
			or (ring_picker != null and ring_picker.is_animating()) or _badges.fading(_clock - delta):
		_dirty = true
	if _slide_ring(delta):
		_dirty = true
	if _label_before != "":
		# Fading: redraw every frame, the last one too (the old name then gone, the new one whole).
		_dirty = true
		if label_share() >= 1.0:
			_label_before = ""
			_label_gone = ""
	if _fading.size() > 0 and _clock - _fade_start >= FADE_TIME:
		_fading.clear()
	for at in range(_flyers.size() - 1, -1, -1):
		if _clock - float(_flyers[at]["start"]) >= FLY_TIME:
			_flyers.remove_at(at)
	if _dirty:
		_dirty = false
		_badges.take(_preview_view if not _preview_cards.is_empty() else _plan(_viewed), _clock)
		if _tree_open:
			_tree.set_marked(_slot)
		_refresh_hints()
		if _label_stale:
			_label_stale = false
			_follow_label()
		if _strip_stale or _paging_glyph_widths() != _strip_glyphs:
			# A chip resized (a new device, the Text size): lay out again round its new size.
			_place()
			_place_strip()
		queue_redraw()


func _process(delta: float) -> void:
	step(delta)


## The Text size changed: lay it out again and redraw (every word is drawn here by hand).
func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_inside_tree() and _open:
		_place()
		_strip_stale = true
		_label_stale = true
		_changed()


## Slide the focus ring `delta` seconds on toward the marked slot (eased: a share of the way each
## sixtieth of a second; Smooth, never a jump); true while it moves.
func _slide_ring(delta: float) -> bool:
	var target: Rect2 = _slot_rect(_slot) if _slot_shown(_slot) else _ring_at
	if target.size == Vector2.ZERO:
		return false
	if _ring_at.size == Vector2.ZERO:
		_ring_at = target
		return true
	if _ring_at.position.distance_to(target.position) <= RING_LANDED:
		if _ring_at == target:
			return false
		_ring_at = target
		return true
	var share: float = 1.0 - pow(1.0 - RING_SLIDE, delta * 60.0)
	_ring_at = Rect2(_ring_at.position.lerp(target.position, share), target.size)
	return true


## The column's label follows the shown staff's name: a new one cross-fades in from the last.
func _follow_label() -> void:
	var shown: String = staff_name(_viewed)
	if shown == _label_now:
		return
	# A change mid-fade keeps whichever name shows more as the one fading out.
	if _label_before == "" or label_share() >= 0.5:
		_label_before = _label_now
	_label_now = shown
	_label_from = _clock
	_fit_labels()


## The two names as drawn, made again (a name changed, or the room: the text size).
func _fit_labels() -> void:
	var room: float = _column.end.x - PAD - _label_x()
	_label_shown = _fit(_label_now.to_upper(), room, UiText.Role.LABEL)
	_label_gone = _fit(_label_before.to_upper(), room, UiText.Role.LABEL) if _label_before != "" else ""


## Where the column's label starts: past the seat's mark and room for four pips.
func _label_x() -> float:
	return _header_at.x + HudArt.MARK_ARM + HudArt.PIP_GAP + HudArt.PIP_STEP * PLAYER_COUNT + 2.0


## The column's label for staff `staff`: its staff's name ("Cog staff"), else what the hub calls it.
func staff_name(staff: int) -> String:
	var base: StaffBase = _mirror.base_of(staff)
	var shown: String = base.shown_name() if base != null else ""
	return shown if shown != "" else _staff_label(staff)


## The column's label now (for tests): the name shown, the one fading out ("" for none) and how far
## the new one has come in, 0 to 1.
func column_label() -> Dictionary:
	return {"name": _label_now, "before": _label_before, "share": label_share()}


func label_share() -> float:
	return clampf((_clock - _label_from) / LABEL_FADE, 0.0, 1.0)


## The focus ring as drawn now (for tests).
func focus_ring_rect() -> Rect2:
	return _ring_at


# --- Input ------------------------------------------------------------------------------

func _prime() -> void:
	if _input == null:
		return
	for action in READ_ACTIONS:
		_seen[action] = _input.get_press_count(index, action)
	_stepper.prime(_input, index)


## New presses since the last poll of one action (a tap within a frame counts).
func _presses(action: StringName) -> int:
	if _input == null:
		return 0
	var count: int = _input.get_press_count(index, action)
	var new: int = count - int(_seen[action])
	_seen[action] = count
	return maxi(new, 0)


## Whether the player holds a gamepad now (its glyphs a pad's): the d-pad's left and right are then
## the marker's, never the one-kind ring's flip, and the hints show the pad's buttons.
func _is_pad() -> bool:
	return _input != null and GlyphsScript.is_pad(_input.glyph_kind(index))


func _poll_buttons() -> void:
	var mouse_slot: int = _mouse_slot()
	for _press in _presses(&"extra"):
		toggle_tree()
	for _press in _presses(&"accept"):
		_press_put()
	for _press in _presses(&"staff_2"):
		if mouse_slot != NONE:
			mark_slot(mouse_slot)
			if _carry != NONE:
				# P1's click on a slot drops the carried card there.
				_drop()
		elif _tree_open and _carry == NONE:
			# The tree has no card pointed at; P1's click on a tile marks its slot.
			var tile: int = _tree.slot_at(get_global_mouse_position()) if _uses_mouse() else NONE
			if tile != NONE:
				mark_slot(tile)
		else:
			_press_put()
	for _press in _presses(&"alternate"):
		_press_alternate()
	for _press in _presses(&"staff_3"):
		# P1's right click on a slot takes that card out.
		if mouse_slot != NONE:
			mark_slot(mouse_slot)
			_take_out()
	for _press in _presses(&"staff_4"):
		_take_out()
	var flips: int = _presses(&"kind_next") - _presses(&"kind_prev")
	if _is_pad():
		# On a pad these are the d-pad's left and right, which move the marker (`_poll_steps`); the
		# card's steps cross from kind to kind instead (`_step_card`).
		flips = 0
	if flips != 0 and layout == Layout.KIND and not _kinds.is_empty():
		_show_kind(posmod(_kind_page + flips, _kinds.size()))


## Show kind `page` on the one-kind ring, pointing at nothing.
func _show_kind(page: int) -> void:
	_kind_page = page
	_rumble(UiHaptics.POINT)
	_menu.pointed = NONE
	_stepped = false
	_released_at = -1.0
	_build_ring()
	_refresh_preview()
	_changed()


## The left stick and the d-pad (the move keys), by the menus' stepper: left and right move the
## marker a slot along; up and down step the pointed card round the ring, or, with no ring to step
## (the tree, a card carried), move the marker a row. A fresh push wraps round, a held repeat stops
## at the end.
func _poll_steps(delta: float) -> void:
	if _input == null:
		return
	var way: Vector2i = _stepper.poll(_input, index, delta)
	if way == Vector2i.ZERO:
		return
	var fresh: bool = not _stepper.is_repeat()
	if way.x != 0:
		_move_marker(way.x, fresh)
	elif _tree_open or _carry != NONE or _menu.is_empty():
		_move_marker(way.y * SLOT_COLUMNS, false)
	else:
		_step_card(way.y, fresh)


## Move the marker `by` slots along the staff (a row is SLOT_COLUMNS); past an end it wraps round
## when `wrap` (a fresh push one slot along), else it stays.
func _move_marker(by: int, wrap: bool) -> void:
	var count: int = cards_of(_viewed).size()
	if count == 0:
		return
	var next: int = _slot + by
	if next < 0 or next >= count:
		if not wrap:
			return
		next = posmod(next, count)
	var was: int = _slot
	mark_slot(next)
	if _slot != was:
		_rumble(UiHaptics.POINT)


## Step the pointed card `by` (+1 clockwise, -1 back) along the ring's order, every kind in turn (the
## one-kind ring shows the kind stepped into). With nothing pointed it points at the card picked
## last (or the ring's first or last card). Past the order's end it wraps round when `wrap`, else
## it stays.
func _step_card(by: int, wrap: bool) -> void:
	var order: PackedInt32Array = _card_order()
	if order.is_empty():
		return
	var at: int = order.find(_menu.pointed) if _menu.pointed != NONE else NONE
	var next: int
	if at == NONE:
		var last: int = _entry_of(_last_id, _last_level)
		next = order.find(last) if last != NONE else NONE
		if next == NONE:
			next = 0 if by > 0 else order.size() - 1
	else:
		next = at + by
		if next < 0 or next >= order.size():
			if not wrap:
				return
			next = posmod(next, order.size())
	var entry: int = order[next]
	if layout == Layout.KIND:
		var page: int = _kinds.find(_entries[entry]["kind"])
		if page != _kind_page and page != NONE:
			_kind_page = page
			_build_ring()
	_point(entry)
	_stepped = true


## Every card's entry in the order the d-pad steps them: each kind in turn, as the whole ring has
## them (only on a step: it allocates).
func _card_order() -> PackedInt32Array:
	var order := PackedInt32Array()
	for kind in _kinds:
		for at in _entries.size():
			if _entries[at]["kind"] == kind:
				order.append(at)
	return order


## The ring entry of card `id` at `level`, or NONE.
func _entry_of(id: StringName, level: int) -> int:
	if id == NO_CARD:
		return NONE
	for at in _entries.size():
		if _entries[at]["id"] == id and int(_entries[at]["level"]) == level:
			return at
	return NONE


## Point at ring entry `entry` (NONE lets go), with a rumble on a card, and show what a put would do.
func _point(entry: int) -> void:
	_released_at = -1.0
	if entry == NONE:
		_stepped = false
	if not _menu.point_at(entry, _clock):
		return
	if entry != NONE:
		_last_id = _entries[entry]["id"]
		_last_level = int(_entries[entry]["level"])
		_rumble(UiHaptics.POINT)
	_refresh_preview()
	_changed()


## Let the pointed card go (the hub shows the staff's numbers again).
func _let_go() -> void:
	_point(NONE)


## The right stick (P1's mouse) picks the card it points at; letting go (the mouse leaving the
## ring) lets the card go RELEASE_HOLD later, or at once when it points at a gap. A card the
## d-pad stepped to stays while the stick rests. A ring style (`ring_picker`) picks in its own way.
func _poll_pointer(delta: float) -> void:
	if _tree_open:
		# The right stick scrolls the tree.
		_tree.step(delta, _input.menu_tilt(index).y if _input != null else 0.0)
		return
	var aim: Vector2 = _menu.aim()
	if _menu.follow(aim):
		_dirty = true
	if _menu.is_empty() or _carry != NONE:
		# A carried card is dropped at the marker, not picked from the ring.
		return
	var picked: int = ring_picker.pick(self, delta) if ring_picker != null else _menu.pick_on_ring(aim)
	var resting: bool = aim == Vector2.ZERO and _menu.stick_tilt() == Vector2.ZERO
	if resting:
		_stick_pick = NONE
	if picked != NONE:
		if _stepped and picked == _stick_pick:
			# The d-pad stepped on from the card the stick still holds: the step wins until the
			# stick lands on another card.
			return
		_stick_pick = picked
		_stepped = false
		_point(picked)
		return
	if _menu.pointed == NONE:
		return
	if not resting:
		# Aimed at a gap (or short of a ring style's pick): nothing is pointed at, a stepped card
		# neither (the stick is pointing again).
		_let_go()
	elif not _stepped:
		if _released_at < 0.0:
			_released_at = _clock
		elif _clock - _released_at >= RELEASE_HOLD:
			_let_go()


## The shared radial menu the ring is (for the ring styles, which pick and draw with it).
func menu() -> RadialMenuScript:
	return _menu


## The ring's angle of a direction: 0 is up, clockwise, 0 to TAU (the radial menu's).
static func angle_of(aim: Vector2) -> float:
	return RadialMenuScript.angle_of(aim)


## The direction of a ring angle (the inverse of `angle_of`).
static func direction_of(angle: float) -> Vector2:
	return RadialMenuScript.direction_of(angle)


## Hold LT (`staff_4`) to clear the rest of the staff, once per hold (owner, 2026-10-31). Its
## press has already acted (`_take_out`); with no card left there is nothing to clear and the
## hold ends quietly.
func _poll_clear(delta: float) -> void:
	var held: bool = _input != null and _input.is_held(index, &"staff_4")
	if not held:
		if _clear_held >= 0.0:
			_changed()
		_clear_held = -1.0
		_clear_done = false
		return
	if _clear_done:
		return
	if not cards_of(_viewed).any(func(id: StringName) -> bool: return id != NO_CARD):
		_clear_held = -1.0
		_clear_done = true
		_changed()
		return
	_clear_held = maxf(_clear_held, 0.0) + delta
	if _clear_held >= CLEAR_HOLD:
		_clear_held = -1.0
		_clear_done = true
		_clear()


## The slot under P1's mouse, or NONE.
func _mouse_slot() -> int:
	if not _uses_mouse():
		return NONE
	return _slot_at(get_global_mouse_position())


## P1's mouse wheel scrolls the tree.
func _unhandled_input(event: InputEvent) -> void:
	if not _open or not _tree_open or not _uses_mouse():
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		_tree.wheel(-1)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_tree.wheel(1)


## P1's mouse works the slots and the tree too: whether it is P1's is the radial menu's question.
func _uses_mouse() -> bool:
	return _menu.uses_mouse()


# --- Building ---------------------------------------------------------------------------

## A or RT: drop the card carried at the marker, else put the pointed card in (nothing in the tree,
## which has no card pointed at).
func _press_put() -> void:
	if _carry != NONE:
		_drop()
	elif not _tree_open:
		_put_in()


## X: drop the card carried; else replace the marked card with the pointed one; else pick the
## marked card up to move it.
func _press_alternate() -> void:
	if _carry != NONE:
		_drop()
		return
	var cards: Array[StringName] = cards_of(_viewed)
	if _slot >= cards.size():
		return
	if _menu.pointed != NONE and not _tree_open:
		_replace()
	elif cards[_slot] != NO_CARD:
		_pick_up()
	else:
		_say(POINT_NOTE)


## Put the pointed card in the marked slot in the place of the card there, whatever `put` says, and
## move the marker on one.
func _replace() -> void:
	var pointed: int = _menu.pointed
	var cards: Array[StringName] = cards_of(_viewed)
	if pointed == NONE or _slot >= cards.size():
		return
	var id: StringName = _entries[pointed]["id"]
	var level: int = int(_entries[pointed]["level"])
	_ask_one(_slot, id, level)
	_fly(_spells.component_icon(id) if _spells != null else null, _menu.tile_center(_menu.angle_of_entry(pointed), RING_RADIUS), _slot_rect(_slot).get_center(), false)
	_rumble(UiHaptics.PUT)
	_marker_on(cards.size())


## Pick the marked card up (X): it moves with the marker, faded, until A, RT or X drops it.
func _pick_up() -> void:
	_carry = _slot
	_let_go()
	if ring_picker != null:
		ring_picker.reset()
	_rumble(UiHaptics.CHOOSE)
	_refresh_preview()
	_changed()


## Drop the card carried at the marker: it swaps places with the card there (an empty slot: a
## move); dropped where it was, it stays.
func _drop() -> void:
	var from: int = _carry
	_carry = NONE
	var cards: Array[StringName] = cards_of(_viewed)
	if from >= cards.size() or cards[from] == NO_CARD:
		# The staff changed under it: nothing left to drop.
		_refresh_preview()
		_changed()
		return
	if from != _slot and _slot < cards.size():
		var levels: PackedInt32Array = _levels_by_slot(cards.size())
		var id: StringName = cards[from]
		var level: int = levels[from]
		cards[from] = cards[_slot]
		levels[from] = levels[_slot]
		cards[_slot] = id
		levels[_slot] = level
		_ask_all(cards, levels)
		_fly(_spells.component_icon(id) if _spells != null else null, _slot_rect(from).get_center(), _slot_rect(_slot).get_center(), false)
	_rumble(UiHaptics.PUT)
	_refresh_preview()
	_changed()


## The shown staff's card levels, one a slot of its `count` (a slot not told at the first level).
func _levels_by_slot(count: int) -> PackedInt32Array:
	var levels: PackedInt32Array = levels_of(_viewed)
	for slot in range(levels.size(), count):
		levels.append(CardLevels.FIRST)
	return levels


## Whether a card is carried (picked up with X), and from which slot (NONE for none).
func carried_slot() -> int:
	return _carry


func _put_in() -> void:
	var pointed: int = _menu.pointed
	if pointed == NONE:
		_say(POINT_NOTE)
		return
	var cards: Array[StringName] = cards_of(_viewed)
	var levels: PackedInt32Array = levels_of(_viewed)
	if _slot >= cards.size():
		return
	var id: StringName = _entries[pointed]["id"]
	var level: int = int(_entries[pointed]["level"])
	if put == Put.PUSH and cards[_slot] != NO_CARD:
		if cards[cards.size() - 1] != NO_CARD:
			_say(FULL_NOTE)
			return
		cards.insert(_slot, id)
		cards.resize(cards.size() - 1)
		levels.insert(_slot, level)
		levels.resize(cards.size())
		_ask_all(cards, levels)
	else:
		_ask_one(_slot, id, level)
	_fly(_spells.component_icon(id) if _spells != null else null, _menu.tile_center(_menu.angle_of_entry(pointed), RING_RADIUS), _slot_rect(_slot).get_center(), false)
	_rumble(UiHaptics.PUT)
	_marker_on(cards.size())


## After a put: the marker on one slot (when there is one) of a staff of `count` slots.
func _marker_on(count: int) -> void:
	if _slot + 1 < count:
		_slot += 1
		_marker_at = _clock
		_scroll_to_marker()
	_refresh_preview()
	_changed()


## What LT does on the marked slot: LT_TAKE, LT_UNDO, LT_GAP or `&""` (nothing).
func lt_action() -> StringName:
	var cards: Array[StringName] = cards_of(_viewed)
	if _slot >= cards.size():
		return &""
	if cards[_slot] != NO_CARD:
		return LT_TAKE
	var after: bool = false
	for slot in range(_slot + 1, cards.size()):
		after = after or cards[slot] != NO_CARD
	if after:
		return LT_GAP if put == Put.PUSH else &""
	for slot in _slot:
		if cards[slot] != NO_CARD:
			return LT_UNDO
	return &""


func _take_out() -> void:
	if _carry != NONE:
		# LT puts a carried card back where it was first, then acts.
		_carry = NONE
		_refresh_preview()
		_changed()
	var action: StringName = lt_action()
	if action == &"":
		_say(EMPTY_NOTE)
		return
	var cards: Array[StringName] = cards_of(_viewed)
	var levels: PackedInt32Array = levels_of(_viewed)
	var at: int = _slot
	if action == LT_UNDO:
		at = _slot - 1
		while at > 0 and cards[at] == NO_CARD:
			at -= 1
	var id: StringName = cards[at]
	if put == Put.PUSH:
		cards.remove_at(at)
		cards.append(NO_CARD)
		levels.remove_at(at)
		levels.append(CardLevels.FIRST)
		_ask_all(cards, levels)
	else:
		_ask_one(at, NO_CARD, CardLevels.FIRST)
	if id != NO_CARD:
		_fly(_spells.component_icon(id) if _spells != null else null, _slot_rect(at).get_center(), _menu.center, true)
	_rumble(UiHaptics.TAKE)
	if at != _slot:
		_slot = at
		_marker_at = _clock
		_scroll_to_marker()
	_refresh_preview()
	_changed()


func _clear() -> void:
	var cards: Array[StringName] = cards_of(_viewed)
	if not cards.any(func(id: StringName) -> bool: return id != NO_CARD):
		_say(EMPTY_NOTE)
		return
	_fading = cards
	_fade_start = _clock
	_ask_all([] as Array[StringName], PackedInt32Array())
	_rumble(UiHaptics.CLEAR)
	_slot = 0
	_first_row = 0
	_marker_at = _clock
	_refresh_preview()
	_changed()


func _ask_one(slot: int, id: StringName, level: int) -> void:
	_note = ""
	if _events != null:
		_events.staff_change_requested.emit(index, _viewed, slot, id, _mirror.body, level)


func _ask_all(cards: Array[StringName], levels: PackedInt32Array) -> void:
	_note = ""
	if _events != null:
		_events.staff_cards_requested.emit(index, _viewed, cards, _mirror.body, levels)


## A refusal's note shown over the card info panel for a moment, with the refusal's rumble while
## the builder is open (every note is a refusal: nothing to point at, a full or empty staff, or
## `build_refused`).
func _say(text: String) -> void:
	_note = text
	_note_left = NOTE_TIME
	_rumble(UiHaptics.REFUSED)
	_changed()


## Rumble the player's pad (`UiHaptics`), only while the builder is open: a refusal that comes
## back after it closed is not felt. The builder makes no sound (owner, 2026-11-19).
func _rumble(motors: Vector3) -> void:
	if _open:
		UiHaptics.pulse(_input, index, motors)


## The slot after the last card (the last slot when the staff is full; 0 when it is empty).
func _end_slot() -> int:
	var cards: Array[StringName] = cards_of(_viewed)
	var last: int = NONE
	for slot in cards.size():
		if cards[slot] != NO_CARD:
			last = slot
	return clampi(last + 1, 0, maxi(cards.size() - 1, 0))


func _show_staff(staff: int) -> void:
	_marks[_viewed] = _slot
	_carry = NONE
	_viewed = staff
	_strip_stale = true
	_label_stale = true
	_slot = _remembered_slot()
	_first_row = 0
	_scroll_to_marker()
	if _tree_open:
		_sync_tree()
	_marker_at = _clock
	_refresh_preview()
	_changed()


## The slot the shown staff was marked at when last shown in this run, else the slot after its
## last card (`_end_slot`), within its slots.
func _remembered_slot() -> int:
	if not _marks.has(_viewed):
		return _end_slot()
	return clampi(int(_marks[_viewed]), 0, maxi(cards_of(_viewed).size() - 1, 0))


## Forget every staff's marked slot (a run started or ended): each staff shows after its last card.
func _forget_marks() -> void:
	_marks.clear()


func _scroll_to_marker() -> void:
	var row: int = _row_of(_slot)
	if row < _first_row:
		_first_row = row
	elif row >= _first_row + SLOT_ROWS:
		_first_row = row - SLOT_ROWS + 1


# --- Numbers ----------------------------------------------------------------------------

## The staff as RT would leave it with the pointed card, compiled for its numbers.
func _refresh_preview() -> void:
	_preview = {}
	_preview_cards = []
	_preview_levels = PackedInt32Array()
	_preview_view = {}
	if (_menu.pointed == NONE and _carry == NONE) or _spells == null:
		return
	var plan: Dictionary = _plan(_viewed)
	var staff: StaffBase = plan.get("staff") as StaffBase
	var cards: Array[StringName] = cards_of(_viewed)
	if staff == null or _slot >= cards.size():
		return
	var levels: PackedInt32Array = _levels_by_slot(cards.size())
	if _carry != NONE:
		# A card carried: the staff as dropping it at the marker would leave it, the two swapped.
		if _carry >= cards.size() or cards[_carry] == NO_CARD:
			return
		var carried: StringName = cards[_carry]
		var carried_level: int = levels[_carry]
		cards[_carry] = cards[_slot]
		levels[_carry] = levels[_slot]
		cards[_slot] = carried
		levels[_slot] = carried_level
		_show_preview(plan, staff, cards, levels)
		return
	var id: StringName = _entries[_menu.pointed]["id"]
	var level: int = int(_entries[_menu.pointed]["level"])
	if put == Put.PUSH and cards[_slot] != NO_CARD:
		if cards[cards.size() - 1] != NO_CARD:
			return
		cards.insert(_slot, id)
		cards.resize(cards.size() - 1)
		levels.insert(_slot, level)
		levels.resize(cards.size())
	else:
		cards[_slot] = id
		levels[_slot] = level
	_show_preview(plan, staff, cards, levels)


## Show `cards` (at `levels`) on staff `staff` of `plan` in the slots, compiled for their numbers.
func _show_preview(plan: Dictionary, staff: StaffBase, cards: Array[StringName], levels: PackedInt32Array) -> void:
	# Compiled with the holder's relics the plan hands back (run loop RL7a), so a graft shows in the preview.
	var relics: Array[RelicBase] = []
	relics.assign(plan.get("relics", []))
	var shaping: StaffShaping = plan.get("shaping") as StaffShaping
	_preview_view = _spells.staff_view(cards, staff, levels, relics, -1, shaping.on_other_cards() if shaping != null else null)
	_preview_cards = cards
	_preview_levels = levels
	_preview = _numbers(_preview_view)


## A staff view's numbers: the dearest cast's mana, the cycle's damage and time, and its dearest chain (`ChainPrice`).
func _numbers(plan: Dictionary) -> Dictionary:
	var mana: float = 0.0
	var damage: float = 0.0
	var seconds: float = 0.0
	var chain: int = 0
	var chain_mana: float = 0.0
	var casts: Variant = plan.get("casts", [])
	if casts is Array:
		for cast: Variant in casts:
			if cast is Dictionary:
				mana = maxf(mana, float((cast as Dictionary).get("mana", 0.0)))
				damage += float((cast as Dictionary).get("damage", 0.0))
				# Its wind-up, then its wait (docs/milestones/cast-timing.md).
				seconds += float((cast as Dictionary).get("wind_up", 0.0)) + float((cast as Dictionary).get("delay", 0.0))
				if float((cast as Dictionary).get("chain_mana", 0.0)) > chain_mana:
					chain = int((cast as Dictionary).get("chain", 0))
					chain_mana = float((cast as Dictionary).get("chain_mana", 0.0))
	return {"mana": mana, "damage": damage, "seconds": seconds, "chain": chain, "chain_mana": chain_mana}


## The share of the viewed staff's pool, in whole percent.
func _percent(mana: float) -> int:
	return roundi(mana / maxf(_pool_of(_viewed), 1.0) * 100.0)


func _number_lines(now: Dictionary, then: Dictionary) -> PackedStringArray:
	var mana: String = "Mana %d%%%s" % [_percent(float(now["mana"])), "!" if _percent(float(now["mana"])) > 100 else ""]
	# To a tenth: an atom's cast is 0.3.
	var damage: String = "Dmg %s" % SpellsScript._short(snappedf(float(now["damage"]), 0.1))
	var seconds: String = "Time %ss" % SpellsScript._short(float(now["seconds"]))
	if not then.is_empty():
		if _percent(float(then["mana"])) != _percent(float(now["mana"])):
			mana += " > %d%%%s" % [_percent(float(then["mana"])), "!" if _percent(float(then["mana"])) > 100 else ""]
		if not is_equal_approx(snappedf(float(then["damage"]), 0.1), snappedf(float(now["damage"]), 0.1)):
			damage += " > %s" % SpellsScript._short(snappedf(float(then["damage"]), 0.1))
		if not is_equal_approx(float(then["seconds"]), float(now["seconds"])):
			seconds += " > %ss" % SpellsScript._short(float(then["seconds"]))
	var lines := PackedStringArray([mana, damage, seconds])
	# What a long chain costs on top, and a cast that no full pool pays for.
	for line: String in [ChainPrice.words(int(now["chain"]), float(now["chain_mana"])), ChainPrice.too_dear(float(now["mana"]), _pool_of(_viewed))] as Array[String]:
		if line != "":
			lines.append(line)
	return lines


# --- Events -----------------------------------------------------------------------------

## The plan of staff number `staff` as announced (`{}` for one not owned).
func _plan(staff: int) -> Dictionary:
	return _mirror.plan_of(staff)


## The seat's wizard says everything it holds anew (a wizard made again): the staffs of the one
## before are forgotten (regression, items I7: a staff only the run's wizard owned stayed on the
## strip back in the hub).
func _on_inventory_announced(player: int, body: int) -> void:
	if player != index:
		return
	if body != _mirror.body:
		# Another wizard's staffs: their marks are not this one's.
		_marks.clear()
	_mirror.clear(body)
	_strip = _mirror.staffs()
	_strip_stale = true
	_label_stale = true
	_changed()


func _on_owned_staff_changed(player: int, staff: int, plan: Dictionary) -> void:
	if player != index:
		return
	_mirror.hear_staff(staff, plan)
	_strip = _mirror.staffs()
	_strip_stale = true
	_label_stale = true
	if staff == _viewed:
		if not holds_staff(_viewed):
			# The staff shown went: show another, from its first slot.
			if holds_staff(_held_from(_viewed, 1)):
				_show_staff(_held_from(_viewed, 1))
			return
		var count: int = cards_of(_viewed).size()
		_slot = clampi(_slot, 0, maxi(count - 1, 0))
		_refresh_preview()
		if _tree_open:
			_sync_tree()
	_changed()


func _on_hands_changed(player: int, hands: PackedInt32Array) -> void:
	if player != index:
		return
	_mirror.hear_hands(hands)
	_strip = _mirror.staffs()
	_strip_stale = true
	_label_stale = true
	_changed()


func _on_bag_changed(player: int, bag: StringName, ids: Array[StringName], counts: PackedInt32Array, capacity: int, levels: PackedInt32Array) -> void:
	if player != index:
		return
	_mirror.hear_bag(bag, ids, counts, capacity, levels)
	if bag != ItemKinds.bag_of(ItemKinds.CARD):
		return
	var keep: StringName = pointed_id()
	var keep_level: int = pointed_level()
	var held: Array[StringName] = []
	for id in _mirror.ids_in(bag):
		if _mirror.count_of(bag, id) > 0:
			held.append(id)
	_entries.clear()
	var ordered: Array[StringName] = ring_order(held)
	# A tile per card and level, counted (items I3; run loop RL6a): a card's levels side by side,
	# lowest first.
	for kind in KINDS:
		for id in ordered:
			if _spells == null or _spells.component_kind(id) != kind:
				continue
			for level: int in _mirror.levels_of_id(bag, id):
				var count: int = _mirror.count_of(bag, id, level)
				if count > 0:
					_entries.append({"id": id, "level": level, "count": count, "kind": kind})
	_kinds.clear()
	for kind in KINDS:
		if _entries.any(func(entry: Dictionary) -> bool: return entry["kind"] == kind):
			_kinds.append(kind)
	_kind_page = clampi(_kind_page, 0, maxi(_kinds.size() - 1, 0))
	_build_ring()
	_menu.pointed = NONE
	for at in _entries.size():
		if _entries[at]["id"] == keep and int(_entries[at]["level"]) == keep_level:
			_menu.pointed = at
	_refresh_preview()
	_changed()


## `ids` A to Z by the name each card shows (natural order, any case: "Card 2" before "Card 10"),
## then by id. Only the ring's order: the bag itself stays as the player has it.
func ring_order(ids: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = ids.duplicate()
	out.sort_custom(func(a: StringName, b: StringName) -> bool:
		var by_name: int = _name_of(a).naturalnocasecmp_to(_name_of(b))
		return by_name < 0 if by_name != 0 else String(a) < String(b))
	return out


func _on_build_refused(player: int, reason: String) -> void:
	if player != index:
		return
	_say(reason)


func _on_stats_changed(player: int, health: float, max_health: float, _mana_shown: float, _max_mana_shown: float) -> void:
	if player != index:
		return
	_health = health
	_max_health = maxf(max_health, 1.0)
	_changed()


func _on_staff_mana_changed(player: int, staff: int, mana: float, max_mana: float) -> void:
	if player != index or staff < 0 or staff >= _mana.size():
		return
	_mana[staff] = mana
	if max_mana > 0.0:
		_max_mana[staff] = max_mana
	if _tree_open and staff == _hand_of(_viewed) and max_mana > 0.0:
		_tree.set_plan(_plan(_viewed), _pool_of(_viewed))
	_changed()


func _on_closed(player: int) -> void:
	if player != index:
		return
	_open = false
	_marks[_viewed] = _slot
	_carry = NONE
	visible = false
	set_process(false)


## B backs out a step at a time: the tree to the ring, a carried card put back, a card the d-pad
## stepped to let go; then the builder closes.
func _on_cancelled(player: int) -> void:
	if player != index or not _open:
		return
	if _tree_open:
		toggle_tree()
	elif _carry != NONE:
		_carry = NONE
		_rumble(UiHaptics.CHOOSE)
		_refresh_preview()
		_changed()
	elif _stepped and _menu.pointed != NONE:
		_let_go()
	else:
		close_builder()


## The player's device changed kind (a pad, the keyboard): the hints and the kind row show its
## buttons.
func _on_glyph_kind_changed(player: int) -> void:
	if player != index or _tree == null:
		return
	_show_kind_glyphs()
	_changed()


## The one-kind ring's flip glyphs: the d-pad's up and down on a pad (the card's steps cross into
## the next kind; its left and right move the marker), else the kind keys.
func _show_kind_glyphs() -> void:
	var pad: bool = _is_pad()
	_kind_glyphs[0].show_action(index, &"quick_up" if pad else &"kind_prev")
	_kind_glyphs[1].show_action(index, &"quick_down" if pad else &"kind_next")


func _on_paged(player: int, step_by: int) -> void:
	if player == index and _open:
		var next: int = _along_strip(_viewed, signi(step_by))
		if next != _viewed:
			_rumble(UiHaptics.POINT)
		_show_staff(next)


# --- The ring ---------------------------------------------------------------------------

## Lay the ring out from the entries: every kind in order with a gap before each (layout ALL),
## or the shown kind alone (KIND). The first card sits at the top.
func _build_ring() -> void:
	var places := PackedInt32Array()
	var widths := PackedFloat32Array()
	if layout == Layout.ALL:
		for kind in _kinds:
			if _kinds.size() > 1:
				places.append(NONE)
				widths.append(GAP_WIDTH)
			for at in _entries.size():
				if _entries[at]["kind"] == kind:
					places.append(at)
					widths.append(1.0)
	elif not _kinds.is_empty():
		for at in _entries.size():
			if _entries[at]["kind"] == _kinds[_kind_page]:
				places.append(at)
				widths.append(1.0)
	_menu.lay_out(places, widths)
	if _menu.is_empty():
		return
	if ring_picker != null:
		ring_picker.reset()


## The kind of ring entry `entry` (the ring's arcs are by kind).
func _kind_of_entry(entry: int) -> StringName:
	return _entries[entry]["kind"]


## The top left of the quarter it lays itself out in (view pixels; INF: its own corner's), set by
## `panels.gd` as its seat's HUD spot moves (`hud/panels/seat_corners.gd`).
var quarter_at: Vector2 = Vector2.INF


## Lay it out in the quarter at `at` from now on (`quarter_at`), at once while it is open: `panels.gd`
## calls it a frame at a time as the quarter slides by whole pixels.
func move_quarter(at: Vector2) -> void:
	quarter_at = at
	if visible:
		_place()
		queue_redraw()


# --- Layout -----------------------------------------------------------------------------

func _place() -> void:
	# In layout pixels: the HUD is laid out at 640 x 360 and drawn at the picture's scale (PictureGrid).
	var view: Vector2 = PictureGrid.layout_of(get_viewport())
	var half: Vector2 = (view * 0.5).floor()
	var right: bool = index % 2 == 1
	var bottom: bool = index >= 2
	_quarter = Rect2(Vector2(half.x if right else 0.0, half.y if bottom else 0.0), half)
	if quarter_at.is_finite():
		# Its seat's quarter as the HUD has it now (the equal split's panes may move it).
		_quarter.position = quarter_at
	# Every quarter as player 1's: the column on the left, the ring on its right (owner, 2026-10-31).
	# The column is a glass card: its label (with the seat's mark), the bars, the strip, the slots and
	# the card's info, each under the last; the label's and the info's lines follow the Text size.
	var column_x: float = _quarter.position.x + EDGE
	var top: float = _quarter.position.y + 2.0
	_column = Rect2(column_x, top, COLUMN_WIDTH, _quarter.size.y - 4.0)
	var inner_x: float = column_x + PAD
	var inner_width: float = COLUMN_WIDTH - PAD * 2.0
	_header_at = Vector2(inner_x, top + PAD)
	_bars_at = Vector2(inner_x, _header_at.y + maxf(_line(UiText.Role.LABEL), HudArt.MARK_ARM) + 1.0)
	_tab_height = maxf(TAB_HEIGHT, ActionGlyphScript.slim_height() + 4.0)
	_tabs_at = Vector2(inner_x, _bars_at.y + BARS_HEIGHT + 2.0)
	_slots_at = Vector2(column_x + floorf((COLUMN_WIDTH - (SLOT_STEP * SLOT_COLUMNS - (SLOT_STEP - SLOT_SIZE))) * 0.5), _tabs_at.y + _tab_height + 2.0)
	_built_in_y = _slots_at.y + SLOT_STEP * SLOT_ROWS + 1.0
	var info_top: float = _slots_at.y + SLOT_STEP * SLOT_ROWS + _built_in_room()
	_info = Rect2(inner_x, info_top, inner_width, _column.end.y - PAD - info_top)
	var ring_left: float = column_x + COLUMN_WIDTH + EDGE
	var ring_right: float = _quarter.end.x - EDGE
	_menu.center = Vector2(floorf((ring_left + ring_right) * 0.5), _quarter.position.y + RING_FROM_EDGE)
	_menu.hints_at = Vector2(ring_left, _quarter.end.y - _menu.hint_height() - 2.0)
	_kinds_at = Vector2(_menu.center.x, _quarter.position.y + 2.0)
	# The ring's side, from the top down to the hint row: the tree's space (part T5), a glass card
	# with the tree inside its room.
	_ring_side = Rect2(ring_left, top, ring_right - ring_left, _menu.hints_at.y - 2.0 - top)
	_tree.position = _ring_side.position + Vector2(PAD, PAD)
	_tree.size = _ring_side.size - Vector2(PAD, PAD) * 2.0
	var tab_x: float = _tabs_at.x
	var glyph_y: float = _tabs_at.y + floorf((_tab_height - _glyph_prev.custom_minimum_size.y) * 0.5)
	_glyph_prev.position = Vector2(tab_x, glyph_y)
	_glyph_next.position = Vector2(tab_x + _glyph_prev.custom_minimum_size.x + 3.0 + _strip_width() + 1.0, glyph_y)
	_fit_labels()


## The staff the builder is on.
func _viewed_staff() -> StaffBase:
	return _plan(_viewed).get("staff") as StaffBase


## The room the row of what it has built in takes under its slots; none for a staff without.
func _built_in_room() -> float:
	return BUILT_IN_ROOM if _viewed_staff() != null and not _viewed_staff().built_in.is_empty() else 0.0


## What the staff has built in, in a row of its own under its slots: the cards' icons and what they do.
func _draw_built_in() -> void:
	if _built_in_room() <= 0.0:
		return
	var registry: RegistryScript = get_node_or_null(^"/root/Registry") as RegistryScript
	var icons: Array[Texture2D] = BuiltInLook.icons_of(_viewed_staff(), registry, BUILT_IN_ICON)
	var x: float = _info.position.x + HudArt.ACCENT
	var room: float = _info.size.x * 0.5
	BuiltInTiles.draw(self, Vector2(x, _built_in_y + 1.0), icons, BUILT_IN_ICON, room)
	x += BuiltInTiles.width(icons.size(), BUILT_IN_ICON, room) + 2.0
	var words: String = BuiltInLook.words_of(_viewed_staff(), registry)
	_text(_fit(words, _info.end.x - x, UiText.Role.LABEL), Vector2(x, _built_in_y + floorf((BUILT_IN_ICON + 2.0 - _line(UiText.Role.LABEL)) * 0.5)), MUTED, false, UiText.Role.LABEL)


func _row_of(slot: int) -> int:
	return floori(float(slot) / float(SLOT_COLUMNS))


func _slot_rect(slot: int) -> Rect2:
	var row: int = _row_of(slot) - _first_row
	var col: int = slot % SLOT_COLUMNS
	return Rect2(_slots_at + Vector2(col * SLOT_STEP, row * SLOT_STEP), Vector2(SLOT_SIZE, SLOT_SIZE))


func _slot_shown(slot: int) -> bool:
	var row: int = _row_of(slot) - _first_row
	return row >= 0 and row < SLOT_ROWS


func _slot_at(point: Vector2) -> int:
	var count: int = cards_of(_viewed).size()
	for slot in count:
		if _slot_shown(slot) and _slot_rect(slot).grow(1.0).has_point(point):
			return slot
	return NONE


## Lay the hints out for what the buttons do now (`Hint`): the moves (the d-pad's up and down a
## row of slots where there is no card to step, the right stick scrolling the tree), LT held; then
## A (put, or drop a carried card), X (replace, pick up or drop), LT (its verb follows the marked
## slot), Y (the tree or the ring) and B (what it backs out of), each glyph then its verb.
func _refresh_hints() -> void:
	var lt: StringName = lt_action()
	var carrying: bool = _carry != NONE
	var pointing: bool = _menu.pointed != NONE and not _tree_open
	var stepping: bool = not (_tree_open or carrying or _menu.is_empty())
	var cards: Array[StringName] = cards_of(_viewed)
	var marked: bool = _slot < cards.size() and cards[_slot] != NO_CARD
	var x_verb: String = DROP_VERB if carrying else (REPLACE_VERB if pointing else PICK_UP_VERB)
	var back_verb: String = CLOSE_VERB
	if _tree_open:
		back_verb = BACK_VERB
	elif carrying:
		back_verb = CANCEL_VERB
	elif _stepped and pointing:
		back_verb = LET_GO_VERB
	var verbs: Array[String] = [
		SLOT_VERB, CARD_VERB if stepping else ROW_VERB, SCROLL_VERB if _tree_open else AIM_VERB, HOLD_CLEAR_VERB,
		DROP_VERB if carrying else PUT_VERB, x_verb,
		UNDO_VERB if lt == LT_UNDO else (GAP_VERB if lt == LT_GAP else TAKE_VERB),
		RING_VERB if _tree_open else TREE_VERB, back_verb,
	]
	var any_card: bool = cards.any(func(id: StringName) -> bool: return id != NO_CARD)
	var live: Array[bool] = [
		cards.size() > 1, stepping or cards.size() > SLOT_COLUMNS, not carrying, any_card,
		carrying or pointing, carrying or pointing or marked, lt != &"", true, true,
	]
	_menu.set_hints(verbs, live, HINT_ACTIONS if _is_pad() else HINT_KEYS)
	var show_kinds: bool = layout == Layout.KIND and _kinds.size() > 1 and not _tree_open
	for glyph in _kind_glyphs:
		glyph.visible = show_kinds
	if show_kinds:
		var width: float = _kind_tabs_width()
		_kind_glyphs[0].position = Vector2(_kinds_at.x - width * 0.5 - _kind_glyphs[0].custom_minimum_size.x - 3.0, _kinds_at.y)
		_kind_glyphs[1].position = Vector2(_kinds_at.x + width * 0.5 + 3.0, _kinds_at.y)


func _kind_tabs_width() -> float:
	var width: float = 0.0
	for kind in _kinds:
		width += ceilf(_text_width(String(KIND_WORDS[kind]).left(1), UiText.Role.LABEL)) + 7.0
	return width - 2.0


# --- Drawing ----------------------------------------------------------------------------

func _changed() -> void:
	_dirty = true
	if _open and not is_processing():
		set_process(true)


## The width of `text` in the thin face's `role` at the Text size now.
func _text_width(text: String, role: UiText.Role = UiText.Role.BODY) -> float:
	return UiText.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x


## A line of the thin face's `role`, whole layout pixels.
func _line(role: UiText.Role) -> float:
	if _lines_size != UiText.text_size:
		_lines_size = UiText.text_size
		_lines.resize(UiText.VARIATIONS.size())
		for at in _lines.size():
			_lines[at] = ceilf(UiText.font().get_height(UiText.size_of(at as UiText.Role)))
	return _lines[role]


## Draw `text` with its top left at `at` (or centred on `at.x`) in the thin face's `role`; `outlined`
## (words over the game, not on glass) in its one-pixel outline.
func _text(text: String, at: Vector2, color: Color, centered: bool = false, role: UiText.Role = UiText.Role.BODY, outlined: bool = false) -> void:
	var font: Font = UiText.font()
	var size: int = UiText.size_of(role)
	var x: float = at.x - (_text_width(text, role) * 0.5 if centered else 0.0)
	var baseline := Vector2(roundf(x * 2.0) * 0.5, roundf(at.y + font.get_ascent(size)))
	if outlined:
		draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, RadialMenuScript.FLAT_TEXT_OUTLINE, OUTLINE)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw() -> void:
	if not _open:
		return
	draw_rect(_quarter, VEIL)
	HudArt.glass(self, _column, HudArt.GLASS_MENU, 0, HudArt.player_ramp(index)[HudArt.LIGHT])
	_draw_bars()
	_draw_tabs()
	_draw_slots()
	_draw_built_in()
	_draw_info()
	if _tree_open:
		HudArt.glass(self, _ring_side, HudArt.GLASS_MENU)
	else:
		_draw_ring()
		_draw_hub()
	# The hint row over a hairline, as the menus' prompts.
	HudArt.hairline(self, Vector2(_ring_side.position.x, _menu.hints_at.y - 1.0), _ring_side.size.x, HAIRLINE)
	_menu.draw_hints()
	_draw_flyers()


## Lay the strip of staffs out (see the class doc): the hands' tabs (each its glyph's width), then
## the bag's, scrolled so the shown staff's tab is in view; each hand's glyph on its tab.
func _place_strip() -> void:
	_strip_stale = false
	_strip_glyphs = _paging_glyph_widths()
	_tab_numbers.clear()
	_tab_hands.clear()
	_tab_rects.clear()
	var widths: Array[float] = []
	for hand in STAFF_COUNT:
		_tab_numbers.append(_mirror.on_hand(hand) if holds_staff(_mirror.on_hand(hand)) else NONE)
		_tab_hands.append(hand)
		widths.append(TAB_WIDTH)
	for staff in _strip:
		if _hand_of(staff) == NONE:
			_tab_numbers.append(staff)
			_tab_hands.append(NONE)
			widths.append(TAB_WIDTH)
	var left: float = _tabs_at.x + _glyph_prev.custom_minimum_size.x + 3.0
	var room: float = _strip_width()
	_glyph_next.position = Vector2(left + room + 1.0, _glyph_prev.position.y)
	var shown: int = _tab_numbers.find(_viewed)
	if shown >= 0:
		_strip_first = mini(_strip_first, shown)
		while _strip_first < shown and _width_of(widths, _strip_first, shown) > room:
			_strip_first += 1
	_strip_first = clampi(_strip_first, 0, maxi(_tab_numbers.size() - 1, 0))
	var x: float = left
	for at in _tab_numbers.size():
		var rect := Rect2(x, _tabs_at.y, widths[at], _tab_height)
		var visible_tab: bool = at >= _strip_first and rect.end.x <= left + room
		if at < _strip_first:
			rect.position.x = -1000.0
		else:
			x += widths[at] + TAB_GAP
		if not visible_tab:
			rect.position.x = -1000.0
		_tab_rects.append(rect)


## The paging glyphs' widths added up (a device change resizes them; no allocation).
func _paging_glyph_widths() -> float:
	return _glyph_prev.custom_minimum_size.x + _glyph_next.custom_minimum_size.x


## The strip's width: the column's room between the paging glyphs, less the shown rows' range
## when the staff has more slots than show.
func _strip_width() -> float:
	var room: float = COLUMN_WIDTH - PAD * 2.0 - _glyph_prev.custom_minimum_size.x - 3.0 - 1.0 - _glyph_next.custom_minimum_size.x
	var count: int = cards_of(_viewed).size()
	if ceili(float(count) / float(SLOT_COLUMNS)) > SLOT_ROWS:
		room -= _text_width("%d-%d" % [count, count], UiText.Role.LABEL) + 4.0
	return room


## The width of tabs `from` to `to` (both in) with their gaps.
static func _width_of(widths: Array[float], from: int, to: int) -> float:
	var total: float = 0.0
	for at in range(from, to + 1):
		total += widths[at] + (TAB_GAP if at > from else 0.0)
	return total


## The strip's tabs as drawn (for tests): per tab {staff (NONE: an empty hand), hand (NONE: in the
## bag), rect (off to the left when scrolled out)}.
func strip_tabs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for at in _tab_numbers.size():
		out.append({"staff": _tab_numbers[at], "hand": _tab_hands[at], "rect": _tab_rects[at]})
	return out


## The strip's tabs, as the menus' tabs: the shown one a faint fill with a gold underline, a held
## one a quiet tile with its staff's head (a hand's with its number), an empty hand's a faint ring.
func _draw_tabs() -> void:
	var hidden_before: bool = false
	var hidden_after: bool = false
	for at in _tab_numbers.size():
		var rect: Rect2 = _tab_rects[at]
		if rect.position.x < 0.0:
			if at < _strip_first:
				hidden_before = true
			else:
				hidden_after = true
			continue
		var staff: int = _tab_numbers[at]
		if staff == NONE:
			# An empty hand: a faint ring, never shown.
			HudArt.cut_ring(self, rect, HudArt.SEGMENT_RING)
			continue
		var on: bool = staff == _viewed
		HudArt.flat_tile(self, rect, HudArt.SEGMENT_CHOSEN if on else HudArt.TILE_EMPTY)
		if on:
			HudArt.accent_bar(self, Vector2(rect.position.x, rect.end.y - HudArt.ACCENT), rect.size.x, GOLD)
		# Its staff's head; a hand's with the hand's number as the hub names it ("Staff 2"), never
		# its button's glyph: in the builder RT and LT put and take.
		var base: StaffBase = _plan(staff).get("staff") as StaffBase
		var head := Rect2(rect.position + Vector2(1.0, floorf((rect.size.y - 10.0) * 0.5)), Vector2(10.0, 10.0))
		if base != null and base.head != null:
			StaffHeadScript.draw(self, base.still_head(), head, index)
		else:
			_text("*", Vector2(rect.get_center().x, head.position.y + 1.0), TEXT if on else MUTED, true, UiText.Role.LABEL)
		if _tab_hands[at] != NONE:
			var number: String = str(_tab_hands[at] + 1)
			var corner := Vector2(rect.end.x - ceilf(_text_width(number, UiText.Role.LABEL)) - 1.0, rect.end.y - _line(UiText.Role.LABEL) - 1.0)
			_text(number, corner, TEXT if on else MUTED, false, UiText.Role.LABEL, true)
	# More staffs past an end of the strip: a small gold notch under that end.
	var y: float = _tabs_at.y + _tab_height + 1.0
	if hidden_before:
		HudArt.accent_bar(self, Vector2(_glyph_prev.position.x + _glyph_prev.custom_minimum_size.x + 1.0, y), 2.0, GOLD)
	if hidden_after:
		HudArt.accent_bar(self, Vector2(_glyph_next.position.x - 3.0, y), 2.0, GOLD)
	var count: int = cards_of(_viewed).size()
	var rows: int = ceili(float(count) / float(SLOT_COLUMNS))
	if rows > SLOT_ROWS:
		# Which rows show, when the staff has more than fit.
		var range_words: String = "%d-%d" % [_first_row * SLOT_COLUMNS + 1, mini((_first_row + SLOT_ROWS) * SLOT_COLUMNS, count)]
		_text(range_words, Vector2(_glyph_next.position.x + _glyph_next.custom_minimum_size.x + 4.0, _tabs_at.y + floorf((_tab_height - _line(UiText.Role.LABEL)) * 0.5)), MUTED, false, UiText.Role.LABEL)


func _draw_slots() -> void:
	# While a card is pointed at, the slots show the staff as RT would leave it: the card faded in
	# at the marker, the rest pushed on, and that staff's casts and wasted cards (owner, 2026-10-27).
	var previewing: bool = not _preview_cards.is_empty()
	var cards: Array[StringName] = _preview_cards if previewing else cards_of(_viewed)
	var levels: PackedInt32Array = _preview_levels if previewing else levels_of(_viewed)
	var plan: Dictionary = _preview_view if previewing else _plan(_viewed)
	var wasted: Dictionary = plan.get("wasted", {}) as Dictionary
	var fade: float = 1.0 - clampf((_clock - _fade_start) / FADE_TIME, 0.0, 1.0) if not _fading.is_empty() else 0.0
	var landing: Dictionary = {}
	for flyer in _flyers:
		if not bool(flyer["fade"]):
			landing[int(flyer["slot"])] = true
	for slot in cards.size():
		if not _slot_shown(slot):
			continue
		var rect: Rect2 = _slot_rect(slot)
		var id: StringName = cards[slot]
		if id == NO_CARD or landing.has(slot):
			HudArt.flat_tile(self, rect, HudArt.TILE_EMPTY)
		elif previewing and slot == _slot:
			HudArt.flat_tile(self, rect, HudArt.TILE_EMPTY)
			_draw_icon(id, rect, 0.55)
		else:
			_draw_card(id, rect, 1.0)
		if id != NO_CARD and not landing.has(slot) and wasted.has(slot):
			_text("!", rect.position + Vector2(rect.size.x - 3.0, 0.0), WARN, false, UiText.Role.LABEL, true)
		if fade > 0.0 and slot < _fading.size() and _fading[slot] != NO_CARD:
			_draw_card(_fading[slot], rect, fade)
	_draw_groups(_groups_of(plan, cards.size()))
	# What the copies became, and the cards' levels, over the casts' frames, so a frame never hides them.
	for slot in cards.size():
		if _slot_shown(slot):
			_badges.draw(self, _spells, slot, _slot_rect(slot), _clock)
		if _slot_shown(slot) and cards[slot] != NO_CARD and not landing.has(slot) and not (previewing and slot == _slot):
			LevelPips.draw(self, _slot_rect(slot).position, CardLevels.level_at(levels, slot))
	# The marked slot: the pointed card faded in it (drawn above when previewing; a caret where a
	# push is refused, the staff being full), then the focus ring: gold, its corners cut, sliding to
	# the slot (`_slide_ring`), so it reads by its shape as well as its colour.
	if _slot < cards.size() and _slot_shown(_slot):
		var mark: Rect2 = _slot_rect(_slot)
		if _menu.pointed != NONE and not previewing:
			var ghost: StringName = _entries[_menu.pointed]["id"]
			if put == Put.PUSH and cards[_slot] != NO_CARD:
				HudArt.accent_bar(self, Vector2(mark.position.x - 2.0, mark.position.y - 1.0), mark.size.y + 2.0, GOLD, true)
			else:
				HudArt.flat_tile(self, mark, HudArt.TILE_EMPTY)
				_draw_icon(ghost, mark, 0.55)
	if _carry != NONE and _carry < cards.size() and _slot_shown(_carry) and _carry != _slot:
		# Where the carried card was picked up: a faint gold ring (its new card faded in it).
		HudArt.cut_ring(self, _slot_rect(_carry).grow(1.0), Color(GOLD, 0.5))
	if _ring_at.size != Vector2.ZERO and _slot < cards.size() and _slot_shown(_slot):
		HudArt.focus_ring(self, _ring_at.grow(1.0), 1.0)
	if _clear_held >= CLEAR_SHOW:
		var share: float = clampf(_clear_held / CLEAR_HOLD, 0.0, 1.0)
		var shown: int = mini(cards.size() - _first_row * SLOT_COLUMNS, SLOT_ROWS * SLOT_COLUMNS)
		var box := Rect2(_slots_at - Vector2(3.0, 3.0), Vector2(SLOT_STEP * SLOT_COLUMNS + 4.0, SLOT_STEP * ceili(float(shown) / float(SLOT_COLUMNS)) + 2.0))
		HudArt.cut_ring(self, box, Color(WARN, 0.3 + 0.6 * share))
		HudArt.accent_bar(self, Vector2(box.position.x, box.end.y - HudArt.ACCENT - HudArt.A), box.size.x * share, WARN)


## The casts of the cycle (owner, 2026-10-27: "show these groups when building the staff"): the
## slots each cast reads share one frame per row, every other cast in the other Bone shade, so
## the cards that fire together read as a group and a break between frames ends a cast. A slot
## read again by a wrapped last cast keeps the frame of its first cast.
func _draw_groups(groups: PackedInt32Array) -> void:
	for slot in groups.size():
		var group: int = groups[slot]
		if group < 0 or not _slot_shown(slot):
			continue
		var color: Color = GROUP_COLORS[group % GROUP_COLORS.size()]
		var box: Rect2 = _slot_rect(slot).grow(1.0)
		var joined_left: bool = slot % SLOT_COLUMNS > 0 and groups[slot - 1] == group
		var joined_right: bool = slot % SLOT_COLUMNS < SLOT_COLUMNS - 1 and slot + 1 < groups.size() and groups[slot + 1] == group
		# One art pixel thin (ART4).
		var thin: float = HudArt.A
		draw_rect(Rect2(box.position.x, box.position.y, box.size.x, thin), color)
		draw_rect(Rect2(box.position.x, box.end.y - thin, box.size.x, thin), color)
		if not joined_left:
			draw_rect(Rect2(box.position.x, box.position.y, thin, box.size.y), color)
		if not joined_right:
			draw_rect(Rect2(box.end.x - thin, box.position.y, thin, box.size.y), color)


## Per slot of the shown staff, the cast of its cycle that first reads it (0 first), or -1 for a
## slot no cast reads; while a card is pointed at, of the staff as RT would leave it. Allocates;
## called when the radial redraws and by tests.
func slot_groups() -> PackedInt32Array:
	if not _preview_cards.is_empty():
		return _groups_of(_preview_view, _preview_cards.size())
	return _groups_of(_plan(_viewed), cards_of(_viewed).size())


func _groups_of(plan: Dictionary, count: int) -> PackedInt32Array:
	var groups := PackedInt32Array()
	groups.resize(count)
	groups.fill(-1)
	var casts: Variant = plan.get("casts", [])
	if not casts is Array:
		return groups
	for c in (casts as Array).size():
		var cast: Variant = (casts as Array)[c]
		if not cast is Dictionary:
			continue
		for slot: int in (cast as Dictionary).get("slots", PackedInt32Array()):
			if slot >= 0 and slot < groups.size() and groups[slot] < 0:
				groups[slot] = c
	return groups


## A slot's card: a flat tile, its icon, and its kind's colour an accent along its foot.
func _draw_card(id: StringName, rect: Rect2, alpha: float) -> void:
	HudArt.flat_tile(self, rect, Color(HudArt.TILE_FILL, HudArt.TILE_FILL.a * alpha))
	_draw_icon(id, rect, alpha)
	var kind: StringName = _spells.component_kind(id) if _spells != null else &""
	HudArt.accent_bar(self, Vector2(rect.position.x + HudArt.A, rect.end.y - HudArt.ACCENT), rect.size.x - HudArt.ACCENT, Color(KIND_COLORS.get(kind, DIM), alpha))


func _draw_icon(id: StringName, rect: Rect2, alpha: float) -> void:
	var size: float = minf(ICON_SIZE, rect.size.x)
	var icon: Texture2D = _spells.component_icon_for(id, size) if _spells != null else null
	if icon == null:
		return
	var at: Vector2 = (rect.get_center() - Vector2(size, size) * 0.5).round()
	draw_texture_rect(icon, Rect2(at, Vector2(size, size)), false, Color(1.0, 1.0, 1.0, alpha))


## The column's label, with the seat's mark and pips before it (whose builder it is, told by the
## pips as well as the colour), and under it the HP and MP lines (owner, 2026-10-31), each in its
## trough with no frame round them (ART4, the owner, 2026-11-27: no HUD boxes).
func _draw_bars() -> void:
	var color: Color = HudArt.player_ramp(index)[HudArt.LIGHT]
	HudArt.seat_mark(self, _header_at, Vector2(1.0, 1.0), index, color)
	var label_x: float = _label_x()
	# The shown staff's name, the last one fading out under it as the new one fades in.
	var share: float = label_share()
	if share < 1.0 and _label_gone != "":
		_text(_label_gone, Vector2(label_x, _header_at.y), Color(HudArt.TEXT_MUTED, 1.0 - share), false, UiText.Role.LABEL)
	_text(_label_shown, Vector2(label_x, _header_at.y), Color(HudArt.TEXT_MUTED, share), false, UiText.Role.LABEL)
	var width: float = COLUMN_WIDTH - PAD * 2.0
	var shares: Vector2 = bar_shares()
	HudArt.meter(self, Rect2(_bars_at, Vector2(width, LINE_HEIGHT)), shares.x, HEALTH_COLOR, MeterLineScript.HEALTH_SHADE)
	HudArt.meter(self, Rect2(_bars_at + Vector2(0.0, BARS_HEIGHT - LINE_HEIGHT), Vector2(width, LINE_HEIGHT)), shares.y, MANA_COLOR, MeterLineScript.MANA_SHADE)


## The card info panel: the card under the slot marker (`card_info`), and a refusal's note over its top.
## No box round it (ART4): its name and kind word over a hairline in the card's kind colour (an
## accent; a quiet hairline for an empty slot), its lines, and its numbers at its foot over a hairline.
func _draw_info() -> void:
	var box: Rect2 = _info
	var info: Dictionary = card_info()
	var body: float = _line(UiText.Role.BODY)
	var rule_y: float = _info_rule_y()
	if info["id"] == NO_CARD:
		_text(info["name"], box.position + Vector2(0.0, 1.0), MUTED)
		HudArt.hairline(self, Vector2(box.position.x, rule_y), box.size.x, HAIRLINE)
	else:
		var kind: StringName = _spells.component_kind(info["id"]) if _spells != null else &""
		var color: Color = KIND_COLORS.get(kind, DIM)
		var kind_word: String = String(info["kind"]).to_upper()
		var kind_x: float = box.end.x - _text_width(kind_word, UiText.Role.LABEL)
		_text(_fit(info["name"], kind_x - box.position.x - 4.0), box.position + Vector2(0.0, 1.0), TEXT)
		_text(kind_word, Vector2(kind_x, box.position.y + 1.0 + floorf(body - _line(UiText.Role.LABEL))), color, false, UiText.Role.LABEL)
		HudArt.accent_bar(self, Vector2(box.position.x, rule_y), box.size.x, Color(color, 0.8))
	_draw_info_lines(box, info["lines"], info["stats"])
	if note_text() != "":
		var note := Rect2(box.position - Vector2(0.0, 1.0), Vector2(box.size.x, body + 4.0))
		HudArt.flat_tile(self, note, Color(OUTLINE, 0.95))
		HudArt.hairline(self, Vector2(note.position.x, note.end.y - HudArt.A), note.size.x, WARN)
		_text(_fit(_note, box.size.x - 4.0), note.position + Vector2(2.0, 2.0), WARN)


## The info panel's hairline, under its name.
func _info_rule_y() -> float:
	return _info.position.y + _line(UiText.Role.BODY) + 2.0


## The info panel's first line's top, under its hairline.
func _info_first_y() -> float:
	return _info_rule_y() + 3.0


## How many lines the info panel has room for over `stats` number lines at its foot.
func info_room(stats: int) -> int:
	var step_y: float = _line(UiText.Role.BODY) + 1.0
	var bottom: float = _info.end.y - (stats * step_y + 3.0 if stats > 0 else 0.0)
	return maxi(floori((bottom - _info_first_y()) / step_y), 0)


## The info panel's lines (muted, cut to the room left: `info_room`) and its numbers at its foot,
## over a hairline; a line each the body role's height at the Text size now.
func _draw_info_lines(box: Rect2, lines: PackedStringArray, stats: PackedStringArray) -> void:
	var step_y: float = _line(UiText.Role.BODY) + 1.0
	var first_y: float = _info_first_y()
	var stats_y: float = box.end.y - stats.size() * step_y
	var room: int = info_room(stats.size())
	for at in mini(lines.size(), room):
		var line: String = lines[at]
		if at == room - 1 and lines.size() > room:
			line = _fit(line + "..", box.size.x)
		_text(line, Vector2(box.position.x, first_y + at * step_y), MUTED)
	if not stats.is_empty():
		HudArt.hairline(self, Vector2(box.position.x, stats_y - 2.0), box.size.x, HAIRLINE)
		for at in stats.size():
			_text(_fit(stats[at], box.size.x), Vector2(box.position.x, stats_y + at * step_y), TEXT)


## `text` broken into lines of at most `width` pixels, at spaces (a word too long is cut).
func _wrap(text: String, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line: String = ""
	for word in text.split(" ", false):
		var tried: String = word if line == "" else line + " " + word
		if line != "" and _text_width(tried) > width:
			lines.append(line)
			line = word
		else:
			line = tried
	if line != "":
		lines.append(_fit(line, width))
	return lines


func _draw_ring() -> void:
	if _menu.is_empty():
		return
	if ring_picker != null and ring_picker.draw(self):
		return
	_menu.draw_ring_line()
	# The kind arcs, outside the ring.
	_menu.draw_group_arcs(_kind_of_entry, KIND_COLORS)
	if layout == Layout.KIND and _kinds.size() > 1:
		_draw_kind_tabs()
	# Where the stick points.
	_menu.draw_pointer()
	var size: float = clampf(floorf(_menu.place_room()) - 2.0, 3.0, TILE_MAX)
	var places: PackedInt32Array = _menu.place_entries()
	var angles: PackedFloat32Array = _menu.place_angles()
	var pointed: int = _menu.pointed
	for at in places.size():
		var entry: int = places[at]
		if entry == NONE or entry == pointed:
			continue
		_draw_ring_card(entry, _menu.tile_center(angles[at], RING_RADIUS), size, false)
	if pointed != NONE:
		var since: float = _menu.pointed_for(_clock)
		var pop: float = clampf(since / POP_TIME, 0.0, 1.0)
		var shake: float = 1.0 if since < POP_TIME * 1.5 and int(since / 0.03) % 2 == 1 else 0.0
		_draw_ring_card(pointed, _menu.tile_center(_menu.angle_of_entry(pointed), RING_RADIUS + 4.0 * pop) + Vector2(shake, 0.0), TILE_PICKED, true)


## A card on the ring: a dark flat tile (so its icon reads over a bright floor), its icon, its kind's
## colour an accent along its foot; picked, a double gold focus ring; a count in a small dark chip
## at its bottom right; its level's pips.
func _draw_ring_card(entry: int, middle: Vector2, size: float, picked: bool) -> void:
	var id: StringName = _entries[entry]["id"]
	var kind: StringName = _entries[entry]["kind"]
	var rect := Rect2((middle - Vector2(size, size) * 0.5).round(), Vector2(size, size))
	if size < ICON_MIN:
		draw_rect(rect, KIND_COLORS[kind])
		return
	HudArt.flat_tile(self, rect, RING_TILE)
	_draw_icon(id, rect.grow(-1.0) if size < ICON_SIZE + 2.0 else rect, 1.0)
	HudArt.accent_bar(self, Vector2(rect.position.x + HudArt.A, rect.end.y - HudArt.ACCENT), rect.size.x - HudArt.ACCENT, KIND_COLORS[kind])
	if picked:
		HudArt.focus_ring(self, rect, 1.0)
		HudArt.focus_ring(self, rect.grow(1.0), 1.0)
	var count: int = int(_entries[entry]["count"])
	if count > 1:
		var number: String = str(count)
		var width: float = ceilf(_text_width(number, UiText.Role.LABEL)) + 2.0
		var height: float = _line(UiText.Role.LABEL) + 1.0
		var badge := Rect2(rect.end - Vector2(width, height), Vector2(width, height))
		HudArt.flat_tile(self, badge, Color(OUTLINE, 0.95))
		_text(number, badge.position + Vector2(1.0, 1.0), TEXT, false, UiText.Role.LABEL)
	LevelPips.draw(self, rect.position, int(_entries[entry]["level"]))


## The kinds' tabs (the layout KIND), as the menus' segmented cells: each a dark cell with its
## kind's letter, the shown one its letter bright over its kind's colour as an underline.
func _draw_kind_tabs() -> void:
	var x: float = _kinds_at.x - _kind_tabs_width() * 0.5
	var height: float = _kind_tab_height()
	for kind in _kinds:
		var letter: String = String(KIND_WORDS[kind]).left(1)
		var rect := Rect2(x, _kinds_at.y, ceilf(_text_width(letter, UiText.Role.LABEL)) + 5.0, height)
		var on: bool = kind == _kinds[_kind_page]
		HudArt.flat_tile(self, rect, RING_TILE)
		if on:
			HudArt.accent_bar(self, Vector2(rect.position.x + HudArt.A, rect.end.y - HudArt.ACCENT), rect.size.x - HudArt.ACCENT, KIND_COLORS[kind])
		_text(letter, Vector2(rect.get_center().x, rect.position.y + floorf((height - _line(UiText.Role.LABEL)) * 0.5)), TEXT if on else HudArt.TEXT_DIM, true, UiText.Role.LABEL)
		x += rect.size.x + 2.0


## A kind tab's height: a slim chip's, so the tabs line up with the glyphs beside them.
func _kind_tab_height() -> float:
	return ActionGlyphScript.slim_height()


## The hub: a glass disc (the radial menu's), and in it the pointed card's icon, name, kind (in its
## colour, in capitals) and numbers; or, pointing at nothing, the staff's label and its cycle's numbers
## (red with "!" past what it can pay) and what to do. The lines are the thin face's, centred on the
## middle as tall as the Text size makes them. What the staff does by itself is under the ring.
func _draw_hub() -> void:
	_menu.draw_hub()
	var center: Vector2 = _menu.center
	var pointed: int = _menu.pointed
	var lines: PackedStringArray = hub_lines()
	var body: float = _line(UiText.Role.BODY)
	var label: float = _line(UiText.Role.LABEL) + 1.0
	if pointed != NONE:
		var id: StringName = _entries[pointed]["id"]
		# As many of its numbers as the disc holds at the Text size now.
		var room: float = HUB_RADIUS * 2.0 - 8.0
		var stats: int = clampi(floori((room - ICON_SIZE - 2.0 - body - label) / label), 0, lines.size() - 2)
		var tall: float = ICON_SIZE + 2.0 + body + label + label * stats
		var y: float = floorf(center.y - tall * 0.5)
		_draw_icon(id, Rect2(Vector2(center.x - ICON_SIZE * 0.5, y), Vector2(ICON_SIZE, ICON_SIZE)), 1.0)
		y += ICON_SIZE + 2.0
		_text(_fit(lines[0], HUB_RADIUS * 2.0 - 8.0), Vector2(center.x, y), TEXT, true)
		y += body
		_text(lines[1].to_upper(), Vector2(center.x, y), KIND_COLORS.get(_entries[pointed]["kind"], MUTED), true, UiText.Role.LABEL)
		y += label
		for at in range(2, 2 + stats):
			_text(_fit(lines[at], room, UiText.Role.LABEL), Vector2(center.x, y + (at - 2) * label), MUTED, true, UiText.Role.LABEL)
		return
	var numbers: int = lines.size() - 1
	var tall_lines: float = body + 2.0 + label * numbers + 2.0 + label
	var top: float = floorf(center.y - tall_lines * 0.5)
	_text(_fit(lines[0], HUB_RADIUS * 2.0 - 8.0), Vector2(center.x, top), TEXT, true)
	HudArt.hairline(self, Vector2(center.x - 12.0, top + body + 0.5), 24.0, HAIRLINE)
	for at in range(1, lines.size()):
		var line: String = lines[at]
		_text(line, Vector2(center.x, top + body + 2.0 + (at - 1) * label), WARN if line.ends_with("!") else MUTED, true, UiText.Role.LABEL)
	# An empty bag says so; otherwise the hub asks for a card (or, one carried, for its drop).
	var ask: String = NO_CARDS_TEXT if _menu.is_empty() else (DROP_VERB if _carry != NONE else "Point")
	_text(ask.to_upper(), Vector2(center.x, top + body + 4.0 + label * numbers), HudArt.TEXT_DIM, true, UiText.Role.LABEL)
	# What the staff does by itself (staff-language L4), under the ring, over the game.
	var by_itself: String = sigil_line(_plan(_viewed))
	if by_itself != "":
		# Over the hints' hairline, however tall their two rows are at the Text size.
		var y: float = minf(center.y + SIGIL_LINE_Y, _menu.hints_at.y - 3.0 - _line(UiText.Role.BODY))
		_text(by_itself, Vector2(center.x, y), SIGIL_TEXT, true, UiText.Role.BODY, true)


## `text` cut with ".." to fit `width` pixels in the thin face's `role`.
func _fit(text: String, width: float, role: UiText.Role = UiText.Role.BODY) -> String:
	if _text_width(text, role) <= width:
		return text
	var cut: String = text
	while cut.length() > 1 and _text_width(cut + "..", role) > width:
		cut = cut.left(cut.length() - 1)
	return cut + ".."


func _draw_flyers() -> void:
	for flyer in _flyers:
		var share: float = clampf((_clock - float(flyer["start"])) / FLY_TIME, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - share, 3.0)
		var at: Vector2 = (flyer["from"] as Vector2).lerp(flyer["to"] as Vector2, eased)
		var icon: Texture2D = flyer["texture"]
		if icon != null:
			var alpha: float = 1.0 - share if bool(flyer["fade"]) else 1.0
			draw_texture_rect(icon, Rect2((at - Vector2(8.0, 8.0)).round(), Vector2(ICON_SIZE, ICON_SIZE)), false, Color(1.0, 1.0, 1.0, alpha))


func _fly(icon: Texture2D, from: Vector2, to: Vector2, fade: bool) -> void:
	_flyers.append({"texture": icon, "from": from, "to": to, "start": _clock, "fade": fade, "slot": _slot})


func _make_glyph(node_name: String) -> ActionGlyphScript:
	var glyph: ActionGlyphScript = ActionGlyphScript.new()
	glyph.name = node_name
	glyph.set_chip_size(ActionGlyphScript.Size.SLIM)
	add_child(glyph)
	return glyph


func _name_of(id: StringName) -> String:
	var shown: String = _spells.component_name(id) if _spells != null else ""
	return shown if shown != "" else String(id)

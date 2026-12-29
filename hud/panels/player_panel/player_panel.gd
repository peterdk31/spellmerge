extends PanelContainer
## One player's corner panel, B "Dock" (HUD redesign H3, the owner's decisions of 2026-12-07: "more
## modern and sharp"): a see-through glass panel flush in its screen corner (`set_corner`), open on the
## two sides that meet the screen's edge, the player's colour along the screen's edge and the seat told
## at its inner corner by its mark and 1-4 seat pips (`HudArt.flush_panel`; no P1-P4 tag, nothing by
## colour alone). `_draw` draws the whole glass (~74%, `HudArt.GLASS_CORNER`) with its hairlines, band
## and mark, one run of rects (one draw call); the theme's `OpenPanel` gives the margins only.
##
## - **Health** as a big number (the thin face's title role) with its red line beside it, and under
##   the line the thin Gold stagger line (`set_stagger`, a `MeterLine`, so it eases). A word takes the
##   number's place when the player is down ("DOWN"), has their overlay open ("MENU") or waits to join
##   ("WAIT"), so the state is never told by colour alone. The number and the word share one fixed cell
##   (as wide as the widest of them at the text size now), so neither reflows the line.
## - Under the stagger line the purse row, small: the shown body's keys (`set_keys`, `key_count.gd`),
##   its reward rerolls (`set_rerolls`), its wards (`set_wards`, `ward_icons.gd`) and the seat's coins
##   and unspent rewards in words (`set_purse`, hidden while both are 0).
## - **Each staff a tile** (`staff_row.gd`): its button chip, its next card large, its casts as pips,
##   its own mana along its foot, its delay as a shade falling from the top. Every staff has a tile (an
##   empty staff a quiet empty one), each as wide as its chip and its card want (a keyboard's "SPACE"
##   is wider than a shoulder's "RB"), so a panel fits a quarter pane at either text size.
## - Under the tiles **one strip of casts** (`cast_strip.gd`), linked like an open tab to the staff cast
##   last: that staff's whole cast sequence, its next cast gold; the tab slides to another staff as it
##   casts, the sequences cross-fading.
## - Beside the tiles the four quick-use slots as a 2x2 block (`set_quick`, `quick_cross.gd`), each
##   with its d-pad direction's tick and its count, a recharge's shutter over its icon.
##
## Every word is the thin face (`UiText`): the labels take their role's theme variation, so the panel
## follows the Text size setting (Normal, Large) and grows cleanly with it.
##
## It only shows what it is told: `set_stats`, `set_menu_open`, `set_online` (a small "ONLINE" over the
## health of a seat played on another machine), `set_join_held`, `set_purse`, `set_keys`,
## `set_rerolls`, `set_wards`, `set_quick`, `set_staff_plan`, `set_staff_mana`, `set_staff_timing` and
## the dev switch `set_reload_style` are called by `hud/panels/panels.gd`, which hears the events and
## reads the staffs' timing from Spells' view. The panel takes no input and listens to nothing itself,
## so it is the same for any player index 0-3. Updating only changes text when a number changed, and a
## tile only redraws when what it shows changed, so a frame with no change allocates nothing.
##
## While the player has a menu open the tiles hide: the builder shows the staffs.
##
## **Drawn once** (the owner, 2026-11-21; `hud/widgets/cached_view.gd`): everything in the panel but
## its glass is drawn into a picture of its own (`%Cache`) only on a frame something on it changed,
## and shown as one picture meanwhile: the glass and the picture are the panel's two draw calls while
## nothing changes. The glass stays drawn live, so its see-through pixels over the world are blended as
## before. So do the parts that move most frames of a fight: the health and the stagger line, each tile's
## shade and rims, its mana line and its sigils' glow are drawn over the picture by one live layer
## (`_live`, plain rects), from their places, again whenever one of them changes (`StaffRow.live_changed`,
## `MeterLine.looks_changed`) or the picture is (`CachedView.marked`), so neither a cooldown's sweep nor
## a stagger meter that drains draws the picture again.

const StaffRowScript := preload("res://hud/panels/player_panel/staff_row.gd")
const CastStripScript := preload("res://hud/panels/player_panel/cast_strip.gd")
const MeterScript := preload("res://hud/widgets/meter_line.gd")
## The stagger line's colours (Gold, as the world's stagger bars) and its height.
const STAGGER_COLOR: Color = Color("f2c230")
const STAGGER_SHADE: Color = Color("a8781f")
const STAGGER_HEIGHT: float = 2.0
const KeyCountScript := preload("res://hud/widgets/key_count.gd")
const WardIconsScript := preload("res://hud/widgets/ward_icons.gd")
const QuickCrossScript := preload("res://hud/widgets/quick_cross.gd")
const CachedViewScript := preload("res://hud/widgets/cached_view.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
## Between the tiles and the quick-use block.
const QUICK_GAP: float = 3.0

const PLAYER_COUNT: int = 4
## The theme's variation of the panel's margins (no background): its glass is `_draw`'s, one run of
## rects with its edges (a StyleBox fill under them would be a draw call of its own).
const OPEN_PANEL: StringName = &"OpenPanel"
## Frames the glass takes to cross-fade from one corner's look to another's (Smooth).
const CORNER_FADE_FRAMES: int = 6
## The widest health a number cell is laid out for.
const WIDEST_NUMBER: String = "000"
const STAFF_COUNT: int = 4
const DOWN_TEXT: String = "DOWN"
const MENU_TEXT: String = "MENU"
## The word of a seat played on another machine (`set_online`).
const ONLINE_TEXT: String = "ONLINE"
## The purse line's words (`set_purse`): the coins, and the rewards waiting (A opens the oldest).
const COINS_TEXT: String = "%d coins"
const UNSPENT_TEXT: String = "%d to pick"
## A seat that joined while the run could not be joined (`set_join_held`; the owner, 2026-11-19):
## the word in the health number's place, and the line under it that says why.
const WAIT_TEXT: String = "WAIT"
const JOIN_HELD_TEXT: String = "Joins after this run:\nthe party left the start room"
## The same line in a chamber run, where it comes in with the party's next move (CH1e).
const JOIN_NEXT_ROOM_TEXT: String = "Joins in the next room"

## The player index 0-3. Set before adding the node to the tree.
@export var index: int = 0

## The screen corner the panel sits flush in (`HudArt.Corner`; its seat's own until `set_corner`), the
## one its glass cross-fades from, and how far that fade is (0 to CORNER_FADE_FRAMES).
var _corner: int = -1
var _corner_was: int = -1
var _corner_fade: int = CORNER_FADE_FRAMES
var _health: float = -1.0
var _downed: bool = false
var _menu_open: bool = false
var _join_held: bool = false
## The line that says why a seat waits to join (`set_join_held`), made in `_ready`.
var _held_note: Label = null
var _rows: Array[StaffRowScript] = []
## The purse line (`set_purse`), made in `_ready` under the health line, and what it shows.
var _purse: Label = null
## The purse's row (the purse line, then the shown body's keys) and its key count (`set_keys`).
var _purse_row: HBoxContainer = null
var _keys: KeyCountScript = null
var _reward_rerolls: KeyCountScript = null
## The wards the shown body holds, after the rerolls (`set_wards`, run loop RL7b).
var _wards: WardIconsScript = null
var _coins: int = 0
var _unspent: int = 0
## The staff tiles with the strip of casts under them, and the quick-use block beside them.
var _lower: HBoxContainer = null
var _strip: CastStripScript = null
var _quick: QuickCrossScript = null
## Drawn over the picture: the rows' parts that move most frames (`_draw_live`).
var _live: Control = null
## The stagger line under the health line (`set_stagger`; the owner's decision of 2026-12-07,
## gameplay/combat/README.md, "Stagger"): the shown body's meter in Gold, easing as a line does.
var _stagger_line: MeterScript = null

@onready var _seat_row: Control = %SeatRow
@onready var _seat: Label = %Seat
@onready var _status: Label = %Status
@onready var _health_line: MeterScript = %HealthLine
@onready var _health_value: Label = %HealthValue
@onready var _staffs: HBoxContainer = %Staffs
@onready var _word: Control = %Word
@onready var _lines: VBoxContainer = %Lines
@onready var _cache: CachedViewScript = %Cache


func _ready() -> void:
	var player: int = clampi(index, 0, PLAYER_COUNT - 1)
	theme_type_variation = OPEN_PANEL
	if _corner < 0:
		_corner = player
		_corner_fade = CORNER_FADE_FRAMES
	queue_redraw()
	for staff in STAFF_COUNT:
		var row := StaffRowScript.new()
		row.name = "StaffRow%d" % (staff + 1)
		row.player = player
		row.staff = staff
		row.live = true
		row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_staffs.add_child(row)
		_rows.append(row)
	_stagger_line = MeterScript.new()
	_stagger_line.name = "StaggerLine"
	_stagger_line.fill_color = STAGGER_COLOR
	_stagger_line.fill_shade = STAGGER_SHADE
	_stagger_line.custom_minimum_size = Vector2(0.0, STAGGER_HEIGHT)
	_lines.add_child(_stagger_line)
	for line: MeterScript in [_health_line, _stagger_line]:
		line.live = true
	_purse = Label.new()
	_purse.name = "Purse"
	_purse.visible = false
	_purse.theme_type_variation = UiText.variation_of(UiText.Role.BODY)
	_purse_row = HBoxContainer.new()
	_purse_row.name = "PurseRow"
	_purse_row.add_theme_constant_override(&"separation", 3)
	_purse_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_purse_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	# The keys first: their left edge never moves, and their room grows by whole pixels (key_count.gd).
	_keys = KeyCountScript.new()
	_keys.name = "Keys"
	_keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_purse_row.add_child(_keys)
	_reward_rerolls = _count_of("RewardRerolls", KeyCountScript.REWARD_REROLL, &"void")
	_wards = WardIconsScript.new()
	_wards.name = "Wards"
	_wards.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_purse_row.add_child(_wards)
	_purse_row.add_child(_purse)
	_lines.add_child(_purse_row)
	# The staff tiles and, on their right, the quick-use block.
	var rows_box: Node = _staffs.get_parent()
	_lower = HBoxContainer.new()
	_lower.name = "Lower"
	_lower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lower.add_theme_constant_override(&"separation", int(QUICK_GAP))
	rows_box.add_child(_lower)
	rows_box.move_child(_lower, _staffs.get_index())
	var hand := VBoxContainer.new()
	hand.name = "Hand"
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand.add_theme_constant_override(&"separation", 0)
	hand.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_lower.add_child(hand)
	_staffs.reparent(hand, false)
	_strip = CastStripScript.new()
	_strip.name = "CastStrip"
	_strip.rows = _rows
	hand.add_child(_strip)
	_strip.resized.connect(_fit_strip)
	for row in _rows:
		row.cast_seen.connect(_strip.show_staff.bind(row.staff))
		row.plan_taken.connect(_keep_strip)
	_quick = QuickCrossScript.new()
	_quick.name = "QuickCross"
	_quick.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_lower.add_child(_quick)
	_held_note = Label.new()
	_held_note.name = "JoinHeld"
	_held_note.visible = false
	_held_note.text = JOIN_HELD_TEXT
	_held_note.theme_type_variation = UiText.variation_of(UiText.Role.BODY)
	rows_box.add_child(_held_note)
	rows_box.move_child(_held_note, _lower.get_index())
	_live = Control.new()
	_live.name = "Live"
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.set_anchors_preset(Control.PRESET_FULL_RECT)
	_live.draw.connect(_draw_live)
	_cache.add_child(_live)
	_cache.marked.connect(_live.queue_redraw)
	for row in _rows:
		row.live_changed.connect(_live.queue_redraw)
	_strip.looks_changed.connect(_live.queue_redraw)
	for line: MeterScript in [_health_line, _stagger_line]:
		line.looks_changed.connect(_live.queue_redraw)
	_lower.minimum_size_changed.connect(_fit_header)
	_fit_word()
	_refresh_status()
	_refresh_rows()


func _notification(what: int) -> void:
	# The text size changed: the number's cell is measured again (its words' widths changed).
	if what == NOTIFICATION_THEME_CHANGED and _word != null:
		_fit_word()


## The glass, its hairlines, the player's band along the screen's edge and the seat's mark and pips at
## the inner corner (`HudArt.flush_panel`). Redrawn only when the panel is laid out again or moves to
## another corner.
func _draw() -> void:
	var whole := Rect2(Vector2.ZERO, size)
	if _corner_fade >= CORNER_FADE_FRAMES or _corner_was < 0:
		HudArt.flush_panel(self, whole, _corner, index, HudArt.GLASS_CORNER)
		return
	var share: float = float(_corner_fade) / float(CORNER_FADE_FRAMES)
	HudArt.flush_panel(self, whole, _corner_was, index, HudArt.GLASS_CORNER, 1.0 - share)
	HudArt.flush_panel(self, whole, _corner, index, HudArt.GLASS_CORNER, share)


## The panel sits flush in screen corner `corner` (`HudArt.Corner`): its open sides and its band follow
## (`panels.gd`, from its seat's spot: `SeatCorners.corner_of`, every frame). A new corner's look
## cross-fades in over CORNER_FADE_FRAMES of these calls (Smooth: no jump as the equal split moves it).
func set_corner(corner: int) -> void:
	if corner != _corner:
		_corner_was = _corner
		_corner = corner
		_corner_fade = 0
		queue_redraw()
	elif _corner_fade < CORNER_FADE_FRAMES:
		_corner_fade += 1
		queue_redraw()


## The screen corner it sits flush in (for tests).
func corner() -> int:
	return _corner


## How far the glass has cross-faded to its corner's look, 0 to 1 (for tests).
func corner_share() -> float:
	return float(_corner_fade) / float(CORNER_FADE_FRAMES)


## The number's cell as wide as the widest it holds at the text size now: the widest health and every
## word, so neither reflows the line beside it.
func _fit_word() -> void:
	var font: Font = UiText.font()
	var number: int = UiText.size_of(UiText.Role.TITLE)
	var word: int = UiText.size_of(UiText.Role.SUB)
	var wide: float = font.get_string_size(WIDEST_NUMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, number).x
	for text: String in [DOWN_TEXT, MENU_TEXT, WAIT_TEXT]:
		wide = maxf(wide, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, word).x)
	_word.custom_minimum_size = Vector2(ceilf(wide), ceilf(font.get_height(number)))
	_fit_header()


## The live layer over the picture: the health and the stagger line, and each shown tile's shade, rims,
## mana line and sigils, at their places in the content (the same place in the picture and drawn live).
func _draw_live() -> void:
	var origin: Vector2 = _cache.content().get_global_transform().origin
	# A pass at a time across every tile and the strip (`StaffRow.Pass`), so the layer stays a few draw
	# calls.
	var strip_at: Vector2 = _strip.get_global_transform().origin - origin
	_draw_line_live(_health_line, origin)
	_draw_line_live(_stagger_line, origin)
	for layer in StaffRowScript.Pass.size():
		for row in _rows:
			if row.live and row.is_visible_in_tree():
				row.draw_live_onto(_live, row.get_global_transform().origin - origin, layer)
		if _strip.is_visible_in_tree():
			_strip.draw_onto(_live, strip_at, layer)


func _draw_line_live(line: MeterScript, origin: Vector2) -> void:
	if line.live and line.is_visible_in_tree():
		line.draw_onto(_live, line.get_global_transform().origin - origin)


## Draw the panel as it was drawn before it was cached (`on`): its content out of the picture,
## the lines drawing themselves and each row its own shade and mana line; off, back to the picture and the live layer.
## A diagnostic: the screenshots compare the two (`tests/screenshots/shot_panel_cache.gd`).
func set_drawn_live(on: bool) -> void:
	for row in _rows:
		row.live = not on
	_health_line.live = not on
	_stagger_line.live = not on
	_cache.set_live(on)
	_live.queue_redraw()


## The live layer drawn over the panel's picture (for tests).
func live_layer() -> Control:
	return _live


## Show the health. A player with no health left is shown as down. Mana is not shown here: each
## staff row shows its own (`set_staff_mana`).
func set_stats(health: float, max_health: float) -> void:
	if health != _health:
		_health = health
		_health_line.set_value(health, maxf(max_health, 1.0))
		# Rounded up: a wizard with part of a point left reads 1, never 0 (which is down).
		_health_value.text = str(ceili(health))
		var downed: bool = health <= 0.0
		if downed != _downed:
			_downed = downed
			_refresh_status()


## Show staff `staff`'s whole mana `mana` of its pool `most` on its row's line (a mana not finite:
## not told yet, the line hides).
func set_staff_mana(staff: int, mana: float, most: float) -> void:
	if staff >= 0 and staff < STAFF_COUNT:
		_rows[staff].set_mana(mana, most)


## Show the stagger meter of the body the seat shows: `share` of it full (`stagger_changed`), on the
## thin Gold line under the health line.
func set_stagger(share: float) -> void:
	_stagger_line.set_value(share, 1.0)


## The stagger line (for tests and screenshots).
func stagger_line() -> MeterScript:
	return _stagger_line


## The health line (for tests and screenshots).
func health_line() -> MeterScript:
	return _health_line


## Show or hide the "MENU" word: this player's overlay is open. The staff rows hide meanwhile.
func set_menu_open(open: bool) -> void:
	if open != _menu_open:
		_menu_open = open
		_refresh_status()
		_refresh_rows()


## Say that this seat is played on another machine (`on`), with a small word at the panel's top;
## a seat played here says nothing (online lobby L5c). Told by `panels.gd`; nothing changes for
## what it shows already.
func set_online(on: bool) -> void:
	if _seat_row.visible != on:
		_seat.text = ONLINE_TEXT
		_seat_row.visible = on


## The seat joined while the run could not be joined (`held`), or no more: "WAIT" in the health
## number's place and the line that says why (the owner, 2026-11-19), or, with `next_room`, that it
## comes in with the party's next move.
func set_join_held(held: bool, next_room: bool = false) -> void:
	_join_held = held
	if held:
		_held_note.text = JOIN_NEXT_ROOM_TEXT if next_room else JOIN_HELD_TEXT
	_held_note.visible = held
	_refresh_status()


## True while the panel says its seat waits to join (for tests).
func is_join_held() -> bool:
	return _join_held


## Show the seat's coins and how many rewards wait to be picked (the unspent icon, DESIGN rule 4):
## one line under the bars, "12 coins  1 to pick", hidden while both are 0. Text changes only when
## a number did.
func set_purse(coins: int, unspent: int) -> void:
	if coins == _coins and unspent == _unspent:
		return
	_coins = coins
	_unspent = unspent
	var words := PackedStringArray()
	if coins != 0:
		words.append(COINS_TEXT % coins)
	if unspent > 0:
		words.append(UNSPENT_TEXT % unspent)
	_purse.text = "  ".join(words)
	_purse.visible = not words.is_empty()


## Show the keys the seat's shown body holds before the coins (`key_count.gd`: played in by whole
## pixels; `at_once`: drawn as it stands).
func set_keys(count: int, at_once: bool) -> void:
	_keys.set_count(count, at_once)


## Show the reward rerolls the seat's shown body holds, after its keys (played in by whole pixels as
## the keys are; `at_once`: drawn as they stand).
func set_rerolls(reward: int, at_once: bool) -> void:
	_reward_rerolls.set_count(reward, at_once)


## Show the wards the seat's shown body holds (`RelicBase.ward_bits`), after its rerolls, each a
## small shield in its element's colour sliding in and out by whole pixels (`ward_icons.gd`; `at_once`:
## drawn as they stand).
func set_wards(bits: int, at_once: bool) -> void:
	_wards.set_wards(bits, at_once)


## The ward icons it shows (its widget, for tests and screenshots).
func ward_icons() -> WardIconsScript:
	return _wards


## The reward reroll count it shows (its widget, for tests).
func reward_reroll_count() -> KeyCountScript:
	return _reward_rerolls


## A count of one currency on the purse row, after those before it.
func _count_of(named: String, picture: PackedStringArray, shades: StringName) -> KeyCountScript:
	var made: KeyCountScript = KeyCountScript.new()
	made.name = named
	made.picture = picture
	made.material_name = shades
	made.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_purse_row.add_child(made)
	return made


## The key count it shows (its widget, for tests).
func key_count() -> KeyCountScript:
	return _keys


## The purse line's words ("" while it hides).
func purse_text() -> String:
	return _purse.text if _purse.visible else ""


## The seat's word shown ("" for a seat played here).
func seat_text() -> String:
	return _seat.text if _seat_row.visible else ""


## Show quick-use slot `slot` (a d-pad arm: 0 up, 1 right, 2 down, 3 left) bound to `icon` (null:
## nothing) with `count` of it held (0: greyed, the binding kept); `at_once` draws it as it stands.
func set_quick(slot: int, icon: Texture2D, count: int, at_once: bool = false) -> void:
	_quick.set_slot(slot, icon, count, at_once)


## Quick-use slot `slot`'s item recharges for `left` more seconds of its `whole` cooldown (0: ready).
func set_quick_recharge(slot: int, left: float, whole: float, at_once: bool = false) -> void:
	_quick.set_recharge(slot, left, whole, at_once)


## The quick-use cross (for tests and screenshots).
func quick_cross() -> QuickCrossScript:
	return _quick


## The picture the panel's content is drawn into (for tests and the benchmark's census).
func cache() -> CachedViewScript:
	return _cache


## Whether staff `staff`'s sigils hold now (staff-language L4): its tile's sigils glow.
func set_sigils_live(staff: int, on: bool) -> void:
	if staff >= 0 and staff < STAFF_COUNT:
		_rows[staff].set_sigils_live(on)


## Show staff `staff` (0-3) as the plan of `staff_changed` says (`Spells.staff_view`), with `icons` the
## icon of each card by slot. A staff with no card shows a quiet empty tile.
func set_staff_plan(staff: int, plan: Dictionary, icons: Array[Texture2D], sigil_icons: Array[Texture2D] = [], signs: Array[Texture2D] = []) -> void:
	if staff >= 0 and staff < STAFF_COUNT:
		_rows[staff].set_plan(plan, icons, sigil_icons, signs)
		_keep_strip()


## The staff's next cast and the seconds of its delay left (`Spells.cast_index`,
## `Spells.cooldown_left`), whether it winds up (`is_winding`) and the cast a press would fire
## with its mana (`firing_cast`; `StaffRow.set_timing`); `shut`: over 0 while its body is a sheep. Called every frame for a shown tile;
## allocates nothing.
func set_staff_timing(staff: int, cursor: int, left: float, winding: bool = false, firing: int = StaffRowScript.FIRING_UNKNOWN, shut: float = 0.0) -> void:
	if staff >= 0 and staff < STAFF_COUNT and _rows[staff].visible:
		_rows[staff].set_timing(cursor, left, winding, firing, shut)
	if staff == STAFF_COUNT - 1:
		# Once a frame: the strip's tab slides and its sequences cross-fade a step.
		_strip.step()


## A press of staff `staff` found no cast its mana pays: its row flashes (`StaffRow.fizzle`).
func staff_fizzled(staff: int) -> void:
	if staff >= 0 and staff < STAFF_COUNT and _rows[staff].visible:
		_rows[staff].fizzle()


## How every row shows its staff's delay: on the button glyph (the default) or on the next cast
## (`StaffRowScript.Style`; the pause menu's Settings page switches it, owner 2026-10-27).
func set_reload_style(style: StaffRowScript.Style) -> void:
	for row in _rows:
		row.style = style


## The row of staff `staff`, or null for a bad index (for tests and screenshots).
func staff_row(staff: int) -> StaffRowScript:
	return _rows[staff] if staff >= 0 and staff < STAFF_COUNT else null


## How many staffs show a card on their tile (an empty staff's tile is a quiet empty cell).
func shown_rows() -> int:
	var shown: int = 0
	for row in _rows:
		if row.visible and row.has_cards():
			shown += 1
	return shown


## Forget every staff: empty tiles until the next `staff_changed` (a player who left, a run that
## ended).
func clear_staffs() -> void:
	var none: Array[Texture2D] = []
	for staff in STAFF_COUNT:
		_rows[staff].set_plan({}, none)
	_keep_strip()


## Back to the empty state (no numbers, not down, no menu word, no mana lines), for a player who
## left or a run that ended. The next `player_stats_changed` fills it again. The staffs stay until
## `clear_staffs`, since a wizard announces them once, when it appears.
func reset() -> void:
	_health = -1
	_downed = false
	_menu_open = false
	_health_line.reset()
	_stagger_line.reset()
	_health_value.text = ""
	for row in _rows:
		row.set_mana(INF, 0.0)
	_refresh_status()
	_refresh_rows()


## The next numbers are another body's (items I8: the seat shows the body it drives): the health
## shown stays until they come, but is no longer what a drop in health is measured from.
func forget_health() -> void:
	_health = -1


## The health shown, or -1 before any numbers arrived.
func health() -> float:
	return _health


func is_downed() -> bool:
	return _downed


## The word in the number's place; empty when nothing special.
func status_text() -> String:
	return _status.text


## The strip of casts under the tiles (for tests and screenshots).
func cast_strip() -> CastStripScript:
	return _strip


## Each staff's sequence laid out for the strip's width.
func _fit_strip() -> void:
	for row in _rows:
		row.strip_width = _strip.room_width()


## The strip keeps showing a staff with cards: before any cast, or when the staff it showed was emptied,
## the first staff that has cards (placed as it stands); none while no staff has.
func _keep_strip() -> void:
	var shown: int = _strip.shown()
	if shown >= 0 and _rows[shown].has_cards():
		return
	for row in _rows:
		if row.has_cards():
			_strip.show_staff(row.staff, true)
			return
	_strip.show_staff(-1, true)


## The health line as long as the tiles' row beside the number's cell, so the panel's two rows end
## together and the line keeps its length while the tiles hide (a menu open: "MENU" shows).
func _fit_header() -> void:
	var gap: float = float((_word.get_parent() as Control).get_theme_constant(&"separation"))
	_lines.custom_minimum_size.x = maxf(_lower.get_combined_minimum_size().x - _word.custom_minimum_size.x - gap, 0.0)


func _refresh_rows() -> void:
	# Every tile shows, an empty staff's too, so the panel never reflows as a staff gets its first card;
	# while a menu is open the tiles and the block hide (the builder shows the staffs).
	for staff in STAFF_COUNT:
		_rows[staff].visible = not _menu_open
	_lower.visible = not _menu_open


func _refresh_status() -> void:
	if _join_held:
		_status.text = WAIT_TEXT
	elif _downed:
		_status.text = DOWN_TEXT
	elif _menu_open:
		_status.text = MENU_TEXT
	else:
		_status.text = ""
	# The word takes the number's place in the same cell, so the line never changes length.
	_status.visible = _status.text != ""
	_health_value.visible = not _status.visible

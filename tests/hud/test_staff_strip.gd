extends "res://tests/support/suite.gd"
## Tests for the staff tiles of each corner panel (HUD redesign H3, the owner's B "Dock" of 2026-12-07;
## rows before, owner 2026-10-27): every staff a tile, an empty one quiet, a staff with cards its next
## card, its casts as pips (the next gold and taller) and its mana along its foot; the cast sequence in
## read order with one group per cast and wasted cards greyed, on the panel's one strip under the tiles,
## linked like a tab to the staff cast last (the owner, 2026-12-07), sliding to the next as it casts; the next-cast mark moving after a cast, the delay
## emptying and the recharge read apart from a plain delay, a long staff's strip scrolled to its next
## cast (owner, 2026-11-19), four staffs still a small corner panel, and the tiles hiding while their
## player has a menu open. The two ways to show the delay (owner, 2026-10-27): a shade falling from the
## tile's top (the default, its next card's frame dashed during a recharge) and a shade on the next card,
## and the white rim when a staff is ready again.
##
## The HUD runs on its own bus with the real `Spells` (a projectile manager and made-up carriers
## from `tests/support/fake_cards.gd`), stepped by hand. Spells keeps staffs by caster (actors
## G3b): the four wizards sit at actor ids apart from their seats, so the HUD has to ask for a
## seat's own wizard (`Spells.home_of_seat`).
const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const PanelScript := preload("res://hud/panels/player_panel/player_panel.gd")
const RowScript := preload("res://hud/panels/player_panel/staff_row.gd")
const StripScript := preload("res://hud/panels/player_panel/cast_strip.gd")
const IconAtlasScript := preload("res://hud/widgets/icon_atlas.gd")
const ClipPenScript := preload("res://hud/widgets/clip_pen.gd")
const FakeCards := preload("res://tests/support/fake_cards.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
## Loaded, not preloaded: the scene is also the "Hud" autoload (tests/README.md).
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
## A save no test writes, so a Hud never reads the real settings (`user://settings.cfg`).
const NO_SAVE: String = "user://test_no_save.cfg"

const DT: float = 1.0 / 60.0
const CARDS: int = 20
## Unseated actors opened before the wizards: seat s is driving the actor id s + FIRST_WIZARD.
const FIRST_WIZARD: int = 3

var _bus: EventsScript
var _spells: SpellsScript
var _mgr: ManagerScript
var _hud: HudScript
var _staff: StaffBase


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_mgr = own(ManagerScript.new()) as ManagerScript
	_mgr.events = _bus
	_mgr.set_cap(512)
	_mgr.actors = own(ActorSeats.table(4, FIRST_WIZARD)) as ActorSeats.ActorsScript
	_spells = own(SpellsScript.new()) as SpellsScript
	# Every made-up card a carrier, so each card is a cast of its own.
	_spells.registry = own(FakeCards.registry(CARDS, &"carrier"))
	_spells.bind(_mgr, _bus)
	_staff = StaffBase.new()
	_staff.slots = CARDS
	_staff.cooldown = 0.5
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.settings = SettingsFile.new(NO_SAVE)
	_hud.ui_focus = own(UIFocusScript.new()) as UIFocusScript
	_hud.spells = _spells
	root.add_child(_hud)
	own(_hud)
	for player in 4:
		_bus.player_joined.emit(player)
	_bus.room_entered.emit(&"arena_01", 0)


## The actor id of `player`'s own wizard: what Spells keeps its staffs by.
func _caster(player: int) -> int:
	return _mgr.actors.home_of_seat(player)


## Build `count` made-up carriers into `player`'s staff `staff` and announce it as the player does.
func _build(player: int, staff: int, count: int) -> void:
	var row: Array[StringName] = []
	for at in CARDS:
		row.append(FakeCards.id(at) if at < count else &"")
	_spells.install_staff(_caster(player), staff, _spells.compile_staff(row, _staff))
	_bus.staff_changed.emit(player, staff, _spells.staff_view(row, _staff))


func _tick(steps: int) -> void:
	for i in steps:
		_mgr.step(DT)
		_spells.step(DT)
	_hud.step_staffs()


func _cast(player: int, staff: int) -> void:
	check(_spells.cast_staff(_caster(player), staff, Vector2.ZERO, Vector2.RIGHT, 1000.0) >= 0.0, "staff %d of player %d cast" % [staff, player])
	_hud.step_staffs()


func _wait_ready(player: int, staff: int) -> void:
	var guard: int = 0
	while _spells.cooldown_left(_caster(player), staff) > 0.0 and guard < 600:
		_tick(1)
		guard += 1


func test_empty_staffs_show_quiet_empty_tiles() -> void:
	for staff in 4:
		_build(0, staff, 0)
	var panel: PanelScript = _hud.get_panel(0)
	check_equal(panel.shown_rows(), 0, "four empty staffs show no card")
	for staff in 4:
		check(panel.staff_row(staff).visible and not panel.staff_row(staff).has_cards(), "staff %d's tile is there, empty: the panel never reflows" % staff)
		check_equal(panel.staff_row(staff).pips(), Vector2i(0, 0), "and has no pips")


func test_one_staff_one_row() -> void:
	_build(1, 2, 3)
	var panel: PanelScript = _hud.get_panel(1)
	check_equal(panel.shown_rows(), 1, "one staff with cards, one row")
	check(panel.staff_row(2).has_cards() and not panel.staff_row(0).has_cards(), "the cards are staff 3's")
	check_equal(panel.staff_row(2).card_count(), 3, "its three cards in read order")
	check_equal(panel.staff_row(2).cast_count(), 3, "three carriers are three casts")
	check_equal(_hud.get_panel(0).shown_rows(), 0, "another player's panel is untouched")


func test_four_staffs_four_rows_in_a_small_panel() -> void:
	for staff in 4:
		_build(3, staff, 2 + staff)
	var panel: PanelScript = _hud.get_panel(3)
	check_equal(panel.shown_rows(), 4, "four staffs with cards, four rows")
	var wanted: Vector2 = panel.get_combined_minimum_size()
	check(wanted.x <= 160.0 and wanted.y <= 90.0, "four tiles still fit a quarter pane of 640x360, got %s" % wanted)


func test_emptying_a_staff_hides_its_row() -> void:
	_build(0, 1, 2)
	_build(0, 1, 0)
	check_equal(_hud.get_panel(0).shown_rows(), 0, "the emptied staff's row is gone")


func test_a_long_staff_scrolls_to_keep_the_next_cast_in_view() -> void:
	_build(0, 0, CARDS)
	# The row learns its width when the panel lays out, on the next frame.
	await process_frame
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	check_equal(row.card_count(), CARDS, "every card is in the strip: none is dropped for a count")
	check_equal(row.scroll(), 0, "it starts at the first cast")
	check(row.is_cast_in_view(0), "which is in view")
	check(row.hides_right() and not row.hides_left(), "an arrow says more cards are to the right")
	var last: int = CARDS - 1
	check(not row.is_cast_in_view(last), "the last cast is out of view")
	row.set_timing(last, 0.0)
	var first_step: int = row.scroll()
	var target: int = row.scroll_target()
	check(target > 0, "the strip is to slide right, to %d" % target)
	check(first_step > 0 and first_step < target, "it moves on the first frame but does not jump there: %d of %d" % [first_step, target])
	var frames: int = 1
	var before: int = first_step
	while row.scroll() != target and frames < 60:
		row.set_timing(last, 0.0)
		check(row.scroll() > before, "every frame on its way it moves on, by whole pixels")
		before = row.scroll()
		frames += 1
	check(frames >= 3, "the slide takes at least 3 frames, took %d" % frames)
	check(row.is_cast_in_view(last), "the next cast is in view at the end")
	check(row.hides_left() and not row.hides_right(), "and the arrow is on the left now")


func test_the_strip_slides_back_when_the_cycle_starts_over() -> void:
	_build(0, 0, CARDS)
	await process_frame
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	for _frame in 60:
		row.set_timing(CARDS - 1, 0.0)
	check(row.scroll() > 0, "on the last cast")
	var far: int = row.scroll()
	row.set_timing(0, 0.4)
	check(row.scroll() > 0 and row.scroll() < far, "back to the first cast: it slides, no jump")
	for _frame in 60:
		row.set_timing(0, 0.4)
	check_equal(row.scroll(), 0, "and ends at the start")


func test_a_short_staff_never_scrolls() -> void:
	_build(0, 0, 3)
	await process_frame
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	row.set_timing(2, 0.0)
	check_equal(row.scroll_target(), 0, "everything fits: nothing to slide")
	check(not row.hides_left() and not row.hides_right(), "and no arrows")


func test_each_tile_has_a_mana_line_along_its_foot() -> void:
	_build(0, 0, 2)
	_bus.staff_mana_changed.emit(0, 0, 50.0, 100.0)
	await process_frame
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	var line: Control = row.mana_line()
	var tile: Rect2 = row.tile_rect()
	check(line.visible, "the staff's mana is told: its line shows")
	check(line.position.x >= tile.position.x and line.position.x + line.size.x <= tile.end.x, "inside the tile's width")
	check(line.position.y > row.card_rect().end.y and line.position.y + line.size.y <= tile.end.y, "along the tile's foot, under its card")
	check(line.size.y <= 2.0, "a thin line")


func test_wasted_cards_are_marked() -> void:
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	var cards: Array[StringName] = [&"a", &"b"]
	var icons: Array[Texture2D] = [null, null]
	var casts: Array[Dictionary] = [{"slots": PackedInt32Array([0, 1]), "wasted": {1: "Nothing to change."}}]
	row.set_plan({"cards": cards, "casts": casts}, icons)
	check_equal(row.card_count(), 2, "both cards show")
	check_equal(row.wasted_count(), 1, "the wasted one is greyed")


## The performance pass (2026-11-21): a row's icons are drawn from one texture, the shared icon
## page, so a row of cards is a run of one texture (one draw call), each the icon's own pixels.
func test_a_rows_icons_are_drawn_from_one_page_with_their_own_pixels() -> void:
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	var cards: Array[StringName] = [&"bolt", &"fire", &"bigger"]
	var icons: Array[Texture2D] = [load("res://content/spells/carriers/bolt/icon.svg"), load("res://content/spells/elements/fire/icon.svg"), load("res://content/spells/modifiers/bigger/icon.svg")]
	var casts: Array[Dictionary] = [{"slots": PackedInt32Array([0, 1, 2]), "wasted": {}}]
	row.set_plan({"cards": cards, "casts": casts}, icons)
	var page: Texture2D = null
	for i in 3:
		var drawn := row.card_texture(i) as AtlasTexture
		check(drawn != null, "card %d drawn from the icon page" % i)
		if drawn == null:
			continue
		if page == null:
			page = drawn.atlas
		check(drawn.atlas == page, "card %d on the same page as the first" % i)
		check_equal(drawn.get_size(), icons[i].get_size(), "card %d its icon's size" % i)
		var own_pixels: Image = icons[i].get_image()
		own_pixels.convert(Image.FORMAT_RGBA8)
		var copied: Image = IconAtlasScript.pixels_of(drawn)
		check(copied != null and copied.get_data() == own_pixels.get_data(), "card %d its icon's own pixels" % i)
	var first: Texture2D = row.card_texture(0)
	row.set_plan({"cards": cards, "casts": casts}, icons)
	check(row.card_texture(0) == first, "a plan told again reuses the copies")


func test_the_next_cast_mark_moves_after_a_cast() -> void:
	_build(2, 1, 3)
	var row: RowScript = _hud.get_panel(2).staff_row(1)
	_hud.step_staffs()
	check_equal(row.next_cast(), 0, "the first cast is next")
	_cast(2, 1)
	check_equal(row.next_cast(), 1, "after a cast the second is next")
	_wait_ready(2, 1)
	_cast(2, 1)
	check_equal(row.next_cast(), 2, "then the third")
	_wait_ready(2, 1)
	_cast(2, 1)
	check_equal(row.next_cast(), 0, "after the last the cycle starts over")


func test_the_delay_empties() -> void:
	_build(0, 0, 2)
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	_hud.step_staffs()
	check_equal(row.cooldown_fill(), 0.0, "a ready staff has nothing to wait")
	_cast(0, 0)
	check(is_equal_approx(row.cooldown_fill(), 1.0), "full right after a cast, got %s" % row.cooldown_fill())
	check(not row.is_recharging(), "a cast before the last is a plain delay")
	var total: float = _spells.cooldown_left(_caster(0), 0)
	_tick(roundi(total * 0.5 / DT))
	check(row.cooldown_fill() > 0.3 and row.cooldown_fill() < 0.7, "about half way, got %s" % row.cooldown_fill())
	_wait_ready(0, 0)
	_hud.step_staffs()
	check_equal(row.cooldown_fill(), 0.0, "empty again when ready")


func test_the_recharge_reads_apart() -> void:
	_build(1, 3, 2)
	var row: RowScript = _hud.get_panel(1).staff_row(3)
	_cast(1, 3)
	_wait_ready(1, 3)
	_cast(1, 3)
	check(row.is_recharging(), "the delay after the last cast is the recharge")
	check(is_equal_approx(row.cooldown_fill(), 1.0), "and it starts full")
	_wait_ready(1, 3)
	_hud.step_staffs()
	check(not row.is_recharging(), "the recharge ends when the staff is ready")


func test_rows_hide_while_a_menu_is_open() -> void:
	_build(0, 0, 2)
	_hud.ui_focus.opened.emit(0)
	check_equal(_hud.get_panel(0).shown_rows(), 0, "the builder shows the staffs; the rows step aside")
	check_equal(_hud.get_panel(0).status_text(), "MENU", "the menu word shows")
	_hud.ui_focus.closed.emit(0)
	check_equal(_hud.get_panel(0).shown_rows(), 1, "and come back when it closes")


func test_a_player_leaving_clears_the_rows() -> void:
	_build(1, 0, 2)
	_bus.player_left.emit(1)
	_bus.player_joined.emit(1)
	check_equal(_hud.get_panel(1).shown_rows(), 0, "a rejoined player waits for their wizard's staffs")


func test_the_header_line_is_gone() -> void:
	var panel: PanelScript = _hud.get_panel(0)
	check(panel.find_child("Name", true, false) == null and panel.find_child("Spell", true, false) == null, "no P1 or Staff N line")


## Each tile is as wide as its own chip and card want (a keyboard's "SPACE" is wider than "RB"): a wide
## chip widens its own tile, never laying its card over the chip.
func test_a_wide_chip_widens_its_own_tile_and_keeps_clear_of_its_card() -> void:
	for staff in 4:
		_build(0, staff, 2)
	var panel: PanelScript = _hud.get_panel(0)
	var narrow: float = panel.staff_row(1).tile_rect().size.x
	var chip: Control = panel.staff_row(2).glyph()
	chip.custom_minimum_size = Vector2(40.0, chip.custom_minimum_size.y)
	await process_frame
	var row: RowScript = panel.staff_row(2)
	check(row.tile_rect().size.x >= 40.0 + RowScript.ICON, "the tile holds its wide chip and its card: %s" % row.tile_rect())
	check(chip.position.x + 40.0 <= row.card_rect().position.x, "the card clear of the chip")
	check_equal(panel.staff_row(1).tile_rect().size.x, narrow, "another tile keeps its own width")


## Regression (owner, 2026-10-27): after a dash's recharge the outline did not come back. Its
## delay counted down in float steps ended on a sliver (1e-7 s) for one frame, and going from that
## sliver to 0 counted as "no change", so the row was never drawn again.
func test_the_outline_comes_back_when_a_recharge_ends_on_a_sliver() -> void:
	_build(0, 0, 1)
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	# The row alone is driven here: the HUD would push the real staff's timing every frame.
	_hud.set_process(false)
	row.set_timing(0, 0.0)
	await process_frame
	await process_frame
	check_equal(row.drawn_outline(), 0, "the outline is drawn on a ready staff")
	row.set_timing(0, 2.0)
	await process_frame
	await process_frame
	check_equal(row.drawn_outline(), -1, "no outline during the recharge")
	row.set_timing(0, 0.0000001)
	await process_frame
	await process_frame
	row.set_timing(0, 0.0)
	await process_frame
	await process_frame
	check_equal(row.drawn_outline(), 0, "the outline is drawn again once the staff is ready")


## A three-cast staff's row of player 0, driven by hand (the HUD would push the real staff's
## timing every frame), drawn twice so `_draw` and the cover's draw ran.
func _hand_row() -> RowScript:
	_build(0, 0, 3)
	_hud.set_process(false)
	return _hud.get_panel(0).staff_row(0)


func _show(row: RowScript, cursor: int, left: float) -> void:
	row.set_timing(cursor, left)
	await process_frame
	await process_frame


func test_the_button_style_is_the_default() -> void:
	for player in 4:
		for staff in 4:
			check(_hud.get_panel(player).staff_row(staff).style == RowScript.Style.BUTTON, "P%d staff %d shows the reload on its button" % [player + 1, staff + 1])


func test_the_button_shade_pulls_back_as_the_delay_runs() -> void:
	var row: RowScript = _hand_row()
	await _show(row, 1, 1.0)
	var full: Rect2 = row.drawn_shade()
	var tile: Rect2 = row.tile_rect()
	check(full.size.y >= tile.size.y - 1.0, "just after a cast the whole tile is shaded, got %s" % full)
	check(full.position == tile.position and full.size.x == tile.size.x, "falling from the tile's top, its whole width: %s" % full)
	await _show(row, 1, 0.5)
	var half: Rect2 = row.drawn_shade()
	check(half.size.y > 2.0 and half.size.y < full.size.y, "half way it covers about half, got %s" % half)
	check_equal(half.position.y, full.position.y, "it pulls back toward the top")
	check_equal(row.drawn_outline(), 1, "the next cast keeps its gold frame during a delay")
	await _show(row, 1, 0.0)
	check_equal(row.drawn_shade(), Rect2(), "no shade on a ready staff")


func test_a_recharge_dashes_the_next_cast_on_the_button_style() -> void:
	var row: RowScript = _hand_row()
	await _show(row, 0, 2.0)
	check_equal(row.drawn_dashed(), 0, "the first cast, next after the recharge, has the dashed frame")
	check_equal(row.drawn_outline(), -1, "and no solid one")
	check(row.drawn_shade().size.y > 0.0, "the tile is shaded too")
	await _show(row, 0, 0.0)
	check_equal(row.drawn_dashed(), -1, "the dashes go when it is ready")
	check_equal(row.drawn_outline(), 0, "and the solid frame is back")


func test_the_next_cast_style_shades_the_next_card() -> void:
	var row: RowScript = _hand_row()
	_hud.get_pause_menu().reload_style_changed.emit(false)
	check(row.style == RowScript.Style.NEXT_CAST, "the pause menu's switch reaches the tile")
	await _show(row, 1, 1.0)
	var card: Rect2 = row.card_rect()
	var shade: Rect2 = row.drawn_shade()
	check(card.encloses(shade), "the shade is on the next card, got %s in %s" % [shade, card])
	check(shade.size.x >= RowScript.ICON - 1.0, "and covers it just after a cast")
	check(row.glyph().modulate != Color.WHITE, "the chip greys while the staff waits")
	await _show(row, 1, 0.5)
	check(row.drawn_shade().size.x < shade.size.x and is_equal_approx(row.drawn_shade().end.x, shade.end.x), "it pulls back from the left, got %s" % row.drawn_shade())
	await _show(row, 0, 2.0)
	check(card.encloses(row.drawn_shade()) and row.drawn_shade().size.x > 0.0, "a recharge shades the next card too, got %s" % row.drawn_shade())
	check_equal(row.drawn_dashed(), 0, "its frame dashed")
	await _show(row, 0, 0.0)
	check_equal(row.drawn_shade(), Rect2(), "no shade on a ready staff")
	check_equal(row.glyph().modulate, Color.WHITE, "and the chip is lit again")
	_hud.get_pause_menu().reload_style_changed.emit(true)
	check(row.style == RowScript.Style.BUTTON, "and the switch goes back")


func test_a_rim_marks_the_staff_ready_for_a_few_frames() -> void:
	var row: RowScript = _hand_row()
	row.set_timing(1, 0.3)
	check(not row.is_rimmed(), "no rim while waiting")
	row.set_timing(1, 0.0)
	check(row.is_rimmed(), "the rim shows when the staff is ready")
	for i in RowScript.RIM_FRAMES:
		row.set_timing(1, 0.0)
	check(not row.is_rimmed(), "and goes after a few frames")


# --- Cast timing (docs/milestones/cast-timing.md, part T5) --------------------------------------

func test_a_wind_up_charges_up_from_the_bottom() -> void:
	var row: RowScript = _hand_row()
	row.set_timing(0, 0.4, true)
	await process_frame
	await process_frame
	var early: Rect2 = row.drawn_shade()
	row.set_timing(0, 0.1, true)
	await process_frame
	await process_frame
	var late: Rect2 = row.drawn_shade()
	check(row.is_winding(), "it winds up")
	check(late.size.y > early.size.y, "the charge grows as it winds up: %s then %s" % [early, late])
	check_equal(late.end.y, early.end.y, "from the bottom, where a wait pulls back from the top")
	check(not row.is_recharging(), "a wind-up is no recharge")
	check_equal(row.drawn_outline(), 0, "the cast winding up keeps its gold frame")


func test_the_gold_frame_marks_the_cast_the_mana_pays() -> void:
	var row: RowScript = _hand_row()
	row.set_timing(0, 0.0, false, 2)
	await process_frame
	await process_frame
	check_equal(row.drawn_outline(), 2, "the press skips to the third cast: it is marked")
	check(row.is_short(0) and row.is_short(1), "the two it skips are short of mana")
	check(not row.is_short(2), "the one it fires is not")
	row.set_timing(1, 0.0, false, -1)
	await process_frame
	await process_frame
	check_equal(row.drawn_outline(), -1, "with no cast left the mana pays, none is marked")
	check(not row.is_short(0) and row.is_short(1) and row.is_short(2), "every cast left is short")


func test_the_hud_reads_the_staffs_mana_and_wind_up() -> void:
	_build(0, 0, 2)
	_bus.staff_mana_changed.emit(0, 0, 0.0, 100.0)
	_hud.step_staffs()
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	check(row.is_short(0) and row.is_short(1), "no mana: both casts are short")
	_bus.staff_mana_changed.emit(0, 0, 100.0, 100.0)
	_hud.step_staffs()
	check(not row.is_short(0), "with mana they are not")


func test_a_fizzle_flashes_the_glyph() -> void:
	_build(0, 0, 2)
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	_spells.cast_staff(_caster(0), 0, Vector2.ZERO, Vector2.RIGHT, 0.0)
	check(row.is_fizzling(), "a press its mana pays nothing for flashes the row")
	for frame in RowScript.RIM_FRAMES + 1:
		_tick(1)
	check(not row.is_fizzling(), "for a few frames")


func test_a_scrolled_strip_still_marks_its_next_cast_and_slides_its_arrows_in() -> void:
	_build(0, 0, CARDS)
	await process_frame
	# The row is stepped by hand here, not by the HUD's frame (which reads the real cursor).
	_hud.set_process(false)
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	check_equal(row.arrow_in(1), RowScript.ARROW_FRAMES, "a long staff starts with its right arrow in")
	check_equal(row.arrow_in(-1), 0, "and no left arrow")
	var next: int = CARDS / 2
	row.set_timing(next, 0.0)
	check_equal(row.arrow_in(-1), 1, "the left arrow starts to slide in, not all at once")
	for _frame in 60:
		row.set_timing(next, 0.0)
	check_equal(row.arrow_in(-1), RowScript.ARROW_FRAMES, "and is in after a few frames")
	await process_frame
	await process_frame
	check(row.scroll() > 0, "scrolled")
	check_equal(row.drawn_outline(), next, "the cast in the middle has the gold frame while scrolled")


# --- The tile's pips and the strip (HUD redesign H3) --------------------------------------------

func test_a_pip_a_cast_the_next_one_gold_and_taller() -> void:
	var row: RowScript = _hand_row()
	await _show(row, 1, 0.0)
	check_equal(row.pips(), Vector2i(0, 3), "three casts, three pips")
	check_equal(row.face_card(), 1, "the tile shows the next cast's card large")
	await _show(row, 2, 0.0)
	check_equal(row.face_card(), 2, "and the next one's after a cast")
	check(RowScript.NEXT_PIP > RowScript.PIP, "the next pip is taller: told by its shape as well as gold")


func test_a_long_cycle_shows_a_window_of_pips_round_its_next_cast() -> void:
	_build(0, 0, CARDS)
	await process_frame
	_hud.set_process(false)
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	row.set_timing(CARDS - 1, 0.0)
	var window: Vector2i = row.pips()
	check(window.y < CARDS and window.y > 3, "as many pips as the tile has room for: %s" % window)
	check(CARDS - 1 >= window.x and CARDS - 1 < window.x + window.y, "the next cast's pip among them: %s" % window)


## The strip draws on the panel's live layer through a `ClipPen` cut to the part of its lane it has
## room: a rect half out is cut at the room's edge, one all out draws nothing, and an icon half out
## shows its half by its source region, so a scrolled sequence never spills past the strip; and at the
## pen's alpha (a sequence cross-fading).
func test_the_clip_pen_cuts_to_its_room() -> void:
	var pen := ClipPenScript.new()
	var out := Recorder.new()
	pen.begin(out, Vector2(10.0, 20.0), Rect2(0.0, 0.0, 6.0, 4.0))
	pen.draw_rect(Rect2(4.0, 1.0, 4.0, 2.0), Color.RED)
	pen.draw_rect(Rect2(7.0, 0.0, 2.0, 2.0), Color.RED)
	check_equal(out.rects, [Rect2(14.0, 21.0, 2.0, 2.0)], "cut at the room's edge and moved to its place; one all out draws nothing")
	var icon := PlaceholderTexture2D.new()
	icon.size = Vector2(16.0, 16.0)
	pen.draw_texture_rect(icon, Rect2(4.0, 0.0, 4.0, 4.0), false, Color.WHITE)
	check_equal(out.sources, [Rect2(0.0, 0.0, 8.0, 16.0)], "an icon half out draws its left half")
	check_equal(out.rects[1], Rect2(14.0, 20.0, 2.0, 4.0), "where its half lands")
	var faded := Recorder.new()
	pen.begin(faded, Vector2.ZERO, Rect2(0.0, 0.0, 10.0, 10.0), 0.25)
	pen.draw_rect(Rect2(0.0, 0.0, 2.0, 2.0), Color(1.0, 0.0, 0.0, 0.8))
	check(is_equal_approx(faded.colors[0].a, 0.2), "drawn at the pen's alpha: %s" % faded.colors[0])


## Records the rects and source regions drawn on it (ClipPen's target).
class Recorder:
	var rects: Array[Rect2] = []
	var sources: Array[Rect2] = []
	var colors: Array[Color] = []

	func draw_rect(rect: Rect2, color: Color) -> void:
		rects.append(rect)
		colors.append(color)

	func draw_texture_rect_region(_texture: Texture2D, rect: Rect2, source: Rect2, _modulate: Color) -> void:
		rects.append(rect)
		sources.append(source)


# --- The strip of casts, a tab to the staff cast last (the owner, 2026-12-07) --------------------

## "It should be linked (like an open tab) to the staff that is casting. And it should simply show the
## last cast staff's list of casts": before any cast the first staff with cards; a cast moves the tab to
## its staff, the neck sliding by whole pixels over frames and the sequences cross-fading (Smooth), and
## it stays there until another staff casts.
func test_the_strip_shows_the_staff_cast_last_and_its_tab_slides_there() -> void:
	for staff in 4:
		_build(0, staff, 2 + staff)
	await process_frame
	var panel: PanelScript = _hud.get_panel(0)
	var strip: StripScript = panel.cast_strip()
	_hud.step_staffs()
	check_equal(strip.shown(), 0, "before any cast: the first staff with cards")
	var home: Vector2 = strip.neck()
	check_equal(home.y, panel.staff_row(0).tile_rect().size.x, "the neck as wide as its tile")
	_cast(0, 2)
	check_equal(strip.shown(), 2, "a cast on staff 3: the strip shows its casts")
	var goal: float = panel.staff_row(2).position.x
	var frames: int = 0
	var last: Vector2 = strip.neck()
	check(last.x < goal, "the neck is not there in one jump: %s of %s" % [last.x, goal])
	while not is_equal_approx(strip.neck().x, goal) and frames < 30:
		_tick(1)
		check(strip.neck().x > last.x and strip.neck().x == roundf(strip.neck().x), "it slides on by whole pixels")
		last = strip.neck()
		frames += 1
	check(frames >= 3, "over at least three frames (%d)" % frames)
	check_equal(strip.neck().x, goal, "under staff 3's tile")
	check_equal(strip.fading(), -1, "and the cross-fade is over")
	_wait_ready(0, 2)
	_tick(10)
	check_equal(strip.shown(), 2, "it keeps showing the staff cast last")


## The sequences cross-fade: a frame after the switch the old one still shows, fading out.
func test_the_sequences_cross_fade() -> void:
	for staff in 2:
		_build(0, staff, 3)
	await process_frame
	var strip: StripScript = _hud.get_panel(0).cast_strip()
	_hud.step_staffs()
	_cast(0, 1)
	_tick(1)
	check_equal(strip.fading(), 0, "staff 1's casts fade out as staff 2's come in")
	for i in StripScript.FADE_FRAMES:
		_tick(1)
	check_equal(strip.fading(), -1, "then only staff 2's show")


## The strip is as wide as the tiles' row, and each staff's sequence is laid out on it: a short one
## does not scroll, a long one does (only when it truly overflows).
func test_the_strip_fills_the_room_under_the_tiles() -> void:
	_build(0, 0, 3)
	_build(0, 1, CARDS)
	await process_frame
	var panel: PanelScript = _hud.get_panel(0)
	var strip: StripScript = panel.cast_strip()
	var tiles: Control = panel.find_child("Staffs", true, false)
	check_equal(strip.size.x, tiles.size.x, "as wide as the tiles' row")
	check(strip.position.y >= tiles.position.y + tiles.size.y, "under the tiles")
	check_equal(panel.staff_row(0).strip_width, strip.room_width(), "each sequence laid out on it")
	check(not panel.staff_row(0).hides_right(), "a short sequence never scrolls")
	check(panel.staff_row(1).hides_right(), "a long one does")
	check_equal(RowScript.STRIP_ICON, RowScript.ICON, "its cards as large as the tile's")


## Emptying the staff shown moves the strip to a staff that has cards.
func test_emptying_the_shown_staff_moves_the_strip() -> void:
	_build(0, 0, 2)
	_build(0, 3, 2)
	var strip: StripScript = _hud.get_panel(0).cast_strip()
	check_equal(strip.shown(), 0, "the first staff with cards")
	_build(0, 0, 0)
	check_equal(strip.shown(), 3, "emptied: the next staff with cards")


## A copied spell (a staff whose sigil copies a foe's; the owner, 2026-12-24) never jumps: the last one
## fades out, the new plan is taken and fades in, its delay running on through it, and the tile rests after.
func test_a_copied_spell_fades_in_as_the_last_fades_out() -> void:
	_build(0, 0, 3)
	_cast(0, 0)
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	for i in RowScript.LOOK_FRAMES:
		_hud.step_staffs()
	var delay: float = row.cooldown_fill()
	check(delay > 0.0, "its delay runs")
	_copy(0, 0, [FakeCards.id(5)])
	check_equal(row.card_count(), 3, "the last spell still shows as the next comes")
	var last: float = row.look_share()
	var lows: int = 0
	for i in RowScript.LOOK_FRAMES * 2:
		_hud.step_staffs()
		var share: float = row.look_share()
		check(is_equal_approx(absf(share - last), 1.0 / RowScript.LOOK_FRAMES), "frame %d: a stage at a time (%s to %s)" % [i, last, share])
		if row.card_count() == 1 and share == 0.0:
			lows += 1
		last = share
	check_equal(lows, 1, "the new spell is taken where the last one has faded out")
	check_equal(row.look_share(), 1.0, "and is there whole")
	check_equal(row.cooldown_fill(), delay, "the delay runs on through it, no new one started")
	_wait_ready(0, 0)
	_tick(RowScript.RIM_FRAMES + 2)
	var rests: int = row.rests
	_copy(0, 0, [FakeCards.id(5)])
	_hud.step_staffs()
	check_equal(row.look_share(), 1.0, "the same spell told again does not fade")
	_tick(3)
	check(row.rests > rests, "and the tile rests")


func test_a_copied_spell_changed_in_its_fade_shows_only_the_newest() -> void:
	_copy(0, 0, [])
	var row: RowScript = _hud.get_panel(0).staff_row(0)
	check(not row.has_cards(), "no spell yet: a quiet tile")
	_copy(0, 0, [FakeCards.id(1)])
	_hud.step_staffs()
	_copy(0, 0, [FakeCards.id(2), FakeCards.id(3)])
	for i in RowScript.LOOK_FRAMES * 2 + 1:
		_hud.step_staffs()
		check(row.card_count() != 1, "frame %d: the spell passed over never shows" % i)
	check_equal(row.card_count(), 2, "the newest is held")
	_build(0, 0, 4)
	for i in RowScript.LOOK_FRAMES * 2:
		_hud.step_staffs()
	check_equal(row.card_count(), 4, "its own cards again, once the sigil is off")
	check_equal(row.look_share(), 1.0, "whole")


## The strip follows a plan that waited for its fade: the only staff with cards is shown once it has them,
## and one left without any is not.
func test_the_strip_follows_a_copied_spell() -> void:
	_copy(0, 0, [])
	var strip: StripScript = _hud.get_panel(0).cast_strip()
	_copy(0, 0, [FakeCards.id(1)])
	for i in RowScript.LOOK_FRAMES * 2:
		_hud.step_staffs()
	check_equal(strip.shown(), 0, "the one staff with cards, with no cast yet")
	_build(0, 2, 3)
	_build(0, 0, 0)
	for i in RowScript.LOOK_FRAMES * 2:
		_hud.step_staffs()
	check_equal(strip.shown(), 2, "the sigil off a staff of no cards: the next staff with cards")


## Announce `player`'s staff `staff` as holding a copied spell of `cards`, as the player's caster does.
func _copy(player: int, staff: int, cards: Array[StringName]) -> void:
	var plan: Dictionary = _spells.staff_view(cards, _staff, PackedInt32Array(), [], cards.size())
	plan["copied"] = true
	_bus.staff_changed.emit(player, staff, plan)


## While its body is a sheep (`staffs_shut`) every tile is shut, by the time left of all of it; then as before.
func test_the_tiles_are_shut_while_the_body_is_a_sheep() -> void:
	_build(0, 0, 3)
	_build(0, 1, 2)
	await process_frame
	var rows: Array[RowScript] = [_hud.get_panel(0).staff_row(0), _hud.get_panel(0).staff_row(1)]
	_bus.staffs_shut.emit(0, 5.0, 5.0)
	_hud.step_staffs()
	for row in rows:
		check_equal(row.cooldown_fill(), 1.0, "shut all over")
		check(not row.is_winding() and not row.is_recharging(), "and neither winding up nor recharging")
	_bus.staffs_shut.emit(0, 2.0, 5.0)
	_hud.step_staffs()
	for row in rows:
		check(absf(row.cooldown_fill() - 0.4) < 0.001, "two of five seconds left")
	_bus.staffs_shut.emit(0, 0.0, 0.0)
	_hud.step_staffs()
	for row in rows:
		check_equal(row.cooldown_fill(), 0.0, "open again")

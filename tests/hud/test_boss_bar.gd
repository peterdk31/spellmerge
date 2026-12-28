extends "res://tests/support/suite.gd"
## The boss bar and the entrance banner (boss plan OB16, hud/panels/boss/): both show only what the
## bus says (`boss_shown`, `boss_health_changed`, `boss_hidden`). The bar, at the top middle for
## everyone while a boss is in play, shows its name, its health and a notch at each phase's mark (dim
## once passed), the first boss shown while there are two, and nothing once it is hidden or the run
## ends; it fits between the top corner panels. The banner shows its name and lore over play for a
## few seconds, fading in and out, stopping nothing. The bodies that send it are tested in
## tests/gameplay/actor/test_boss_presence.gd.
const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const BossBarScript := preload("res://hud/panels/boss/boss_bar.gd")
const BossBannerScript := preload("res://hud/panels/boss/boss_banner.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
## Loaded when needed, not preloaded: the scene is also the "Hud" autoload (see test_panels.gd).
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_no_save.cfg"
const MARKS: PackedFloat32Array = [0.6, 0.25]

var hud: HudScript
var bus: EventsScript


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	var focus: UIFocusScript = own(UIFocusScript.new()) as UIFocusScript
	hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	hud.events = bus
	hud.settings = SettingsFile.new(NO_SAVE)
	hud.ui_focus = focus
	root.add_child(hud)


func after_each() -> void:
	hud.free()


func test_nothing_shows_with_no_boss() -> void:
	check(not hud.get_boss_bar().visible, "no bar")
	check(not hud.get_boss_banner().visible, "no banner")


func test_the_banner_keeps_off_the_boss() -> void:
	var banner: BossBannerScript = hud.get_boss_banner()
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bus.boss_drawn.emit(7, Rect2(0.45, 0.05, 0.2, 0.4))
	banner.step(0.05)
	check(banner.is_low(), "a boss in the upper middle: its words stand low")
	for i in 30:
		banner.step(1.0 / 60.0)
	check_equal(banner.modulate.a, 1.0, "read there")
	check(absf(banner.position.y - banner.get_parent_area_size().y * BossBannerScript.DROP_LOW) < 1.0, "its place is truly the lower one (%s)" % banner.position)
	bus.boss_drawn.emit(7, Rect2(0.45, 0.6, 0.2, 0.3))
	var low: bool = banner.is_low()
	for i in 30:
		var seen: float = banner.modulate.a
		banner.step(1.0 / 60.0)
		check(absf(banner.modulate.a - seen) < 0.2, "it fades over")
		if banner.is_low() != low:
			check(seen < 0.01, "it goes to its other place unseen")
			low = banner.is_low()
	check(not low and banner.modulate.a == 1.0, "a boss below: they stand high")
	bus.boss_drawn.emit(7, Rect2(0.0, 0.0, 1.0, 1.0))
	banner.step(1.0 / 60.0)
	check(not banner.is_low() and banner.modulate.a == 1.0, "a boss over both: they stay")


func test_a_boss_shown_fills_the_bar_and_its_health_follows() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bus.boss_health_changed.emit(7, 400.0, 400.0)
	check(bar.visible, "the bar shows")
	check_equal(bar.shown_boss(), 7, "of this boss")
	check_equal(bar.shown_name(), "The Test Boss", "its name")
	check_equal(bar.shown_marks(), MARKS, "a mark at each phase")
	check_equal(bar.shown_share(), 1.0, "full")
	bus.boss_health_changed.emit(7, 100.0, 400.0)
	check_equal(bar.shown_share(), 0.25, "a quarter")
	bus.boss_health_changed.emit(3, 1.0, 400.0)
	check_equal(bar.shown_share(), 0.25, "another actor's health is not its")
	bar.step(1.0)
	bus.boss_hidden.emit(7)
	check_equal(bar.shown_boss(), -1, "none")
	check(bar.visible, "its bar fades out, never popping")
	bar.step(BossBarScript.FADE_OUT * 0.5)
	check(bar.visible and bar.size.y > 0.0, "half gone, the panel shrinking")
	bar.step(BossBarScript.FADE_OUT)
	check(not bar.visible, "then gone")


## The stagger line under the health (gameplay/combat/README.md, "Stagger"): the shown boss's meter
## as `stagger_changed` tells it, eased over frames to the share and its notch (docs/STYLE.md,
## "Smooth"); another actor's meter is not its.
func test_the_stagger_line_eases_to_the_boss_s_meter() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bus.boss_health_changed.emit(7, 400.0, 400.0)
	check_equal(bar.shown_stagger(), Vector2(0.0, 1.0), "an empty meter")
	bus.stagger_changed.emit(7, 0.5, 0.8, false)
	bus.stagger_changed.emit(3, 1.0, 1.0, false)
	bar.step(1.0 / 60.0)
	var first: Vector2 = bar.shown_stagger()
	check(first.x > 0.0 and first.x < 0.5, "it eases toward half, not in one frame: %s" % first)
	for i in 60:
		bar.step(1.0 / 60.0)
	check_equal(bar.shown_stagger(), Vector2(0.5, 0.8), "then shows the meter and its notch")
	bus.boss_hidden.emit(7)
	bar.step(1.0 / 60.0)
	check(bar.shown_stagger().x < 0.5, "a boss gone takes its meter with it")


## The owner, 2026-12-09: "When multiple enemies with health bars are in the same arena, multiple
## health bars should show." A bar for each, stacked in their order; a foe that shows a bar
## (`bar_shown`) has one too, with no label; each comes in and goes smoothly, the panel growing and
## shrinking with them; past MOST_ROWS the rest fold into thin bars.
func test_every_body_with_a_bar_has_its_own_stacked() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	bus.boss_shown.emit(4, "The Heap", "", PackedFloat32Array([0.5]), false)
	bus.boss_health_changed.emit(4, 100.0, 100.0)
	for i in 30:
		bar.step(1.0 / 60.0)
	var one: float = bar.size.y
	check(one > 0.0, "one bar")
	bus.bar_shown.emit(5, "Pile", PackedFloat32Array())
	bus.bar_shown.emit(6, "Pile", PackedFloat32Array())
	bus.boss_health_changed.emit(5, 30.0, 60.0)
	check_equal(bar.shown_bosses(), PackedInt32Array([4, 5, 6]), "three bars, in the order shown")
	check_equal(bar.name_of(5), "Pile", "each with its name")
	check(is_equal_approx(bar.share_of(5), 0.5), "and its own health")
	check_equal(bar.shown_amount(5), 0.0, "coming in from nothing")
	bar.step(BossBarScript.FADE_IN * 0.5)
	var middle: float = bar.size.y
	check(middle > one and bar.shown_amount(5) > 0.0 and bar.shown_amount(5) < 1.0, "growing, not popping: %s" % middle)
	bar.step(BossBarScript.FADE_IN)
	check(bar.size.y > middle, "all in: the panel three rows tall")
	check(not hud.get_boss_banner().is_showing() or hud.get_boss_banner().shown_name() == "The Heap", "no banner for a foe's bar")
	bus.boss_hidden.emit(4)
	check_equal(bar.shown_bosses(), PackedInt32Array([5, 6]), "the first goes")
	check_equal(bar.shown_name(), "Pile", "the next is first")
	var before: float = bar.size.y
	bar.step(BossBarScript.FADE_OUT * 0.5)
	check(bar.size.y < before and bar.size.y > 0.0, "shrinking as it fades")
	bar.step(BossBarScript.FADE_OUT)
	for id in range(10, 14):
		bus.bar_shown.emit(id, "More", PackedFloat32Array())
	for i in 60:
		bar.step(1.0 / 60.0)
	check_equal(bar.shown_bosses().size(), 6, "six bars told")
	check_equal(bar.whole_rows(), BossBarScript.MOST_ROWS, "four drawn whole, the rest folded")
	check(bar.size.y < 360.0 * 0.5, "the panel stays short: %s" % bar.size.y)


## Smooth (docs/STYLE.md): with folded bars, a whole one going lets the next unfold over frames, the
## panel never jumping; a bar shown again while it fades comes back from where it was.
func test_folding_and_unfolding_never_pops() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	for id in range(1, 7):
		bus.bar_shown.emit(id, "Foe %d" % id, PackedFloat32Array())
	for i in 60:
		bar.step(1.0 / 60.0)
	check_equal(bar.whole_rows(), BossBarScript.MOST_ROWS, "four whole, two folded")
	bus.boss_hidden.emit(1)
	var last: float = bar.size.y
	var most_jump: float = 0.0
	for i in 90:
		bar.step(1.0 / 60.0)
		most_jump = maxf(most_jump, absf(bar.size.y - last))
		last = bar.size.y
	check(most_jump <= 3.0, "the panel moves a few pixels a frame at most: %s" % most_jump)
	check_equal(bar.whole_rows(), BossBarScript.MOST_ROWS, "the fifth unfolded into the place left")
	bus.boss_hidden.emit(2)
	bar.step(BossBarScript.FADE_OUT * 0.5)
	var going: float = bar.shown_amount(2)
	check(going > 0.0 and going < 1.0, "half gone")
	bus.bar_shown.emit(2, "Foe 2", PackedFloat32Array())
	check(is_equal_approx(bar.shown_amount(2), going), "shown again, it comes back from where it was, never popping")
	check(bar.shown_bosses().has(2), "and stays")


func test_with_two_bosses_the_first_shows_until_it_goes() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	bus.boss_shown.emit(4, "First", "", PackedFloat32Array(), false)
	bus.boss_health_changed.emit(4, 50.0, 100.0)
	bus.boss_shown.emit(9, "Second", "", PackedFloat32Array([0.5]), false)
	bus.boss_health_changed.emit(9, 30.0, 40.0)
	check_equal(bar.shown_name(), "First", "the first shown")
	check_equal(bar.shown_share(), 0.5, "with its own health")
	bus.boss_hidden.emit(4)
	check_equal(bar.shown_name(), "Second", "then the next")
	check_equal(bar.shown_share(), 0.75, "with the health told of it meanwhile")
	check_equal(bar.shown_marks(), PackedFloat32Array([0.5]), "and its marks")


func test_a_run_ending_or_starting_clears_both() -> void:
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bus.run_ended.emit(false)
	check(not hud.get_boss_bar().visible, "no bar after the run")
	check(not hud.get_boss_banner().visible, "no banner after the run")
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bus.run_started.emit(1)
	check(not hud.get_boss_bar().visible, "none as a run starts")


func test_the_banner_shows_its_name_and_lore_and_fades() -> void:
	var banner: BossBannerScript = hud.get_boss_banner()
	bus.boss_shown.emit(7, "The Test Boss", "It was made for this test.", MARKS, false)
	check(banner.visible and banner.is_showing(), "the banner shows")
	check_equal(banner.shown_name(), "The Test Boss", "its name")
	check_equal(banner.shown_lore(), "It was made for this test.", "its lore line")
	check_equal(banner.modulate.a, 0.0, "fading in from nothing")
	banner.step(BossBannerScript.FADE_IN)
	check_equal(banner.modulate.a, 1.0, "then full")
	banner.step(BossBannerScript.HOLD + BossBannerScript.FADE_OUT * 0.5)
	check(banner.modulate.a < 1.0 and banner.visible, "fading out after its hold")
	banner.step(BossBannerScript.FADE_OUT)
	check(not banner.visible and not banner.is_showing(), "then gone")
	check(hud.get_boss_bar().visible, "the bar stays")
	check_equal(banner.mouse_filter, Control.MOUSE_FILTER_IGNORE, "it takes no input")


## Its words never lie over its boss's first blow: they go as it winds up.
func test_the_banner_gives_way_to_its_boss_s_first_attack() -> void:
	var banner: BossBannerScript = hud.get_boss_banner()
	var winds: Callable = func(caster: int) -> void:
		bus.cast_winding.emit(caster, 0, &"bolt", Vector2.ZERO, Vector2.RIGHT, 0.5, Color.WHITE, 0, 0, &"", [] as Array[StringName], PackedFloat32Array())
	bus.boss_shown.emit(7, "The Test Boss", "It was made for this test.", MARKS, false)
	banner.step(1.0)
	winds.call(8)
	banner.step(0.1)
	check_equal(banner.modulate.a, 1.0, "another's cast is not its business")
	winds.call(7)
	banner.step(BossBannerScript.GIVES_WAY * 0.5)
	check(banner.modulate.a > 0.3 and banner.modulate.a < 0.7, "it fades, no jump: %f" % banner.modulate.a)
	banner.step(BossBannerScript.GIVES_WAY)
	check(not banner.is_showing(), "gone before the blow")
	bus.boss_shown.emit(7, "The Test Boss", "", MARKS, false)
	banner.step(1.0)
	check_equal(banner.modulate.a, 1.0, "the next one shows whole")
	bus.boss_shown.emit(9, "Its Twin", "", MARKS, false)
	banner.step(1.0)
	winds.call(7)
	banner.step(BossBannerScript.GIVES_WAY)
	check(not banner.is_showing(), "nor over the blow of one told of just before")


func test_the_banner_spans_the_view_in_its_upper_middle() -> void:
	var banner: BossBannerScript = hud.get_boss_banner()
	bus.boss_shown.emit(7, "The Test Boss", "It was made for this test.", MARKS, false)
	await process_frame
	var view: Vector2 = banner.get_parent_area_size()
	check_equal(banner.size.x, view.x, "as wide as the view, so its lines are centred and never squeezed")
	check(is_equal_approx(banner.position.y, view.y * BossBannerScript.DROP), "its top in the upper middle, got %s" % banner.position.y)
	check(banner.size.y < view.y * 0.3, "a band, got %s" % banner.size.y)


func test_a_boss_with_no_lore_shows_its_name_alone() -> void:
	var banner: BossBannerScript = hud.get_boss_banner()
	bus.boss_shown.emit(7, "Nameless", "", PackedFloat32Array(), false)
	check_equal(banner.shown_name(), "Nameless", "its name")
	check(not (banner.get_node("Lore") as Label).visible, "no empty lore line")


func test_a_notch_dims_once_its_mark_is_passed() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	bus.boss_shown.emit(7, "The Test Boss", "", MARKS, false)
	bus.boss_health_changed.emit(7, 100.0, 100.0)
	check(not bar.is_passed(0.6) and not bar.is_passed(0.25), "full: both marks ahead")
	bus.boss_health_changed.emit(7, 60.0, 100.0)
	check(bar.is_passed(0.6) and not bar.is_passed(0.25), "at the first mark: it is passed, the second not")


func test_the_bar_fits_between_the_top_corner_panels_and_over_the_pad_line() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	for player in 4:
		bus.player_joined.emit(player)
	bus.room_entered.emit(&"arena_01", 0)
	bus.boss_shown.emit(7, "The Test Boss", "", MARKS, false)
	await process_frame
	await process_frame
	check_equal(bar.anchor_left, 0.5, "anchored to the middle")
	var rect: Rect2 = bar.get_global_rect()
	for player in 2:
		var panel: Rect2 = hud.get_panel(player).get_global_rect()
		check(not rect.intersects(panel), "clear of corner panel %d: %s against %s" % [player + 1, rect, panel])
	var pad_top: float = HudScript.EDGE_MARGIN + HudScript.PAD_LINE_DROP
	check(rect.end.y + BossBarScript.MARK_OUT <= pad_top, "its notches end above the pad line, %s against %s" % [rect.end.y + BossBarScript.MARK_OUT, pad_top])
	check_equal(rect.position.y, 0.0, "it hangs from the screen's top edge (B \"Dock\")")
	check(bar.get_index() < (hud.get_node("Root/PauseMenu") as Node).get_index(), "under the pause menu")
	check(bar.mouse_filter == Control.MOUSE_FILTER_IGNORE, "it takes no input")


## B "Dock" (HUD redesign H3): the name at the sub-title size, its health in percent, and the health
## bar easing to a new share (Smooth) rather than jumping; the panel grows with Large text.
func test_the_docked_bar_says_its_percent_and_eases_its_health() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	bus.boss_shown.emit(7, "The Test Boss", "", MARKS, false)
	bus.boss_health_changed.emit(7, 100.0, 100.0)
	bar.step(1.0 / 60.0)
	check_equal(bar.shown_percent(), "100%", "full: 100%")
	check_equal(bar.drawn_share(), 1.0, "a boss shown is drawn where it stands")
	bus.boss_health_changed.emit(7, 62.0, 100.0)
	check_equal(bar.shown_percent(), "62%", "its share in percent")
	bar.step(1.0 / 60.0)
	check(bar.drawn_share() < 1.0 and bar.drawn_share() > 0.62, "the bar eases down, not in one jump: %s" % bar.drawn_share())
	for i in 60:
		bar.step(1.0 / 60.0)
	check_equal(bar.drawn_share(), 0.62, "and ends where it was told")
	var normal: Vector2 = bar.get_combined_minimum_size()
	UiText.apply(TextSize.LARGE)
	var large: Vector2 = bar.get_combined_minimum_size()
	UiText.apply(TextSize.NORMAL)
	check(large.y > normal.y and large.x == normal.x, "Large text: a taller words' row, the same width: %s, %s" % [normal, large])


## The phases are gaps in the bar (a shape, never colour alone): each mark breaks the bar's fill.
func test_each_phase_is_a_gap_in_the_bar() -> void:
	var pen := Pen.new()
	var marks := PackedFloat32Array([0.25, 0.5])
	HudArt.gapped_meter(pen, Rect2(0.0, 0.0, 100.0, 4.0), 1.0, Color.RED, Color.DARK_RED, marks)
	for mark in marks:
		check(pen.has(Rect2(roundf(100.0 * mark), 0.0, HudArt.METER_GAP, 4.0), HudArt.OUTLINE), "a gap at %s, the bar's whole height" % mark)


## A recorder of the rects drawn on it.
class Pen:
	var rects: Array[Rect2] = []
	var colors: Array[Color] = []

	func draw_rect(rect: Rect2, color: Color, _filled: bool = true, _width: float = -1.0) -> void:
		rects.append(rect)
		colors.append(color)

	func has(rect: Rect2, color: Color) -> bool:
		for i in rects.size():
			if rects[i].is_equal_approx(rect) and colors[i].is_equal_approx(color):
				return true
		return false


## Regression (review): the docked bar is taller than the old one; the online line slides just under it
## and the pad line under both, by whole pixels, never over the bar.
func test_the_online_and_pad_lines_slide_under_the_docked_bar() -> void:
	bus.boss_shown.emit(7, "The Test Boss", "", MARKS, false)
	await process_frame
	var bar: BossBarScript = hud.get_boss_bar()
	var online: Control = hud.get_node("Root/OnlineLine")
	var pad: Control = hud.get_pad_line()
	var last: float = online.position.y
	for frame in 60:
		hud.step_online_line()
		check(absf(online.position.y - last) <= 16.0, "the online line slides, never jumps")
		last = online.position.y
	check(online.position.y >= bar.size.y, "the online line under the bar: %s, %s" % [online.position.y, bar.size.y])
	check(pad.position.y >= online.position.y + online.size.y, "the pad line under both")


func test_a_boss_behind_the_bar_is_seen_through_it() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bar.step(1.0)
	bus.boss_drawn.emit(7, Rect2(0.4, 0.5, 0.2, 0.3))
	bar.step(1.0)
	check_equal(bar.clearness(), 0.0, "one down in the picture leaves it whole")
	bus.boss_drawn.emit(7, Rect2(0.4, 0.0, 0.2, 0.3))
	bar.step(BossBarScript.CLEARS * 0.5)
	check(bar.clearness() > 0.3 and bar.clearness() < 0.7, "one behind it: it fades, never in a jump (%.2f)" % bar.clearness())
	bar.step(1.0)
	check_equal(bar.clearness(), 1.0, "all it goes")
	var edge: float = (bar.position.y + bar.size.y + BossBarScript.CLEAR_OF * 0.5) / bar.get_parent_area_size().y
	bus.boss_drawn.emit(7, Rect2(0.4, edge, 0.2, 0.3))
	bar.step(1.0)
	check_equal(bar.clearness(), 1.0, "just under it, it does not flicker")
	bus.boss_drawn.emit(7, Rect2())
	bar.step(1.0)
	check_equal(bar.clearness(), 0.0, "gone from there, it is whole")
	bus.boss_drawn.emit(9, Rect2(0.4, 0.0, 0.2, 0.3))
	bar.step(1.0)
	check_equal(bar.clearness(), 0.0, "a body with no bar is not its")


func test_the_next_bar_comes_in_whole() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bus.boss_drawn.emit(7, Rect2(0.4, 0.0, 0.2, 0.3))
	bar.step(1.0)
	bus.boss_hidden.emit(7)
	bar.step(BossBarScript.FADE_OUT * 0.5)
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bar.step(1.0)
	check_equal(bar.clearness(), 0.0, "back before it was gone: not where it was")
	bus.boss_drawn.emit(7, Rect2(0.4, 0.0, 0.2, 0.3))
	bar.step(1.0)
	bus.boss_hidden.emit(7)
	bar.step(BossBarScript.FADE_OUT + 0.1)
	bar.step(0.0)
	bus.boss_shown.emit(8, "The Next", "A line.", MARKS, false)
	bar.step(0.01)
	check_equal(bar.clearness(), 0.0, "one that died behind it leaves nothing to the next")


## A boss's health that waits at a mark (`EnemyPhase.health_waits`): the bar cools down and warms again, never in one jump.
func test_a_health_that_waits_is_shown_eased() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bar.step(1.0)
	check_equal(bar.shown_wait(), 0.0, "it goes on: its own colours")
	for waits: bool in [true, false]:
		bus.boss_health_waits.emit(7, waits)
		for i in 60:
			var seen: float = bar.shown_wait()
			bar.step(1.0 / 60.0)
			check(absf(bar.shown_wait() - seen) < 0.1, "eased")
		check_equal(bar.shown_wait(), 1.0 if waits else 0.0, "waits: %s" % waits)
	bus.boss_health_waits.emit(8, true)
	bar.step(1.0)
	check_equal(bar.shown_wait(), 0.0, "another body's wait is not this one's")


## What a boss resists and is weak to (docs/milestones/resistances.md; the owner: "Only once you've found
## out"): no sign until a hit shows it, then it comes in smoothly; one it has no number for never.
func test_a_sign_comes_in_once_it_is_found_out() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	var known: Array[int] = [0]
	bar.signs_known = func(_foe: StringName) -> int: return known[0]
	bus.boss_shown.emit(7, "The Test Boss", "A line.", MARKS, false)
	bus.boss_elements_told.emit(7, &"test_boss", PackedFloat32Array([-0.25, 0.6, 0.0]))
	for i in 60:
		bar.step(1.0 / 60.0)
	check_equal(bar.signs_of(7), PackedFloat32Array([0.0, 0.0, 0.0]), "nothing before it is found")
	bus.boss_element_struck.emit(7, &"test_boss", &"frost")
	var last: float = 0.0
	for i in 60:
		bar.step(1.0 / 60.0)
		var now: float = bar.signs_of(7)[1]
		check(now >= last and now - last < 0.1, "it comes in smoothly")
		last = now
	check_equal(bar.signs_of(7), PackedFloat32Array([0.0, 1.0, 0.0]), "frost's stands, fire's is not found yet")
	bus.boss_element_struck.emit(7, &"test_boss", &"lightning")
	bar.step(1.0)
	check_equal(bar.signs_of(7)[2], 0.0, "an element it has no number for has no sign")
	bus.boss_hidden.emit(7)
	bar.step(1.0)
	bus.boss_shown.emit(8, "The Test Boss", "A line.", MARKS, false)
	bus.boss_elements_told.emit(8, &"test_boss", PackedFloat32Array([-0.25, 0.6, 0.0]))
	check_equal(bar.signs_of(8), PackedFloat32Array([0.0, 1.0, 0.0]), "back in this run, what was found stands there")
	bar.clear()
	known[0] = 1
	bus.boss_shown.emit(9, "The Test Boss", "A line.", MARKS, false)
	bus.boss_elements_told.emit(9, &"test_boss", PackedFloat32Array([-0.25, 0.6, 0.0]))
	check_equal(bar.signs_of(9), PackedFloat32Array([1.0, 0.0, 0.0]), "another run: what the save knows, from the start")


## Two bosses that fight together keep their own signs.
func test_a_pair_keeps_its_own_signs() -> void:
	var bar: BossBarScript = hud.get_boss_bar()
	for actor: int in [7, 8]:
		bus.boss_shown.emit(actor, "Half", "", MARKS, false)
		bus.boss_elements_told.emit(actor, StringName("half_%d" % actor), PackedFloat32Array([0.3, 0.0, 0.0]))
	bus.boss_element_struck.emit(8, &"half_8", &"fire")
	bar.step(1.0)
	check_equal([bar.signs_of(7)[0], bar.signs_of(8)[0]], [0.0, 1.0], "only the one that was hit")

extends "res://tests/support/suite.gd"
## The end panels (docs/milestones/run-loop.md, RL9, "The run's end"; hud/panels/end/end_panel.gd,
## hud/panels): the HUD keeps the run's summary (`run_summary_told`) and, once the hub stands and the
## departure's cover is gone, opens each joined player's panel (victory or defeat, the stats, the party's
## best in words); it unrolls over several frames (Smooth); that player's A (`take`, never Space's
## `accept`, which casts) or B closes it and no other player's, B opening nothing; anyone stepping on the teleporter closes every one; it opens no menu and takes no focus;
## a machine that never heard the summary shows none; going to the main menu forgets it.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const EndPanelScript := preload("res://hud/panels/end/end_panel.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.events = _bus
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	for seat in 2:
		_input.add_virtual_device(seat)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_end_panel_save.cfg")
	root.add_child(_hud)
	own(_hud)
	for seat in 2:
		_bus.player_joined.emit(seat)
	_bus.room_entered.emit(&"test_room", 0)


func _tap(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)


func _rows(victory: bool) -> Array[Dictionary]:
	var tally := RunTally.new()
	tally.begin(5, &"crypt", &"stone", 0)
	tally.add(0, RunTally.Stat.FOES, 9.0)
	tally.add(1, RunTally.Stat.FOES, 4.0)
	tally.add(1, RunTally.Stat.DEALT, 310.0)
	tally.add(0, RunTally.Stat.DEALT, 120.0)
	tally.finish(victory, 60 * 95)
	return tally.rows()


## The run ends and the party is back in the hub, as the events say it: the summary under the loading
## screen, the hub standing, the screen gone.
func _back_in_hub(victory: bool) -> void:
	_bus.run_departure_changed.emit(true)
	_bus.run_ended.emit(victory)
	_bus.run_summary_told.emit(_rows(victory))
	_bus.hub_changed.emit(true)
	_bus.room_entered.emit(&"hub", 0)
	_hud.step_ends()
	check(not _hud.get_end_panel(0).visible, "no panel while the departure's cover is over the hub")
	_bus.run_departure_changed.emit(false)


func _settle(panel: EndPanelScript, most: int = 30) -> int:
	var frames: int = 0
	while panel.is_moving() and frames < most:
		_hud.step_ends()
		frames += 1
	return frames


func test_back_in_the_hub_each_player_s_panel_unrolls() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	var panel: EndPanelScript = _hud.get_end_panel(0)
	check(panel.is_open() and _hud.get_end_panel(1).is_open(), "each joined player's panel opens")
	check(not _hud.get_end_panel(2).is_open(), "none for a seat not in the game")
	check(panel.size.y > 0.0 and panel.is_moving(), "it unrolls, a step a frame")
	check(_settle(panel) >= 3, "over at least 3 frames (Smooth)")
	check_equal(panel.title_text(), "VICTORY", "it says the run was won")
	check_equal(panel.line_words(&"foes"), PackedStringArray(["Enemies killed", "9", "best: you"]), "seat 0's foes, the party's best")
	check_equal(panel.line_words(&"dealt"), PackedStringArray(["Damage dealt", "120", "best 310 P2"]), "seat 0's damage, the best and whose")
	check_equal(_hud.get_end_panel(1).line_words(&"dealt")[2], "best: you", "seat 1 holds the best damage dealt")
	check(not _focus.is_open(0), "it takes no focus")
	check(Rect2(Vector2.ZERO, (_hud.get_node("Root") as Control).size).encloses(Rect2(panel.position, panel.size)), "it lies inside the view")


func test_it_names_the_run_played() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	check_equal(_hud.get_end_panel(0).time_words(), "The Crypt · Time 1:35", "the run by its name, and its time")
	var alone := own(EndPanelScript.new()) as EndPanelScript
	root.add_child(alone)
	alone.open_panel(_rows(true)[0])
	check_equal(alone.time_words(), "Time 1:35", "a row with no name: its time alone")


func test_a_defeat_says_so() -> void:
	_back_in_hub(false)
	_hud.step_ends()
	check_equal(_hud.get_end_panel(1).title_text(), "DEFEAT", "it says the run was lost")


func test_that_player_s_a_closes_it_and_no_other_s() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	_settle(_hud.get_end_panel(0))
	_tap(1, &"take")
	_hud.poll()
	check(_hud.get_end_panel(0).is_open(), "seat 1's A leaves seat 0's panel")
	check(not _hud.get_end_panel(1).is_open(), "and closes its own")
	_tap(0, &"take")
	_hud.poll()
	check(not _hud.get_end_panel(0).is_open(), "seat 0's A closes seat 0's")
	var frames: int = _settle(_hud.get_end_panel(0))
	check(frames >= 3, "it rolls up over at least 3 frames")
	check(not _hud.get_end_panel(0).visible, "and is gone")


## The review's case: back in the hub, A at an Armory stand both closes the panel and picks the build.
func test_a_with_the_panel_up_still_does_what_a_does_there() -> void:
	var picks: Array = []
	_bus.starter_pick_requested.connect(func(seat: int, build: StringName) -> void: picks.append([seat, build]))
	_back_in_hub(true)
	_hud.step_ends()
	_bus.armory_near_changed.emit(0, &"warden", Vector2(40, 30))
	_hud.step_hints(1.0 / 60.0)
	_tap(0, &"take")
	_tap(0, &"accept")
	_hud.poll()
	check(not _hud.get_end_panel(0).is_open(), "A closed the panel")
	check_equal(picks, [[0, &"warden"]], "and took the Armory's build all the same")


func test_a_seat_another_machine_plays_gets_no_panel_here() -> void:
	_bus.online_changed.emit(EventsScript.ONLINE_PLAYING, "", &"", {})
	_back_in_hub(true)
	_hud.step_ends()
	check(not _hud.get_end_panel(0).is_open() and not _hud.get_end_panel(1).is_open(), "virtual seats played online have their panels on their own machines")


func test_stepping_on_the_teleporter_closes_every_panel() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	_bus.start_stone_changed.emit(1, 2, false)
	check(not _hud.get_end_panel(0).is_open() and not _hud.get_end_panel(1).is_open(), "anyone on the stone closes every panel")


func test_a_panel_stops_nothing() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	check(not _input.is_captured(0) and not _focus.is_open(0), "it holds no input: the player walks and casts under it")
	_tap(0, &"pause")
	_hud.poll()
	check(_hud.get_pause_menu().is_open(), "Start opens the pause menu as ever")
	check(not _hud.get_end_panel(0).is_open(), "and the panel rolls up under it (the pad routing pass, 2026-12-16)")


func test_a_machine_that_never_heard_the_summary_shows_none() -> void:
	_bus.hub_changed.emit(true)
	_bus.room_entered.emit(&"hub", 0)
	_hud.step_ends()
	for seat in 4:
		check(not _hud.get_end_panel(seat).is_open(), "no panel for seat %d" % seat)


func test_the_main_menu_forgets_the_summary() -> void:
	_bus.run_summary_told.emit(_rows(true))
	_bus.main_menu_requested.emit(0)
	_bus.hub_changed.emit(true)
	_hud.step_ends()
	check(not _hud.get_end_panel(0).is_open(), "after the main menu, no panel")


func test_the_summary_opens_once() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	_hud.close_ends()
	_bus.hub_changed.emit(false)
	_bus.hub_changed.emit(true)
	_hud.step_ends()
	check(not _hud.get_end_panel(0).is_open(), "a later hub shows the summary no more")


## The flat look (HUD redesign H5a): measured from the Text size, so Large lays it out
## taller (and wider where its words want it), its height stepping there; nothing of it outside the view.
func test_it_follows_the_text_size() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	var panel: EndPanelScript = _hud.get_end_panel(0)
	_settle(panel)
	var normal: Vector2 = panel.size
	UiText.apply(TextSize.LARGE)
	panel.notification(Control.NOTIFICATION_THEME_CHANGED)
	var frames: int = _settle(panel)
	var large: Vector2 = panel.size
	var inside: bool = Rect2(Vector2.ZERO, (_hud.get_node("Root") as Control).size).encloses(Rect2(panel.position, panel.size))
	UiText.apply(TextSize.NORMAL)
	panel.notification(Control.NOTIFICATION_THEME_CHANGED)
	_settle(panel)
	check(large.x >= normal.x and large.y > normal.y, "taller at Large: %s to %s" % [normal, large])
	check(frames >= 1, "its height steps there, a step a frame (%d)" % frames)
	check(inside, "inside the view at Large")
	check_equal(panel.size, normal, "back at Normal")


## The meta line (meta progression MP5, MP5b): the Runedust taken and a deed done in the run
## (`meta_told`, before the summary) are one more gold line under the stats, the panel that much
## taller; a run that did nothing for the save shows no line and the panel as before.
func test_a_deed_done_is_a_line_under_the_stats() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	var plain: EndPanelScript = _hud.get_end_panel(0)
	_settle(plain)
	var plain_height: float = plain.size.y
	check_equal(plain.meta_words(), "", "a run that did nothing for the save: no meta line")
	_hud.close_ends()
	_settle(plain)
	_bus.run_departure_changed.emit(true)
	_bus.meta_told.emit(25, [&"old_broom_downed"] as Array[StringName], [] as Array[StringName], 30)
	_bus.run_summary_told.emit(_rows(true))
	_bus.run_departure_changed.emit(false)
	_hud.step_ends()
	var panel: EndPanelScript = _hud.get_end_panel(0)
	_settle(panel)
	check_equal(panel.meta_words(), "Runedust +25 · Heartwood +30 · Deed done: Beat the Old Broom", "the Runedust taken, the Heartwood left, then the deed by its name")
	check(panel.size.y > plain_height, "one line taller (%s, was %s)" % [panel.size.y, plain_height])
	check_equal(_hud.get_end_panel(1).meta_words(), "Runedust +25 · Heartwood +30 · Deed done: Beat the Old Broom", "every seat's panel says it: the dust and the deed are the party's")
	_hud.close_ends()
	_settle(panel)
	_bus.run_departure_changed.emit(true)
	_bus.run_summary_told.emit(_rows(false))
	_bus.run_departure_changed.emit(false)
	_hud.step_ends()
	_settle(panel)
	check_equal(panel.meta_words(), "", "the line is the run's: the next summary with no meta_told has none")
	check_equal(panel.size.y, plain_height, "and the panel is as before")
	_hud.close_ends()
	_settle(panel)
	_bus.run_departure_changed.emit(true)
	_bus.meta_told.emit(8, [] as Array[StringName], [] as Array[StringName], 0)
	_bus.run_summary_told.emit(_rows(false))
	_bus.run_departure_changed.emit(false)
	_hud.step_ends()
	_settle(panel)
	check_equal(panel.meta_words(), "Runedust +8", "a lost run's Runedust, kept, alone on the line")
	# MP9: the blueprints a run kept (its finds) on the line, after its Runedust.
	_hud.close_ends()
	_settle(panel)
	_bus.run_departure_changed.emit(true)
	_bus.meta_told.emit(8, [] as Array[StringName], [&"frost", &"penta"] as Array[StringName], 0)
	_bus.run_summary_told.emit(_rows(false))
	_bus.run_departure_changed.emit(false)
	_hud.step_ends()
	_settle(panel)
	check_equal(panel.meta_words(), "Runedust +8 · Blueprints +2", "a run's blueprints kept, counted")


## Regression (the pad routing pass, 2026-12-16): only A closed it, and B opened the builder over it.
## Space (`accept` alone, a cast on the keyboard) closes nothing.
func test_b_closes_it_and_opens_nothing_and_a_cast_closes_nothing() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	_settle(_hud.get_end_panel(0))
	_tap(0, &"accept")
	_hud.poll()
	check(_hud.get_end_panel(0).is_open(), "accept alone (Space casts) leaves it up")
	_tap(0, &"back")
	_hud.poll()
	_focus.poll()
	check(not _hud.get_end_panel(0).is_open(), "B closes it")
	check(not _hud.get_radial(0).is_open(), "and opens no builder over it")
	_hud.poll()
	_tap(0, &"back")
	_hud.poll()
	check(_hud.get_radial(0).is_open(), "with it gone, B opens the builder again")


## Regression (2026-12-16): its "Close" stood where the glyph of the device it opened with ended, so a
## device of another width drew the words over the chip or far from it.
func test_its_close_words_follow_the_glyph_of_a_new_device() -> void:
	_back_in_hub(true)
	_hud.step_ends()
	var panel: EndPanelScript = _hud.get_end_panel(0)
	_settle(panel)
	var glyph: Control = panel.get_node(^"Close") as Control
	check_equal(StringName(glyph.call(&"action")), EndPanelScript.CLOSE_ACTION, "its glyph is the pickup key's")
	await process_frame
	var redraws: Array[int] = [0]
	panel.draw.connect(func() -> void: redraws[0] += 1)
	_input.glyph_kind_changed.emit(1)
	await process_frame
	check_equal(redraws[0], 0, "another seat's device: nothing drawn again")
	_input.glyph_kind_changed.emit(0)
	await process_frame
	check(redraws[0] > 0, "its seat's device: drawn again")
	check_equal(panel.close_words_x(), EndPanelScript.EDGE + glyph.custom_minimum_size.x + 3.0, "right after the new chip")


func test_a_run_lost_to_the_last_foe_says_how_far_it_came() -> void:
	var panel := own(EndPanelScript.new()) as EndPanelScript
	root.add_child(panel)
	var row: Dictionary = _rows(false)[0]
	panel.open_panel(row)
	var tall: float = panel._full_height
	check_equal(panel.foe_words(), "", "a run lost before that says nothing more")
	row["last_foe"] = &"wizard"
	panel.open_panel(row)
	check_equal(panel.foe_words(), "The Favourite fell. The wizard did not.", "lost to him")
	check(panel._full_height > tall, "a line of its own")
	row["victory"] = true
	panel.open_panel(row)
	check_equal(panel.foe_words(), "", "won: he fell")


func test_a_staff_a_boss_gave_has_a_line_with_its_picture() -> void:
	var panel := own(EndPanelScript.new()) as EndPanelScript
	root.add_child(panel)
	var row: Dictionary = _rows(true)[0]
	panel.open_panel(row)
	var tall: float = panel._full_height
	var crown := load("res://content/wizard/staffs/crown/crown.tres") as StaffBase
	row["staffs_home"] = [{"staff": crown, "name": crown.shown_name()}, {"staff": crown, "name": "The Old Hat"}]
	panel.open_panel(row)
	check_equal([panel.staff_words(0), panel.staff_words(1)], ["The Crown hangs on your rack", "The Old Hat hangs on your rack"], "a line each")
	check(panel._full_height >= tall + 2.0 * EndPanelScript.STAFF_ICON, "room for both")
	_settle(panel)
	await process_frame

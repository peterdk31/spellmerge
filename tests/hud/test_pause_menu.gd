extends "res://tests/support/suite.gd"
## Tests for the pause menu (hud/menus/pause) and the buttons that open menus (owner,
## 2026-10-26), one behaviour per test: `pause` (Start) opens it for the player who pressed it and
## stops the game for everyone; only that player works it; Resume, `back` on the main page and
## `pause` again close it and the game goes on; Settings is one
## page of tabs (owner, 2026-11-18): Graphics (Fullscreen, Dynamic lighting, Shadows, Fog, Ambient
## particles, Environment interaction, Floor marks), Performance (Effect slots, Particles, Particle
## amount, Particles without tails, Max shots, and on a desktop "Simulation thread (experimental)", which
## is saved, sent nowhere and changes nothing in the run it is set in), Audio (Music, Sound, Ambience and UI volume) and Interface (Screen shake, Damage
## numbers, Show FPS, and the switches of the builder and of where the staff rows show the reload),
## LB and RB (Z and C) paging them round from either end with their glyphs at the row's ends, a switch
## focusing the tab's first row, the underline sliding and the rows stepping in by whole pixels, the panel
## one size on every tab and inside the view, no Back row and `back` going up to the main page on
## Settings; the rows that need Dynamic lighting greyed and skipped while it is off;
## `back` (B) opens the builder in play, but not from inside a menu nor while paused; `pause` closes
## an open builder; A on the hub's lit stone, then by an item; Main menu
## and Leave game let the game go first; a seat waiting for its unplugged gamepad is named and can
## be let go. The menu's stop is a reason of its own (online-ready N4). The flat look (H4a): a glass
## card of flat rows, switches as Off | On cells, the focus ring easing, slim chips for the prompts,
## the card laid out again at the Large text size.
##
## The settings' switches (Screen shake, Damage numbers, Floor marks, Dynamic lighting, Shadows, Fog,
## Ambient particles, Environment interaction) and sliders (Effect slots, Particles, Particle amount,
## Max shots, Particles without tails, and the four volumes) behave alike, so each of
## those behaviours is one test over every switch or every slider (`_switches()`, `_sliders()`).
##
## Each test builds what it needs with `_setup`: the HUD (hud/panels/panels.tscn) on a bus, input
## manager (virtual devices), UI focus and save of its own, and a stand-in for the main menu scene.
## After each test it is all freed, the save file is removed, the tree is unpaused and the current
## scene is the one before.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
## Loaded when needed, not preloaded: this scene is also the "Hud" autoload (see test_radial_builder.gd).
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const LostLinkScript := preload("res://hud/panels/online/lost_link.gd")
const RunKeeperScript := preload("res://hud/panels/run_keeper.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const RoomCodeScript := preload("res://hud/widgets/room_code.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const PauseMenuScript := preload("res://hud/menus/pause/pause_menu.gd")
const RadialScript := preload("res://hud/builder/radial_builder.gd")
const MenuTabsScript := preload("res://hud/widgets/menu_tabs.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
const RingZoomScript := preload("res://hud/builder/rings/ring_zoom.gd")
const RingKindsScript := preload("res://hud/builder/rings/ring_kinds.gd")
const StaffRowScript := preload("res://hud/panels/player_panel/staff_row.gd")

const SAVE_PATH: String = "user://test_pause_menu_save.cfg"
## The gamepad buttons a seat at one is played with here (`_at_gamepads`).
const PAD_BUTTONS: Dictionary[StringName, JoyButton] = {&"accept": JOY_BUTTON_A, &"pause": JOY_BUTTON_START}
## The main page out of a run of rooms, one player here.
const MAIN_PAGE: Array[String] = ["Resume", "Settings", "Online", "MainMenu"]
## The name of the stand-in the HUD shows for the main menu.
const MENU_STAND_IN: String = "MenuStandIn"
## The settings' signals, by row: what each row's moves send (feel, the projectile manager).
const SIGNAL_OF: Dictionary = {
	"EffectSlots": &"effect_slots_changed",
	"MoteCap": &"mote_cap_changed",
	"MoteDensity": &"mote_density_changed",
	"ShotCap": &"projectile_cap_changed",
	"TaillessMotes": &"tailless_motes_changed",
	"ScreenShake": &"screen_shake_changed",
	"ScreenFlash": &"screen_flash_changed",
	"SplitScreen": &"split_screen_changed",
	"TextSize": &"text_size_changed",
	"Effects": &"effects_changed",
	"FrameCap": &"frame_cap_changed",
	"PictureEnlarging": &"picture_enlarging_changed",
	"DamageNumbers": &"damage_numbers_changed",
	"FloorMarks": &"floor_marks_changed",
	"EnemyTelegraphs": &"enemy_telegraphs_changed",
	"BossTelegraphs": &"boss_telegraphs_changed",
	"DimHalls": &"dark_halls_dim_changed",
	"HitStop": &"hit_stop_changed",
	"SimRate": &"sim_rate_changed",
	"SpellLight": &"spell_light_changed",
	"Shadows": &"shadows_changed",
	"Fog": &"fog_changed",
	"AmbientParticles": &"ambient_particles_changed",
	"EnvironmentInteraction": &"environment_interaction_changed",
	"MusicVolume": &"music_volume_changed",
	"SoundVolume": &"sound_volume_changed",
	"AmbienceVolume": &"ambience_volume_changed",
	"UiVolume": &"ui_volume_changed",
}
## The Settings tabs, left to right.
const TAB_ORDER: Array[String] = ["Graphics", "Performance", "Audio", "Interface", "Gameplay"]
## Each Settings tab's rows, in order.
const TAB_ROWS: Dictionary = {
	"Graphics": ["Fullscreen", "Effects", "FrameCap", "SpellLight", "Shadows", "Fog", "AmbientParticles", "EnvironmentInteraction", "FloorMarks"],
	# "SimThread": a build with threads (the desktop's and the web's): never made without them.
	"Performance": ["EffectSlots", "MoteCap", "MoteDensity", "TaillessMotes", "ShotCap", "SimThread"],
	"Audio": ["MusicVolume", "SoundVolume", "AmbienceVolume", "UiVolume"],
	"Interface": ["ScreenShake", "ScreenFlash", "SplitScreen", "TextSize", "DamageNumbers", "ShowFps", "RingStyle", "PutStyle", "ReloadStyle"],
	"Gameplay": ["EnemyTelegraphs", "BossTelegraphs", "DimHalls", "HitStop", "SimRate"],
}
## The game's view (project.godot), which every page fits in.
const VIEW: Vector2 = Vector2(640.0, 360.0)

## Whether the menu's last `pause_requested` asked the game to stop.
var _stops: bool = false
var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
## Every `shot_cap_requested` the bus sent, as [player, cap] (online-ready N11: the run's cap).
var _cap_requests: Array[Array] = []
## Every `hit_stop_requested` the bus sent, as [player, rule] (the owner, 2026-12-14: the run's rule).
var _hit_stop_requests: Array[Array] = []
## What each settings row's signal sent, by row name (SIGNAL_OF), from before the Hud binds.
var _heard: Dictionary = {}
## The current scene before the test (the main menu's stand-in may take its place).
var _scene_before: Node


func before_each() -> void:
	_scene_before = current_scene
	DirAccess.remove_absolute(SAVE_PATH)


func after_each() -> void:
	_teardown()
	_enlarging_shown = false
	paused = false
	var shown: Node = current_scene
	if shown != _scene_before and shown != null and is_instance_valid(shown):
		shown.free()
	current_scene = _scene_before
	DirAccess.remove_absolute(SAVE_PATH)


## The HUD for `count` seats on virtual devices, in a room; it reads and writes the test's own save
## (empty unless a test wrote it).
## Whether `_setup` makes the menu as on the web, with its "Picture enlarged by" row.
var _enlarging_shown: bool = false


func _setup(count: int, sim_thread_shown: bool = true, sim_thread_later: String = PauseMenuScript.NEXT_START) -> void:
	_teardown()
	_bus = EventsScript.new()
	_input = InputManagerScript.new()
	_input.events = _bus
	_focus = UIFocusScript.new()
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	_bus.shot_cap_requested.connect(func(player: int, cap: int) -> void: _cap_requests.append([player, cap]))
	_bus.hit_stop_requested.connect(func(player: int, rule: int) -> void: _hit_stop_requests.append([player, rule]))
	for row: String in SIGNAL_OF:
		_heard[row] = []
		_bus.connect(SIGNAL_OF[row], func(value: Variant) -> void: (_heard[row] as Array).append(value))
	# The menu's pause is a command (online-ready N4): the stop it asks for, last heard.
	_stops = false
	_bus.pause_requested.connect(func(_player: int, on: int) -> void: _stops = on != 0)
	for index in count:
		_input.add_virtual_device(index)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	# Tests never touch the real save: an empty one of their own.
	_hud.settings = SettingsFile.new(SAVE_PATH)
	# As on a desktop (the default) or the web, before the menu is ready.
	(_hud.get_node(^"Root/PauseMenu") as PauseMenuScript).sim_thread_shown = sim_thread_shown
	(_hud.get_node(^"Root/PauseMenu") as PauseMenuScript).picture_enlarging_shown = _enlarging_shown
	# The desktop's words for "it takes hold later" (the default) or the web's.
	(_hud.get_node(^"Root/PauseMenu") as PauseMenuScript).sim_thread_later = sim_thread_later
	_hud.main_menu = _stand_in()
	root.add_child(_hud)
	for index in count:
		_bus.player_joined.emit(index)
	_bus.room_entered.emit(&"test_room", 0)


## A scene of one plain node named MENU_STAND_IN, for the main menu.
func _stand_in() -> PackedScene:
	var scene := PackedScene.new()
	var made := Node.new()
	made.name = MENU_STAND_IN
	scene.pack(made)
	made.free()
	return scene


func _teardown() -> void:
	_stops = false
	_cap_requests.clear()
	_hit_stop_requests.clear()
	_heard.clear()
	for node: Node in [_hud, _focus, _input]:
		if node != null and is_instance_valid(node):
			if node.is_inside_tree():
				node.get_parent().remove_child(node)
			node.free()
	_hud = null
	_focus = null
	_input = null
	_bus = null


func _tap(player: int, action: StringName) -> void:
	_send(player, action, 1.0)
	_send(player, action, 0.0)


## `action` from the seat's virtual device, or a gamepad's A or Start for a seat at one (`_at_gamepads`).
func _send(player: int, action: StringName, strength: float) -> void:
	if InputManagerScript.is_virtual(_input.device_of(player)):
		_input.send_virtual(player, action, strength)
	elif PAD_BUTTONS.has(action):
		var button := InputEventJoypadButton.new()
		button.device = player
		button.button_index = PAD_BUTTONS[action]
		button.pressed = strength > 0.0
		_input.handle_event(button)


## The first `count` seats played at gamepads of this machine: a virtual device is a bot's, or a player's on another.
func _at_gamepads(count: int) -> void:
	for seat in count:
		_input.leave(seat)
		_input.join_as(seat, seat)


## A pad's A (or Enter): it presses `accept` and `take` both.
func _tap_a(player: int) -> void:
	_tap(player, &"accept")
	_tap(player, &"take")


func _frame() -> void:
	_hud.poll()
	_focus.poll()


## `action` tapped by `player`, then a frame.
func _do(player: int, action: StringName) -> void:
	_tap(player, action)
	_frame()


func _menu() -> PauseMenuScript:
	return _hud.get_pause_menu()


func _names() -> Array[String]:
	var names: Array[String] = []
	for shown: Button in _menu().shown_buttons():
		names.append(String(shown.name))
	return names


## Press `button_name` on the menu as `player` (a row of Settings reached first as a player would:
## `_reach`).
func _press(player: int, button_name: String) -> void:
	_reach(player, button_name)
	_focus.focus(player, _menu().button(button_name))
	_tap(player, &"accept")
	_frame()


func _focused(button_name: String) -> bool:
	var row: Button = _menu().button(button_name)
	return _menu().focused_row() == row and bool(row.call("is_focused"))


func _text_of(button_name: String) -> String:
	return _menu().button(button_name).text


## The Settings tab holding `button_name` shown, if it is not: Settings opened from the main page
## (up to it first from another page), then RB until the tab shows, all as `player`.
func _reach(player: int, button_name: String) -> void:
	var on: int = _menu().tab_of(_menu().button(button_name))
	if on < 0:
		return
	if _menu().page != PauseMenuScript.Page.SETTINGS:
		if _menu().page != PauseMenuScript.Page.MAIN:
			_do(player, &"back")
		_focus.focus(player, _menu().button("Settings"))
		_tap(player, &"accept")
		_frame()
	for _tab in PauseMenuScript.Tab.size():
		if _menu().tab == on:
			return
		_do(player, &"page_next")


## `player` opens the menu.
func _open(player: int = 0) -> void:
	_do(player, &"pause")


## One seat with the Settings page open.
func _settings() -> void:
	_setup(1)
	_open()
	_press(0, "Settings")
	_settle_height()


## The card's height eased to its page's (as the frames would).
func _settle_height() -> void:
	for _frame_at in 30:
		_menu().step_height(1.0 / 60.0)


## Two values that may be an int and a float (a stop, as sent, saved or held).
func _same(a: Variant, b: Variant) -> bool:
	return a != null and b != null and is_equal_approx(float(a), float(b))


# --- Opening and closing -----------------------------------------------------------------------


func test_closed_and_running_at_the_start() -> void:
	_setup(2)
	check(not _menu().visible and not _stops, "closed and running at the start")


func test_start_opens_the_pause_menu() -> void:
	_setup(2)
	_open(1)
	check(_menu().is_open() and _menu().visible, "Start opens the pause menu")


func test_the_menu_is_for_the_player_who_pressed_start() -> void:
	_setup(2)
	_open(1)
	check_equal(_menu().owner_player, 1, "for the player who pressed it")


func test_start_stops_the_game_for_everyone() -> void:
	_setup(2)
	_open(1)
	check(_stops, "the game stops for everyone (the command pause_requested)")


func test_the_main_page_out_of_a_run_of_rooms() -> void:
	_setup(2)
	_at_gamepads(2)
	_open(1)
	check_equal(_names(), ["Resume", "Settings", "Online", "LeaveGame", "MainMenu"], "the main page out of a run of rooms, two playing")


func test_the_focus_is_ringed() -> void:
	_setup(2)
	_open(1)
	check(_focused("Resume"), "the focused row has the ring")
	var row: Button = _menu().button("Resume")
	row.call("step", 1.0)
	check_equal(float(row.call("focus_strength")), 1.0, "drawn in full once eased in")


## The flat look's "Rail" (HUD redesign H4a, the owner, 2026-12-07): a glass card, its rows flat
## RailRows.
func test_the_rows_are_flat_rows_on_a_glass_card() -> void:
	_setup(1)
	_open(0)
	check_equal(_menu().theme_type_variation, &"GlassCard", "the menu is a glass card")
	for shown: Button in _menu().shown_buttons():
		check_equal(shown.theme_type_variation, &"RailRow", "%s is a flat row" % shown.name)
		check_equal(shown.text, str(shown.get_meta(PauseMenuScript.BASE_TEXT_META)), "%s: its words, no mark" % shown.name)


## The focus ring eases (Smooth): the row left fades out over frames, the row reached fades in,
## never in one jump.
func test_the_focus_ring_eases_from_row_to_row() -> void:
	_setup(1)
	_open(0)
	var resume: Button = _menu().button("Resume")
	resume.call("step", 1.0)
	_do(0, &"move_down")
	var settings: Button = _menu().button("Settings")
	check(_focused("Settings"), "the focus moved down")
	check_equal(float(settings.call("focus_strength")), 0.0, "the new row's ring starts unlit")
	check_equal(float(resume.call("focus_strength")), 1.0, "the old row's ring is still lit")
	var lit: Array[float] = []
	for _frame_at in 20:
		resume.call("step", 1.0 / 60.0)
		settings.call("step", 1.0 / 60.0)
		lit.append(float(settings.call("focus_strength")))
	check(lit.size() >= 3 and lit[0] < 1.0 and lit[1] < 1.0, "lit over several frames: %s" % [lit])
	check_equal(lit.back(), 1.0, "then in full")
	check_equal(float(resume.call("focus_strength")), 0.0, "the old ring gone")


## Every switch is a segmented Off | On choice, the lists their words, the sliders a track.
func test_switches_are_segmented_and_sliders_have_a_track() -> void:
	_settings()
	for switch: String in ["Fullscreen", "SpellLight", "Shadows", "Fog", "AmbientParticles", "EnvironmentInteraction", "FloorMarks", "ScreenShake", "ScreenFlash", "DamageNumbers", "ShowFps", "EnemyTelegraphs", "BossTelegraphs", "DimHalls", "HitStop", "SimRate"]:
		check_equal(_menu().button(switch).call("choices"), ["Off", "On"] as Array[String], "%s: Off | On" % switch)
	check_equal(_menu().button("TextSize").call("choices"), TextSize.WORDS, "Text size: Normal | Large")
	check_equal(_menu().button("Effects").call("choices"), EffectsSetting.WORDS, "Effects: its modes")
	for slider: String in ["EffectSlots", "MoteCap", "MoteDensity", "TaillessMotes", "ShotCap", "MusicVolume", "SoundVolume", "AmbienceVolume", "UiVolume"]:
		check(_menu().button(slider).call("track") != null, "%s has a track" % slider)
	for row: String in MAIN_PAGE:
		check(_menu().button(row).call("choices").is_empty() and _menu().button(row).call("track") == null, "%s is plain" % row)


func test_another_players_buttons_do_nothing_to_it() -> void:
	_setup(2)
	_open(0)
	_tap(1, &"accept")
	_do(1, &"pause")
	check(_menu().is_open() and _menu().owner_player == 0, "another player's buttons do nothing to it")


func test_nobody_opens_a_builder_while_the_game_is_paused() -> void:
	_setup(2)
	_open(0)
	_do(1, &"back")
	check(not _hud.get_radial(1).is_open(), "nobody opens a builder while the game is paused")


## The menu opened by the one seat, then `way` tapped (accept lands on Resume, the first button).
func _closed_with(way: StringName) -> void:
	_setup(1)
	_open()
	check(_menu().is_open() and _stops, "%s: open" % way)
	_do(0, way)


func test_resume_closes_it() -> void:
	_closed_with(&"accept")
	check(not _menu().is_open() and not _menu().visible, "Resume closes the menu")


func test_b_on_the_main_page_closes_it() -> void:
	_closed_with(&"back")
	check(not _menu().is_open() and not _menu().visible, "B closes the menu")


func test_start_again_closes_it() -> void:
	_closed_with(&"pause")
	check(not _menu().is_open() and not _menu().visible, "Start closes the menu")


func test_closing_it_lets_the_game_go() -> void:
	for way: StringName in [&"accept", &"back", &"pause"]:
		_closed_with(way)
		check(not _stops, "%s: the game goes on" % way)


func test_closing_it_with_b_opens_no_builder() -> void:
	_closed_with(&"back")
	check(not _hud.get_radial(0).is_open(), "closing with B does not open the builder")


func test_a_run_ending_closes_it() -> void:
	_setup(1)
	_open()
	_bus.run_ended.emit(false)
	check(not _menu().is_open(), "a run ending closes the menu")


func test_a_run_ending_lets_the_game_go() -> void:
	_setup(1)
	_open()
	_bus.run_ended.emit(false)
	check(not _stops, "a run ending lets the game go")


# --- The builder's and the reload's switches (Settings) ---------------------------------------


## Two seats, seat `player` on its Settings page, where the builder's and the reload's switches are.
func _switches_page(player: int = 1) -> void:
	_setup(2)
	_open(player)
	_press(player, "Settings")


func test_the_settings_page_stays_after_each_builder_switch() -> void:
	for row: String in ["RingStyle", "PutStyle", "ReloadStyle"]:
		_switches_page()
		_press(1, row)
		check(_menu().is_open() and _menu().page == PauseMenuScript.Page.SETTINGS and _menu().tab == PauseMenuScript.Tab.INTERFACE, "the tab stays after %s, for another press" % row)


# --- The reload's place (Settings) -------------------------------------------------------------


func test_the_reload_is_on_the_button_by_default() -> void:
	_switches_page(0)
	check(_text_of("ReloadStyle").ends_with("Reload: Button"), "the reload is on the button by default")


func test_the_staff_rows_draw_the_reload_on_the_button_by_default() -> void:
	_switches_page(0)
	check_equal(_hud.get_panel(1).staff_row(0).style, StaffRowScript.Style.BUTTON, "the rows draw it there")


func test_the_reload_flips_to_the_next_cast() -> void:
	_switches_page(0)
	_press(0, "ReloadStyle")
	check(_text_of("ReloadStyle").ends_with("Reload: Next cast"), "it flips to the next cast")


func test_every_staff_row_of_every_panel_follows_the_reload() -> void:
	_switches_page(0)
	_press(0, "ReloadStyle")
	for player in 4:
		for staff in 4:
			check(_hud.get_panel(player).staff_row(staff).style == StaffRowScript.Style.NEXT_CAST, "every row of every panel follows (P%d staff %d)" % [player + 1, staff + 1])


func test_each_reload_flip_goes_out() -> void:
	_switches_page(0)
	var sent: Array[bool] = []
	_menu().reload_style_changed.connect(func(on_button: bool) -> void: sent.append(on_button))
	_press(0, "ReloadStyle")
	_press(0, "ReloadStyle")
	check_equal(sent, [false, true] as Array[bool], "each flip goes out")


func test_the_reload_flips_back_on_the_button() -> void:
	_switches_page(0)
	_press(0, "ReloadStyle")
	_press(0, "ReloadStyle")
	check_equal(_hud.get_panel(0).staff_row(2).style, StaffRowScript.Style.BUTTON, "back on the button")


# --- The builder's options (Settings) ----------------------------------------------------------


func test_there_is_no_switch_to_another_builder() -> void:
	_switches_page(0)
	check(_menu().button("BuilderStyle") == null, "no switch to another builder: the list builder is gone")


func test_a_full_slot_pushes_right_by_default() -> void:
	_switches_page(0)
	check(_text_of("PutStyle").ends_with("Full slot: Push right"), "a full slot pushes right by default")


func test_each_builder_option_flip_goes_out() -> void:
	_switches_page(0)
	var options: Array = []
	_menu().builder_options_changed.connect(func(ring: int, push: bool) -> void: options.append([ring, push]))
	_press(0, "RingStyle")
	_press(0, "PutStyle")
	check(options == [[1, true], [1, false]], "each flip goes out, got %s" % [options])


func test_the_second_ring_style_shows_one_kind_at_a_time() -> void:
	_switches_page(0)
	_press(0, "RingStyle")
	check_equal(_hud.get_radial(0).layout, RadialScript.Layout.KIND, "the ring shows one kind at a time")


func test_the_full_slot_flip_replaces_a_full_slot() -> void:
	_switches_page(0)
	_press(0, "PutStyle")
	check_equal(_hud.get_radial(0).put, RadialScript.Put.REPLACE, "a full slot is replaced")


## The ring styles to try (owner, 2026-10-30), then round to the first again: the words shown
## and the radial's ring picker after each of the four presses after the first.
func _ring_styles() -> Array:
	_switches_page(0)
	_press(0, "RingStyle")
	var words: Array[String] = []
	var styles: Array = []
	for _step in 4:
		_press(0, "RingStyle")
		words.append(_text_of("RingStyle").get_slice("Ring: ", 1))
		styles.append(_hud.get_radial(0).ring_picker.get_script() if _hud.get_radial(0).ring_picker != null else null)
	return [words, styles]


func test_the_ring_steps_through_its_styles() -> void:
	var words: Array = _ring_styles()[0]
	check(words == ["Zoom", "Kinds: hold", "Kinds: depth", "Every card"], "the ring steps through the styles, got %s" % [words])


func test_the_radial_gets_each_ring_style() -> void:
	var styles: Array = _ring_styles()[1]
	check(styles == [RingZoomScript, RingKindsScript, RingKindsScript, null], "the radial gets each style")


func test_the_ring_styles_come_round_to_every_card() -> void:
	_ring_styles()
	check_equal(_hud.get_radial(0).layout, RadialScript.Layout.ALL, "every card again")


# --- The Settings page: its tabs -----------------------------------------------------------------
# One page with a row of tabs (owner, 2026-11-18): Graphics, Performance, Audio, Interface; LB and RB
# (Z and C) page them, round from the ends; the glyphs at the row's ends; a switch focuses the tab's
# first row; B goes up to the main page on Settings; no Back row; the panel the same size on every
# tab, inside the view.


## The tab shown, by name.
func _tab_name() -> String:
	return PauseMenuScript.TAB_NAMES[_menu().tab]


## `player` on the main page, then on Settings.
func _open_settings(player: int = 0) -> void:
	_focus.focus(player, _menu().button("Settings"))
	_tap(player, &"accept")
	_frame()


func test_settings_opens_on_graphics_with_its_first_row_focused() -> void:
	_settings()
	check(_menu().page == PauseMenuScript.Page.SETTINGS and _tab_name() == "Graphics", "Settings opens on Graphics, got %s" % _tab_name())
	check(_focused("Fullscreen"), "its first row focused")
	check_equal(_menu().get_node("Rows/Title").text, "Settings", "the title")
	check_equal(_menu().get_node("Rows/Overline").text, "PAUSED", "the small label over it")
	check(_menu().get_node("Rows/Overline").visible, "shown on Settings")
	_do(0, &"back")
	check_equal(_menu().get_node("Rows/Title").text, "Paused", "the main page's title")
	check(not _menu().get_node("Rows/Overline").visible, "just Paused: no small label over it (the owner, 2026-12-07)")


## Smooth: between the pages the card's height eases over several frames, by whole layout pixels,
## never in one jump, both ways; the rows show at once.
func test_the_cards_height_eases_between_pages() -> void:
	_setup(1)
	_open()
	var main_height: float = _menu().get_combined_minimum_size().y
	_press(0, "Settings")
	check(_menu().page == PauseMenuScript.Page.SETTINGS and _menu().is_resizing(), "Settings shown, the card growing")
	check(_menu().is_processing(), "it steps by itself while easing")
	check(_body_height() < _menu().tab_body().get_node("TabRows").size.y, "growing: the Settings rows clipped until there is room")
	var grown: Array[float] = _heights()
	check_equal(grown[0], main_height, "it starts at the main page's height")
	check(not _menu().is_processing(), "and stops once there")
	_settle_height()
	var settings_height: float = _menu().get_combined_minimum_size().y
	check(settings_height > main_height, "Settings is taller: %s to %s" % [main_height, settings_height])
	_do(0, &"back")
	check(_menu().page == PauseMenuScript.Page.MAIN and _menu().is_resizing(), "the main page shown, the card shrinking")
	check((_menu().get_node("Rows/HeightRoom") as Control).custom_minimum_size.y > 0.0, "shrinking: room kept over the prompts")
	var shrunk: Array[float] = _heights()
	for pair: Array in [[grown, settings_height], [shrunk, main_height]]:
		var heights: Array[float] = pair[0]
		check(heights.size() >= 4, "over at least 3 frames: %s" % [heights])
		check_equal(heights.back(), pair[1], "it ends at the page's height")
		var travel: float = absf(settings_height - main_height)
		var way: float = signf(heights.back() - heights[0])
		for at in range(1, heights.size()):
			check(absf(heights[at] - heights[at - 1]) <= travel * 0.5, "no frame moves more than half the way: %s" % [heights])
			check((heights[at] - heights[at - 1]) * way >= 0.0, "only one way: %s" % [heights])
		for height: float in heights:
			check_equal(height, roundf(height), "whole layout pixels: %s" % [heights])


## The Settings rows' box's height now (clipped while the card grows).
func _body_height() -> float:
	return _menu().tab_body().custom_minimum_size.y


## The card's height each frame (as drawn) until it stops easing, the first before a step.
func _heights() -> Array[float]:
	var heights: Array[float] = [_menu().get_combined_minimum_size().y]
	for _frame_at in 30:
		if not _menu().is_resizing():
			break
		_menu().step_height(1.0 / 60.0)
		heights.append(_menu().get_combined_minimum_size().y)
	return heights


## A page changed while the menu is closed (its close, its open) never eases: it opens at its size.
func test_the_menu_opens_at_its_size() -> void:
	_setup(1)
	_open()
	var main_height: float = _menu().get_combined_minimum_size().y
	check(not _menu().is_resizing(), "nothing to ease as it opens")
	_press(0, "Settings")
	_menu().step_height(1.0 / 60.0)
	check(_menu().is_resizing(), "mid-ease on Settings")
	_do(0, &"pause")
	check(not _menu().is_open() and not _menu().is_resizing(), "closed mid-ease: still at once")
	_open()
	check(not _menu().is_resizing(), "reopened at its size")
	check_equal(_menu().get_combined_minimum_size().y, main_height, "the main page's height")


## Paging a tab mid-ease goes on with the ease as it was (the same height), never starting it again.
func test_paging_mid_ease_keeps_the_ease() -> void:
	_setup(1)
	_open()
	_press(0, "Settings")
	_menu().step_height(1.0 / 60.0)
	var part: float = _menu().get_combined_minimum_size().y
	_do(0, &"page_next")
	check(_menu().is_resizing(), "still easing")
	check_equal(_menu().get_combined_minimum_size().y, part, "from where it was")
	_menu().step_height(1.0 / 60.0)
	check(_menu().get_combined_minimum_size().y > part, "and on up")


func test_the_tabs_in_order() -> void:
	_settings()
	check_equal(_menu().tabs().names(), Array(TAB_ORDER, TYPE_STRING, &"", null), "the tabs, left to right")


func test_each_tab_has_its_rows() -> void:
	_settings()
	for at in TAB_ORDER.size():
		check_equal(_names(), Array(TAB_ROWS[TAB_ORDER[at]], TYPE_STRING, &"", null), "%s's rows" % TAB_ORDER[at])
		_do(0, &"page_next")


func test_rb_goes_to_the_next_tab_from_each_and_round() -> void:
	_settings()
	for at in TAB_ORDER.size():
		var next: String = TAB_ORDER[(at + 1) % TAB_ORDER.size()]
		_do(0, &"page_next")
		check_equal(_tab_name(), next, "RB from %s" % TAB_ORDER[at])
		check(_menu().tabs().selected() == _menu().tab, "the tab row selects %s too" % next)


func test_lb_goes_to_the_previous_tab_from_each_and_round() -> void:
	_settings()
	for at in range(TAB_ORDER.size(), 0, -1):
		var from: String = TAB_ORDER[at % TAB_ORDER.size()]
		_do(0, &"page_prev")
		check_equal(_tab_name(), TAB_ORDER[at - 1], "LB from %s" % from)


func test_lb_from_graphics_wraps_round_to_interface() -> void:
	_settings()
	_do(0, &"page_prev")
	check_equal(_tab_name(), "Gameplay", "LB on the first tab goes round to the last")


func test_rb_from_interface_wraps_round_to_graphics() -> void:
	_settings()
	_do(0, &"page_prev")
	_do(0, &"page_next")
	check_equal(_tab_name(), "Graphics", "RB on the last tab goes round to the first")


func test_a_switch_focuses_the_tabs_first_row() -> void:
	_settings()
	for at in range(1, TAB_ORDER.size()):
		_do(0, &"page_next")
		var first: String = TAB_ROWS[TAB_ORDER[at]][0]
		check(_focused(first), "%s opens on %s" % [_tab_name(), first])
	_do(0, &"page_next")
	check(_tab_name() == "Graphics" and _focused("Fullscreen"), "round to Graphics, on its first row")


## Each tab keeps the row its seat was last on there (the owner, 2026-12-16): paged back to, the
## focus is there again.
func test_paged_back_to_a_tab_the_focus_is_on_its_row_again() -> void:
	_settings()
	_do(0, &"move_down")
	_do(0, &"move_down")
	_do(0, &"page_next")
	_do(0, &"move_down")
	_do(0, &"page_prev")
	check(_tab_name() == "Graphics" and _focused(TAB_ROWS["Graphics"][2]), "Graphics again on its third row")
	_do(0, &"page_next")
	check(_focused(TAB_ROWS["Performance"][1]), "Performance again on its second row")


func test_down_goes_through_every_row_of_a_tab_and_round() -> void:
	_settings()
	for tab_name: String in TAB_ORDER:
		var rows: Array = TAB_ROWS[tab_name]
		for at in rows.size():
			check(_focused(rows[at]), "%s: down reaches %s" % [tab_name, rows[at]])
			_do(0, &"move_down")
		check(_focused(rows[0]), "%s: down from its last row comes round to %s" % [tab_name, rows[0]])
		_do(0, &"page_next")


func test_paging_does_nothing_off_the_settings_page() -> void:
	_setup(1)
	_open()
	_do(0, &"page_next")
	check(_menu().page == PauseMenuScript.Page.MAIN and _focused("Resume"), "RB on the main page changes nothing")


func test_another_players_rb_does_not_page_the_tabs() -> void:
	_setup(2)
	_open(1)
	_open_settings(1)
	_do(0, &"page_next")
	check_equal(_tab_name(), "Graphics", "P1's RB leaves P2's Settings on Graphics")


func test_b_from_each_tab_goes_up_to_the_main_page_on_settings() -> void:
	for at in TAB_ORDER.size():
		_settings()
		for _step in at:
			_do(0, &"page_next")
		_do(0, &"back")
		check(_menu().is_open() and _menu().page == PauseMenuScript.Page.MAIN and _focused("Settings"), "B on %s: the main page, on Settings" % TAB_ORDER[at])


## Settings opens where its seat left it, the tab and the row (the owner, 2026-12-16), after B and
## after the menu closed and opened again.
func test_settings_opens_again_on_the_tab_and_row_left() -> void:
	_settings()
	_do(0, &"page_next")
	_do(0, &"move_down")
	_do(0, &"move_down")
	_do(0, &"back")
	_open_settings()
	check(_tab_name() == "Performance" and _focused(TAB_ROWS["Performance"][2]), "after B: Performance, its third row")
	_do(0, &"back")
	_do(0, &"back")
	check(not _menu().is_open(), "closed")
	_open()
	check(_focused("Resume"), "the main page opens on Resume")
	_open_settings()
	check(_tab_name() == "Performance" and _focused(TAB_ROWS["Performance"][2]), "opened again: Performance, its third row")


## Each seat has its own place in Settings: another seat's opens on Graphics.
func test_another_seat_opens_settings_on_graphics() -> void:
	_setup(2)
	_open(0)
	_open_settings(0)
	_do(0, &"page_next")
	_do(0, &"page_next")
	_do(0, &"back")
	_do(0, &"back")
	_open(1)
	_open_settings(1)
	check(_tab_name() == "Graphics" and _focused("Fullscreen"), "P2's Settings on Graphics, its first row")
	_do(1, &"back")
	_do(1, &"back")
	_open(0)
	_open_settings(0)
	check_equal(_tab_name(), "Audio", "P1's still on Audio")


## A run's start or end forgets every seat's place: Settings opens on Graphics again.
func test_a_runs_start_or_end_forgets_the_place_in_settings() -> void:
	for ends: bool in [false, true]:
		_settings()
		_do(0, &"page_next")
		_do(0, &"move_down")
		_do(0, &"back")
		if ends:
			_bus.run_ended.emit(false)
		else:
			_bus.run_started.emit(1)
		# The run's end closes the panels over the game: the menu is opened straight.
		if not _menu().is_open():
			_menu().open_menu(0)
		_open_settings()
		check(_tab_name() == "Graphics" and _focused("Fullscreen"), "after the run's %s: Graphics, its first row" % ("end" if ends else "start"))


func test_there_is_no_back_row_in_settings() -> void:
	for row: String in ["SettingsBack", "GraphicsBack", "PerformanceBack", "AudioBack", "InterfaceBack", "GameplayBack", "Graphics", "Performance", "Audio", "Interface", "Gameplay"]:
		_settings()
		check(_menu().button(row) == null, "no %s row" % row)


func test_the_hint_shows_the_back_button() -> void:
	_settings()
	check_equal(_menu().hint_glyph().current_glyph()["label"], "B", "the B glyph beside Back")
	check(_menu().hint_glyph().is_visible_in_tree(), "shown on Settings")
	check_equal(_menu().get_node("Rows/Hint/Back/BackWords").text, "Back", "its words")
	_do(0, &"back")
	check(_menu().hint_glyph().is_visible_in_tree(), "and on the main page")
	check_equal(_menu().get_node("Rows/Hint/Back/BackWords").text, "Resume", "where B resumes")


## Left and right adjust a switch: left to Off, right to On, stopping there (never round), each
## change sent once; the focus stays.
func test_left_and_right_set_a_switch_and_stop_at_its_ends() -> void:
	for row: String in ["ScreenShake", "DamageNumbers", "HitStop", "EnemyTelegraphs"]:
		_settings()
		_reach(0, row)
		_focus.focus(0, _menu().button(row))
		var words: String = _text_of(row).get_slice(":", 0)
		# Left from On sends Off; from Off, nothing.
		var sent: Array = [false, true] if _text_of(row).ends_with("On") else [true]
		_do(0, &"move_left")
		_do(0, &"move_left")
		check_equal(_text_of(row), words + ": Off", "%s: left sets it Off" % row)
		_do(0, &"move_right")
		_do(0, &"move_right")
		check_equal(_text_of(row), words + ": On", "%s: right sets it On, and stays" % row)
		check(_focused(row), "%s: the focus stays" % row)
		check_equal(_heard[row], sent, "%s: each change sent once" % row)


## Left and right step a list of choices back and forward, stopping at its ends (never round);
## A still steps it forward, round from the last.
func test_left_and_right_step_a_list_and_stop_at_its_ends() -> void:
	var lists: Dictionary = {"Effects": EffectsSetting.WORDS, "FrameCap": FrameCap.WORDS, "SplitScreen": SplitScreenSetting.WORDS, "TextSize": TextSize.WORDS, "RingStyle": PauseMenuScript.RING_WORDS, "PutStyle": ["Push right", "Replace"], "ReloadStyle": ["Button", "Next cast"]}
	for row: String in lists:
		var words: Array = lists[row]
		_settings()
		_reach(0, row)
		_focus.focus(0, _menu().button(row))
		for _step in words.size() + 1:
			_do(0, &"move_right")
		check_equal(_chosen(row), words.size() - 1, "%s: right stops at its last choice: %s" % [row, _text_of(row)])
		_press(0, row)
		check_equal(_chosen(row), 0, "%s: A from the last goes round to the first: %s" % [row, _text_of(row)])
		_do(0, &"move_left")
		check_equal(_chosen(row), 0, "%s: left at the first stays: %s" % [row, _text_of(row)])
		check(_focused(row), "%s: the focus stays" % row)
	_bus.text_size_changed.emit(TextSize.DEFAULT)
	UiText.apply(TextSize.DEFAULT)


## The index of the choice `row` (a list) is on, from the menu's own value.
func _chosen(row: String) -> int:
	match row:
		"Effects":
			return _menu().effects
		"FrameCap":
			return _menu().frame_cap
		"SplitScreen":
			return _menu().split_screen
		"TextSize":
			return _menu().text_size
		"RingStyle":
			return _menu().ring
		"PutStyle":
			return 0 if _menu().put_push else 1
		"ReloadStyle":
			return 0 if _menu().reload_on_button else 1
	return -1


## Left and right on Fullscreen ask the window: right fills the screen, again changes nothing, left
## leaves it.
func test_left_and_right_set_fullscreen() -> void:
	var fake: FakeDisplay = _fullscreen_settings()
	_focus.focus(0, _menu().button("Fullscreen"))
	_do(0, &"move_right")
	_do(0, &"move_right")
	check(fake.on and fake.toggles == 1 and _text_of("Fullscreen") == "Fullscreen: On", "right: fullscreen, once")
	_do(0, &"move_left")
	check(not fake.on and _text_of("Fullscreen") == "Fullscreen: Off", "left: windowed")


## A row kept in a tab that is greyed since: the tab opens on its first row that is not.
func test_a_kept_row_greyed_since_gives_way_to_the_first_row() -> void:
	_settings()
	_reach(0, "Shadows")
	var shadows: Button = _menu().button("Shadows")
	shadows.disabled = false
	_focus.focus(0, shadows)
	_do(0, &"page_next")
	shadows.disabled = true
	_do(0, &"page_prev")
	check(_focused("Fullscreen"), "Graphics on its first row, not the greyed one: %s" % _menu().focused_row().name)


## Held, right on a list repeats and stops at its last choice (never round).
func test_a_held_move_on_a_list_stops_at_its_end() -> void:
	_settings()
	_reach(0, "RingStyle")
	_focus.focus(0, _menu().button("RingStyle"))
	_hold(0, &"move_right", 3.0)
	check_equal(_menu().ring, PauseMenuScript.Ring.size() - 1, "held right ends on the last ring")


## On the main page left and right do nothing: it is a list down the page.
func test_left_and_right_do_nothing_on_the_main_page() -> void:
	_setup(1)
	_open()
	_do(0, &"move_down")
	for move: StringName in [&"move_left", &"move_right"]:
		_do(0, move)
		check(_menu().is_open() and _menu().page == PauseMenuScript.Page.MAIN and _focused("Settings"), "%s stays on Settings" % move)


## The d-pad's "Adjust" prompt shows while the focused row adjusts (every Settings row), never on the
## main page.
func test_the_adjust_prompt_shows_on_rows_that_adjust() -> void:
	_settings()
	var adjust: Control = _menu().get_node("Rows/Hint/Adjust")
	check(adjust.is_visible_in_tree(), "shown on a Settings switch")
	check_equal((_menu().get_node("Rows/Hint/Adjust/AdjustWords") as Label).text, "Adjust", "its words")
	check_equal((_menu().get_node("Rows/Hint/Adjust/AdjustGlyph") as ActionGlyphScript).action(), GlyphsScript.DPAD_MOVE, "the d-pad")
	_do(0, &"page_next")
	check(adjust.is_visible_in_tree(), "shown on a slider")
	_do(0, &"back")
	check(not adjust.is_visible_in_tree(), "not on the main page")


## The prompts are slim chips with their words along the bottom: A to choose or change, B.
func test_the_prompts_are_slim_chips() -> void:
	_settings()
	check_equal(_menu().accept_glyph().current_glyph()["label"], "A", "the A glyph")
	check_equal(_menu().get_node("Rows/Hint/Accept/AcceptWords").text, "Change", "A changes a setting")
	for glyph: Control in [_menu().accept_glyph(), _menu().hint_glyph(), _menu().tabs().prev_glyph(), _menu().tabs().next_glyph()]:
		check(glyph.call("chip_size") == ActionGlyphScript.Size.SLIM, "%s is slim" % glyph.name)
	_do(0, &"back")
	check_equal(_menu().get_node("Rows/Hint/Accept/AcceptWords").text, "Choose", "A chooses on the main page")


## The Text size setting (H1): at Large the card is laid out again a size up, still one width for
## every row and inside the view, and back at Normal it is as it was.
func test_the_card_follows_the_text_size() -> void:
	_settings()
	var normal: Vector2 = _menu().get_combined_minimum_size()
	var row_normal: float = _menu().button("Fullscreen").get_combined_minimum_size().y
	UiText.apply(TextSize.LARGE)
	_menu().propagate_notification(Control.NOTIFICATION_THEME_CHANGED)
	var large: Vector2 = _menu().get_combined_minimum_size()
	var wide: float = _menu().button("Fullscreen").custom_minimum_size.x
	var all_as_wide: bool = true
	for tab_name: String in TAB_ORDER:
		for row: String in TAB_ROWS[tab_name]:
			all_as_wide = all_as_wide and _menu().button(row).custom_minimum_size.x == wide
	var row_large: float = _menu().button("Fullscreen").get_combined_minimum_size().y
	var tabs_least: float = _menu().tabs().get_combined_minimum_size().x
	var rows_wide: float = (_menu().get_node("Rows") as Control).custom_minimum_size.x
	UiText.apply(TextSize.NORMAL)
	_menu().propagate_notification(Control.NOTIFICATION_THEME_CHANGED)
	check(large.x > normal.x and large.y > normal.y, "bigger at Large: %s to %s" % [normal, large])
	check(row_large > row_normal, "taller rows: %s to %s" % [row_normal, row_large])
	check(all_as_wide, "every row as wide at Large")
	check(rows_wide >= tabs_least, "the card as wide as the tabs measured at Large: %s, %s" % [rows_wide, tabs_least])
	check(large.x <= 640.0 and large.y <= 360.0, "inside the view at Large: %s" % [large])
	check_equal(_menu().get_combined_minimum_size(), normal, "as it was at Normal")


func test_the_tab_row_shows_lb_and_rb_on_a_pad() -> void:
	_settings()
	check_equal(_menu().tabs().prev_glyph().current_glyph()["label"], "LB", "LB at the left end")
	check_equal(_menu().tabs().next_glyph().current_glyph()["label"], "RB", "RB at the right end")


func test_the_glyphs_sit_at_the_tab_rows_ends() -> void:
	_settings()
	var tabs: MenuTabsScript = _menu().tabs()
	var first: Rect2 = tabs.tab_rect(0)
	var last: Rect2 = tabs.tab_rect(TAB_ORDER.size() - 1)
	check(tabs.prev_glyph().position.x + tabs.prev_glyph().size.x <= first.position.x, "LB left of the first tab")
	check(tabs.next_glyph().position.x >= last.end.x, "RB right of the last tab")
	check(tabs.next_glyph().position.x + tabs.next_glyph().size.x <= tabs.size.x, "RB inside the row")


func test_the_tab_row_follows_the_device_of_the_player_working_it() -> void:
	# P1 on a plain pad (LB, RB), P2 on a PlayStation pad (L1, R1): P2 opens Settings.
	await _pad_seats("PS5 Controller")
	_seat_one_settings()
	check(_menu().owner_player == 1 and _menu().page == PauseMenuScript.Page.SETTINGS, "P2 has Settings open")
	check_equal(_menu().tabs().prev_glyph().current_glyph()["label"], "L1", "P2's L1 at the left end")
	check_equal(_menu().tabs().next_glyph().current_glyph()["label"], "R1", "P2's R1 at the right end")
	check_equal(_menu().hint_glyph().current_glyph()["label"], "circle", "P2's circle beside Back")


## Seat 1 (on its real pad, device 3) opens the pause menu with Start, then Settings.
func _seat_one_settings() -> void:
	var start := InputEventJoypadButton.new()
	start.device = 3
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	_input.handle_event(start)
	# A pad's Start acts as it is let go (the developer menu's combo, hud/menus/dev/dev_combo.gd).
	var up := start.duplicate() as InputEventJoypadButton
	up.pressed = false
	_input.handle_event(up)
	_frame()
	_focus.focus(1, _menu().button("Settings"))
	_focus.activate(1)
	_frame()


func test_the_glyphs_follow_a_device_change_while_settings_is_open() -> void:
	_settings()
	var least: Vector2 = _menu().get_combined_minimum_size()
	_input._pad_kind[0] = GlyphsScript.Kind.PLAYSTATION
	_input.glyph_kind_changed.emit(0)
	check(_menu().tabs().prev_glyph().current_glyph()["label"] == "L1" and _menu().tabs().next_glyph().current_glyph()["label"] == "R1", "the tab row's glyphs follow")
	check_equal(_menu().hint_glyph().current_glyph()["label"], "circle", "and the hint's")
	check_equal(_menu().get_combined_minimum_size(), least, "the panel keeps its size")


func test_the_owners_pad_gone_on_another_tab_then_another_player_opens_settings_on_graphics() -> void:
	await _pad_seats()
	_seat_one_settings()
	_focus.paged.emit(1, 1)
	check_equal(_tab_name(), "Performance", "P2 on Performance")
	_input._on_joy_connection_changed(3, false)
	_bus.pad_wait_changed.emit(1 << 1)
	check(not _menu().is_open(), "P2's menu closed with its pad gone")
	_open(0)
	_open_settings(0)
	check(_tab_name() == "Graphics" and _focused("Fullscreen"), "P1's Settings opens on Graphics, on its first row")
	check(not _menu().tabs().is_sliding() and _rows_x() == PauseMenuScript.ROW_SHIFT, "still, the rows in place")


## One seat on this machine's keyboard, the pause menu open by Escape, on Settings.
func _keyboard_settings() -> void:
	_setup(0)
	_input.join(InputManagerScript.KEYBOARD)
	_bus.player_joined.emit(0)
	_bus.room_entered.emit(&"test_room", 0)
	_key(KEY_ESCAPE)
	_focus.focus(0, _menu().button("Settings"))
	_focus.activate(0)
	_frame()


## A key pressed and let go on the keyboard, then a frame.
func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = down
		_input.handle_event(event)
	_frame()


func test_on_the_keyboard_z_and_c_page_the_tabs() -> void:
	_keyboard_settings()
	check(_menu().is_open() and _menu().page == PauseMenuScript.Page.SETTINGS, "Escape opened the menu, on Settings")
	_key(KEY_C)
	check_equal(_tab_name(), "Performance", "C: the next tab")
	_key(KEY_Z)
	_key(KEY_Z)
	check_equal(_tab_name(), "Gameplay", "Z twice: back round to the last")


func test_on_the_keyboard_the_tab_row_shows_z_and_c() -> void:
	_keyboard_settings()
	check_equal(_menu().tabs().prev_glyph().current_glyph()["label"], "Z", "Z at the left end")
	check_equal(_menu().tabs().next_glyph().current_glyph()["label"], "C", "C at the right end")
	check_equal(_menu().hint_glyph().current_glyph()["label"], "E", "E beside Back")


func test_on_the_keyboard_e_goes_back_to_the_main_page() -> void:
	_keyboard_settings()
	_key(KEY_E)
	check(_menu().page == PauseMenuScript.Page.MAIN and _focused("Settings"), "E: the main page, on Settings")


func test_the_panel_is_the_same_size_on_every_tab_and_fits_the_view() -> void:
	_settings()
	var first: Vector2 = _menu().get_combined_minimum_size()
	for tab_name: String in TAB_ORDER:
		var shown: Vector2 = _menu().get_combined_minimum_size()
		check_equal(shown, first, "the panel on %s" % tab_name)
		check(shown.y <= VIEW.y and shown.x <= VIEW.x, "%s: %s fits the %s view" % [tab_name, shown, VIEW])
		_do(0, &"page_next")


func test_the_panels_size_holds_as_the_focus_moves_and_switches_flip() -> void:
	_settings()
	var least: Vector2 = _menu().get_combined_minimum_size()
	for tab_name: String in TAB_ORDER:
		for at in (TAB_ROWS[tab_name] as Array).size():
			_do(0, &"move_down")
			check_equal(_menu().get_combined_minimum_size(), least, "%s: the same with the focus on its row %d" % [tab_name, at + 1])
		_do(0, &"page_next")
	for switch: String in ["SpellLight", "Shadows", "Fog", "AmbientParticles", "EnvironmentInteraction", "FloorMarks", "ScreenShake", "ScreenFlash", "ShowFps", "RingStyle", "PutStyle", "ReloadStyle"]:
		_settings()
		_press(0, switch)
		check_equal(_menu().get_combined_minimum_size(), least, "the same with %s flipped" % switch)


func test_every_row_of_every_tab_is_as_wide() -> void:
	_settings()
	var wide: float = _menu().button("Fullscreen").custom_minimum_size.x
	for tab_name: String in TAB_ORDER:
		for row: String in TAB_ROWS[tab_name]:
			check_equal(_menu().button(row).custom_minimum_size.x, wide, "%s as wide as the rest" % row)


func test_every_setting_row_is_reached_by_paging_and_moving() -> void:
	_settings()
	for tab_name: String in TAB_ORDER:
		for row: String in TAB_ROWS[tab_name]:
			check(_focused(row) and _menu().button(row).is_visible_in_tree(), "%s reached on %s" % [row, tab_name])
			_do(0, &"move_down")
		_do(0, &"page_next")


## Where the Settings rows stand in their box (ROW_SHIFT when in place).
func _rows_x() -> float:
	return (_menu().tab_body().get_node("TabRows") as Control).position.x


func test_a_switch_slides_the_box_and_steps_the_rows_in_by_whole_pixels() -> void:
	_settings()
	var tabs: MenuTabsScript = _menu().tabs()
	var from: float = tabs.box().position.x
	_do(0, &"page_next")
	var rows: Control = _menu().tab_body().get_node("TabRows") as Control
	var body: Control = _menu().tab_body()
	check_equal(rows.position.x, 2.0 * PauseMenuScript.ROW_SHIFT, "the rows start to the right, toward the tab paged to")
	var boxes: Array[float] = [from]
	var shifts: Array[float] = [rows.position.x]
	for _frame_at in 12:
		tabs.step(1.0 / 60.0)
		if tabs.box().position.x != boxes.back():
			boxes.append(tabs.box().position.x)
		if rows.position.x != shifts.back():
			shifts.append(rows.position.x)
		check(rows.position.x >= 0.0 and rows.position.x + rows.size.x <= body.custom_minimum_size.x, "the rows inside their box, never cut: at %s" % rows.position.x)
	check(boxes.size() >= 5, "the box passes at least 3 places between the tabs: %s" % [boxes])
	check(shifts.size() >= 4, "the rows at least 3 steps in: %s" % [shifts])
	for x: float in boxes + shifts:
		check_equal(x, roundf(x), "whole pixels")
	check(boxes.back() == tabs.tab_rect(1).position.x and rows.position.x == PauseMenuScript.ROW_SHIFT, "both end in place")


func test_lb_steps_the_rows_in_from_the_left() -> void:
	_settings()
	_do(0, &"page_next")
	_menu().tabs().step(1.0)
	_do(0, &"page_prev")
	check_equal(_rows_x(), 0.0, "from the left, as the box goes left")


func test_on_a_wrap_the_rows_step_in_from_the_side_the_box_goes() -> void:
	_settings()
	_do(0, &"page_prev")
	check_equal(_menu().tabs().travel_side(), 1, "LB on Graphics: the box goes right, round to Interface")
	check_equal(_rows_x(), 2.0 * PauseMenuScript.ROW_SHIFT, "the rows from the right too")
	_menu().tabs().step(1.0)
	_do(0, &"page_next")
	check(_menu().tabs().travel_side() == -1 and _rows_x() == 0.0, "RB on Interface: both from the left")


func test_paging_twice_within_a_slide_ends_on_the_last_tab_in_place() -> void:
	_settings()
	_do(0, &"page_next")
	_menu().tabs().step(1.0 / 60.0)
	_do(0, &"page_next")
	for _frame_at in 12:
		_menu().tabs().step(1.0 / 60.0)
	check(_tab_name() == "Audio" and _focused("MusicVolume"), "on Audio, its first row focused")
	check(not _menu().tabs().is_sliding() and _rows_x() == PauseMenuScript.ROW_SHIFT, "the rows in place")
	check(_menu().tabs().box() == _menu().tabs().tab_rect(PauseMenuScript.Tab.AUDIO), "the box on Audio")


func test_closed_mid_slide_settings_opens_still_again() -> void:
	_settings()
	_do(0, &"page_next")
	_menu().tabs().step(1.0 / 60.0)
	_do(0, &"pause")
	check(not _menu().is_open(), "closed mid-slide")
	_open()
	_open_settings()
	check(_tab_name() == "Performance" and not _menu().tabs().is_sliding() and _rows_x() == PauseMenuScript.ROW_SHIFT, "Settings opens still, on the tab left (Performance)")
	check(_menu().tabs().box() == _menu().tabs().tab_rect(1), "the box on Performance")


func test_settings_opens_still() -> void:
	_settings()
	check(not _menu().tabs().is_sliding() and _rows_x() == PauseMenuScript.ROW_SHIFT, "nothing slides as Settings opens")



# --- The rows that need Dynamic lighting ---------------------------------------------------------
# Shadows, Fog and Ambient particles need the light: with Dynamic lighting off they show their
# choice greyed, the focus skips them and they change nothing; on again, they work.

const NEED_LIGHT: Array[String] = ["Shadows", "Fog", "AmbientParticles"]


func test_the_rows_that_need_the_light_work_while_it_is_on() -> void:
	_settings()
	for row in NEED_LIGHT:
		check(not _menu().button(row).disabled, "%s works with the light on" % row)


func test_dynamic_lighting_off_greys_the_rows_that_need_it() -> void:
	_settings()
	_press(0, "SpellLight")
	for row in NEED_LIGHT:
		check(_menu().button(row).disabled and _text_of(row).ends_with(": On"), "%s greyed, its choice kept: %s" % [row, _text_of(row)])
	check(not _menu().button("EnvironmentInteraction").disabled and not _menu().button("FloorMarks").disabled, "the others work")


func test_the_focus_skips_the_greyed_rows() -> void:
	_settings()
	_press(0, "SpellLight")
	_do(0, &"move_down")
	check(_focused("EnvironmentInteraction"), "down from Dynamic lighting skips to Environment interaction")


func test_the_greyed_rows_stay_greyed_and_skipped_after_a_tab_switch() -> void:
	_settings()
	_press(0, "SpellLight")
	_do(0, &"page_next")
	_do(0, &"page_prev")
	for row in NEED_LIGHT:
		check(_menu().button(row).disabled, "%s still greyed back on Graphics" % row)
	# Back on the row it was left on, Dynamic lighting.
	check(_focused("SpellLight"), "back on Dynamic lighting")
	_do(0, &"move_down")
	check(_focused("EnvironmentInteraction"), "down from Dynamic lighting still skips them")


func test_dynamic_lighting_on_again_lets_them_work() -> void:
	_settings()
	_press(0, "SpellLight")
	_press(0, "SpellLight")
	for row in NEED_LIGHT:
		check(not _menu().button(row).disabled, "%s works again" % row)


func test_a_saved_dynamic_lighting_off_greys_them_from_the_start() -> void:
	_settings()
	_press(0, "SpellLight")
	_setup(1)
	for row in NEED_LIGHT:
		check(_menu().button(row).disabled, "%s greyed in a later menu" % row)


func test_a_spell_light_saved_before_the_rename_carries_over() -> void:
	# The row was "Spell light"; its save key is kept.
	var old := SettingsFile.new(SAVE_PATH)
	old.set_setting(&"spell_light", not SpellLightSetting.default_on())
	_settings()
	check(_text_of("SpellLight").ends_with("Dynamic lighting: %s" % ("On" if not SpellLightSetting.default_on() else "Off")), "the saved choice shows: %s" % _text_of("SpellLight"))


func test_settings_has_no_fire_settings() -> void:
	# The Gameplay page and its Friendly fire and Enemy fire rows are gone (actors G3c: every spell
	# hits everything, always).
	_settings()
	check(_menu().button("FriendlyFire") == null and _menu().button("EnemyFire") == null, "no fire settings")



# --- Fullscreen --------------------------------------------------------------------------------


## A stand-in for `core/display` (headless has no window to fill).
class FakeDisplay:
	extends Node
	var on: bool = false
	var toggles: int = 0

	func is_fullscreen() -> bool:
		return on

	func toggle_fullscreen() -> void:
		on = not on
		toggles += 1


## The Settings page on a stand-in display, freed after the test.
func _fullscreen_settings() -> FakeDisplay:
	_setup(1)
	var display := own(FakeDisplay.new()) as FakeDisplay
	_menu().display = display
	_open()
	_press(0, "Settings")
	return display


func test_fullscreen_says_off_in_a_window() -> void:
	_fullscreen_settings()
	check(_text_of("Fullscreen").ends_with("Fullscreen: Off"), "off in a window")


func test_fullscreen_asks_display_to_fill_the_screen() -> void:
	var display: FakeDisplay = _fullscreen_settings()
	_press(0, "Fullscreen")
	check(display.toggles == 1 and display.on, "it asks Display to fill the screen")


func test_fullscreen_then_shows_on() -> void:
	_fullscreen_settings()
	_press(0, "Fullscreen")
	check(_text_of("Fullscreen").ends_with("Fullscreen: On"), "and shows On")


func test_fullscreen_stays_on_the_settings_page() -> void:
	_fullscreen_settings()
	_press(0, "Fullscreen")
	check(_menu().page == PauseMenuScript.Page.SETTINGS and _menu().tab == PauseMenuScript.Tab.GRAPHICS, "it stays on the tab")


func test_fullscreen_shows_the_windows_own_state_when_shown_again() -> void:
	# The browser leaves fullscreen on its own (Escape): the word follows the window when shown again.
	var display: FakeDisplay = _fullscreen_settings()
	_press(0, "Fullscreen")
	display.on = false
	_do(0, &"back")
	_reach(0, "Fullscreen")
	check(_text_of("Fullscreen").ends_with("Fullscreen: Off"), "the window's own state shows when Settings opens again")


func test_fullscreen_shows_the_windows_own_state_when_its_tab_is_paged_to() -> void:
	var display: FakeDisplay = _fullscreen_settings()
	_press(0, "Fullscreen")
	_do(0, &"page_next")
	display.on = false
	_do(0, &"page_prev")
	check(_text_of("Fullscreen").ends_with("Fullscreen: Off"), "the window's own state shows back on Graphics")


# --- The switches ------------------------------------------------------------------------------
# Screen shake and Damage numbers (props W5) are on by default; Floor marks (spell spectacle P2a),
# Dynamic lighting (P3a's "Spell light") and the atmosphere's switches start at the platform's
# default. None sends anything at its default; accept
# flips it and tells feel, and the choice is saved: a menu bound to the same save later starts with
# it and tells feel.


## Each switch: its row, the words before ": On", its setting, its menu field and its default.
func _switches() -> Array[Dictionary]:
	return [
		{"row": "ScreenShake", "words": "Screen shake", "key": &"screen_shake", "field": "screen_shake", "start": true},
		{"row": "ScreenFlash", "words": "Flashes", "key": &"screen_flash", "field": "screen_flash", "start": true},
		{"row": "DamageNumbers", "words": "Damage numbers", "key": &"damage_numbers", "field": "damage_numbers", "start": true},
		{"row": "FloorMarks", "words": "Floor marks", "key": &"floor_marks", "field": "floor_marks", "start": FloorMarks.default_on()},
		{"row": "EnemyTelegraphs", "words": "Enemy attack warnings", "key": &"enemy_telegraphs", "field": "enemy_telegraphs", "start": TelegraphLanes.DEFAULT_ENEMIES},
		{"row": "BossTelegraphs", "words": "Boss attack warnings", "key": &"boss_telegraphs", "field": "boss_telegraphs", "start": TelegraphLanes.DEFAULT_BOSSES},
		{"row": "DimHalls", "words": "Brighter dark halls", "key": &"dark_halls_dim", "field": "dark_halls_dim", "start": DarkHallsSetting.DEFAULT_DIM},
		{"row": "HitStop", "words": "Pause on big hits", "key": &"hit_stop", "field": "hit_stop", "start": HitStopSetting.DEFAULT},
		{"row": "SpellLight", "words": "Dynamic lighting", "key": &"spell_light", "field": "spell_light", "start": SpellLightSetting.default_on()},
		{"row": "Shadows", "words": "Shadows", "key": &"shadows", "field": "shadows", "start": ShadowsSetting.default_on()},
		{"row": "Fog", "words": "Fog", "key": &"fog", "field": "fog", "start": FogSetting.default_on()},
		{"row": "AmbientParticles", "words": "Dust in the air", "key": &"ambient_particles", "field": "ambient_particles", "start": AmbientParticles.default_on()},
		{"row": "EnvironmentInteraction", "words": "Moving plants and props", "key": &"environment_interaction", "field": "environment_interaction", "start": EnvironmentInteraction.default_on()},
	]


func _switch_text(switch: Dictionary, on: bool) -> String:
	return "%s: %s" % [switch["words"], "On" if on else "Off"]


## A fresh menu (on a fresh save) with `switch` pressed `presses` times on the Settings page.
func _flipped(switch: Dictionary, presses: int = 1) -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	_settings()
	for i in presses:
		_press(0, switch["row"])


## `switch` flipped once, then a later menu bound to the same save.
func _later_menu_after_flipping(switch: Dictionary) -> void:
	_flipped(switch)
	_setup(1)


func test_no_switch_sends_anything_at_its_default() -> void:
	for switch in _switches():
		_setup(1)
		check((_heard[switch["row"]] as Array).is_empty(), "%s: nothing is sent at its default" % switch["row"])


func test_every_switch_shows_its_default() -> void:
	for switch in _switches():
		_settings()
		check(_text_of(switch["row"]).ends_with(_switch_text(switch, switch["start"])), "%s: the default at the start: %s" % [switch["row"], _text_of(switch["row"])])


func test_accept_flips_a_switch() -> void:
	for switch in _switches():
		_flipped(switch)
		check(_text_of(switch["row"]).ends_with(_switch_text(switch, not switch["start"])), "%s: it flips: %s" % [switch["row"], _text_of(switch["row"])])
		check_equal(bool(_menu().get(switch["field"])), not switch["start"], "%s: the menu holds it" % switch["row"])


func test_a_flipped_switch_tells_feel() -> void:
	for switch in _switches():
		_flipped(switch)
		check(_heard[switch["row"]] == [not switch["start"]], "%s: feel is told, got %s" % [switch["row"], _heard[switch["row"]]])


func test_the_save_remembers_a_flipped_switch() -> void:
	for switch in _switches():
		_flipped(switch)
		check_equal(bool(SettingsFile.new(SAVE_PATH).get_setting(switch["key"], switch["start"])), not switch["start"], "%s: the save remembers it" % switch["row"])


func test_a_switch_flipped_back_tells_feel() -> void:
	for switch in _switches():
		_flipped(switch, 2)
		check(_heard[switch["row"]] == [not switch["start"], switch["start"]], "%s: it flips back, feel told, got %s" % [switch["row"], _heard[switch["row"]]])


func test_a_switch_flipped_back_is_saved() -> void:
	for switch in _switches():
		_flipped(switch, 2)
		check_equal(bool(SettingsFile.new(SAVE_PATH).get_setting(switch["key"], not switch["start"])), switch["start"], "%s: flipped back, saved" % switch["row"])


func test_a_later_menu_starts_with_a_saved_switch() -> void:
	for switch in _switches():
		_later_menu_after_flipping(switch)
		check_equal(bool(_menu().get(switch["field"])), not switch["start"], "%s: a later menu starts with the saved choice" % switch["row"])


func test_a_later_menu_tells_feel_a_saved_switch_when_the_hud_binds() -> void:
	for switch in _switches():
		_later_menu_after_flipping(switch)
		check(_heard[switch["row"]] == [not switch["start"]], "%s: feel is told when the Hud binds, got %s" % [switch["row"], _heard[switch["row"]]])


# --- Split screen ------------------------------------------------------------------------------
# "Split screen: Dynamic" (the Voronoi split) by default; accept steps to Equal and back, each sent
# to feel and saved; a later menu starts with the saved mode and tells feel when the Hud binds.


func test_split_screen_says_dynamic_by_default_and_sends_nothing() -> void:
	_settings()
	check(_text_of("SplitScreen").ends_with("Split screen: Dynamic"), "Dynamic at the start: %s" % _text_of("SplitScreen"))
	check((_heard["SplitScreen"] as Array).is_empty(), "nothing is sent at the default")


func test_split_screen_steps_to_equal_and_back_saved_and_sent() -> void:
	_settings()
	_press(0, "SplitScreen")
	check(_text_of("SplitScreen").ends_with("Split screen: Equal"), "accept: Equal (%s)" % _text_of("SplitScreen"))
	check_equal(int(_menu().get("split_screen")), SplitScreenSetting.EQUAL, "the menu holds it")
	check(_heard["SplitScreen"] == [SplitScreenSetting.EQUAL], "feel is told, got %s" % [_heard["SplitScreen"]])
	check_equal(int(SettingsFile.new(SAVE_PATH).get_setting(SplitScreenSetting.KEY, -1)), SplitScreenSetting.EQUAL, "the save remembers it")
	_press(0, "SplitScreen")
	check(_text_of("SplitScreen").ends_with("Split screen: Dynamic"), "accept again: Dynamic")
	check(_heard["SplitScreen"] == [SplitScreenSetting.EQUAL, SplitScreenSetting.DYNAMIC], "feel is told, got %s" % [_heard["SplitScreen"]])
	check_equal(int(SettingsFile.new(SAVE_PATH).get_setting(SplitScreenSetting.KEY, -1)), SplitScreenSetting.DYNAMIC, "saved")


func test_a_later_menu_starts_with_the_saved_split_screen_and_tells_feel() -> void:
	_settings()
	_press(0, "SplitScreen")
	_setup(1)
	check_equal(int(_menu().get("split_screen")), SplitScreenSetting.EQUAL, "a later menu starts with Equal")
	check(_heard["SplitScreen"] == [SplitScreenSetting.EQUAL], "and tells feel when the Hud binds, got %s" % [_heard["SplitScreen"]])


func test_a_saved_split_screen_feel_does_not_know_loads_as_dynamic() -> void:
	SettingsFile.new(SAVE_PATH).set_setting(SplitScreenSetting.KEY, 7)
	_setup(1)
	check_equal(int(_menu().get("split_screen")), SplitScreenSetting.DYNAMIC, "an unknown saved mode: Dynamic")


# --- Text size -------------------------------------------------------------------------------
# "Text size: Normal" by default (HUD redesign H1, the owner, 2026-12-07); accept steps to Large and
# back, each sent to core/display and saved; a later menu starts with the saved size and tells it
# when the Hud binds; the menu's own words stay in the game's face (it switches nothing visible).


func test_text_size_says_normal_by_default_and_sends_nothing() -> void:
	_settings()
	check(_text_of("TextSize").ends_with("Text size: Normal"), "Normal at the start: %s" % _text_of("TextSize"))
	check((_heard["TextSize"] as Array).is_empty(), "nothing is sent at the default")


func test_text_size_steps_to_large_and_back_saved_and_sent() -> void:
	_settings()
	_press(0, "TextSize")
	check(_text_of("TextSize").ends_with("Text size: Large"), "accept: Large (%s)" % _text_of("TextSize"))
	check_equal(int(_menu().get("text_size")), TextSize.LARGE, "the menu holds it")
	check(_heard["TextSize"] == [TextSize.LARGE], "core/display is told, got %s" % [_heard["TextSize"]])
	check_equal(int(SettingsFile.new(SAVE_PATH).get_setting(TextSize.KEY, -1)), TextSize.LARGE, "the save remembers it")
	_press(0, "TextSize")
	check(_text_of("TextSize").ends_with("Text size: Normal"), "accept again: Normal")
	check(_heard["TextSize"] == [TextSize.LARGE, TextSize.NORMAL], "told, got %s" % [_heard["TextSize"]])
	check_equal(int(SettingsFile.new(SAVE_PATH).get_setting(TextSize.KEY, -1)), TextSize.NORMAL, "saved")


func test_a_later_menu_starts_with_the_saved_text_size_and_tells_display() -> void:
	_settings()
	_press(0, "TextSize")
	_setup(1)
	check_equal(int(_menu().get("text_size")), TextSize.LARGE, "a later menu starts with Large")
	check(_heard["TextSize"] == [TextSize.LARGE], "and tells core/display when the Hud binds, got %s" % [_heard["TextSize"]])


func test_a_saved_text_size_not_known_loads_as_normal() -> void:
	SettingsFile.new(SAVE_PATH).set_setting(TextSize.KEY, 7)
	_setup(1)
	check_equal(int(_menu().get("text_size")), TextSize.NORMAL, "an unknown saved size: Normal")


# --- Frame rate ------------------------------------------------------------------------------
# "Frame rate: 60" on the web and "Display" on the desktop by default (the owner, 2026-12-14), never
# sent when bound (core/display applied the saved one as the game started); accept steps through 60,
# 120 and Display, each sent and saved; a later menu shows the saved one.


func test_frame_rate_shows_this_builds_default_and_sends_nothing_when_bound() -> void:
	_settings()
	var expected: int = FrameCap.default_for(OS.has_feature("web"))
	check_equal(int(_menu().get("frame_cap")), expected, "this build's default")
	check(_text_of("FrameCap").ends_with("Frame rate: " + FrameCap.word_of(expected)), "shown: %s" % _text_of("FrameCap"))
	check((_heard["FrameCap"] as Array).is_empty(), "nothing sent when bound")
	check_equal(_menu().button("FrameCap").call("choices"), FrameCap.WORDS, "its modes")


func test_frame_rate_steps_through_every_mode_saved_and_sent() -> void:
	_settings()
	var sent: Array = []
	var mode: int = int(_menu().get("frame_cap"))
	for step in FrameCap.WORDS.size():
		mode = (mode + 1) % FrameCap.WORDS.size()
		_press(0, "FrameCap")
		sent.append(mode)
		check(_text_of("FrameCap").ends_with("Frame rate: " + FrameCap.word_of(mode)), "accept: %s" % _text_of("FrameCap"))
		check(_heard["FrameCap"] == sent, "core/display is told, got %s" % [_heard["FrameCap"]])
		check_equal(int(SettingsFile.new(SAVE_PATH).get_setting(FrameCap.KEY, -1)), mode, "the save remembers %s" % FrameCap.word_of(mode))


func test_a_later_menu_shows_the_saved_frame_rate() -> void:
	SettingsFile.new(SAVE_PATH).set_setting(FrameCap.KEY, FrameCap.CAP_120)
	_setup(1)
	check_equal(int(_menu().get("frame_cap")), FrameCap.CAP_120, "a later menu starts with 120")


# --- Picture enlarged by -----------------------------------------------------------------------
# A row of the web's alone, "Game" by default: never sent when bound (core/display applied the saved one
# as the game started); accept steps to Browser and back, each sent and saved.


func test_who_enlarges_the_picture_is_asked_on_the_web_alone() -> void:
	_settings()
	check(not _names().has("PictureEnlarging"), "off the web there is no such row")
	_enlarging_shown = true
	_setup(1)
	_settings()
	check_equal(_names().find("PictureEnlarging"), _names().find("FrameCap") + 1, "on the web it is under the frame rate")
	check(_text_of("PictureEnlarging").ends_with("Picture enlarged by: Game"), "the game's by default: %s" % _text_of("PictureEnlarging"))
	check((_heard["PictureEnlarging"] as Array).is_empty(), "nothing sent when bound")
	var shown: Vector2 = _menu().get_combined_minimum_size()
	check(shown.y <= VIEW.y and shown.x <= VIEW.x, "the page with the row more, %s, fits the view" % shown)


func test_who_enlarges_the_picture_is_saved_and_sent() -> void:
	_enlarging_shown = true
	_setup(1)
	_settings()
	_press(0, "PictureEnlarging")
	check(_text_of("PictureEnlarging").ends_with("Picture enlarged by: Browser"), "accept: %s" % _text_of("PictureEnlarging"))
	check_equal(int(SettingsFile.new(SAVE_PATH).get_setting(PictureEnlarging.KEY, -1)), PictureEnlarging.BROWSER, "saved")
	_press(0, "PictureEnlarging")
	check_equal(_heard["PictureEnlarging"], [PictureEnlarging.BROWSER, PictureEnlarging.GAME], "core/display is told each time")
	_press(0, "PictureEnlarging")
	_setup(1)
	check_equal(_menu().picture_enlarging, PictureEnlarging.BROWSER, "a later menu shows the saved one")


# --- Effects ---------------------------------------------------------------------------------
# "Effects: Auto" by default (the frames choose the row), sent to feel whenever the Hud binds (feel
# draws the high row until told); accept steps to Low, Medium, High and back to Auto, each sent and
# saved; a later menu starts with the saved mode.


func test_effects_says_auto_by_default_and_tells_feel() -> void:
	_settings()
	check(_text_of("Effects").ends_with("Effects: Auto"), "Auto at the start: %s" % _text_of("Effects"))
	check(_heard["Effects"] == [EffectsSetting.AUTO], "feel is told Auto when the Hud binds, got %s" % [_heard["Effects"]])


func test_effects_steps_through_every_mode_saved_and_sent() -> void:
	_settings()
	var sent: Array = [EffectsSetting.AUTO]
	for mode: int in [EffectsSetting.LOW, EffectsSetting.MEDIUM, EffectsSetting.HIGH, EffectsSetting.AUTO]:
		_press(0, "Effects")
		sent.append(mode)
		var word: String = EffectsSetting.word_of(mode)
		check(_text_of("Effects").ends_with("Effects: " + word), "accept: %s (%s)" % [word, _text_of("Effects")])
		check_equal(int(_menu().get("effects")), mode, "the menu holds %s" % word)
		check(_heard["Effects"] == sent, "feel is told %s, got %s" % [word, _heard["Effects"]])
		check_equal(int(SettingsFile.new(SAVE_PATH).get_setting(EffectsSetting.KEY, -1)), mode, "the save remembers %s" % word)


func test_a_later_menu_starts_with_the_saved_effects_and_tells_feel() -> void:
	_settings()
	_press(0, "Effects")
	_setup(1)
	check_equal(int(_menu().get("effects")), EffectsSetting.LOW, "a later menu starts with Low")
	check(_heard["Effects"] == [EffectsSetting.LOW], "and tells feel when the Hud binds, got %s" % [_heard["Effects"]])


## Auto shows the row feel draws now (the owner, 2026-11-22: "Auto (Medium)"), as it changes; a fixed
## mode shows only itself.
func test_auto_shows_the_row_feel_draws_as_it_changes() -> void:
	_settings()
	_bus.effects_row_changed.emit(EffectsSetting.MEDIUM)
	check(_text_of("Effects").ends_with("Effects: Auto (Medium)"), "Auto drawing medium: %s" % _text_of("Effects"))
	_bus.effects_row_changed.emit(EffectsSetting.LOW)
	check(_text_of("Effects").ends_with("Effects: Auto (Low)"), "then low: %s" % _text_of("Effects"))
	_press(0, "Effects")
	_bus.effects_row_changed.emit(EffectsSetting.LOW)
	check(_text_of("Effects").ends_with("Effects: Low"), "Low fixed: no row after it (%s)" % _text_of("Effects"))
	for step in 3:
		_press(0, "Effects")
	_bus.effects_row_changed.emit(EffectsSetting.HIGH)
	check(_text_of("Effects").ends_with("Effects: Auto (High)"), "Auto again: its row (%s)" % _text_of("Effects"))
	check(EffectsSetting.every_word().has("Auto (Medium)"), "the menu's width counts the longest words")


func test_a_saved_effects_mode_feel_does_not_know_loads_as_auto() -> void:
	SettingsFile.new(SAVE_PATH).set_setting(EffectsSetting.KEY, 9)
	_setup(1)
	check_equal(int(_menu().get("effects")), EffectsSetting.AUTO, "an unknown saved mode: Auto")


# --- Show FPS ----------------------------------------------------------------------------------
# Off by default (the readout hidden), flips on accept, shows the readout, and is kept in the save:
# a Hud bound to the same save later shows it from the start.


func test_the_fps_readout_is_hidden_by_default() -> void:
	_setup(1)
	var fps: Label = _hud.get_fps_counter()
	check(fps != null and not fps.visible, "the readout is hidden by default")


func test_the_show_fps_switch_says_off_by_default() -> void:
	_settings()
	check(_text_of("ShowFps").ends_with("Show FPS: Off"), "the switch says Off")


func test_show_fps_shows_the_readout() -> void:
	_settings()
	_press(0, "ShowFps")
	check(_text_of("ShowFps").ends_with("Show FPS: On"), "it flips on")
	check(_hud.get_fps_counter().visible, "and shows the readout")


func test_the_fps_readout_reads_n_fps() -> void:
	_settings()
	_press(0, "ShowFps")
	check(_hud.get_fps_counter().text.ends_with(" FPS"), "the readout reads 'N FPS', got '%s'" % _hud.get_fps_counter().text)


func test_the_save_remembers_show_fps() -> void:
	_settings()
	_press(0, "ShowFps")
	check(bool(SettingsFile.new(SAVE_PATH).get_setting(&"show_fps", false)), "the save remembers it")


func test_a_later_hud_shows_the_fps_readout_from_the_start() -> void:
	_settings()
	_press(0, "ShowFps")
	_setup(1)
	check(_menu().show_fps and _hud.get_fps_counter().visible, "a later Hud shows it from the start")


func test_show_fps_flips_back_off_saved() -> void:
	_settings()
	_press(0, "ShowFps")
	_settings()
	_press(0, "ShowFps")
	check(not _hud.get_fps_counter().visible, "the readout hides again")
	check(not bool(SettingsFile.new(SAVE_PATH).get_setting(&"show_fps", true)), "off, saved")


# --- The sliders -------------------------------------------------------------------------------
# Effect slots, Particles (spell spectacle P1a: Minimal to High, no Off since S3), Particle amount
# (P1b: None to Double), Max shots, Particles without tails (S5 step 4: a dev slider) and Ambience volume
# (atmosphere, "Settings": 0% to 100%) start at their
# default (the platform's cap for Particles and Max shots) and send nothing; left and right step
# through the stops, keep the focus and tell feel or the projectile manager, the ends do not move;
# accept steps up and wraps; and every one but Effect slots is saved: a menu bound to the same
# save later starts with it and tells them.


## Each slider: its row, its stops, its default, its menu field, its setting (none for Effect
## slots, which is not saved), its words for a stop and its bar's value for a stop.
func _sliders() -> Array[Dictionary]:
	var slots: Array = []
	for value in range(EffectSlots.MIN, EffectSlots.MAX + 1, EffectSlots.STEP):
		slots.append(value)
	var volumes: Array = []
	for value in range(AmbienceVolume.MIN, AmbienceVolume.MAX + 1, AmbienceVolume.STEP):
		volumes.append(value)
	return [
		{"row": "EffectSlots", "stops": slots, "start": EffectSlots.DEFAULT, "field": "effect_slots", "key": &"",
			"text": func(v: Variant) -> String: return "Max effects: %d" % int(v), "bar": func(v: Variant) -> float: return float(v)},
		{"row": "MoteCap", "stops": Array(MoteCap.STOPS), "start": MoteCap.default_cap(), "field": "mote_cap", "key": &"mote_cap",
			"text": func(v: Variant) -> String: return "Particles: %s" % MoteCap.word_of(int(v)), "bar": func(v: Variant) -> float: return float(MoteCap.index_of(int(v)))},
		{"row": "MoteDensity", "stops": Array(MoteDensity.STOPS), "start": MoteDensity.DEFAULT, "field": "mote_density", "key": &"mote_density",
			"text": func(v: Variant) -> String: return "Particle amount: %s" % MoteDensity.word_of(float(v)), "bar": func(v: Variant) -> float: return float(MoteDensity.index_of(float(v)))},
		{"row": "ShotCap", "stops": Array(ShotCap.STOPS), "start": ShotCap.default_cap(), "field": "shot_cap", "key": &"projectile_cap",
			"text": func(v: Variant) -> String: return "Max shots: %d" % int(v), "bar": func(v: Variant) -> float: return float(ShotCap.index_of(int(v)))},
		{"row": "TaillessMotes", "stops": Array(TaillessMotes.STOPS), "start": TaillessMotes.DEFAULT, "field": "tailless_motes", "key": &"tailless_motes",
			"text": func(v: Variant) -> String: return "Particles without tails: %d" % int(v), "bar": func(v: Variant) -> float: return float(TaillessMotes.index_of(int(v)))},
		{"row": "MusicVolume", "stops": volumes, "start": AmbienceVolume.DEFAULT, "volume": PauseMenuScript.Volume.MUSIC, "key": &"music_volume",
			"text": func(v: Variant) -> String: return "Music volume: %d%%" % int(v), "bar": func(v: Variant) -> float: return float(v)},
		{"row": "SoundVolume", "stops": volumes, "start": AmbienceVolume.DEFAULT, "volume": PauseMenuScript.Volume.SOUND, "key": &"sound_volume",
			"text": func(v: Variant) -> String: return "Sound volume: %d%%" % int(v), "bar": func(v: Variant) -> float: return float(v)},
		{"row": "AmbienceVolume", "stops": volumes, "start": AmbienceVolume.DEFAULT, "volume": PauseMenuScript.Volume.AMBIENCE, "key": &"ambience_volume",
			"text": func(v: Variant) -> String: return "Ambience volume: %d%%" % int(v), "bar": func(v: Variant) -> float: return float(v)},
		{"row": "UiVolume", "stops": volumes, "start": AmbienceVolume.DEFAULT, "volume": PauseMenuScript.Volume.UI, "key": &"ui_volume",
			"text": func(v: Variant) -> String: return "UI volume: %d%%" % int(v), "bar": func(v: Variant) -> float: return float(v)},
	]


func _saved_sliders() -> Array[Dictionary]:
	return _sliders().filter(func(slider: Dictionary) -> bool: return slider["key"] != &"")


func _index_of(slider: Dictionary, value: Variant) -> int:
	var stops: Array = slider["stops"]
	for at in stops.size():
		if _same(stops[at], value):
			return at
	return -1


## The move that steps `slider` from its default to a stop next to it: right, or left at the top.
func _away(slider: Dictionary) -> StringName:
	return &"move_right" if _index_of(slider, slider["start"]) < (slider["stops"] as Array).size() - 1 else &"move_left"


## The stop `_away` steps `slider` to.
func _next_to_start(slider: Dictionary) -> Variant:
	var at: int = _index_of(slider, slider["start"])
	return slider["stops"][at + 1 if _away(slider) == &"move_right" else at - 1]


## A fresh menu (on a fresh save) on the Settings page with the focus on `slider`'s row.
func _on_slider(slider: Dictionary) -> Button:
	DirAccess.remove_absolute(SAVE_PATH)
	_settings()
	_reach(0, slider["row"])
	var row: Button = _menu().button(slider["row"])
	_focus.focus(0, row)
	return row


## `slider` moved `times` times by `move`.
func _move(slider: Dictionary, move: StringName, times: int = 1) -> void:
	for i in times:
		_do(0, move)


func _heard_of(slider: Dictionary) -> Array:
	return _heard[slider["row"]]


## The menu's value of `slider` (a volume's from the menu's `volumes`).
func _value_of(slider: Dictionary) -> Variant:
	if slider.has("volume"):
		return _menu().volume(slider["volume"])
	return _menu().get(slider["field"])


## `action` held by `player` for `seconds`, the focus polled every 60th of a second, then let go.
func _hold(player: int, action: StringName, seconds: float) -> void:
	_send(player, action, 1.0)
	for _poll in roundi(seconds * 60.0):
		_focus.poll(1.0 / 60.0)
	_send(player, action, 0.0)
	_focus.poll(1.0 / 60.0)


## Held, left or right repeats a slider's steps, quickening, and stops at its end (never round).
func test_a_held_move_repeats_a_sliders_steps_and_stops_at_its_end() -> void:
	var slider: Dictionary = _sliders()[0]
	var stops: int = (slider["stops"] as Array).size()
	_on_slider(slider)
	_hold(0, &"move_left", 0.3)
	check_equal(_heard_of(slider).size(), 1, "one step before the repeat starts")
	_hold(0, &"move_left", 4.0)
	check(_same(_value_of(slider), slider["stops"][0]), "held, it reaches the bottom: %s" % _value_of(slider))
	_hold(0, &"move_right", 0.35 + 0.09 * 3 + 0.01)
	check(_index_of(slider, _value_of(slider)) >= 3, "and up again by repeats: %s" % _value_of(slider))
	_hold(0, &"move_right", 4.0)
	check(_same(_value_of(slider), slider["stops"][stops - 1]), "held, it stops at the top: %s" % _value_of(slider))
	check(_focused(slider["row"]), "the focus stays on it")


## Set the menu's value of `slider` to `value`, as a test's starting point.
func _set_value(slider: Dictionary, value: Variant) -> void:
	if slider.has("volume"):
		_menu().volumes[slider["volume"]] = int(value)
	else:
		_menu().set(slider["field"], value)


func test_no_slider_sends_anything_at_its_default() -> void:
	for slider in _sliders():
		_setup(1)
		check(_heard_of(slider).is_empty(), "%s: nothing is sent at the default" % slider["row"])


func test_every_slider_shows_its_default_in_words_and_on_the_bar() -> void:
	for slider in _sliders():
		var row: Button = _on_slider(slider)
		var bar: HSlider = row.get_node("Bar") as HSlider
		check(row.text.ends_with((slider["text"] as Callable).call(slider["start"])), "%s: the default in words: %s" % [slider["row"], row.text])
		check(is_equal_approx(bar.value, (slider["bar"] as Callable).call(slider["start"])), "%s: the default on the bar: %s" % [slider["row"], bar.value])


func test_a_slider_step_asks_for_the_next_stop() -> void:
	for slider in _sliders():
		_on_slider(slider)
		_move(slider, _away(slider))
		check(_heard_of(slider).size() == 1 and _same(_heard_of(slider)[0], _next_to_start(slider)), "%s: a step asks for %s, got %s" % [slider["row"], _next_to_start(slider), _heard_of(slider)])


func test_a_slider_step_shows_the_new_stop() -> void:
	for slider in _sliders():
		var row: Button = _on_slider(slider)
		_move(slider, _away(slider))
		var bar: HSlider = row.get_node("Bar") as HSlider
		check(row.text.ends_with((slider["text"] as Callable).call(_next_to_start(slider))), "%s: the new stop in words: %s" % [slider["row"], row.text])
		check(is_equal_approx(bar.value, (slider["bar"] as Callable).call(_next_to_start(slider))), "%s: the new stop on the bar: %s" % [slider["row"], bar.value])


func test_the_focus_stays_on_a_slider_after_a_step() -> void:
	for slider in _sliders():
		var row: Button = _on_slider(slider)
		_move(slider, _away(slider))
		check(_focus.focused(0) == row, "%s: the focus stays on the slider" % slider["row"])
		check_equal(_menu().page, _menu().page_of(row), "%s: on its page" % slider["row"])


func test_left_steps_a_slider_down_to_its_bottom() -> void:
	for slider in _sliders():
		_on_slider(slider)
		_move(slider, &"move_left", (slider["stops"] as Array).size() + 1)
		var bottom: Variant = slider["stops"][0]
		check(_same(_value_of(slider), bottom), "%s: it stops at the bottom, at %s" % [slider["row"], _value_of(slider)])
		check(_heard_of(slider).is_empty() or _same(_heard_of(slider).back(), bottom), "%s: the bottom is the last sent, got %s" % [slider["row"], _heard_of(slider)])


func test_right_steps_a_slider_up_to_its_top() -> void:
	for slider in _sliders():
		_on_slider(slider)
		_move(slider, &"move_right", (slider["stops"] as Array).size() + 1)
		var top: Variant = (slider["stops"] as Array).back()
		check(_same(_value_of(slider), top), "%s: it stops at the top, at %s" % [slider["row"], _value_of(slider)])
		check(_heard_of(slider).is_empty() or _same(_heard_of(slider).back(), top), "%s: the top is the last sent, got %s" % [slider["row"], _heard_of(slider)])


func test_past_a_sliders_end_nothing_is_sent() -> void:
	for slider in _sliders():
		for move: StringName in [&"move_left", &"move_right"]:
			_on_slider(slider)
			_move(slider, move, (slider["stops"] as Array).size())
			var sent: int = _heard_of(slider).size()
			_move(slider, move)
			check_equal(_heard_of(slider).size(), sent, "%s: past the end of %s nothing is sent" % [slider["row"], move])


func test_accept_steps_a_slider_up() -> void:
	for slider in _sliders():
		_on_slider(slider)
		_move(slider, &"move_left", (slider["stops"] as Array).size())
		_press(0, slider["row"])
		check(_same(_value_of(slider), slider["stops"][1]), "%s: accept steps up, to %s" % [slider["row"], _value_of(slider)])
		check(_same(_heard_of(slider).back(), slider["stops"][1]), "%s: and sends it, got %s" % [slider["row"], _heard_of(slider)])


func test_accept_at_a_sliders_top_wraps_to_the_bottom() -> void:
	for slider in _sliders():
		_on_slider(slider)
		_set_value(slider, (slider["stops"] as Array).back())
		_press(0, slider["row"])
		check(_same(_value_of(slider), slider["stops"][0]), "%s: accept at the top wraps to the bottom, at %s" % [slider["row"], _value_of(slider)])


func test_down_leaves_a_slider() -> void:
	var slider: Dictionary = _sliders()[0]
	_on_slider(slider)
	_do(0, &"move_down")
	check(_focus.focused(0) == _menu().button("MoteCap"), "down leaves the Effect slots slider for the row below")


func test_the_save_remembers_a_slider_step() -> void:
	for slider in _saved_sliders():
		_on_slider(slider)
		_move(slider, _away(slider))
		var saved: Variant = SettingsFile.new(SAVE_PATH).get_setting(slider["key"], null)
		check(_same(saved, _next_to_start(slider)), "%s: the save remembers it, got %s" % [slider["row"], saved])


func test_a_later_menu_starts_with_a_saved_slider_stop() -> void:
	for slider in _saved_sliders():
		_on_slider(slider)
		_move(slider, _away(slider))
		_setup(1)
		check(_same(_value_of(slider), _next_to_start(slider)), "%s: a later menu starts with the saved stop, at %s" % [slider["row"], _value_of(slider)])


func test_a_later_menu_tells_them_a_saved_slider_stop_when_the_hud_binds() -> void:
	for slider in _saved_sliders():
		_on_slider(slider)
		_move(slider, _away(slider))
		_setup(1)
		check(_heard_of(slider).size() == 1 and _same(_heard_of(slider)[0], _next_to_start(slider)), "%s: told once when the Hud binds, got %s" % [slider["row"], _heard_of(slider)])


func test_the_platforms_particle_cap_is_a_stop_above_minimal() -> void:
	var at: int = MoteCap.index_of(MoteCap.default_cap())
	check(MoteCap.STOPS[at] == MoteCap.default_cap() and at > 0, "the platform's cap is a stop above Minimal")


func test_the_platforms_shot_cap_is_a_stop() -> void:
	check_equal(ShotCap.STOPS[ShotCap.index_of(ShotCap.default_cap())], ShotCap.default_cap(), "the platform's cap is a stop")


func test_a_max_shots_step_is_asked_for_in_the_run_by_the_seat_that_opened_the_menu() -> void:
	var slider: Dictionary = _sliders()[3]
	_on_slider(slider)
	_move(slider, &"move_left")
	var below: int = ShotCap.STOPS[ShotCap.index_of(ShotCap.default_cap()) - 1]
	check(_cap_requests == [[0, below]], "asked for in the run, as the seat that opened the menu, got %s" % [_cap_requests])


func test_a_particle_cap_saved_as_off_loads_as_minimal() -> void:
	# A cap saved as Off before S3 (0).
	SettingsFile.new(SAVE_PATH).set_setting(&"mote_cap", 0)
	_setup(1)
	check(_menu().mote_cap == MoteCap.STOPS[0], "a saved Off loads as Minimal, at %d" % _menu().mote_cap)
	check(not (_heard["MoteCap"] as Array).is_empty() and (_heard["MoteCap"] as Array).back() == MoteCap.STOPS[0], "and feel is told Minimal, got %s" % [_heard["MoteCap"]])


# --- The builder from play ---------------------------------------------------------------------


func test_b_opens_the_builder_in_play() -> void:
	_setup(2)
	_do(1, &"back")
	check(_hud.get_radial(1).is_open(), "B opens the builder in play")


func test_b_opens_only_the_pressers_builder() -> void:
	_setup(2)
	_do(1, &"back")
	check(not _hud.get_radial(0).is_open(), "only the presser's")


func test_the_builder_never_pauses() -> void:
	_setup(2)
	_do(1, &"back")
	check(not paused and not _stops, "the builder never pauses")


func test_b_closes_the_builder_again() -> void:
	_setup(2)
	_do(1, &"back")
	_do(1, &"back")
	check(not _hud.get_radial(1).is_open(), "B closes it again")


func test_a_builder_closed_with_b_stays_closed() -> void:
	_setup(2)
	_do(1, &"back")
	_do(1, &"back")
	_frame()
	check(not _hud.get_radial(1).is_open(), "and it stays closed")


func test_no_builder_outside_a_room() -> void:
	_setup(2)
	_bus.room_cleared.emit(&"test_room", 0)
	_bus.run_ended.emit(false)
	_do(0, &"back")
	check(not _hud.get_radial(0).is_open(), "no builder outside a room")


func test_start_closes_an_open_builder() -> void:
	_setup(1)
	_do(0, &"back")
	_do(0, &"pause")
	check(not _hud.get_radial(0).is_open(), "Start closes an open builder")


func test_start_on_an_open_builder_does_not_pause() -> void:
	_setup(1)
	_do(0, &"back")
	_do(0, &"pause")
	check(not _menu().is_open(), "rather than pausing on top of it")


# --- A on the hub's stone and by an item -------------------------------------------------------
# The hub's stone (online-lobby L1): A (`take`, the pickup key; never `accept`, Space on the keyboard,
# the owner's playtest of 2026-12-04) sends `run_requested` for its player only while the stone is
# lit and that player has no menu open; never while the pause menu is open.


## Two seats; every `run_requested` heard.
func _stone_hud() -> Array[int]:
	_setup(2)
	var asked: Array[int] = []
	_bus.run_requested.connect(func(player: int) -> void: asked.append(player))
	return asked


func _light_stone() -> void:
	_bus.start_stone_changed.emit(2, 2, true)


func _put_out_stone() -> void:
	_bus.start_stone_changed.emit(0, 2, false)


func test_a_with_no_stone_lit_asks_nothing() -> void:
	var asked: Array[int] = _stone_hud()
	_tap_a(1)
	_frame()
	check(asked.is_empty(), "A with no stone lit asks nothing")


func test_a_on_the_lit_stone_asks_for_the_run_for_its_player() -> void:
	var asked: Array[int] = _stone_hud()
	_light_stone()
	_tap_a(1)
	_frame()
	check_equal(asked, [1] as Array[int], "A on the lit stone asks for the run, for its player")


## The owner's playtest, 2026-12-04: Space (and Enter's `accept`) started the run; the pickup key does.
func test_take_alone_on_the_lit_stone_asks_for_the_run() -> void:
	var asked: Array[int] = _stone_hud()
	_light_stone()
	_do(1, &"take")
	check_equal(asked, [1] as Array[int], "take (F on the keyboard) on the lit stone asks for the run")


func test_accept_alone_on_the_lit_stone_asks_nothing() -> void:
	var asked: Array[int] = _stone_hud()
	_light_stone()
	_do(1, &"accept")
	check(asked.is_empty(), "accept alone (Space on the keyboard, which casts) asks nothing: %s" % [asked])


func test_a_cast_on_the_lit_stone_asks_nothing() -> void:
	var asked: Array[int] = _stone_hud()
	_light_stone()
	_do(1, &"staff_1")
	check(asked.is_empty(), "a cast (Space, Shift) asks nothing: %s" % [asked])


func test_a_inside_a_builder_by_the_lit_stone_is_the_builders() -> void:
	var asked: Array[int] = _stone_hud()
	_light_stone()
	_do(0, &"back")
	_do(0, &"accept")
	check(asked.is_empty(), "A inside a builder is the builder's: %s" % [asked])


func test_a_while_paused_does_not_ask_for_the_run() -> void:
	var asked: Array[int] = _stone_hud()
	_light_stone()
	_open(1)
	_tap_a(1)
	_frame()
	check(asked.is_empty(), "A while paused asks nothing: %s" % [asked])


func test_a_once_the_stone_is_out_asks_nothing() -> void:
	var asked: Array[int] = _stone_hud()
	_light_stone()
	_bus.start_stone_changed.emit(1, 2, false)
	_tap_a(1)
	_frame()
	check(asked.is_empty(), "A once the stone is out asks nothing: %s" % [asked])


## Items I6: A (`take`; never `accept` alone, Space on the keyboard, which casts) with an item in
## reach (`item_near_changed`) sends `item_take_requested` for its player and that item, with no
## menu open; the lit stone's A comes first. The hint shows over the item while
## it is in reach, hides while its player has a menu open, and shakes red on `item_refused`.
## Two seats, item 7 (a staff) in seat 1's reach; every `item_take_requested` and `run_requested`
## heard, as [takes, runs].
func _item_hud() -> Array:
	_setup(2)
	var takes: Array = []
	var runs: Array[int] = []
	_bus.item_take_requested.connect(func(player: int, item: int) -> void: takes.append([player, item]))
	_bus.run_requested.connect(func(player: int) -> void: runs.append(player))
	_bus.item_near_changed.emit(1, 7, Vector2(40, 40), {"kind": &"staff", "id": &"star", "name": "Wild star", "slots": 4, "cooldown": 0.15, "max_mana": 100.0, "cards": [&"bolt"]})
	_hud.step_hints(0.016)
	return [takes, runs]


func _hint() -> Control:
	return _hud.get_item_hints().call("hint_of", 1) as Control


func test_the_item_hint_shows_over_the_item() -> void:
	_item_hud()
	check(_hint().visible, "the hint shows over the item")


## The hint's row says the verb alone; its item card names the item (the owner, 2026-12-07).
func test_the_item_hint_card_names_the_item() -> void:
	_item_hud()
	check_equal(String(_hint().call("title")), "Take", "the verb alone")
	check_equal(String((_hint().call("card") as Control).call("title")), "Wild star", "its card names the item")


func test_the_item_hint_shows_a_staffs_numbers() -> void:
	_item_hud()
	check(String(_hint().call("line")).begins_with("4 slots"), "a staff's numbers: %s" % _hint().call("line"))


func test_accept_alone_takes_no_item() -> void:
	var heard: Array = _item_hud()
	_do(1, &"accept")
	check((heard[0] as Array).is_empty(), "accept alone (Space on the keyboard, which casts) takes nothing: %s" % [heard[0]])


func test_a_takes_the_item() -> void:
	var heard: Array = _item_hud()
	_tap_a(1)
	_frame()
	check(heard[0] == [[1, 7]], "A (take) takes the item: %s" % [heard[0]])


func test_a_refused_take_shakes_the_hint_red() -> void:
	_item_hud()
	_bus.item_refused.emit(1, 7)
	check(bool(_hint().call("is_refused")), "a refused take shakes it red")


func test_the_refused_shake_lasts_a_moment() -> void:
	_item_hud()
	_bus.item_refused.emit(1, 7)
	_hud.step_hints(1.0)
	check(not bool(_hint().call("is_refused")), "for a moment")


func test_on_the_lit_stone_a_starts_the_run_not_the_take() -> void:
	var heard: Array = _item_hud()
	_light_stone()
	_tap_a(1)
	_frame()
	check((heard[0] as Array).is_empty() and heard[1] == [1], "on the lit stone A starts the run: %s %s" % [heard[0], heard[1]])


func test_the_item_hint_hides_while_its_players_builder_is_open() -> void:
	_item_hud()
	_do(1, &"back")
	_hud.step_hints(0.016)
	check(not _hint().visible, "hidden while its player's builder is open")


func test_a_inside_the_builder_takes_no_item() -> void:
	var heard: Array = _item_hud()
	_do(1, &"back")
	_tap_a(1)
	_frame()
	check((heard[0] as Array).is_empty(), "A inside the builder is the builder's: %s" % [heard[0]])


func test_the_item_hint_hides_with_nothing_in_reach() -> void:
	_item_hud()
	_bus.item_near_changed.emit(1, -1, Vector2.ZERO, {})
	_hud.step_hints(0.016)
	check(not _hint().visible, "hidden with nothing in reach")


# --- Online ------------------------------------------------------------------------------------


## The owner, 2026-12-30: "a player can pause the game in run, and select "online" which then shows the code".
## Every request the page sends, by name.
func _online_page() -> Array[StringName]:
	_setup(2)
	var asked: Array[StringName] = []
	_bus.online_open_requested.connect(func(_player: int) -> void: asked.append(&"open"))
	_bus.online_code_requested.connect(func(_player: int) -> void: asked.append(&"code"))
	_bus.online_close_requested.connect(func(_player: int) -> void: asked.append(&"close"))
	_open(0)
	_press(0, "Online")
	return asked


func _say_room(state: StringName, code: String = "", left_s: int = -1, reason: StringName = &"") -> void:
	_bus.online_room_changed.emit(state, code, left_s, reason)


func test_online_opens_the_room_and_shows_its_code() -> void:
	var asked: Array[StringName] = _online_page()
	check_equal(asked, [&"open"] as Array[StringName], "opening the page opens the party")
	check_equal(_names(), ["NewCode"], "nothing to close before there is a room")
	_say_room(EventsScript.ROOM_OPEN, "K7RMX", 900)
	check_equal(_names(), ["NewCode", "CloseRoom"], "a room: it can be closed")
	var room := _menu().get_node("Rows/Room") as RoomCodeScript
	for i in 30:
		room.step(1.0 / 60.0)
	check_equal(room.shown().code, "K7RMX", "its code")
	check_equal(room.shown().lines[1], "Works for 15 more minutes.", "and for how long")
	_press(0, "NewCode")
	check_equal(asked, [&"open", &"code"] as Array[StringName], "New code, at any time")
	_press(0, "CloseRoom")
	check_equal(asked, [&"open", &"code", &"close"] as Array[StringName], "Close the room")
	check_equal(_menu().page, PauseMenuScript.Page.MAIN, "and back to the main page")


func test_an_open_room_is_shown_again_not_opened_again() -> void:
	var asked: Array[StringName] = _online_page()
	_say_room(EventsScript.ROOM_OPEN, "K7RMX", 900)
	_do(0, &"back")
	_press(0, "Online")
	check_equal(asked, [&"open"] as Array[StringName], "the room stays open behind the page")


func test_a_code_that_ran_out_says_so_and_a_new_one_is_a_press_away() -> void:
	_online_page()
	_say_room(EventsScript.ROOM_OPEN, "K7RMX", 900)
	_say_room(EventsScript.ROOM_GONE, "", -1, OnlineWhy.CODE_RAN_OUT)
	var room := _menu().get_node("Rows/Room") as RoomCodeScript
	for i in 30:
		room.step(1.0 / 60.0)
	check_equal([room.shown().code, room.shown().gone], ["", PackedStringArray(["The code has run out."])], "said")
	check_equal(_names(), ["NewCode"], "New code is there")


# --- Main menu and Leave game ------------------------------------------------------------------


## "Main menu" (online lobby: a machine whose host left joins another room from the menu): the
## menu closes and lets the game go first, then `main_menu_requested` asks this machine to leave,
## and the HUD itself shows the main menu again with no panel or menu over it. Two seats, seat 1
## pressed it; what the bus said in order.
func _main_menu_pressed() -> Array[String]:
	_setup(2)
	var heard: Array[String] = []
	_bus.pause_requested.connect(func(player: int, on: int) -> void: heard.append("pause %d %d" % [player, on]))
	# Heard before the HUD's own handler (which closes every menu too), so the order is the menu's.
	var hud_heard := Callable(_hud, &"_on_main_menu_requested")
	ViewLater.unhear(_bus.main_menu_requested, hud_heard)
	_bus.main_menu_requested.connect(func(player: int) -> void: heard.append("menu %d" % player))
	ViewLater.hear(_bus.main_menu_requested, hud_heard)
	_open(1)
	heard.clear()
	_press(1, "MainMenu")
	return heard


func test_main_menu_closes_the_pause_menu() -> void:
	_main_menu_pressed()
	check(not _menu().is_open() and not _stops, "Main menu closes the menu and lets the game go")


func test_main_menu_lets_the_game_go_before_this_machine_leaves() -> void:
	# First: while a replay file plays the menu's closing unpauses the tree itself, which it no
	# longer does once the replay has ended on the way out.
	check_equal(_main_menu_pressed(), ["pause 1 0", "menu 1"] as Array[String], "first the game is let go, then this machine leaves")


func test_main_menu_shows_the_main_menu_as_the_current_scene() -> void:
	_main_menu_pressed()
	var shown: Node = current_scene
	check(shown != null and shown.name == MENU_STAND_IN and shown.get_parent() == root, "the main menu is the current scene")


func test_main_menu_leaves_no_panel_over_it() -> void:
	_main_menu_pressed()
	check(not _hud.get_panel(0).visible and not _hud.get_panel(1).visible, "no panel is left over it")


## "Leave game" (items I2, in place of the `leave` action): the menu closes and lets the game go
## first, then `seat_leave_requested` for the seat that opened it, whose device the input layer lets
## go (`device_left`: the seat's LEAVE in its next frame); the other seat plays on. Two seats, seat
## 1 pressed it; what the bus said in order.
func _left_game() -> Array[String]:
	_setup(2)
	_at_gamepads(2)
	var heard: Array[String] = []
	_bus.pause_requested.connect(func(player: int, on: int) -> void: heard.append("pause %d %d" % [player, on]))
	# Heard before the input layer, so the order is the menu's.
	_bus.seat_leave_requested.connect(func(player: int) -> void: heard.append("leave %d" % player))
	# The input layer hears the request once it is in the tree, as the autoload is.
	root.add_child(_input)
	await process_frame
	_bus.device_left.connect(func(player: int, _device: int) -> void: heard.append("gone %d" % player))
	_open(1)
	heard.clear()
	_press(1, "LeaveGame")
	return heard


func test_leave_game_closes_the_pause_menu() -> void:
	await _left_game()
	check(not _menu().is_open() and not _stops, "Leave game closes the menu and lets the game go")


func test_leave_game_lets_the_game_go_before_the_seat_leaves() -> void:
	check_equal(await _left_game(), ["pause 1 0", "leave 1", "gone 1"] as Array[String], "first the game is let go, then the seat leaves")


func test_leave_game_lets_the_seat_that_opened_the_menu_go() -> void:
	await _left_game()
	check(not _input.is_joined(1), "the seat that opened the menu is gone")


func test_leave_game_leaves_the_other_seat_playing() -> void:
	await _left_game()
	check(_input.is_joined(0), "the other seat plays on")


# --- A seat waiting for its gamepad ------------------------------------------------------------
# The owner, 2026-11-13: while the game waits for a seat's unplugged gamepad, the HUD says whose
# controller is gone (the pad line, from co-op's `pad_wait_changed`), the waiting seat's own pause
# menu closes, and the menu another player opens lets the waiting seat leave.


## Two players of this machine: seat 0 on gamepad 0, seat 1 on gamepad 3 (named `pad_name` by the system),
## the input layer in the tree.
func _pad_seats(pad_name: String = "") -> void:
	_setup(1)
	if pad_name != "":
		_input.joy_name_provider = func(_device: int) -> String: return pad_name
	_at_gamepads(1)
	root.add_child(_input)
	await process_frame
	var join := InputEventJoypadButton.new()
	join.device = 3
	join.button_index = JOY_BUTTON_A
	join.pressed = true
	_input.handle_event(join)
	_bus.player_joined.emit(1)
	check_equal(_input.player_of(3), 1, "the gamepad sits on seat 1")


## `_pad_seats` with seat 1's pause menu open, then its gamepad gone and co-op saying seat 1 waits.
func _seat_one_waits() -> void:
	await _pad_seats()
	var start := InputEventJoypadButton.new()
	start.device = 3
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	_input.handle_event(start)
	# A pad's Start acts as it is let go (the developer menu's combo, hud/menus/dev/dev_combo.gd).
	var up := start.duplicate() as InputEventJoypadButton
	up.pressed = false
	_input.handle_event(up)
	_frame()
	check_equal(_menu().owner_player, 1, "seat 1 opened the pause menu")
	_input._on_joy_connection_changed(3, false)
	# Co-op's part, done here: the waiting seats said.
	_bus.pad_wait_changed.emit(1 << 1)


## `_seat_one_waits` with seat 0's menu open.
func _other_menu_while_seat_one_waits() -> void:
	await _seat_one_waits()
	_open(0)


func test_no_pad_line_while_every_seat_has_its_device() -> void:
	await _pad_seats()
	check(not _hud.get_pad_line().visible, "no line while every seat has its device")


func test_a_waiting_seats_own_menu_closes() -> void:
	await _seat_one_waits()
	check(not _menu().is_open(), "the waiting seat's menu closes: it cannot work it")


func test_the_pad_line_names_the_waiting_seat() -> void:
	await _seat_one_waits()
	var line: Label = _hud.get_pad_line()
	check(line.visible and line.text.contains("P2:") and not line.text.contains("P1:"), "the line names the seat: %s" % line.text)


func test_another_players_menu_offers_the_waiting_seats_leave() -> void:
	await _other_menu_while_seat_one_waits()
	check(_menu().owner_player == 0 and _names().has("LeaveWaiting"), "the menu offers the waiting seat's leave: %s" % [_names()])
	check(_text_of("LeaveWaiting").contains("P2"), "naming the seat: %s" % _text_of("LeaveWaiting"))


func test_leave_waiting_lets_only_the_waiting_seat_go() -> void:
	await _other_menu_while_seat_one_waits()
	_press(0, "LeaveWaiting")
	check(not _input.is_joined(1) and _input.is_joined(0), "only the waiting seat left")


func test_the_menu_stays_open_after_leave_waiting() -> void:
	await _other_menu_while_seat_one_waits()
	_press(0, "LeaveWaiting")
	check(_menu().is_open(), "the menu stays open")
	await process_frame
	check(not _names().has("LeaveGame") and _focused("Resume"), "one alone now: no Leave game")


func test_the_leave_waiting_row_goes_at_once() -> void:
	await _other_menu_while_seat_one_waits()
	_press(0, "LeaveWaiting")
	check(not _names().has("LeaveWaiting"), "the row goes at once, so a second press asks nothing")


func test_with_nobody_waiting_no_line_and_no_row_show() -> void:
	await _other_menu_while_seat_one_waits()
	_bus.pad_wait_changed.emit(0)
	check(not _hud.get_pad_line().visible and not _names().has("LeaveWaiting"), "nobody waits: no line, no row: %s" % [_names()])


func test_another_machines_waiting_seat_is_named_not_offered() -> void:
	# A seat that waits on another machine is not this menu's to let go.
	await _other_menu_while_seat_one_waits()
	_bus.pad_wait_changed.emit(1 << 2)
	var line: Label = _hud.get_pad_line()
	check(line.visible and line.text.contains("P3"), "another machine's waiting seat is named: %s" % line.text)
	check(not _names().has("LeaveWaiting"), "not offered: %s" % [_names()])


func test_back_at_the_main_menu_no_pad_line_stays() -> void:
	await _seat_one_waits()
	_bus.main_menu_requested.emit(0)
	check(not _hud.get_pad_line().visible, "back at the main menu no line stays")


func test_a_waiting_seats_builder_closes() -> void:
	# As when a device left: the builder closes and frees the seat.
	_setup(2)
	_hud.get_radial(1).open_builder()
	check(_hud.get_radial(1).is_open(), "seat 1's builder is open")
	_bus.pad_wait_changed.emit(1 << 1)
	check(not _hud.get_radial(1).is_open() and not _input.is_captured(1), "a waiting seat's builder closes and frees it")


# --- Simulation thread (perf plan T4-11j) ---------------------------------------------------------
# "Simulation thread (experimental): On" on the Performance tab of a desktop (on by default since the
# owner's word of 2026-12-14): accept flips it and
# saves it, nothing is sent and nothing in the game changes (the game read the setting as it
# started: `SimThreadSetting.at_start`); while the saved choice is not the game's the row says it
# takes hold at the next start (on the web: after a reload). Never made where the thread cannot be
# (a build without threads).


## The row's words for `on` saved, as the game runs now (threaded or not: the suite may run threaded).
func _sim_thread_words(on: bool) -> String:
	var running: bool = _menu().sim_thread_running()
	return "Simulation thread (experimental): %s%s" % ["On" if on else "Off", " (next start)" if on != running else ""]


func test_the_simulation_thread_row_is_on_and_marked_experimental() -> void:
	_settings()
	check(SimThreadSetting.DEFAULT, "on by default (the owner, 2026-12-14)")
	check_equal(_text_of("SimThread").trim_prefix("> "), _sim_thread_words(true), "the row at the start (nothing saved: on)")
	check(_text_of("SimThread").trim_prefix("> ").begins_with("Simulation thread (experimental): On"), "on by default, marked experimental")


func test_the_simulation_thread_switch_is_saved_and_changes_nothing_in_this_run() -> void:
	var tick: Node = root.get_node(^"Tick")
	var asked: bool = bool(tick.get(&"thread_asked"))
	var threaded: bool = bool(tick.get(&"threaded"))
	var at_start: bool = SimThreadSetting.at_start()
	_settings()
	var heard_before: Dictionary = _heard.duplicate(true)
	_press(0, "SimThread")
	check_equal(_text_of("SimThread").trim_prefix("> "), _sim_thread_words(false), "flipped off: it takes hold at the next start, if the game runs otherwise")
	check(not SimThreadSetting.saved(SettingsFile.new(SAVE_PATH)), "the save holds it off")
	check_equal(_heard, heard_before, "nothing is sent")
	check(SimThreadSetting.at_start() == at_start, "the game's own reading is as it started")
	check(bool(tick.get(&"thread_asked")) == asked and bool(tick.get(&"threaded")) == threaded, "the game's Tick is as it was")
	_press(0, "SimThread")
	check_equal(_text_of("SimThread").trim_prefix("> "), _sim_thread_words(true), "flipped back")
	check(SimThreadSetting.saved(SettingsFile.new(SAVE_PATH)), "the save holds it on")


func test_a_later_menu_shows_the_saved_simulation_thread() -> void:
	_settings()
	_press(0, "SimThread")
	_setup(1)
	_open()
	_press(0, "Settings")
	check(not _menu().sim_thread, "a later menu starts with the saved choice (off)")
	check_equal(_text_of("SimThread").trim_prefix("> "), _sim_thread_words(false), "and says when it takes hold")


func test_no_simulation_thread_row_where_threads_are_not() -> void:
	_setup(1, false)
	_open()
	_press(0, "Settings")
	check(_menu().button("SimThread") == null, "no row is made (a build without threads)")
	_reach(0, "EffectSlots")
	check_equal(_names(), ["EffectSlots", "MoteCap", "MoteDensity", "TaillessMotes", "ShotCap"], "the Performance tab without it")


func test_the_simulation_thread_row_compares_with_how_the_game_runs() -> void:
	var tick: Node = root.get_node(^"Tick")
	var was: bool = bool(tick.get(&"threaded"))
	_settings()
	# On by default (nothing saved). The game's Tick runs threaded (as a machine whose thread started): no note.
	tick.set(&"threaded", true)
	_do(0, &"back")
	_press(0, "Settings")
	check(_text_of("SimThread").ends_with("Simulation thread (experimental): On"), "on and running: no note: %s" % _text_of("SimThread"))
	# Asked on, but the thread did not start: the note stays.
	tick.set(&"threaded", false)
	_do(0, &"back")
	_press(0, "Settings")
	check(_text_of("SimThread").ends_with("On (next start)"), "on saved, the game on one thread: the note: %s" % _text_of("SimThread"))
	tick.set(&"threaded", was)


func test_on_the_web_the_simulation_thread_takes_hold_after_a_reload() -> void:
	var tick: Node = root.get_node(^"Tick")
	var was: bool = bool(tick.get(&"threaded"))
	# The web's words (a reload is its next start; the save is the browser's).
	_setup(1, true, PauseMenuScript.AFTER_RELOAD)
	_open()
	_press(0, "Settings")
	tick.set(&"threaded", false)
	_reach(0, "SimThread")
	# Off, then on again: saved on.
	_press(0, "SimThread")
	_press(0, "SimThread")
	check(_text_of("SimThread").ends_with("Simulation thread (experimental): On (after reload)"), "saved on, the game on one thread (not started yet, or its start given up): %s" % _text_of("SimThread"))
	check(SimThreadSetting.saved(SettingsFile.new(SAVE_PATH)), "the save holds it")
	tick.set(&"threaded", true)
	_do(0, &"back")
	_press(0, "Settings")
	check(_text_of("SimThread").ends_with("Simulation thread (experimental): On"), "on and running: no note: %s" % _text_of("SimThread"))
	tick.set(&"threaded", was)


func test_a_simulation_thread_that_would_not_start_says_so() -> void:
	var tick: Node = root.get_node(^"Tick")
	var was_threaded: bool = bool(tick.get(&"threaded"))
	var was_thread: TickThread = tick.get(&"thread") as TickThread
	# A thread whose start was given up (the web's bounded start; here its stand-in, held).
	var late := TickThread.new()
	late.bounded = true
	late.hold_start = true
	check(not late.start(), "its start is given up")
	tick.set(&"threaded", false)
	tick.set(&"thread", late)
	_settings()
	# On by default (nothing saved).
	check(_text_of("SimThread").ends_with("Simulation thread (experimental): On (would not start)"), "saved on, the start given up: %s" % _text_of("SimThread"))
	_press(0, "SimThread")
	check(_text_of("SimThread").ends_with("Simulation thread (experimental): Off"), "saved off: no note: %s" % _text_of("SimThread"))
	tick.set(&"thread", was_thread)
	tick.set(&"threaded", was_threaded)
	late.release_start()
	for i in 2000:
		if not late.is_alive():
			break
		OS.delay_usec(1000)
	late.end()
	check(late.is_joined(), "the late thread ended and joined")


## "Pause on big hits" flipped is asked for in the run playing by the seat that opened the menu (a command,
## the owner, 2026-12-14), each way; loading the saved choice asks nothing of a run.
func test_a_hit_stop_flip_is_asked_for_in_the_run_by_the_seat_that_opened_the_menu() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	_settings()
	check(_hit_stop_requests.is_empty(), "nothing asked as the menu loads")
	_press(0, "HitStop")
	check(_hit_stop_requests == [[0, 0]], "off asked for in the run, got %s" % [_hit_stop_requests])
	_press(0, "HitStop")
	check(_hit_stop_requests == [[0, 0], [0, 1]], "and on again, got %s" % [_hit_stop_requests])


## "30 ticks a second (experimental)" (the owner's trial of 2026-12-14): off at the start; flipped, it
## is saved and sent (`sim_rate_changed`), so the next run plays at 30; loading the saved choice sends
## nothing (the frames service read it, and `--sim-rate`, as the game started) and asks nothing of the
## run playing.
func test_the_sim_rate_switch_is_saved_and_sent_for_the_next_run() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	_settings()
	check(_text_of("SimRate").ends_with("30 ticks a second (experimental): Off"), "off at the start: %s" % _text_of("SimRate"))
	check((_heard["SimRate"] as Array).is_empty(), "nothing sent as the menu loads")
	_press(0, "SimRate")
	check_equal(_heard["SimRate"], [true], "sent on")
	check(_hit_stop_requests.is_empty(), "nothing asked of the run playing")
	_setup(1)
	_settings()
	check(_text_of("SimRate").ends_with("30 ticks a second (experimental): On"), "the saved choice shown: %s" % _text_of("SimRate"))
	check_equal(_heard["SimRate"], [], "and nothing sent as it loads")


func _words(node_name: String) -> String:
	var label := _menu().find_child(node_name, true, false) as Label
	return label.text if label.visible else ""


## In a run the main page says what becomes of it, and lets it be given up, asked first (the owner, 2026-12-30).
func test_a_run_is_given_up_after_a_question() -> void:
	_setup(2)
	var given: Array[int] = []
	_bus.run_give_up_requested.connect(func(player: int) -> void: given.append(player))
	_open()
	check(not _names().has("GiveUp") and _words("Standing") == "", "out of a run neither")
	_menu().close_menu()
	_bus.run_begun.emit(&"crypt", 2)
	for told: Array in [[RunKeeperScript.Standing.NOT_YET, "next room"], [RunKeeperScript.Standing.SAVED, "start of this room"], [RunKeeperScript.Standing.FAILED, "went wrong"]]:
		_menu().run_standing = func() -> int: return told[0]
		_open(1)
		check(_words("Standing").contains(told[1]), "it says how the run stands: %s" % _words("Standing"))
		_menu().close_menu()
	_open(1)
	_press(1, "GiveUp")
	check_equal(_names(), ["KeepPlaying", "GiveUpNow"], "the question's answers")
	check(_focused("KeepPlaying") and _words("GiveUpCost").contains("lost run"), "with its cost, Keep playing first")
	_press(1, "KeepPlaying")
	check(_focused("GiveUp") and given.is_empty(), "nothing done")
	_press(1, "GiveUp")
	_press(1, "GiveUpNow")
	check_equal(given, [1], "given up")
	check(not _menu().is_open(), "the game goes on to its end")
	_bus.hub_changed.emit(true)
	_open()
	check(not _names().has("GiveUp"), "not in the hub")


## Won, with its ending still on: nothing is saved or given up any more, in a menu open already either.
func test_a_decided_run_is_not_given_up() -> void:
	_setup(1)
	_bus.run_begun.emit(&"crypt", 1)
	_menu().run_standing = func() -> int: return RunKeeperScript.Standing.SAVED
	_open()
	_press(0, "GiveUp")
	_bus.run_outcome_decided.emit(true)
	check_equal(_names(), MAIN_PAGE, "the main page, with no such row")
	check_equal(_words("Standing"), "", "and nothing of a save")
	check(_focused("Resume"), "a row focused")


## The last boss fell: for the seconds until the outcome is decided the run is not given up either.
func test_a_run_whose_ending_is_on_is_not_given_up() -> void:
	_setup(1)
	_bus.run_begun.emit(&"crypt", 1)
	_menu().run_standing = func() -> int: return RunKeeperScript.Standing.SAVED
	_open()
	check(_names().has("GiveUp"), "while it goes")
	_bus.ending_opened.emit(0, Vector2.ZERO, 0, true, false)
	check_equal(_names(), MAIN_PAGE, "no such row once the last boss fell")
	check_equal(_words("Standing"), "", "and nothing of a save")


## One alone reads "Leave game" as "I stop for today": that is Main menu's, which keeps the run (the owner, 2026-12-30).
func test_leaving_is_for_several_and_says_who() -> void:
	_setup(1)
	_at_gamepads(1)
	_open()
	check(not _names().has("LeaveGame"), "alone: Main menu alone")
	_setup(2)
	_at_gamepads(2)
	_open(1)
	check_equal(_text_of("LeaveGame"), "Player 2 leaves", "in the hub")
	_menu().close_menu()
	_bus.run_begun.emit(&"crypt", 2)
	_open(1)
	check_equal(_text_of("LeaveGame"), "Player 2 leaves, the wizard stays", "in a run")
	_input.leave(0)
	_bus.player_left.emit(0)
	check(not _names().has("LeaveGame"), "the other gone another way: alone, with the menu open")


## Online the others' seats are here too, on virtual devices: one alone on their machine is alone.
func test_players_on_other_machines_are_not_players_here() -> void:
	_setup(1)
	_at_gamepads(1)
	root.add_child(_input)
	await process_frame
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	var asked: Array[int] = []
	_bus.main_menu_requested.connect(func(player: int) -> void: asked.append(player))
	_open()
	check(not _names().has("LeaveGame"), "alone on this machine: Main menu alone")
	_menu().close_menu()
	_bus.seat_leave_requested.emit(0)
	await process_frame
	check_equal(asked, [0], "nobody of this machine plays any more: the main menu")


func test_the_last_seat_let_go_goes_to_the_main_menu() -> void:
	_setup(2)
	_at_gamepads(2)
	root.add_child(_input)
	await process_frame
	var asked: Array[int] = []
	_bus.main_menu_requested.connect(func(player: int) -> void: asked.append(player))
	_bus.seat_leave_requested.emit(1)
	await process_frame
	check(asked.is_empty(), "one still plays")
	_bus.seat_leave_requested.emit(0)
	await process_frame
	check_equal(asked, [0], "nobody does: the main menu")


func test_a_guest_cannot_give_the_run_up() -> void:
	_setup(1)
	_bus.run_begun.emit(&"crypt", 2)
	_menu().is_host = func() -> bool: return false
	_open()
	check_equal(_names(), ["Resume", "Settings", "MainMenu"], "its host's to do, and so is Online")


## docs/milestones/online-runs.md, step 5.
func test_a_lost_link_closes_the_menu_under_its_screen() -> void:
	_setup(1)
	_menu().open_menu(0)
	check(_menu().is_open(), "the menu is open")
	_bus.online_changed.emit(EventsScript.ONLINE_RETURNING, "", &"", {})
	check(not _menu().is_open(), "it goes as the link is lost")
	var screen: LostLinkScript = _hud.get_node("Root/LostLink") as LostLinkScript
	var alone: Button = screen.get("_alone") as Button
	check(screen.is_open, "and the screen that says so stands")
	check(not alone.has_focus(), "what was pressed in the menu presses nothing here")
	for i in ceili(LostLinkScript.QUIET_S * 60.0) + 1:
		screen.step(1.0 / 60.0)
	check(alone.has_focus(), "its first button has the focus once all is quiet")


## The A that presses the lost link's button is not also the game's.
func test_the_press_that_closes_the_lost_link_does_nothing_in_the_game() -> void:
	_setup(1)
	var took: Array[int] = []
	_bus.run_requested.connect(func(player: int) -> void: took.append(player))
	_hud._stone_lit = true
	_bus.online_changed.emit(EventsScript.ONLINE_RETURNING, "", &"", {})
	_frame()
	_input.send_virtual(0, &"take", 1.0)
	_bus.online_changed.emit(EventsScript.ONLINE_ENDED, "", &"", {})
	_hud.poll()
	check_equal(took, [] as Array[int], "the press was the screen's")
	_input.send_virtual(0, &"take", 0.0)
	_hud.poll()
	_input.send_virtual(0, &"take", 1.0)
	_hud.poll()
	check_equal(took, [0] as Array[int], "the next is the game's")

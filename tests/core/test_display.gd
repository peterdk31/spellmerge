extends "res://tests/support/suite.gd"
## `core/display` (the `Display` autoload): the `fullscreen` action (F11, Alt+Enter) and
## `toggle_fullscreen` switch the window between fullscreen and windowed, read from the window
## itself (owner, 2026-10-27: the web version must run in fullscreen). The window is faked:
## headless has none.
const DisplayScript := preload("res://core/display/display.gd")

var _mode: int = DisplayServer.WINDOW_MODE_WINDOWED
var _sets: Array[int] = []


func _display() -> DisplayScript:
	_mode = DisplayServer.WINDOW_MODE_WINDOWED
	_sets.clear()
	var display: DisplayScript = own(DisplayScript.new()) as DisplayScript
	display.get_mode = func() -> int: return _mode
	display.set_mode = func(mode: int) -> void:
		_mode = mode
		_sets.append(mode)
	return display


func test_toggle_goes_fullscreen_and_back() -> void:
	var display: DisplayScript = _display()
	var heard: Array[bool] = []
	display.fullscreen_changed.connect(func(on: bool) -> void: heard.append(on))
	check(not display.is_fullscreen(), "a window to start with")
	display.toggle_fullscreen()
	check(display.is_fullscreen(), "fullscreen")
	check_equal(_sets, [DisplayServer.WINDOW_MODE_FULLSCREEN] as Array[int], "it asked for fullscreen")
	display.toggle_fullscreen()
	check(not display.is_fullscreen(), "and back to a window")
	check_equal(heard, [true, false] as Array[bool], "told both times")


func test_it_reads_the_window_itself() -> void:
	var display: DisplayScript = _display()
	display.toggle_fullscreen()
	_mode = DisplayServer.WINDOW_MODE_WINDOWED
	check(not display.is_fullscreen(), "a browser leaving fullscreen on its own is seen")
	display.toggle_fullscreen()
	check(display.is_fullscreen(), "so the next toggle goes back in, not out")


func test_setting_what_it_is_changes_nothing() -> void:
	var display: DisplayScript = _display()
	display.set_fullscreen(false)
	check(_sets.is_empty(), "already windowed: no call")


func test_the_action_is_bound_to_f11_and_alt_enter() -> void:
	check(InputMap.has_action(&"fullscreen"), "the fullscreen action exists")
	var keys: Array[String] = []
	for event: InputEvent in InputMap.action_get_events(&"fullscreen"):
		var key := event as InputEventKey
		if key != null:
			keys.append(("Alt+" if key.alt_pressed else "") + OS.get_keycode_string(key.physical_keycode))
	check(keys.has("F11") and keys.has("Alt+Enter"), "F11 and Alt+Enter (got %s)" % [keys])


func test_the_action_toggles() -> void:
	var display: DisplayScript = _display()
	root.add_child(display)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_F11
	press.pressed = true
	display._unhandled_input(press)
	check(display.is_fullscreen(), "F11 fills the screen")


## The owner's decision of 2026-11-25: whole numbers where they fill the screen, a fraction (aspect
## kept, hard pixels) where they would leave it mostly empty: 1080p shows the 1280 x 720 picture 1.5
## times; 720p, 1440p and 4K stay whole; a 1366 x 768 laptop keeps its thin borders; a window smaller
## than the picture shrinks it.
func test_the_picture_is_stretched_by_whole_numbers_unless_they_leave_the_screen_empty() -> void:
	var picture := Vector2(1280.0, 720.0)
	var whole: int = Window.CONTENT_SCALE_STRETCH_INTEGER
	var fraction: int = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	check_equal(int(DisplayScript.stretch_for(Vector2(1280.0, 720.0), picture)), whole, "720p: once")
	check_equal(int(DisplayScript.stretch_for(Vector2(1920.0, 1080.0), picture)), fraction, "1080p: 1.5 times, not once in a frame")
	check_equal(int(DisplayScript.stretch_for(Vector2(2560.0, 1440.0), picture)), whole, "1440p: twice")
	check_equal(int(DisplayScript.stretch_for(Vector2(3840.0, 2160.0), picture)), whole, "4K: three times")
	check_equal(int(DisplayScript.stretch_for(Vector2(1366.0, 768.0), picture)), whole, "1366 x 768: once, nearly full")
	check_equal(int(DisplayScript.stretch_for(Vector2(1920.0, 1200.0), picture)), fraction, "1920 x 1200: a fraction")
	check_equal(int(DisplayScript.stretch_for(Vector2(1000.0, 600.0), picture)), fraction, "a small window: shrunk")
	var root_window: Window = root
	check_equal(int(root_window.content_scale_stretch), int(DisplayScript.stretch_for(Vector2(root_window.size), Vector2(root_window.content_scale_size))), "the game's window follows the rule")


func test_a_filled_window_has_no_bars_and_pixels_as_large_as_before() -> void:
	var picture := Vector2(1280.0, 720.0)
	check_equal(DisplayScript.filled_size(Vector2(3840.0, 2160.0), picture), Vector2i(1280, 720), "4K: the picture itself, three times")
	check_equal(DisplayScript.filled_size(Vector2(1366.0, 768.0), picture), Vector2i(1366, 768), "a laptop: its thin borders filled, once")
	check_equal(DisplayScript.filled_size(Vector2(3440.0, 1440.0), picture), Vector2i(1720, 720), "ultrawide: wider, twice")
	check_equal(DisplayScript.filled_size(Vector2(1920.0, 1080.0), picture), Vector2i(1280, 720), "a fraction: left to the engine, which grows it to the shape")


func test_filling_the_window_is_put_back_as_it_was() -> void:
	var display: DisplayScript = _display()
	root.add_child(display)
	var was: Vector2i = root.content_scale_size
	var aspect: int = root.content_scale_aspect
	display.fill_window(true)
	check_equal(int(root.content_scale_aspect), int(Window.CONTENT_SCALE_ASPECT_EXPAND), "the picture takes the window's shape")
	display.fill_window(true)
	display.fill_window(false)
	check_equal(root.content_scale_size, was, "the picture's size again")
	check_equal(int(root.content_scale_aspect), aspect, "and its shape, asked twice or not")


## A window grown by less than a whole factor only grows its bars, which the engine does not tell of
## with `size_changed`: the filled picture kept its old size.
func test_a_filled_window_grown_a_little_stays_filled() -> void:
	var display: DisplayScript = _display()
	root.add_child(display)
	var was: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	display.fill_window(true)
	root.size = Vector2i(1366, 768)
	await process_frame
	await process_frame
	check_equal(root.content_scale_size, Vector2i(1366, 768), "the picture grew with it")
	display.fill_window(false)
	root.size = was


## The engine sends no `size_changed` while the picture keeps its size, so a window grown from 720p to 1080p
## kept the picture at its own size in the middle, and one shrunk from 4K kept whole numbers.
func test_a_window_grown_or_shrunk_is_fitted_again() -> void:
	var display: DisplayScript = _display()
	root.add_child(display)
	var was: Vector2i = root.size
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(3840, 2160), Vector2i(3840, 2000), Vector2i(1280, 720)]:
		root.size = size
		await process_frame
		await process_frame
		check_equal(int(root.content_scale_stretch), int(DisplayScript.stretch_for(Vector2(size), Vector2(root.content_scale_size))), "%s" % size)
	root.size = was


## The frame rate (`FrameCap`; the owner, 2026-12-14): 60 on the web and the display's rate on the
## desktop by default, a saved choice taken as the game starts (`take_saved_frame_cap`) as
## `Engine.max_fps`, and the menu's as it changes (`set_frame_cap`); an unknown saved mode: the default.
func test_the_frame_rate_saved_is_applied_at_the_start_and_defaults_by_platform() -> void:
	var was: int = Engine.max_fps
	var display: DisplayScript = _display()
	var path: String = "user://test_display_frame_cap.cfg"
	DirAccess.remove_absolute(path)
	var settings := SettingsFile.new(path)
	check_equal(display.take_saved_frame_cap(settings, true), FrameCap.CAP_60, "the web: 60 unless chosen")
	check_equal(Engine.max_fps, 60, "capped at 60")
	check_equal(display.take_saved_frame_cap(settings, false), FrameCap.DISPLAY, "the desktop: the display's rate")
	check_equal(Engine.max_fps, 60, "none saved: the engine's own left as it was (an engine --max-fps kept)")
	settings.set_setting(FrameCap.KEY, FrameCap.DISPLAY)
	display.take_saved_frame_cap(SettingsFile.new(path), true)
	check_equal(Engine.max_fps, 0, "Display chosen: no cap")
	settings.set_setting(FrameCap.KEY, FrameCap.CAP_120)
	check_equal(display.take_saved_frame_cap(SettingsFile.new(path), true), FrameCap.CAP_120, "a saved choice is taken as the game starts")
	check_equal(Engine.max_fps, 120, "capped at 120")
	settings.set_setting(FrameCap.KEY, 9)
	check_equal(display.take_saved_frame_cap(SettingsFile.new(path), true), FrameCap.CAP_60, "an unknown saved mode: the default")
	settings.set_setting(FrameCap.KEY, "fast")
	check_equal(display.take_saved_frame_cap(SettingsFile.new(path), false), FrameCap.DISPLAY, "a saved value of another type: the default")
	display.set_frame_cap(FrameCap.DISPLAY)
	check_equal(Engine.max_fps, 0, "the menu's choice applied")
	check_equal(FrameCap.max_fps_of(FrameCap.CAP_60), 60, "60")
	check_equal(FrameCap.WORDS, ["60", "120", "Display"] as Array[String], "the menu's words")
	DirAccess.remove_absolute(path)
	Engine.max_fps = was


## A test or a benchmark keeps its own frame rate: the saved one is not applied when nobody plays.
func test_nobody_playing_keeps_its_own_frame_rate() -> void:
	var was: int = Engine.max_fps
	Engine.max_fps = 37
	var display: DisplayScript = _display()
	root.add_child(display)
	check_equal(Engine.max_fps, 37, "under a test script: untouched")
	Engine.max_fps = was


## Who enlarges the picture on the web (`PictureEnlarging`) is said in the window's title, in the words the
## page's script looks for (both web presets' `html/head_include`); the default leaves the title alone.
func test_the_page_is_told_who_enlarges_the_picture_by_the_title() -> void:
	var display: DisplayScript = _display()
	var titles: Array[String] = []
	display.set_title = func(title: String) -> void: titles.append(title)
	var path: String = "user://test_display_picture_enlarging.cfg"
	DirAccess.remove_absolute(path)
	var settings := SettingsFile.new(path)
	check_equal(display.take_saved_picture_enlarging(settings), PictureEnlarging.GAME, "the game unless chosen")
	check_equal(titles, [] as Array[String], "and the title left alone")
	settings.set_setting(PictureEnlarging.KEY, PictureEnlarging.BROWSER)
	check_equal(display.take_saved_picture_enlarging(SettingsFile.new(path)), PictureEnlarging.BROWSER, "a saved choice is taken as the game starts")
	display.set_picture_enlarging(PictureEnlarging.GAME)
	var name: String = String(ProjectSettings.get_setting("application/config/name"))
	check_equal(titles, [name + " " + PictureEnlarging.TITLE_END, name] as Array[String], "the title says it, and no more once it is the game again")
	for wrong: Variant in [9, -1, "fast"]:
		settings.set_setting(PictureEnlarging.KEY, wrong)
		check_equal(PictureEnlarging.saved(SettingsFile.new(path)), PictureEnlarging.DEFAULT, "an unknown saved value (%s): the default" % wrong)
	DirAccess.remove_absolute(path)
	var presets := ConfigFile.new()
	check_equal(presets.load("res://export_presets.cfg"), OK, "the presets load")
	var heads: int = 0
	for section: String in presets.get_sections():
		if String(presets.get_value(section, "platform", "")) == "Web":
			heads += 1
			check(String(presets.get_value(section + ".options", "html/head_include", "")).contains("document.title.endsWith('%s')" % PictureEnlarging.TITLE_END), "%s: the page's script looks for the same words" % section)
	check_equal(heads, 2, "the web's presets")


## The saved choice is said once the engine has titled its window, which it does after every autoload is
## ready: said before, the engine's title took its place and a reload of the page forgot the choice.
func test_the_saved_picture_enlarging_is_said_after_the_engines_own_title() -> void:
	var path: String = "user://test_display_enlarging_start.cfg"
	SettingsFile.new(path).set_setting(PictureEnlarging.KEY, PictureEnlarging.BROWSER)
	var display: DisplayScript = _display()
	var titles: Array[String] = []
	display.set_title = func(title: String) -> void: titles.append(title)
	check(display.enlarging_settings == null, "off the web nothing is read")
	display.enlarging_settings = SettingsFile.new(path)
	root.add_child(display)
	check_equal(titles.size(), 0, "not as the autoload starts")
	await process_frame
	await process_frame
	check(titles.size() == 1 and titles[0].ends_with(PictureEnlarging.TITLE_END), "at the first frame, once: %s" % [titles])
	DirAccess.remove_absolute(path)

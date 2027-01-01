extends Node
## The game window (owner, 2026-10-27: the web version must run in fullscreen). One autoload,
## `Display`. The `fullscreen` action (F11, or Alt+Enter, which a browser leaves to the page)
## toggles fullscreen anywhere, menus and play alike; the pause menu's Settings page has the same
## switch. `is_fullscreen()` reads the window itself, so a browser leaving fullscreen on its own
## (Escape) is seen at once.
##
## On the web the page asks the browser (`requestFullscreen`), which only allows it right after a
## key press or a click on the page: a gamepad button does not count, so on the web the switch is
## worked with the keyboard or the mouse. The web export already fills the browser window
## (`html/canvas_resize_policy` 2, adaptive); this makes it fill the screen.
##
## **How the picture is stretched to the window** (the owner's decision of 2026-11-25; docs/STYLE.md,
## "The picture and the art's detail"): the 1280 x 720 picture is drawn to the window by whole
## numbers (project.godot), unless that leaves the window mostly empty: where the largest whole
## number fills less than FILL_LEAST of the window's width or height the picture is stretched by the
## largest factor that fits, its aspect kept and its pixels hard (nearest), so a 1920 x 1080 screen
## shows it 1.5 times, each picture pixel 1 or 2 screen pixels. A 2560 x 1440 or 3840 x 2160 screen
## stays at 2 and 3. `stretch_for(window, picture)` decides, every time the window's size changes (`_process` watches it).
## View only: nothing in the game reads it. A screen whose picture goes on past 16:9 (the main menu's)
## asks for the whole window with `fill_window(true)`: the picture then grows to the window's own shape at
## the same factor, with no bars, until `fill_window(false)`.
##
## It also makes the game's pixel font every theme's default as the game starts (`PixelFont.install`),
## sets the HUD's thin text roles on the project theme (`UiText.install`), and applies the "Text
## size" setting to them as it changes (`text_size_changed`, `UiText.apply`).
##
## **The frame rate** (`FrameCap`, core/settings; the owner, 2026-12-14): the saved choice is applied as
## the game starts (`take_saved_frame_cap`: 60 on the web, the display's rate on the desktop unless
## chosen), and the pause menu's as it changes (`frame_cap_changed`), as `Engine.max_fps`. Not when
## nobody is there to play (`CommandLine.automated`: a test, a bot or a benchmark keeps its own).
##
## **Who enlarges the picture on the web** (`PictureEnlarging`, core/settings): the saved choice is applied
## as the game starts and the pause menu's as it changes, by the window's title, which the page reads.

## Fullscreen went on or off through `set_fullscreen` (the window may also leave on its own).
signal fullscreen_changed(on: bool)

## The least share of the window's width or height that whole-number scaling must fill; below it the
## picture is stretched by a fraction (1280 x 720 at 1 on 1920 x 1080 fills two thirds; on a
## 1366 x 768 laptop 94%, which stays whole).
const FILL_LEAST: float = 0.85

## How the window mode is read and set; tests swap them for fakes (headless has no window).
var get_mode: Callable = DisplayServer.window_get_mode
var set_mode: Callable = DisplayServer.window_set_mode
## How the window's title is set (`set_picture_enlarging`); tests swap it.
var set_title: Callable = DisplayServer.window_set_title
## Where the saved "Picture enlarged by" is read as the game starts (null off the web, which has no such
## setting; a test gives its own before this is in the tree).
var enlarging_settings: SettingsFile = SettingsFile.new() if PictureEnlarging.shown() else null
## Whether the picture fills the window now (`fill_window`), and the picture's size when it does not.
var _filling: bool = false
var _unfilled: Vector2i = Vector2i.ZERO
## The window's size the picture was last fitted to.
var _fitted_to: Vector2i = Vector2i.ZERO


func _enter_tree() -> void:
	# The game's pixel font, the default of every theme before anything draws text (core/display/pixel_font.gd).
	PixelFont.install()
	# The HUD's thin text roles on the project theme (core/display/ui_text.gd).
	UiText.install()


func _ready() -> void:
	# Works while the game is paused (the pause menu has the switch).
	process_mode = Node.PROCESS_MODE_ALWAYS
	var events: EventBus = EventBus.of(self)
	if events != null:
		ViewLater.hear(events.text_size_changed, UiText.apply)
		ViewLater.hear(events.frame_cap_changed, set_frame_cap)
		ViewLater.hear(events.picture_enlarging_changed, set_picture_enlarging)
	if enlarging_settings != null:
		# At the first frame: the engine titles its window itself once the autoloads are ready.
		get_tree().process_frame.connect(take_saved_picture_enlarging.bind(enlarging_settings), CONNECT_ONE_SHOT)
	if not CommandLine.automated():
		take_saved_frame_cap(SettingsFile.new(), OS.has_feature("web"))
	var window: Window = get_tree().root
	window.size_changed.connect(_fit_stretch)
	_fit_stretch()


## Whole-number or fractional stretching for a window of `window` px showing a picture of `picture`
## px (`Window.CONTENT_SCALE_STRETCH_*`): whole numbers while the largest that fits fills at least
## FILL_LEAST of the window's width or height, and the picture fits at least once; a fraction
## otherwise.
static func stretch_for(window: Vector2, picture: Vector2) -> Window.ContentScaleStretch:
	if picture.x <= 0.0 or picture.y <= 0.0 or window.x <= 0.0 or window.y <= 0.0:
		return Window.CONTENT_SCALE_STRETCH_INTEGER
	var fit: float = minf(window.x / picture.x, window.y / picture.y)
	var whole: float = floorf(fit + 0.0001)
	if whole < 1.0:
		return Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	var filled: float = maxf(picture.x * whole / window.x, picture.y * whole / window.y)
	return Window.CONTENT_SCALE_STRETCH_INTEGER if filled >= FILL_LEAST else Window.CONTENT_SCALE_STRETCH_FRACTIONAL


## The size of the picture that fills a window of `window` px with no bars, its pixels as large as
## `stretch_for` makes a `picture`'s: `picture` itself where a fraction stretches it (the engine then
## grows it to the window's shape), else as many whole pixels as the window has room for.
static func filled_size(window: Vector2, picture: Vector2) -> Vector2i:
	if stretch_for(window, picture) == Window.CONTENT_SCALE_STRETCH_FRACTIONAL or picture.x <= 0.0 or picture.y <= 0.0:
		return Vector2i(picture)
	var whole: float = maxf(floorf(minf(window.x / picture.x, window.y / picture.y) + 0.0001), 1.0)
	return Vector2i((window / whole).floor())


## Shows the picture over the whole window, wider or taller than 16:9 where the window is (`on`), or in
## its own shape with bars again.
func fill_window(on: bool) -> void:
	if on == _filling:
		return
	_filling = on
	var window: Window = get_tree().root
	if on:
		_unfilled = window.content_scale_size
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if on else Window.CONTENT_SCALE_ASPECT_KEEP
	if not on:
		window.content_scale_size = _unfilled
	_fit_stretch()


## The window's size is watched: the engine sends no `size_changed` while the picture keeps its own size,
## though the window may have grown or shrunk past where whole numbers still suit it (a page leaving
## fullscreen, `PictureEnlarging` switched back to the game).
func _process(_delta: float) -> void:
	var window: Window = get_tree().root
	if window.size != _fitted_to:
		_fit_stretch()


func _fit_stretch() -> void:
	var window: Window = get_tree().root
	var picture: Vector2 = Vector2(_unfilled if _filling else window.content_scale_size)
	var stretch: Window.ContentScaleStretch = stretch_for(Vector2(window.size), picture)
	_fitted_to = window.size
	if _filling:
		var filled: Vector2i = filled_size(Vector2(window.size), picture)
		if window.content_scale_size != filled:
			window.content_scale_size = filled
	if window.content_scale_stretch != stretch:
		window.content_scale_stretch = stretch


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fullscreen") and not event.is_echo():
		toggle_fullscreen()
		get_viewport().set_input_as_handled()


## True when the window fills the screen.
func is_fullscreen() -> bool:
	var mode: int = int(get_mode.call())
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## Fills the screen (`on`) or goes back to a window.
func set_fullscreen(on: bool) -> void:
	if on == is_fullscreen():
		return
	set_mode.call(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	fullscreen_changed.emit(on)


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


## The frame rate kept in `settings` (`FrameCap.saved`; `web`: this build's default is the web's)
## applied; returns the mode. With none saved and the default the display's rate, `Engine.max_fps` is
## left as the engine started (an engine `--max-fps` kept).
func take_saved_frame_cap(settings: SettingsFile, web: bool) -> int:
	var mode: int = FrameCap.saved(settings, web)
	if settings != null and not settings.has_setting(FrameCap.KEY) and FrameCap.max_fps_of(mode) == 0:
		return mode
	set_frame_cap(mode)
	return mode


## The most frames drawn a second from now on: `mode`'s (`FrameCap`), as `Engine.max_fps`.
func set_frame_cap(mode: int) -> void:
	Engine.max_fps = FrameCap.max_fps_of(mode)


## The picture enlarged from now on as `settings` keeps it (`PictureEnlarging.saved`); returns the mode.
## The default leaves the title as the page made it.
func take_saved_picture_enlarging(settings: SettingsFile) -> int:
	var mode: int = PictureEnlarging.saved(settings)
	if mode != PictureEnlarging.DEFAULT:
		set_picture_enlarging(mode)
	return mode


## The picture enlarged by `mode` (`PictureEnlarging`) from now on: said in the window's title.
func set_picture_enlarging(mode: int) -> void:
	set_title.call(PictureEnlarging.title_for(String(ProjectSettings.get_setting("application/config/name")), mode))

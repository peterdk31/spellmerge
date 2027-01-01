class_name PictureEnlarging
extends RefCounted
## The "Picture enlarged by" setting of the web build: who makes the 1280 x 720 picture as large as the
## window. GAME (the default): the engine draws it onto a canvas as large as the window, 8.3 million pixels
## a frame on a 4K screen. BROWSER: the canvas is the picture's own size and the browser enlarges it, which
## costs the graphics card less; the same pixels, as hard.
##
## The engine cannot size its canvas by itself, and the game runs no script of the page's. So the game says
## which it is where a page may be told something: in the window's title (`title_for`, set by `Display`), and
## a script of the page's own (`html/head_include` of both web presets, export_presets.cfg) reads it there and
## tells the engine the size. Off the web there is no canvas, and no such setting.
##
## A setting of this machine alone, never a run's rule. Saved with the other settings (KEY), applied by
## `Display` as the game starts and whenever the pause menu's row changes it (`picture_enlarging_changed`).

const GAME: int = 0
const BROWSER: int = 1
const DEFAULT: int = GAME
## The saved setting's key.
const KEY: StringName = &"picture_enlarging"
## The menu's words for each, by mode.
const WORDS: Array[String] = ["Game", "Browser"]
## What the window's title ends with while the browser enlarges: the page's script looks for these words.
const TITLE_END: String = "(enlarged by the browser)"


## Whether this build has the setting: the web's.
static func shown() -> bool:
	return OS.has_feature("web")


## `mode` as a known mode (another value: the default).
static func snap(mode: int) -> int:
	return mode if mode >= 0 and mode < WORDS.size() else DEFAULT


## The menu's word for `mode`.
static func word_of(mode: int) -> String:
	return WORDS[snap(mode)]


## The title of a window named `name` with the picture enlarged by `mode`.
static func title_for(name: String, mode: int) -> String:
	return "%s %s" % [name, TITLE_END] if snap(mode) == BROWSER else name


## The mode kept in `settings`, else the default.
static func saved(settings: SettingsFile) -> int:
	var kept: Variant = settings.get_setting(KEY, DEFAULT) if settings != null else DEFAULT
	return snap(int(kept)) if kept is int else DEFAULT

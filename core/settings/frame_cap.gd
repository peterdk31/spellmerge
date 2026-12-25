class_name FrameCap
extends RefCounted
## The "Frame rate" setting (the owner's choice of 2026-12-14, after the drawing audit, #1315): the most
## frames this machine draws a second. CAP_60 and CAP_120 cap it there (`Engine.max_fps`); DISPLAY
## draws at the display's own rate (no cap: vsync's). 60 by default on the web (half the work a second
## on a 120 Hz display: battery, heat, fans) and the display's rate on the desktop (`default_for`). The
## motion stays smooth at any cap: bodies are drawn between ticks (DrawnPlaces, #1306).
##
## A setting of this machine alone, never a run's rule: it changes how often the picture is drawn,
## never what the game computes (no hash, no `SessionRules`, no `InputFrame`). Saved with the other
## settings (`SettingsFile`, KEY), applied by `Display` (core/display) as the game starts
## (`Display.take_saved_frame_cap`) and whenever the pause menu's row changes it (`frame_cap_changed`).

const CAP_60: int = 0
const CAP_120: int = 1
const DISPLAY: int = 2
## The saved setting's key.
const KEY: StringName = &"frame_cap"
## The menu's words for each mode, by mode (the menu steps through them in this order).
const WORDS: Array[String] = ["60", "120", "Display"]
## Each mode's `Engine.max_fps` (0: no cap, the display's rate).
const MAX_FPS: PackedInt32Array = [60, 120, 0]


## The default on the web (`web`) or the desktop: 60 on the web, the display's rate on the desktop.
static func default_for(web: bool) -> int:
	return CAP_60 if web else DISPLAY


## This build's default.
static func default_here() -> int:
	return default_for(OS.has_feature("web"))


## `mode` as a known mode (a saved value from elsewhere: `fallback`).
static func snap(mode: int, fallback: int = DISPLAY) -> int:
	return mode if mode >= 0 and mode < WORDS.size() else fallback


## The menu's word for `mode`.
static func word_of(mode: int) -> String:
	return WORDS[snap(mode)]


## `Engine.max_fps` for `mode` (0: no cap).
static func max_fps_of(mode: int) -> int:
	return MAX_FPS[snap(mode)]


## The mode kept in `settings`, else the default for the web (`web`) or the desktop.
static func saved(settings: SettingsFile, web: bool) -> int:
	var fallback: int = default_for(web)
	if settings == null:
		return fallback
	var kept: Variant = settings.get_setting(KEY, fallback)
	return snap(int(kept), fallback) if kept is int else fallback

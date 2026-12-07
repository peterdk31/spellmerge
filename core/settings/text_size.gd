class_name TextSize
extends RefCounted
## The "Text size" setting (HUD redesign H1; the owner, 2026-12-07: "Add a text-size setting"): how
## large this machine draws the HUD's thin text. NORMAL (the default) or LARGE, which draws every
## text role a face up (`UiText.NORMAL`, `UiText.LARGE`, core/display). A view setting of this
## machine alone: saved with the other settings (`user://`), sent as `text_size_changed`, never in
## the simulation (no hash, no `SessionRules`, no `InputFrame`). Its numbers live in core, so the
## pause menu that sets it (hud) and the text that follows it (core/display's `UiText`) read the
## same ones.

const NORMAL: int = 0
const LARGE: int = 1
## The default: Normal.
const DEFAULT: int = NORMAL
## The saved setting's key.
const KEY: StringName = &"text_size"
## The menu's words for each size, by size.
const WORDS: Array[String] = ["Normal", "Large"]


## `size` as a known size (a saved value from elsewhere: the default).
static func snap(size: int) -> int:
	return size if size >= 0 and size < WORDS.size() else DEFAULT


## The menu's word for `size`.
static func word_of(size: int) -> String:
	return WORDS[snap(size)]

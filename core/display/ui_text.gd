class_name UiText
extends RefCounted
## The HUD's text roles (HUD redesign H1, the owner's choice of 2026-12-07) and the "Text size"
## setting they follow (`TextSize`, core/settings). Every role is drawn in the thin face
## (`ThinFont`) at a face of its own: labels (small capitals, written in capitals by the surface),
## body, numbers, sub-titles and titles, each one face up at Large (`NORMAL`, `LARGE`: cap heights in
## picture pixels, each a face of its own on the sheet, so every size is pixel-perfect).
##
## **How a surface follows the setting without code of its own:**
## - a Label (or a control with a Label's look) takes the role's theme type variation
##   (`theme_type_variation = &"ThinBody"`; `variation_of`): `install` sets the thin font and the
##   role's size on the project theme's variations (`hud/theme/spellmerge_theme.tres` names them,
##   based on Label, with their Normal sizes), and `apply` sets the sizes again when the setting
##   changes, so every control of a variation is laid out again by itself;
## - text drawn by hand (`draw_string`) asks `font()` and `size_of(role)` as it draws, and draws
##   again on NOTIFICATION_THEME_CHANGED (sent to every control when `apply` changes the theme).
##
## `Display` (the autoload) installs it as the game starts and applies `text_size_changed`. View only:
## nothing in the simulation reads it.

enum Role { LABEL, BODY, NUMBER, SUB, TITLE }

## Each role's theme type variation, by Role.
const VARIATIONS: Array[StringName] = [&"ThinLabel", &"ThinBody", &"ThinNumber", &"ThinSub", &"ThinTitle"]
## Each role's size at Normal, by Role (the thin face's cap height in picture pixels).
const NORMAL: Array[int] = [6, 7, 8, 11, 14]
## Each role's size at Large, by Role: a face or two up (labels 6 -> 8, the smallest the most, body
## 7 -> 9, numbers 8 -> 10, sub-titles 11 -> 13, titles 14 -> 16), so no two roles share a face at
## either size.
const LARGE: Array[int] = [8, 9, 10, 13, 16]

## The text size now (`TextSize.NORMAL` or LARGE): this machine's, set by `apply`.
static var text_size: int = TextSize.DEFAULT


## The thin face (every role's font).
static func font() -> FontFile:
	return ThinFont.font()


## The font size of `role` at the text size now.
static func size_of(role: Role) -> int:
	return size_for(role, text_size)


## The font size of `role` at text size `size` (`TextSize`).
static func size_for(role: Role, size: int) -> int:
	return (LARGE if TextSize.snap(size) == TextSize.LARGE else NORMAL)[role]


## The theme type variation of `role`.
static func variation_of(role: Role) -> StringName:
	return VARIATIONS[role]


## The thin font and each role's size at the text size now set on `theme`'s variations (the
## project theme's by default; Display calls it as the game starts).
static func install(theme: Theme = null) -> void:
	var into: Theme = theme if theme != null else ThemeDB.get_project_theme()
	if into == null:
		return
	for role: int in VARIATIONS.size():
		var variation: StringName = VARIATIONS[role]
		if into.get_type_variation_base(variation) == &"":
			into.set_type_variation(variation, &"Label")
		if into.get_font(&"font", variation) != font():
			into.set_font(&"font", variation, font())
		var size: int = size_of(role as Role)
		if not into.has_font_size(&"font_size", variation) or into.get_font_size(&"font_size", variation) != size:
			into.set_font_size(&"font_size", variation, size)


## The text size set to `size` (`TextSize`) and every role's size on `theme` (the project theme's
## by default) set to it: every control of a role is laid out again.
static func apply(size: int, theme: Theme = null) -> void:
	text_size = TextSize.snap(size)
	install(theme)

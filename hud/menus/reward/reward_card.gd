extends Control
## One choice of a reward offer as a card (hud/menus/reward, the owner's redesign of 2026-11-19):
## the item it wraps, as the view says it (every reward is an inventory item, the owner's of
## 2026-11-19): the item's own icon, name and description (`ItemLooks`: a card's builder line, a
## potion's or the coin's own words), with nothing of a reward's own; each wrapped to the card's width at spaces (a word too long for a
## line is cut across lines, never clipped), centred. `reward_menu.gd` makes one a choice, sets its
## width (`fit_width`, which says the height its words need) and how far it is raised (`lift`, by
## whole pixels, the focused one LIFT up); it is drawn by itself, in the palette, by whole pixels.
## A UIFocus control: focus and A are the menu's. In the flat look (HUD redesign H5a) it keeps its
## outline (cut at the corners, lit top-left), in its tier's colour from uncommon up (`LootTier`), its
## name in that colour and the tier's word under it in small capitals (the word says it; the colour
## only repeats it), its words in the thin face (`UiText`, following the Text size: the menu asks
## `fit_width` again as it changes). A staff's card leads with what the staff is best at (the view's `strong`:
## "Damage 260%"), larger and bright, the other numbers under it (`rest`); `tight` (the menu's, in a room too low
## for them all) leaves those to the popover under the row, which lists every number, and keeps what is on it
## (`comes_with`), and cuts the empty air over and under its head (HEAD_TIGHT).

## Its words' roles in the thin face: the name and description, and the tier's word.
const ROLE: UiText.Role = UiText.Role.BODY
const TIER_ROLE: UiText.Role = UiText.Role.LABEL
const STRONG_ROLE: UiText.Role = UiText.Role.SUB
## The air under each line of words.
const LEADING: float = 2.0
## The icon's size, and the air inside the card's frame.
const ICON: float = 32.0
## A staff's head sheet frame (world units, as the ground draws it).
const HEAD_FRAME: Vector2 = Vector2(48.0, 48.0)
## How much of its height a tight card shows of it (a head lies along its middle).
const HEAD_TIGHT: float = 18.0
const PAD: float = 4.0
## Air between the icon, the name and the description.
const SPACE: float = 3.0
## How far the focused card stands up (whole pixels; the menu raises it one a frame).
const LIFT: int = 3

const RunedustLook := preload("res://hud/widgets/runedust_look.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const BODY: Color = Color("#2b2840")
const RIM: Color = Color("#4a4663")
const RIM_LIGHT: Color = Color("#7a7694")
const TEXT: Color = HudArt.TEXT
const MUTED: Color = HudArt.TEXT_MUTED

## The choice shown (the Rewards area's view: kind, id, count, and the item's name, icon and
## description).
var choice: Dictionary = {}
## How far it is raised now, 0 to LIFT (the menu's).
var lift: int = 0

## A staff's other numbers are left out (the class doc).
var tight: bool = false

var _name_lines: PackedStringArray = PackedStringArray()
var _strong_lines: PackedStringArray = PackedStringArray()
var _text_lines: PackedStringArray = PackedStringArray()
## The tier's word in capitals (empty for common), made as it is shown.
var _tier_text: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Show `view`, one choice of an offer.
func show_choice(view: Dictionary) -> void:
	choice = view
	if choice.get("icon") == null and RunedustLook.icon_of(StringName(choice.get("kind", &""))) != null:
		# A rune shrine's pile of Runedust (MP5c) is no item: its icon is the HUD's own.
		choice = view.duplicate()
		choice["icon"] = RunedustLook.icon_of(StringName(view.get("kind", &"")))
	_tier_text = LootTier.name_of(_tier()).to_upper() if _tier() > LootTier.COMMON else ""
	queue_redraw()


## Its tier (`LootTier`), as the view says (common when it says none).
func _tier() -> int:
	return int(choice.get("tier", LootTier.COMMON))


## Its tier's word as shown (empty: common, none shown; for tests).
func tier_words() -> String:
	return _tier_text


## One line of its words: the body role's height (or `role`'s) and its leading.
func line_step(role: UiText.Role = ROLE) -> float:
	return ceilf(_font().get_height(UiText.size_of(role))) + LEADING


## Its name, as the view says.
func words() -> String:
	return String(choice.get("name", ""))


## What it does, as the view says; a staff's, past what it leads with (`strong`).
func description() -> String:
	if strong() != "":
		return String(choice.get("comes_with" if tight else "rest", ""))
	return String(choice.get("description", ""))


## What a staff is best at, in words, as the view says (empty for anything else).
func strong() -> String:
	return String(choice.get("strong", ""))


## How high its picture is: the icon's, a tight staff's head without the air round it.
func picture_height() -> float:
	return HEAD_TIGHT if tight and choice.get("head") != null else ICON


## Its name and description as wrapped for its width (for tests).
func name_lines() -> PackedStringArray:
	return _name_lines


func strong_lines() -> PackedStringArray:
	return _strong_lines


func description_lines() -> PackedStringArray:
	return _text_lines


## Wrap its words for a card `width` pixels wide and say the height the card needs (its frame, the
## icon, the name and the description, and LIFT above it to stand up into).
func fit_width(width: float) -> float:
	var inner: float = width - 2.0 * PAD
	_name_lines = wrap_words(words(), inner)
	_strong_lines = wrap_words(strong(), inner, STRONG_ROLE)
	_text_lines = wrap_words(description(), inner)
	queue_redraw()
	var line: float = line_step()
	var tier: float = line if _tier_text != "" else 0.0
	var led: float = SPACE + line_step(STRONG_ROLE) * float(_strong_lines.size()) if not _strong_lines.is_empty() else 0.0
	return float(LIFT) + PAD * 2.0 + picture_height() + SPACE + line * float(_name_lines.size()) + tier + led + (SPACE + line * float(_text_lines.size()) if not _text_lines.is_empty() else 0.0)


## The width of `text` in the thin face's `role` at the text size now.
func text_width(text: String, role: UiText.Role = ROLE) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x


## `text` broken into lines of at most `width` pixels at spaces; a word wider than a line is cut
## across lines, so nothing is ever clipped.
func wrap_words(text: String, width: float, role: UiText.Role = ROLE) -> PackedStringArray:
	var lines := PackedStringArray()
	var line: String = ""
	for word in text.split(" ", false):
		var tried: String = word if line == "" else line + " " + word
		if text_width(tried, role) <= width:
			line = tried
			continue
		if line != "":
			lines.append(line)
		line = word
		while line.length() > 1 and text_width(line, role) > width:
			var cut: int = line.length() - 1
			while cut > 1 and text_width(line.left(cut), role) > width:
				cut -= 1
			lines.append(line.left(cut))
			line = line.substr(cut)
	if line != "":
		lines.append(line)
	return lines


func _draw() -> void:
	var top: float = float(LIFT - lift)
	var body := Rect2(Vector2(0.0, top), Vector2(size.x, size.y - float(LIFT)))
	# Its outline cut at the corners and lit top-left, at the art's detail (ART4).
	draw_rect(HudArt.inside_cut(body), BODY)
	var tier: int = _tier()
	if tier > LootTier.COMMON:
		var colour: Color = LootTier.colour_of(tier)
		HudArt.tile(self, body, colour, colour.darkened(0.45))
	else:
		HudArt.tile(self, body, RIM_LIGHT, RIM)
	var y: float = top + PAD
	var icon_at := Vector2(floorf((size.x - ICON) * 0.5), y)
	var icon: Texture2D = choice.get("icon") as Texture2D
	var head: Texture2D = choice.get("head") as Texture2D
	if head != null:
		# A rolled staff (docs/milestones/run-loop.md, RL5b): the middle of its head sheet's first frame (HEAD_FRAME
		# world units), its whole width, since a long staff reaches past an icon's, as high as an icon, at its own detail.
		var frame: Vector2 = ArtDetail.to_art(head, HEAD_FRAME)
		var shown := Vector2(HEAD_FRAME.x, picture_height())
		var crop: Vector2 = ArtDetail.to_art(head, shown)
		draw_texture_rect_region(head, Rect2(Vector2(floorf((size.x - shown.x) * 0.5), y), shown), Rect2(((frame - crop) * 0.5).floor(), crop))
	elif icon != null:
		draw_texture_rect(icon, Rect2(icon_at, Vector2(ICON, ICON)), false)
	y += picture_height() + SPACE
	var step: float = line_step()
	var name_colour: Color = LootTier.colour_of(tier) if tier > LootTier.COMMON else TEXT
	for line: String in _name_lines:
		_text(line, y, name_colour, ROLE)
		y += step
	if _tier_text != "":
		_text(_tier_text, y, name_colour, TIER_ROLE)
		y += step
	if not _strong_lines.is_empty():
		y += SPACE
	for line: String in _strong_lines:
		_text(line, y, TEXT, STRONG_ROLE)
		y += line_step(STRONG_ROLE)
	y += SPACE
	for line: String in _text_lines:
		_text(line, y, MUTED, ROLE)
		y += step


func _text(line: String, y: float, color: Color, role: UiText.Role) -> void:
	var font: Font = _font()
	var font_size: int = UiText.size_of(role)
	var x: float = floorf((size.x - font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) * 0.5)
	draw_string(font, Vector2(x, y + font.get_ascent(font_size)).round(), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _font() -> Font:
	return UiText.font()

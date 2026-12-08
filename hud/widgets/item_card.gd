extends Control
## The item card (the owner, 2026-12-07: "stats (and comparisons) should be clearly visible for every
## item (also before picking them)"): one item's name in its tier's colour with its tier's word, and
## for a staff its numbers (Damage, Delay, Mana, Spread, Slots), each compared with what it would
## replace, its cards with their level pips and its sigils; for anything else its icon and what it
## does. One widget wherever an item is offered (the item hint over a ground item or a shop's or
## altar's, the reward menu under its choices; later the Equipment screen under its list): it knows
## nothing of where it is shown, and is told what to show (`show_card`, the subject and what it is
## compared with as `item_card_data.gd` makes them).
##
## A compared number has an arrow and words, never colour alone: ▲ better, ▼ worse, = the same, with
## "+18 more", "+0.1s slower", "+20 costlier" (`ItemStats`; better and worse per number). Compared with
## nothing (an empty hand), a number stands alone.
##
## Smooth (docs/STYLE.md): it unrolls from its top over UNROLL_FRAMES frames and fades in as it shows,
## rolls up and fades as it hides, and a change of what it shows fades out and in again over FADE_FRAMES
## a way while its height steps to the new one; one step a frame (`step`, its owner's each frame). Drawn
## at the art's detail (ART4: `HudArt`), shapes, then icons, then text. In the flat look (HUD redesign
## H5a): the thin face's roles (`UiText`: the name, the words and the numbers in the body role, the
## rows' labels and the tier's word in small capitals), following the Text size: laid out again on
## NOTIFICATION_THEME_CHANGED (its owner sees `is_moving` and follows). Framed (the reward menu), it
## sits on a flat tile; unframed, its owner's glass is round it.
## Its rows come in columns where it is wide enough (COLUMN_WIDTH), so a 4-player quarter keeps it
## short; narrower than COMPACT_BELOW it labels its numbers short ("DMG").
##
##     card.fit_width(150.0)
##     card.show_card(subject, against, "vs Maul staff (RB)")
##     card.step()        # each frame

const HudArt := preload("res://hud/widgets/hud_art.gd")
const LevelPips := preload("res://hud/widgets/level_pips.gd")
const ItemStatsScript := preload("res://hud/widgets/item_stats.gd")

## Its words' roles in the thin face: the name, the words, the values and the description; the rows'
## labels and the tier's word (small capitals).
const ROLE: UiText.Role = UiText.Role.BODY
const LABEL_ROLE: UiText.Role = UiText.Role.LABEL
## The air under each line of words, in layout pixels.
const LEADING: float = 2.0
## The air inside its frame (none unframed: its owner's frame is round it).
const PAD: float = 4.0
## A card's icon on its strip, the gap between two, and the room under it for its level pips.
const CARD_ICON: float = 8.0
const CARD_GAP: float = 1.0
const PIP_ROOM: float = 4.0
## An item's own icon (not a staff), and the gap to its words.
const ICON: float = 16.0
const ICON_GAP: float = 4.0
## Gaps between a row's label, value, arrow and words, and the arrow's width.
const COLUMN_GAP: float = 4.0
## The ▲/▼ arrow, in art pixels: ARROW_ROWS rows, its widest row 2 * ARROW_ROWS - 1 (`ARROW` layout
## pixels wide), the thin text's height.
const ARROW_ROWS: int = 4
const ARROW: float = float(ARROW_ROWS * 2 - 1) * HudArt.A
## Two columns of rows from this width on; short labels under COMPACT_BELOW.
const COLUMN_WIDTH: float = 260.0
const COMPACT_BELOW: float = 140.0
## Its widths: the least, and as wide as it is asked.
const MIN_WIDTH: float = 96.0
## Frames to unroll (or roll up), and to fade out or in (a change of what it shows).
const UNROLL_FRAMES: int = 4
const FADE_FRAMES: int = 3

const TEXT: Color = HudArt.TEXT
const MUTED: Color = HudArt.TEXT_MUTED
## The rows' labels, quieter than their values.
const LABEL: Color = HudArt.TEXT_DIM
## The hairline under its owner's row when unframed (the flat look's quiet edge).
const RULE: Color = HudArt.EDGE_SIDE
## A number better (Arc's light), worse (Fire's light), the same (Bone).
const BETTER_COLOUR: Color = Color("#b4e82a")
const WORSE_COLOUR: Color = Color("#ffa23c")
const SAME_COLOUR: Color = Color("#a39fb8")

## True: it draws its own frame and backing (the reward menu); false: its owner's frame is round it
## (the item hint), and it draws a rule along its top.
var framed: bool = true
## True: no description or icon of its own and no strip of cards (shown beside something that shows
## them already: the reward menu's card of the same choice), only its name, tier, what it is compared
## with and its numbers.
var brief: bool = false
## True: no line of its own for the name and the tier (its owner names the item already: the item
## hint at an altar, whose row says "Buy Crystal staff (14)"; the owner, 2026-12-07: "the altars have
## plenty of room on the staff card itself to show the comparison"). Changed while shown, it lays out
## again (its owner fades it over).
## False: unframed, it draws no rule of its own (its owner draws one across its whole box: the item
## hint, the owner's of 2026-12-07).
var own_rule: bool = true
var headless: bool = false:
	set(value):
		if headless != value:
			headless = value
			if not _subject.is_empty():
				_lay_out()

var _width: float = 150.0
var _compact: bool = false
## What it shows now, and what it fades to (`_pending`: true while a change waits for the fade out).
var _subject: Dictionary = {}
var _against: Dictionary = {}
var _words: String = ""
var _rows: Array[Dictionary] = []
var _next_subject: Dictionary = {}
var _next_against: Dictionary = {}
var _next_words: String = ""
var _pending: bool = false
## Laid out with what it shows: the description's lines, its columns and the height unrolled.
var _lines: PackedStringArray = PackedStringArray()
## The rows' labels in capitals, and the tier's word, made as it lays out (never a frame).
var _labels: PackedStringArray = PackedStringArray()
var _tier_text: String = ""
var _columns: int = 1
var _label_width: float = 0.0
var _value_width: float = 0.0
var _full: float = 0.0
## Shown (or showing), the height it is unrolled to now, and its fade (0 to FADE_FRAMES).
var _open: bool = false
var _height: float = 0.0
var _fade: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	visible = false
	modulate = Color(1.0, 1.0, 1.0, 0.0)


## Be `width` layout pixels wide (at least MIN_WIDTH, and as wide as its words need).
func fit_width(width: float) -> void:
	var was: float = _width
	_width = maxf(roundf(width), MIN_WIDTH)
	_compact = _width < COMPACT_BELOW
	if was != _width and not _subject.is_empty():
		_lay_out()


## Show `subject` (`ItemCardData.subject_of`), compared with `against` (a staff's numbers; empty:
## nothing to compare with) under `words` ("vs Maul staff (RB)"; empty: no such line). Already
## showing something else, it fades over to it; an empty subject hides it.
func show_card(subject: Dictionary, against: Dictionary = {}, words: String = "") -> void:
	if subject.is_empty():
		hide_card()
		return
	if visible and not _subject.is_empty() and _fade > 0:
		if _same(subject, against, words, _subject, _against, _words):
			# The same again: kept (and it unrolls again should it have been rolling up).
			_open = true
			_pending = false
			return
		_open = true
		_next_subject = subject
		_next_against = against
		_next_words = words
		_pending = true
		return
	_open = true
	visible = true
	_pending = false
	_apply(subject, against, words)


## Roll up and fade out (hidden once rolled up).
func hide_card() -> void:
	_open = false
	_pending = false


## Hidden at once, rolled up and empty (its owner shows another thing, or nothing: a new item
## unrolls afresh).
func reset() -> void:
	_open = false
	_pending = false
	_height = 0.0
	_fade = 0
	_subject = {}
	_rows.clear()
	visible = false
	_apply_look()


## One frame of its looks: unrolling or rolling up, fading out or in.
func step() -> void:
	if not is_moving():
		return
	if _pending:
		_fade -= 1
		if _fade <= 0:
			_fade = 0
			_pending = false
			_apply(_next_subject, _next_against, _next_words)
	elif _open and _fade < FADE_FRAMES:
		_fade += 1
	elif not _open and _fade > 0:
		_fade -= 1
	var target: float = _full if _open else 0.0
	if _height != target:
		var stride: float = ceilf(maxf(_full, 1.0) / float(UNROLL_FRAMES))
		_height = move_toward(_height, target, stride)
	if not _open and _height <= 0.0 and _fade <= 0:
		visible = false
	_apply_look()


## True while any of its looks is still changing (for tests and screenshots).
func is_moving() -> bool:
	if not visible:
		return false
	if not _open:
		# Rolling up: moving until it hides.
		return true
	return _pending or _height != _full or _fade != FADE_FRAMES


## True while it shows (or unrolls to show) an item.
func is_open() -> bool:
	return _open


## Its height fully unrolled, and the height `subject` would have (a menu making room for its
## tallest).
func full_height() -> float:
	return _full


func height_for(subject: Dictionary, words: String) -> float:
	if subject.is_empty():
		return 0.0
	var font: Font = _font()
	var rows: int = ItemStatsScript.STATS.size() if subject.has("numbers") and not (subject["numbers"] as Dictionary).is_empty() else 0
	var lines: int = 0 if rows > 0 or brief else _wrap(font, String(subject.get("description", "")), _words_width()).size()
	return _height_of(rows, lines, words != "", _has_strip(subject), brief)


## What it shows (for tests): the subject's name, its tier's word, the words over the rows, and its
## rows (`ItemStats.compare`'s: key, label, value, way, words).
func title() -> String:
	return String(_subject.get("name", ""))


func tier_word() -> String:
	return LootTier.name_of(int(_subject.get("tier", LootTier.COMMON)))


func against_text() -> String:
	return _words


func rows() -> Array[Dictionary]:
	return _rows


func description_lines() -> PackedStringArray:
	return _lines


## The width it is laid out at.
func card_width() -> float:
	return _width


func is_compact() -> bool:
	return _compact


func columns() -> int:
	return _columns


func _apply(subject: Dictionary, against: Dictionary, words: String) -> void:
	_subject = subject
	_against = against
	_words = words
	_rows = ItemStatsScript.compare(subject.get("numbers", {}), against)
	_lay_out()


func _lay_out() -> void:
	var font: Font = _font()
	_label_width = 0.0
	_value_width = 0.0
	_labels.resize(_rows.size())
	for at in _rows.size():
		var row: Dictionary = _rows[at]
		_labels[at] = _label_of(row).to_upper()
		_label_width = maxf(_label_width, _text_width(font, _labels[at], LABEL_ROLE))
		_value_width = maxf(_value_width, _text_width(font, String(row["value"])))
	_tier_text = tier_word().to_upper()
	_columns = 2 if _width >= COLUMN_WIDTH and not _rows.is_empty() else 1
	_lines = PackedStringArray() if not _rows.is_empty() or brief else _wrap(font, String(_subject.get("description", "")), _words_width())
	_full = _height_of(_rows.size(), _lines.size(), _words != "", _has_strip(_subject), brief)
	size = Vector2(_width, _height)
	queue_redraw()


func _height_of(rows: int, lines: int, has_words: bool, strip: bool, short: bool) -> float:
	var line: float = _line()
	var inner: float = _pad() * 2.0 + (_rule_room() if not framed else 0.0)
	var height: float = inner + _head()
	if has_words:
		height += line
	if rows > 0:
		var columns: int = 2 if _width >= COLUMN_WIDTH else 1
		height += line * ceilf(float(rows) / float(columns))
		if strip and not short:
			height += CARD_ICON + PIP_ROOM + 1.0
		return height
	if short:
		return height
	return height + maxf(ICON, line * float(lines)) + 1.0


## One line of words: the body role's height and its leading, whole layout pixels.
func _line() -> float:
	return ceilf(_font().get_height(UiText.size_of(ROLE))) + LEADING


## The air over its first line unframed: under its owner's hairline.
func _rule_room() -> float:
	return 2.0


func _apply_look() -> void:
	size = Vector2(_width, roundf(_height))
	modulate = Color(1.0, 1.0, 1.0, float(_fade) / float(FADE_FRAMES))


func _pad() -> float:
	return PAD if framed else 0.0


## The name and tier's line: none headless.
func _head() -> float:
	return 0.0 if headless else _line() + 1.0


## The width the description wraps to: beside the item's icon.
func _words_width() -> float:
	return _width - _pad() * 2.0 - ICON - ICON_GAP


func _has_strip(subject: Dictionary) -> bool:
	return not (subject.get("cards", []) as Array).is_empty() or not (subject.get("sigil_icons", []) as Array).is_empty()


func _label_of(row: Dictionary) -> String:
	return String(row["short"] if _compact else row["label"])


func _name_colour() -> Color:
	var tier: int = int(_subject.get("tier", LootTier.COMMON))
	return LootTier.colour_of(tier) if tier > LootTier.COMMON else TEXT


static func _way_colour(way: int) -> Color:
	if way == ItemStatsScript.BETTER:
		return BETTER_COLOUR
	if way == ItemStatsScript.WORSE:
		return WORSE_COLOUR
	return SAME_COLOUR


static func _same(a: Dictionary, a_against: Dictionary, a_words: String, b: Dictionary, b_against: Dictionary, b_words: String) -> bool:
	return a_words == b_words and a_against == b_against and a == b


func _draw() -> void:
	if _subject.is_empty():
		return
	var font: Font = _font()
	var size_now: int = UiText.size_of(ROLE)
	var label_size: int = UiText.size_of(LABEL_ROLE)
	var line: float = _line()
	var pad: float = _pad()
	var inner: float = _width - pad * 2.0
	var top: float = pad + (_rule_room() if not framed else 0.0)
	var ascent: float = font.get_ascent(size_now)
	# The label role's baseline on a body line (both end on the line's baseline).
	var tier_words: String = _tier_text
	var tier_width: float = _text_width(font, tier_words, LABEL_ROLE)
	var tier_x: float = pad + inner - tier_width - 2.0
	var tier_on: bool = int(_subject.get("tier", 0)) > LootTier.COMMON
	# Shapes: its tile (or its hairline), the tier's tag, the arrows, the level pips.
	if framed:
		HudArt.flat_tile(self, Rect2(Vector2.ZERO, Vector2(_width, _full)))
	elif own_rule:
		HudArt.hairline(self, Vector2.ZERO, _width, RULE)
	if not headless and tier_on:
		# The tier's word in a tag of its colour (the word says it; the colour only repeats it).
		var tag := Rect2(Vector2(tier_x - 2.0, top - 1.0), Vector2(tier_width + 4.0, line - 1.0))
		HudArt.cut_ring(self, tag, Color(_name_colour(), 0.7))
	var rows_top: float = top + _head() + (line if _words != "" else 0.0)
	var column_width: float = floorf(inner / float(_columns))
	var words_at: float = _label_width + COLUMN_GAP + _value_width + COLUMN_GAP
	for at in _rows.size():
		var row: Dictionary = _rows[at]
		var way: int = int(row["way"])
		if way == ItemStatsScript.BETTER or way == ItemStatsScript.WORSE:
			var base: float = rows_top + line * floorf(float(at) / float(_columns)) + ascent
			var corner := Vector2(pad + column_width * float(at % _columns) + words_at, base - float(ARROW_ROWS) * HudArt.A)
			_draw_arrow(corner, way == ItemStatsScript.BETTER, _way_colour(way))
	var strip_top: float = rows_top + line * ceilf(float(_rows.size()) / float(_columns))
	if not brief:
		# The pips (shapes), then the icons: the cards and sigils of a staff, or the item's own.
		_draw_strip_pips(pad, rows_top, strip_top)
		_draw_icons(pad, inner, rows_top, strip_top)
	# Text: the name and its tier, the words over the rows, the rows, the description.
	if not headless:
		draw_string(font, Vector2(pad, top + ascent).round(), title(), HORIZONTAL_ALIGNMENT_LEFT, maxf(tier_x - pad - COLUMN_GAP, 1.0), size_now, _name_colour())
		draw_string(font, Vector2(tier_x, top + ascent).round(), tier_words, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, _name_colour() if tier_on else LABEL)
	if _words != "":
		draw_string(font, Vector2(pad, top + _head() + ascent).round(), _words, HORIZONTAL_ALIGNMENT_LEFT, inner, size_now, MUTED)
	for at in _rows.size():
		var row: Dictionary = _rows[at]
		var x: float = pad + column_width * float(at % _columns)
		var y: float = rows_top + line * floorf(float(at) / float(_columns)) + ascent
		draw_string(font, Vector2(x, y).round(), _labels[at], HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, LABEL)
		draw_string(font, Vector2(x + _label_width + COLUMN_GAP, y).round(), String(row["value"]), HORIZONTAL_ALIGNMENT_LEFT, -1, size_now, TEXT)
		var way: int = int(row["way"])
		if way == ItemStatsScript.NONE:
			continue
		var said: String = String(row["words"]) if way != ItemStatsScript.SAME else "= " + String(row["words"])
		var said_at: float = x + words_at + (ARROW + 2.0 if way != ItemStatsScript.SAME else 0.0)
		draw_string(font, Vector2(said_at, y).round(), said, HORIZONTAL_ALIGNMENT_LEFT, maxf(column_width - (said_at - x), 1.0), size_now, _way_colour(way))
	for at in _lines.size():
		draw_string(font, Vector2(pad + ICON + ICON_GAP, rows_top + line * float(at) + ascent).round(), _lines[at], HORIZONTAL_ALIGNMENT_LEFT, -1, size_now, TEXT)


## A staff's cards' level pips under its strip, or an item's (a card's) under its own icon.
func _draw_strip_pips(pad: float, rows_top: float, strip_top: float) -> void:
	if not _rows.is_empty():
		var levels: PackedInt32Array = _subject.get("levels", PackedInt32Array())
		var cards: Array = _subject.get("cards", [])
		for at in mini(cards.size(), levels.size()):
			LevelPips.draw(self, Vector2(pad + float(at) * (CARD_ICON + CARD_GAP), strip_top + CARD_ICON + 1.0), levels[at])
	elif int(_subject.get("level", CardLevels.FIRST)) > CardLevels.FIRST:
		LevelPips.draw(self, Vector2(pad, rows_top + ICON + 1.0), int(_subject["level"]))


## A staff's cards along its strip and its sigils at the strip's right end, or the item's own icon.
func _draw_icons(pad: float, inner: float, rows_top: float, strip_top: float) -> void:
	if _rows.is_empty():
		_draw_own_icon(Vector2(pad, rows_top))
		return
	var icons: Array = _subject.get("card_icons", [])
	for at in icons.size():
		var icon: Texture2D = icons[at] as Texture2D
		if icon != null:
			draw_texture_rect(icon, Rect2(Vector2(pad + float(at) * (CARD_ICON + CARD_GAP), strip_top), Vector2(CARD_ICON, CARD_ICON)), false)
	var sigils: Array = _subject.get("sigil_icons", [])
	for at in sigils.size():
		var sigil: Texture2D = sigils[at] as Texture2D
		if sigil != null:
			draw_texture_rect(sigil, Rect2(Vector2(pad + inner - float(at + 1) * (CARD_ICON + CARD_GAP) + CARD_GAP, strip_top), Vector2(CARD_ICON, CARD_ICON)), false)


## The item's own icon (a staff's head when it has no icon), ICON square at `at`.
func _draw_own_icon(at: Vector2) -> void:
	var icon: Texture2D = _subject.get("icon") as Texture2D
	if icon != null:
		draw_texture_rect(icon, Rect2(at, Vector2(ICON, ICON)), false)


## A small flat arrow ARROW wide and ARROW_ROWS art pixels tall with its corner at `corner`: pointing
## up (better) or down (worse), in art pixels (the thin text's own), on its owner's glass.
func _draw_arrow(corner: Vector2, up: bool, colour: Color) -> void:
	var a: float = HudArt.A
	for depth in ARROW_ROWS:
		var y: float = corner.y + a * (float(depth) if up else float(ARROW_ROWS - 1 - depth))
		draw_rect(Rect2(Vector2(corner.x + a * float(ARROW_ROWS - 1 - depth), y), Vector2(a * float(depth * 2 + 1), a)), colour)


func _notification(what: int) -> void:
	# The text size changed: laid out again (its height steps to the new one in `step`).
	if what == NOTIFICATION_THEME_CHANGED and not _subject.is_empty():
		_lay_out()


func _font() -> Font:
	return UiText.font()


static func _text_width(font: Font, text: String, role: UiText.Role = ROLE) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x


## `text` broken into lines of at most `width` pixels at spaces; a word wider than a line is cut
## across lines, so nothing is clipped.
static func _wrap(font: Font, text: String, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line: String = ""
	for word in text.split(" ", false):
		var tried: String = word if line == "" else line + " " + word
		if _text_width(font, tried) <= width:
			line = tried
			continue
		if line != "":
			lines.append(line)
		line = word
		while line.length() > 1 and _text_width(font, line) > width:
			var cut: int = line.length() - 1
			while cut > 1 and _text_width(font, line.left(cut)) > width:
				cut -= 1
			lines.append(line.left(cut))
			line = line.substr(cut)
	if line != "":
		lines.append(line)
	return lines

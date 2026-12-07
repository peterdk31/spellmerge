extends Control
## One look of an action row (`action_row.gd`): its entries' glyphs (children, `action_glyph.gd`) and
## their words and icons (drawn). The row holds two and cross-fades between them; this file also holds
## what an entry is (`ENTRY_*`), the row's measures and its icons, so the row and its layers share one
## place for them. Display only. It allocates only as its entries change (a glyph made the first time
## it needs one more). In the flat look (HUD redesign H5a): slim chips (`ActionGlyph.Size.SLIM`) and
## its words in the thin face's body role (`UiText`, following the Text size; `height` follows it too).

const InputManagerScript := preload("res://core/input/input_manager.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

## What an entry's icon is: none, two arrows (switch the one compared), one arrow (the next action),
## two arrows chasing round (reroll).
enum Icon { NONE, SWITCH, NEXT, REROLL }

## An entry's keys: `action` (the glyph's action; `&""`: words alone, a note), `lead` (words in
## TEXT), `name` (words after them in `tint`), `icon` (`Icon`) and `after` (an action whose glyph
## follows the icon).
const ENTRY_ACTION: StringName = &"action"
const ENTRY_LEAD: StringName = &"lead"
const ENTRY_NAME: StringName = &"name"
const ENTRY_TINT: StringName = &"tint"
const ENTRY_ICON: StringName = &"icon"
const ENTRY_AFTER: StringName = &"after"

## Its words' role in the thin face (the Rail menus' prompts' own, `MenuPrompt`).
const ROLE: UiText.Role = UiText.Role.BODY
## The air between a glyph and its words or icon, and between two entries.
const GAP: float = 3.0
const SPACE: float = 7.0
## An icon's room in the row, in layout pixels.
const ICON_WIDTH: float = 8.0
const TEXT: Color = HudArt.TEXT
const REFUSED: Color = Color(0.9, 0.25, 0.22, 1.0)
## The icons' tones (`PixelShape`: Outline, light, base, shadow): flat, one material in the flat look's
## text colour, as the button chips (`HudArt`'s flat look, the owner's of 2026-12-07).
const ICON_TONES: PackedColorArray = [HudArt.TEXT, HudArt.TEXT, HudArt.TEXT, HudArt.TEXT]
## The icons in art pixels (`#` filled; flat, no Outline or shade, as the chips): SWITCH two arrows, the
## upper pointing right and the lower left; NEXT one arrow pointing right.
const SWITCH_ROWS: Array[String] = [
	"..........#...",
	"..........##..",
	"..........###.",
	"##############",
	"##############",
	"..........###.",
	"..........##..",
	"..........#...",
	"..............",
	"...#..........",
	"..##..........",
	".###..........",
	"##############",
	"##############",
	".###..........",
	"..##..........",
	"...#..........",
]
const REROLL_ROWS: Array[String] = [
	"..........#.....",
	".....#######....",
	"....#########...",
	"...####..###....",
	"..###.....#.....",
	".###............",
	".###..........#.",
	".##..........##.",
	".##..........##.",
	".#..........###.",
	"............###.",
	".....#.....###..",
	"....###..####...",
	"...#########....",
	"....#######.....",
	".....#..........",
]
const NEXT_ROWS: Array[String] = [
	"........#...",
	"........##..",
	"........###.",
	"############",
	"############",
	"........###.",
	"........##..",
	"........#...",
]

## Its entries, and the width they take (layout pixels).
var entries: Array[Dictionary] = []
var width: float = 0.0
## True while its words are drawn red.
var refused: bool = false

var _input: InputManagerScript = null
## The seat whose buttons it shows.
var _player: int = 0
## Its glyphs, made as it first needs them.
var _glyphs: Array[ActionGlyphScript] = []
## By entry: where its words start, and its icon's left edge.
var _words_x: PackedFloat32Array = PackedFloat32Array()
var _icon_x: PackedFloat32Array = PackedFloat32Array()

static var _switch: PixelShape = null
static var _next: PixelShape = null
static var _reroll: PixelShape = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## A row's height at the text size now: a slim chip's, or its words' line when that is more.
static func height() -> float:
	return maxf(ActionGlyphScript.slim_height(), ceilf(UiText.font().get_height(UiText.size_of(ROLE))))


## Use this input manager for its glyphs.
func bind(input: InputManagerScript) -> void:
	_input = input
	for glyph: ActionGlyphScript in _glyphs:
		glyph.bind(input)


## Its shown glyph of `action` (null: none).
func glyph_of(action: StringName) -> ActionGlyphScript:
	for glyph: ActionGlyphScript in _glyphs:
		if glyph.visible and glyph.action() == action:
			return glyph
	return null


## Show `shown` for `player`'s buttons, laid out from the left.
func set_entries(player: int, shown: Array[Dictionary]) -> void:
	entries = shown.duplicate()
	_words_x.resize(entries.size())
	_icon_x.resize(entries.size())
	_player = player
	var used: int = 0
	var x: float = 0.0
	var font: Font = UiText.font()
	var font_size: int = UiText.size_of(ROLE)
	for at in entries.size():
		var entry: Dictionary = entries[at]
		if at > 0:
			x += SPACE
		var action: StringName = StringName(entry.get(ENTRY_ACTION, &""))
		var words: String = String(entry.get(ENTRY_LEAD, "")) + String(entry.get(ENTRY_NAME, ""))
		var icon: int = int(entry.get(ENTRY_ICON, Icon.NONE))
		if action != &"":
			x += _place_glyph(used, player, action, x)
			used += 1
			if words != "" or icon != Icon.NONE:
				x += GAP
		_words_x[at] = x
		if words != "":
			x += font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			if icon != Icon.NONE:
				x += GAP
		_icon_x[at] = x
		if icon != Icon.NONE:
			x += ICON_WIDTH
		var after: StringName = StringName(entry.get(ENTRY_AFTER, &""))
		if after != &"":
			x += GAP + _place_glyph(used, player, after, x + GAP)
			used += 1
	for at in range(used, _glyphs.size()):
		_glyphs[at].visible = false
	width = ceilf(x)
	size = Vector2(width, height())
	queue_redraw()


## Laid out again for the text size now (the row's, on NOTIFICATION_THEME_CHANGED).
func refit() -> void:
	set_entries(_player, entries)


## Glyph `index` shows `action` for `player` at `x`; its width.
func _place_glyph(index: int, player: int, action: StringName, x: float) -> float:
	while _glyphs.size() <= index:
		var made := ActionGlyphScript.new()
		made.name = "Glyph%d" % _glyphs.size()
		made.set_chip_size(ActionGlyphScript.Size.SLIM)
		add_child(made)
		made.bind(_input)
		_glyphs.append(made)
	var glyph: ActionGlyphScript = _glyphs[index]
	glyph.visible = true
	glyph.show_action(player, action)
	glyph.position = Vector2(x, floorf((height() - glyph.glyph_height()) * 0.5))
	return glyph.custom_minimum_size.x


## The SWITCH icon (two arrows), baked once.
static func switch_icon() -> PixelShape:
	if _switch == null:
		_switch = PixelShape.from_rows(PackedStringArray(SWITCH_ROWS), false, false)
	return _switch


## The REROLL icon (two arrows chasing round), baked once.
static func reroll_icon() -> PixelShape:
	if _reroll == null:
		_reroll = PixelShape.from_rows(PackedStringArray(REROLL_ROWS), false, false)
	return _reroll


## The NEXT icon (one arrow), baked once.
static func next_icon() -> PixelShape:
	if _next == null:
		_next = PixelShape.from_rows(PackedStringArray(NEXT_ROWS), false, false)
	return _next


func _draw() -> void:
	if entries.is_empty():
		return
	# The icons first, then the words (shapes, then text).
	var tall: float = height()
	for at in entries.size():
		var icon: int = int(entries[at].get(ENTRY_ICON, Icon.NONE))
		if icon == Icon.NONE:
			continue
		var shape: PixelShape = switch_icon() if icon == Icon.SWITCH else (reroll_icon() if icon == Icon.REROLL else next_icon())
		shape.draw(self, Vector2(_icon_x[at] + ICON_WIDTH * 0.5, roundf(tall * 0.5)), ICON_TONES)
	var font: Font = UiText.font()
	var font_size: int = UiText.size_of(ROLE)
	var y: float = roundf((tall - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size))
	for at in entries.size():
		var entry: Dictionary = entries[at]
		var lead: String = String(entry.get(ENTRY_LEAD, ""))
		var named: String = String(entry.get(ENTRY_NAME, ""))
		var x: float = _words_x[at]
		if lead != "":
			draw_string(font, Vector2(x, y), lead, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, REFUSED if refused else TEXT)
			x += font.get_string_size(lead, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if named != "":
			var tint: Color = entry.get(ENTRY_TINT, TEXT) as Color
			draw_string(font, Vector2(x, y), named, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, REFUSED if refused else tint)

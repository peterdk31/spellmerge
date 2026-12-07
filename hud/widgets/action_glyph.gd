extends Control
## The button that does an action, drawn in code: a key cap, the mouse, a round face button
## with a letter or a PlayStation symbol, or a shoulder button, whatever `player` holds right
## now. It replaces writing the action's name: "Use (Cast)" becomes the verb with this glyph
## beside it. Display only: no input, no focus.
##
##     glyph.bind(input)              # the PlayerInput node (null: the "PlayerInput" autoload)
##     glyph.show_action(player, &"cast")
##
## It redraws on the input manager's `glyph_kind_changed(player)`, so it follows the player
## from an Xbox pad to a PlayStation pad or to the keyboard (a leave and a join) and from the
## keyboard to the mouse (the mouse aim turning on) as it happens. It allocates only when the
## kind changes, never per frame.
##
## **A flat chip at the art's detail** (the owner's choice of 2026-12-07, "Flat chips"; ART4 part 3):
## each glyph is drawn at half a layout pixel, one picture pixel, its body baked as the kind changes
## (`PixelShape`: the Outline an art pixel round it, its corners cut). A face button (Xbox, Switch) is
## a flat disc in its colour with its letter in ink; a PlayStation button a flat disc in the chip's
## fill with its symbol in its colour; every other button a flat keycap in `HudArt`'s chip colours (its
## fill, its inner edge lit one art pixel where light from the top-left falls on it, its word): a key, a bumper with its top corners
## rounded, a trigger with its top cut away, the mouse with its button lit in gold and the d-pad's
## cross with the arm's arrow lit. Told apart by shape and word, never by colour alone. It sits on
## the game with no box behind it; its Outline keeps its edge over a bright floor.
##
## **Slim** (`slim`; the owner, 2026-12-07: "Slimmer with the font"; HUD redesign H3): the chip a
## surface in the flat look shows beside the thin text (the corner panels' staff tiles first). Its word
## is the thin face's label role (`UiText`, in capitals), its height that word's cap and SLIM_PAD
## (`slim_height`), so it follows the Text size setting: drawn again on NOTIFICATION_THEME_CHANGED.

const InputManagerScript := preload("res://core/input/input_manager.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const GLYPH_HEIGHT: float = 10.0
const FONT_SIZE: int = 8
## A key cap is at least this wide, and each letter adds its own width plus a margin.
const KEY_MIN_WIDTH: float = 10.0
const KEY_MARGIN: float = 4.0
const ROUND_WIDTH: float = 10.0
const SHOULDER_MIN_WIDTH: float = 12.0
const MOUSE_WIDTH: float = 8.0
## A slim chip: layout pixels round its word's cap height (top and bottom together), and round its
## word across (`slim`).
const SLIM_PAD: float = 3.0
const SLIM_MARGIN: float = 3.0
const OUTLINE: Color = HudArt.OUTLINE
## A chip's word, and a face button's letter on its colour.
const TEXT_ON_PLAIN: Color = HudArt.CHIP_TEXT
const TEXT_ON_COLOR: Color = HudArt.INK
## The tones (`PixelShape`: Outline, light, base, shadow) of every chip but a face button's: flat, its
## fill with the inner top and left edge lit (`HudArt.chip`'s look), nothing shaded.
const CHIP_TONES: PackedColorArray = [HudArt.OUTLINE, HudArt.CHIP_EDGE, HudArt.CHIP_FILL, HudArt.CHIP_FILL]
## The mouse's lit button.
const MOUSE_LIT: Color = HudArt.GOLD
## The art pixel, in layout pixels; how far each shape's top (and bottom) corners are cut, in art
## pixels.
const ART: float = PixelShape.ART_PIXEL
const CUT_KEY: int = 1
const CUT_SHOULDER: int = 2
const CUT_TRIGGER: int = 7
const CUT_MOUSE: int = 4
## The d-pad: its arms' width in art pixels, and the lit arrow at an arm's tip: DPAD_ARROW_ROWS rows,
## two art pixels wide at its point and two wider a row, its point DPAD_ARROW_IN art pixels in from
## the arm's end (worked out from the cross's size, so it stays centred in the arm).
const DPAD_ARM: int = 6
const DPAD_ARROW_ROWS: int = 3
const DPAD_ARROW_IN: int = 2
const DPAD_TURNS: Array[String] = ["up", "right", "down", "left"]
## The PlayStation symbols, 8 × 8 art pixels, strokes two art pixels thick (`#` lit); the circle is a
## ring of the same band.
const SYMBOL_ROWS: Dictionary = {
	"cross": ["##....##", "###..###", ".######.", "..####..", "..####..", ".######.", "###..###", "##....##"],
	"square": ["########", "########", "##....##", "##....##", "##....##", "##....##", "########", "########"],
	"triangle": ["...##...", "..####..", "..####..", ".##..##.", ".##..##.", "##....##", "########", "########"],
}
const SYMBOL_SIDE: int = 8

var _input: InputManagerScript = null
var _player: int = 0
var _action: StringName = &""
var _glyph: Dictionary = GlyphsScript.NO_GLYPH
## The glyph's body and its symbol (a PlayStation glyph's) at the art's detail, baked as the kind
## changes; and the tones its body and its symbol are drawn in (set as the kind changes, never a frame).
var _body: PixelShape = null
var _symbol: PixelShape = null
var _tones: PackedColorArray = PackedColorArray(CHIP_TONES)
var _symbol_tones: PackedColorArray = PackedColorArray(CHIP_TONES)
## Every body and symbol baked so far, by its shape, size and label (`_baked_shape`): a shape is
## never changed once baked, so glyphs alike share one, and a menu's glyphs are made in no time (#972:
## a bake took about 0.75 ms, and the HUD's start baked some hundred of them, twice each).
static var _baked: Dictionary = {}

## Drawn slim, its word in the thin face (see the top); set before or after it shows.
var slim: bool = false:
	set(value):
		if value != slim:
			slim = value
			_refresh()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ROUND_WIDTH, GLYPH_HEIGHT)


## A slim chip's height at the text size now (layout pixels): the label role's cap and SLIM_PAD.
static func slim_height() -> float:
	return ceilf(float(UiText.size_of(UiText.Role.LABEL)) / float(PictureGrid.PICTURE_SCALE)) + SLIM_PAD


## The chip's height: GLYPH_HEIGHT, or `slim_height` when slim.
func height() -> float:
	return slim_height() if slim else GLYPH_HEIGHT


## Use this input manager; null uses the "PlayerInput" autoload.
func bind(input: InputManagerScript) -> void:
	if _input != null and _input.glyph_kind_changed.is_connected(_on_kind_changed):
		_input.glyph_kind_changed.disconnect(_on_kind_changed)
	_input = input
	if _input != null:
		_input.glyph_kind_changed.connect(_on_kind_changed)
	_refresh()


## Draw the button of `action` for `player`.
func show_action(player: int, action: StringName) -> void:
	_player = player
	_action = action
	if _input == null:
		bind(get_node_or_null("/root/PlayerInput") as InputManagerScript)
	else:
		_refresh()


func action() -> StringName:
	return _action


## What is drawn, as GlyphsScript.glyph answers: shape, label and colour.
func current_glyph() -> Dictionary:
	return _glyph


func _notification(what: int) -> void:
	# The HUD theme's font is known only inside the tree, so measure again there.
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_THEME_CHANGED:
		_refresh()


func _on_kind_changed(player: int) -> void:
	if player == _player:
		_refresh()


func _refresh() -> void:
	var kind: int = GlyphsScript.Kind.KEYBOARD if _input == null else _input.glyph_kind(_player)
	_glyph = GlyphsScript.glyph(kind, _action)
	custom_minimum_size = Vector2(ceilf(_glyph_width()), height())
	_bake()
	queue_redraw()


## The glyph's body at the art's detail (for tests).
func body() -> PixelShape:
	return _body


## The body (and the symbol) of the glyph shown, at the art's detail, its Outline in its own size.
func _bake() -> void:
	var wide: int = roundi(custom_minimum_size.x / ART) - 2
	var tall: int = roundi(height() / ART) - 2
	_symbol = null
	var color: Color = _glyph["color"]
	_tones = PackedColorArray(CHIP_TONES)
	var shape: int = int(_glyph["shape"])
	_body = _baked_shape(shape, wide, tall)
	match shape:
		GlyphsScript.Shape.FACE:
			# Flat in its colour, edge to edge, in its Outline.
			_tones = PackedColorArray([OUTLINE, color, color, color])
		GlyphsScript.Shape.SYMBOL:
			_symbol = _baked_symbol(String(_glyph["label"]))
			_symbol_tones = PackedColorArray([OUTLINE, color, color, color])


## The body of a glyph of `shape` (`GlyphsScript.Shape`), `wide` × `tall` art pixels inside its
## Outline, baked once (`_baked`).
static func _baked_shape(shape: int, wide: int, tall: int) -> PixelShape:
	var key := Vector3i(shape, wide, tall)
	if _baked.has(key):
		return _baked[key]
	var body: PixelShape = null
	match shape:
		GlyphsScript.Shape.KEY:
			body = PixelShape.from_rows(cap_rows(wide, tall, CUT_KEY, CUT_KEY), true)
		GlyphsScript.Shape.SHOULDER:
			body = PixelShape.from_rows(cap_rows(wide, tall, cut_for(CUT_SHOULDER, tall), CUT_KEY), true)
		GlyphsScript.Shape.TRIGGER:
			body = PixelShape.from_rows(cap_rows(wide, tall, cut_for(CUT_TRIGGER, tall), CUT_KEY), true)
		GlyphsScript.Shape.MOUSE:
			body = PixelShape.from_rows(cap_rows(wide, tall, cut_for(CUT_MOUSE, tall), cut_for(CUT_MOUSE, tall)), true)
		GlyphsScript.Shape.DPAD:
			body = PixelShape.from_rows(dpad_rows(tall), true)
		GlyphsScript.Shape.FACE, GlyphsScript.Shape.SYMBOL:
			body = PixelShape.disc(tall, false)
	_baked[key] = body
	return body


## A PlayStation glyph's symbol (`label`: cross, square, triangle, else the circle), baked once.
static func _baked_symbol(label: String) -> PixelShape:
	if _baked.has(label):
		return _baked[label]
	var symbol: PixelShape = PixelShape.from_rows(PackedStringArray(SYMBOL_ROWS[label]), false, false) if SYMBOL_ROWS.has(label) else PixelShape.ring(SYMBOL_SIDE, 2, false, false)
	_baked[label] = symbol
	return symbol


## A cut of `cut` art pixels on a cap `tall` art pixels high: as it is, but never past the cap's
## middle less a row (a slim chip's trigger keeps its word's rows whole).
static func cut_for(cut: int, tall: int) -> int:
	return mini(cut, maxi(tall / 2 - 1, 1))


## A cap's rows, `wide` × `tall` art pixels (`#` filled), its top corners cut by `top` stepping in a
## pixel a row and its bottom ones by `bottom`.
static func cap_rows(wide: int, tall: int, top: int, bottom: int) -> PackedStringArray:
	var rows := PackedStringArray()
	for y in tall:
		var inset: int = _inset(y, tall, top, bottom)
		rows.append(".".repeat(inset) + "#".repeat(maxi(wide - 2 * inset, 0)) + ".".repeat(inset))
	return rows


## How far row `y` of a cap `tall` rows high is cut in at each end.
static func _inset(y: int, tall: int, top: int, bottom: int) -> int:
	if y < top:
		return top - y
	if y >= tall - bottom:
		return bottom - (tall - 1 - y)
	return 0


## The d-pad's cross, `side` × `side` art pixels, its arms DPAD_ARM wide.
static func dpad_rows(side: int) -> PackedStringArray:
	var rows := PackedStringArray()
	var from: int = (side - DPAD_ARM) / 2
	for y in side:
		var row: String = ""
		for x in side:
			var in_arm: bool = (x >= from and x < from + DPAD_ARM) or (y >= from and y < from + DPAD_ARM)
			row += "#" if in_arm else "."
		rows.append(row)
	return rows


func _glyph_width() -> float:
	var label: String = _glyph["label"]
	if slim:
		# Each as wide as it is tall at least (a disc a circle), a word with its margin.
		var tall: float = slim_height()
		match int(_glyph["shape"]):
			GlyphsScript.Shape.KEY, GlyphsScript.Shape.SHOULDER, GlyphsScript.Shape.TRIGGER:
				return maxf(tall + 2.0, ceilf(_text_width(_word(label)) + 2.0 * SLIM_MARGIN))
			GlyphsScript.Shape.MOUSE:
				return tall - 2.0
		return tall
	match int(_glyph["shape"]):
		GlyphsScript.Shape.KEY:
			return maxf(KEY_MIN_WIDTH, _text_width(label) + KEY_MARGIN)
		GlyphsScript.Shape.SHOULDER, GlyphsScript.Shape.TRIGGER:
			return maxf(SHOULDER_MIN_WIDTH, _text_width(label) + KEY_MARGIN)
		GlyphsScript.Shape.MOUSE:
			return MOUSE_WIDTH
	return ROUND_WIDTH


## The word a chip writes for `label`: as it is, or in capitals when slim (the label role's).
func _word(label: String) -> String:
	return label.to_upper() if slim else label


func _text_width(text: String) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x


func _font() -> Font:
	return UiText.font() if slim else get_theme_default_font()


func _font_size() -> int:
	return UiText.size_of(UiText.Role.LABEL) if slim else FONT_SIZE


func _draw() -> void:
	if _body == null:
		return
	# Shapes, then the symbol and the marks, then the word (the README, "Draw calls and glyphs").
	var area := Rect2(Vector2.ZERO, Vector2(custom_minimum_size.x, height()))
	_body.draw_at(self, Vector2.ZERO, _tones)
	match int(_glyph["shape"]):
		GlyphsScript.Shape.KEY, GlyphsScript.Shape.SHOULDER, GlyphsScript.Shape.TRIGGER:
			_draw_label(area, _glyph["label"], TEXT_ON_PLAIN)
		GlyphsScript.Shape.FACE:
			_draw_label(area, _glyph["label"], TEXT_ON_COLOR)
		GlyphsScript.Shape.SYMBOL:
			if _symbol != null:
				_symbol.draw(self, area.get_center(), _symbol_tones)
		GlyphsScript.Shape.MOUSE:
			_draw_mouse(area)
		GlyphsScript.Shape.DPAD:
			_draw_dpad()


func _draw_label(area: Rect2, text: String, text_color: Color) -> void:
	var font: Font = _font()
	var size: int = _font_size()
	var word: String = _word(text)
	var width: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if slim:
		# The thin face's cap centred on the chip, at the picture's pixels (half a layout pixel).
		var cap: float = float(size) / float(PictureGrid.PICTURE_SCALE)
		var at := Vector2(area.position.x + (area.size.x - width) * 0.5, area.position.y + (area.size.y + cap) * 0.5)
		draw_string(font, (at / ART).round() * ART, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, text_color)
		return
	var ascent: float = font.get_ascent(size)
	var height: float = font.get_height(size)
	var origin := Vector2(area.position.x + (area.size.x - width) * 0.5, area.position.y + (area.size.y - height) * 0.5 + ascent)
	draw_string(font, origin.round(), word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, text_color)


## The d-pad's lit arm (its label: `up`, `right`, `down`, `left`), or every arm (`all`): an arrow at
## its tip in the chip's word colour, pointing out.
func _draw_dpad() -> void:
	draw_dpad_arrows(self, String(_glyph["label"]), roundi(height() / ART) - 2)


## The d-pad's arrows for `label` on `target` (anything with `draw_rect`), the cross `side` art pixels
## square inside its Outline: each arrow's rows mirrored about the cross's middle for each arm, so
## every arm's is the up arm's turned.
static func draw_dpad_arrows(target: Object, label: String, side: int) -> void:
	for turn in DPAD_TURNS.size():
		if label != DPAD_TURNS[turn] and label != "all":
			continue
		for row in DPAD_ARROW_ROWS:
			var length: int = 2 + 2 * row
			var x: int = side / 2 - 1 - row
			var y: int = DPAD_ARROW_IN + row
			var run := Rect2(x, y, length, 1)
			match turn:
				1:
					run = Rect2(side - 1 - y, x, 1, length)
				2:
					run = Rect2(side - x - length, side - 1 - y, length, 1)
				3:
					run = Rect2(y, side - x - length, 1, length)
			# The cross sits inside its Outline, an art pixel in.
			target.draw_rect(Rect2((run.position + Vector2.ONE) * ART, run.size * ART), TEXT_ON_PLAIN)


## The mouse: its body with the button of its label lit (LMB the left, RMB the right), split down
## the middle and from the palm by the Outline, the way a player reads "click".
func _draw_mouse(area: Rect2) -> void:
	var wide: int = roundi(area.size.x / ART) - 2
	var tall: int = roundi(area.size.y / ART) - 2
	var half: int = wide / 2
	var right: bool = String(_glyph["label"]) == "RMB"
	var rows: int = tall / 2 - 1
	for y in rows:
		var inset: int = _inset(y, tall, CUT_MOUSE, CUT_MOUSE)
		var from: int = half + 1 if right else inset
		var to: int = wide - inset if right else half
		if to > from:
			draw_rect(Rect2((from + 1) * ART, (y + 1) * ART, (to - from) * ART, ART), MOUSE_LIT)
	draw_rect(Rect2((half + 1) * ART, ART, ART, rows * ART), OUTLINE)
	draw_rect(Rect2(2.0 * ART, (rows + 1) * ART, (wide - 2) * ART, ART), OUTLINE)

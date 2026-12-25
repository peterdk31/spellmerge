extends Control
## One row of a hub place's menu (hud/menus/place; meta progression MP6): a `RowView` drawn, whatever
## kind of row made it (a boon, and later a blueprint, a pact, an islet). Its icon, its name and its
## rank as pips (filled for each built, of its top rank), what it does under them, and at its right its
## price with Runedust's icon (red, with SHORT under it, when the hub's Runedust is too little) or a
## word for a row that cannot be acted on ("Built", "Locked"), or "Free" for a price of nothing (an islet raised, MP8). A UIFocus control: focus and A are the
## menu's. Drawn by itself, in the palette, by whole pixels, in the flat look of the merge menu's rows
## (`merge_row.gd`): a flat tile, the words in the thin face (`UiText`), as tall as the text size wants
## (`row_height`).

const HudArt := preload("res://hud/widgets/hud_art.gd")
const RunedustLook := preload("res://hud/widgets/runedust_look.gd")

## Its words' roles in the thin face: the name, what it does, the price and the word under it.
const ROLE: UiText.Role = UiText.Role.BODY
const DETAIL_ROLE: UiText.Role = UiText.Role.LABEL
const PRICE_ROLE: UiText.Role = UiText.Role.NUMBER
const NOTE_ROLE: UiText.Role = UiText.Role.LABEL
## Its least height and its width, the icon's size, the price's column and the air inside its tile.
const HEIGHT: float = 26.0
const WIDTH: float = 236.0
const ICON: float = 16.0
const PRICE_WIDTH: float = 40.0
const PAD: float = 4.0
## Where its words start, and the width they have before its price: what it does is one line, cut there.
const WORDS_X: float = PAD + ICON + 5.0
const WORDS_WIDTH: float = WIDTH - WORDS_X - PRICE_WIDTH - PAD
## A rank pip's size and step.
const PIP: float = 3.0
const PIP_STEP: float = 5.0
const RIM: Color = Color("#4a4663")
const TEXT: Color = HudArt.TEXT
const MUTED: Color = HudArt.TEXT_MUTED
const DIM: Color = HudArt.TEXT_DIM
const GOLD: Color = HudArt.GOLD
const RED: Color = Color("#e0592f")
const OUTLINE: Color = HudArt.OUTLINE
## Said under a price the hub's Runedust cannot pay (the red repeats it), and in place of a price.
const SHORT_TEXT: String = "SHORT"
const BUILT_TEXT: String = "Built"
const LOCKED_TEXT: String = "Locked"
## Said in place of a price of nothing (an islet's raising: the owner's answer 14, no Runedust).
const FREE_TEXT: String = "Free"

## The row shown (null: hidden).
var view: RowView = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit()


## A row's height at the text size now: HEIGHT, or its two lines of words and its air when more.
static func row_height() -> float:
	var font: Font = UiText.font()
	var words: float = ceilf(font.get_height(UiText.size_of(ROLE))) + ceilf(font.get_height(UiText.size_of(DETAIL_ROLE))) + 1.0
	return maxf(HEIGHT, words + PAD * 2.0)


func _fit() -> void:
	custom_minimum_size = Vector2(WIDTH, row_height())
	size = custom_minimum_size


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_fit()
		queue_redraw()


## Show `shown` (null hides it: UIFocus then skips it).
func show_view(shown: RowView) -> void:
	view = shown
	visible = shown != null
	queue_redraw()


## Its name (for tests and the menu's title).
func words() -> String:
	return view.title if view != null else ""


## What its right column says: the price, or a word for a row that cannot be acted on.
func price_words() -> String:
	if view == null:
		return ""
	if view.price == 0:
		return FREE_TEXT
	if view.price > 0:
		return str(view.price)
	if view.done:
		return BUILT_TEXT
	return view.note if view.note != "" else LOCKED_TEXT


func _draw() -> void:
	if view == null:
		return
	HudArt.flat_tile(self, Rect2(Vector2.ZERO, size))
	var icon_at := Vector2(PAD, floorf((size.y - ICON) * 0.5))
	var box := Rect2(icon_at, Vector2(ICON, ICON))
	draw_rect(box.grow(1.0), OUTLINE)
	if view.icon != null:
		draw_texture_rect(view.icon, box, false)
	else:
		draw_rect(box, RIM)
	var font: Font = UiText.font()
	var name_size: int = UiText.size_of(ROLE)
	var detail_size: int = UiText.size_of(DETAIL_ROLE)
	var x: float = WORDS_X
	var text_width: float = WORDS_WIDTH
	var name_height: float = ceilf(font.get_height(name_size))
	var top: float = floorf((size.y - name_height - 1.0 - ceilf(font.get_height(detail_size))) * 0.5)
	var name_at := Vector2(x, top + font.get_ascent(name_size)).round()
	draw_string(font, name_at, view.title, HORIZONTAL_ALIGNMENT_LEFT, text_width, name_size, TEXT)
	# Its rank as pips after its name: one a rank, filled gold for each built.
	if view.top_rank > 1:
		var pips_x: float = x + font.get_string_size(view.title, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x + 4.0
		var pip_y: float = top + floorf((name_height - PIP) * 0.5)
		for rank in view.top_rank:
			var pip := Rect2(Vector2(pips_x + float(rank) * PIP_STEP, pip_y), Vector2(PIP, PIP))
			draw_rect(pip.grow(1.0), OUTLINE)
			draw_rect(pip, GOLD if rank < view.rank else RIM)
	var detail_at := Vector2(x, top + name_height + 1.0 + font.get_ascent(detail_size)).round()
	draw_string(font, detail_at, view.detail, HORIZONTAL_ALIGNMENT_LEFT, text_width, detail_size, MUTED)
	_draw_price(font)


## The right column: the price and Runedust's icon (red, SHORT under it, when too little), else a word.
func _draw_price(font: Font) -> void:
	var price_size: int = UiText.size_of(PRICE_ROLE)
	var note_size: int = UiText.size_of(NOTE_ROLE)
	var right: float = size.x - PAD
	var words_now: String = price_words()
	if view.price == 0:
		# Free: the word in gold, no Runedust's icon (nothing to pay).
		var free_width: float = font.get_string_size(words_now, HORIZONTAL_ALIGNMENT_LEFT, -1, price_size).x
		draw_string(font, Vector2(right - free_width, floorf(size.y * 0.5) + floorf(font.get_ascent(price_size) * 0.5)).round(), words_now, HORIZONTAL_ALIGNMENT_LEFT, -1, price_size, GOLD)
		return
	if view.price < 0:
		var width: float = font.get_string_size(words_now, HORIZONTAL_ALIGNMENT_LEFT, -1, note_size).x
		draw_string(font, Vector2(right - width, floorf(size.y * 0.5) + floorf(font.get_ascent(note_size) * 0.5)).round(), words_now, HORIZONTAL_ALIGNMENT_LEFT, -1, note_size, DIM)
		return
	var short: bool = view.short
	var colour: Color = RED if short else GOLD
	var icon_size: float = 10.0
	var price_width: float = font.get_string_size(words_now, HORIZONTAL_ALIGNMENT_LEFT, -1, price_size).x
	var line_height: float = ceilf(font.get_height(price_size))
	var top: float = floorf((size.y - line_height - (ceilf(font.get_height(note_size)) + 1.0 if short else 0.0)) * 0.5)
	var icon_at := Vector2(right - icon_size, top + floorf((line_height - icon_size) * 0.5))
	draw_texture_rect(RunedustLook.ICON, Rect2(icon_at.round(), Vector2(icon_size, icon_size)), false)
	draw_string(font, Vector2(icon_at.x - 2.0 - price_width, top + font.get_ascent(price_size)).round(), words_now, HORIZONTAL_ALIGNMENT_LEFT, -1, price_size, colour)
	if short:
		var short_width: float = font.get_string_size(SHORT_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, note_size).x
		draw_string(font, Vector2(right - short_width, top + line_height + 1.0 + font.get_ascent(note_size)).round(), SHORT_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, note_size, RED)

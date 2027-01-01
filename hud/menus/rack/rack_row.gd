extends "res://hud/menus/sendoff/sendoff_row.gd"
## A row of a seat's rack menu (hud/menus/rack; kept staffs KS4, KS6): a staff as the Sendoff's (`sendoff_row.gd`), or one
## thing to do with a staff (`rack_sheet.gd`'s view): its title, its number now and next beside it or what it
## means under it, and at its right the Heartwood it costs (red when that is short) or gives back, or a word. A number
## grown glows gold and eases back.

const HeartwoodCount := preload("res://hud/widgets/heartwood_count.gd")
const PRICE_ROLE: UiText.Role = UiText.Role.NUMBER
const WOOD_ICON: float = 10.0
## Where a number now ends and its next begins, the sign between them.
const NOW_END: float = 118.0
const NEXT_AT: float = 134.0
const ARROW: String = ">"
const RED: Color = Color("#e0592f")
## The seconds a grown number glows.
const GLOW: float = 0.5

## How much of its glow is left, 1 to 0.
var glow: float = 0.0


func words() -> String:
	return String(view.get("title", super()))


## Its second line: what doing it means.
func detail_words() -> String:
	return String(view.get("detail", ""))


## Its number now and next ("16 > 17"; at its highest only now).
func number_words() -> String:
	return " ".join([view["now"], ARROW, view["next"]]) if view.has("next") else String(view.get("now", ""))


func price_words() -> String:
	return ("+%d" if view.get("back", false) else "%d") % int(view["price"]) if view.has("price") else note_words()


func shine() -> void:
	glow = 1.0
	queue_redraw()


## The glow eases by `delta` seconds (the menu steps it a drawn frame).
func step(delta: float) -> void:
	if glow > 0.0:
		glow = maxf(glow - delta / GLOW, 0.0)
		queue_redraw()


func _draw() -> void:
	if not view.has("title"):
		super()
		return
	HudArt.flat_tile(self, Rect2(Vector2.ZERO, size))
	var font: Font = UiText.font()
	var title_size: int = UiText.size_of(NAME_ROLE)
	var detail_size: int = UiText.size_of(NUMBERS_ROLE)
	if view.has("now"):
		_draw_price(font)
		_draw_numbers(font, title_size)
		return
	var title_height: float = ceilf(font.get_height(title_size))
	var top: float = floorf((size.y - title_height - ceilf(font.get_height(detail_size))) * 0.5)
	var words_width: float = size.x - PAD * 4.0 - _draw_price(font)
	draw_string(font, Vector2(PAD * 2.0, top + font.get_ascent(title_size)).round(), words(), HORIZONTAL_ALIGNMENT_LEFT, words_width, title_size, HudArt.TEXT)
	draw_string(font, Vector2(PAD * 2.0, top + title_height + font.get_ascent(detail_size)).round(), detail_words(), HORIZONTAL_ALIGNMENT_LEFT, words_width, detail_size, HudArt.TEXT_MUTED)


## Its title, its number now (glowing when it just grew) and the next, on one line.
func _draw_numbers(font: Font, title_size: int) -> void:
	var number_size: int = UiText.size_of(PRICE_ROLE)
	draw_string(font, Vector2(PAD * 2.0, _base_line(font, title_size)), words(), HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, HudArt.TEXT)
	var now: String = view["now"]
	var line: float = _base_line(font, number_size)
	var width: float = font.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
	draw_string(font, Vector2(roundf(NOW_END - width), line), now, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, HudArt.TEXT_MUTED.lerp(HudArt.GOLD, glow))
	if view.has("next"):
		var arrow: float = font.get_string_size(ARROW, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
		draw_string(font, Vector2(roundf((NOW_END + NEXT_AT - arrow) * 0.5), line), ARROW, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, HudArt.TEXT_DIM)
		draw_string(font, Vector2(NEXT_AT, line), String(view["next"]), HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, HudArt.TEXT)


## Where a line of `words_size` in the row's middle stands.
func _base_line(font: Font, words_size: int) -> float:
	return roundf((size.y - font.get_height(words_size)) * 0.5 + font.get_ascent(words_size))


## The price and Heartwood's icon, or the row's word; the width it takes.
func _draw_price(font: Font) -> float:
	var said: String = price_words()
	if said == "":
		return 0.0
	var priced: bool = view.has("price")
	var words_size: int = UiText.size_of(PRICE_ROLE if priced else NUMBERS_ROLE)
	var width: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size).x
	var right: float = size.x - PAD * 2.0
	if priced:
		draw_texture_rect(HeartwoodCount.ICON, Rect2(right - WOOD_ICON, floorf((size.y - WOOD_ICON) * 0.5), WOOD_ICON, WOOD_ICON), false)
		right -= WOOD_ICON + PAD
	var colour: Color = HudArt.TEXT_MUTED if not priced else RED if view.get("short", false) else HeartwoodCount.WARM
	draw_string(font, Vector2(roundf(right - width), _base_line(font, words_size)), said, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size, colour)
	return size.x - right + width

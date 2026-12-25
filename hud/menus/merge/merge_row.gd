extends Control
## One pair a seat may merge at a Spellmerger, a row of its merge menu (hud/menus/merge; docs/
## milestones/run-loop.md, RL6b): the card's icon twice, overlapping (the two copies), an arrow, the
## card a level up with its level's gold pips, its name, and the price in coins under it (red when the
## seat has too few). As the Rewards area's view says it (`merger_near_changed`'s pair: `icon`,
## `name`, `level`, `from`, `price`, `afford`). A UIFocus control: focus and A are the menu's. Drawn
## by itself, in the palette, by whole pixels. In the flat look (HUD redesign H5a, a "Rail" row): a
## flat tile, no outline (the menu's gold focus ring says which is focused), its words in the thin face
## (`UiText`: the name and the price in the body role, SHORT after the price in small capitals when
## the seat has too few coins, never by colour alone), as tall as the text size wants (`row_height`).

const HudArt := preload("res://hud/widgets/hud_art.gd")

## Its words' roles in the thin face: the name, the price, and SHORT after it.
const ROLE: UiText.Role = UiText.Role.BODY
const PRICE_ROLE: UiText.Role = UiText.Role.BODY
const SHORT_ROLE: UiText.Role = UiText.Role.LABEL
## Its least height and its width, the icons' size and the air inside its tile.
const HEIGHT: float = 22.0
const WIDTH: float = 168.0
const ICON: float = 16.0
const PAD: float = 3.0
## How far the second copy sits from the first.
const OVERLAP: float = 6.0
const RIM: Color = Color("#4a4663")
const TEXT: Color = HudArt.TEXT
const MUTED: Color = HudArt.TEXT_MUTED
const GOLD: Color = HudArt.GOLD
const RED: Color = Color("#e0592f")
const OUTLINE: Color = HudArt.OUTLINE
const PRICE_TEXT: String = "%d coins"
## Said after the price when the seat has too few coins (the red repeats it).
const SHORT_TEXT: String = "SHORT"

## The pair shown (the Rewards area's view).
var pair: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit()


## A row's height at the text size now: HEIGHT, or its two lines of words and its air when more.
static func row_height() -> float:
	var font: Font = UiText.font()
	var words: float = ceilf(font.get_height(UiText.size_of(ROLE))) + ceilf(font.get_height(UiText.size_of(PRICE_ROLE))) + 1.0
	return maxf(HEIGHT, words + PAD * 2.0)


func _fit() -> void:
	custom_minimum_size = Vector2(WIDTH, row_height())
	size = custom_minimum_size


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_fit()
		queue_redraw()


## Show `view`, one pair; an empty one hides it (UIFocus then skips it).
func show_pair(view: Dictionary) -> void:
	pair = view
	visible = not view.is_empty()
	queue_redraw()


## Its words: the card's name at its new level, and the price (for tests).
func words() -> String:
	return String(pair.get("name", ""))


func price_words() -> String:
	return PRICE_TEXT % int(pair.get("price", 0))


func _draw() -> void:
	if pair.is_empty():
		return
	HudArt.flat_tile(self, Rect2(Vector2.ZERO, size))
	var icon: Texture2D = pair.get("icon") as Texture2D
	var y: float = floorf((size.y - ICON) * 0.5)
	# The two copies, the second over the first.
	_icon(icon, Vector2(PAD, y))
	_icon(icon, Vector2(PAD + OVERLAP, y))
	# An arrow, then the card a level up.
	var arrow_x: float = PAD + OVERLAP + ICON + 3.0
	var mid: float = floorf(size.y * 0.5)
	draw_rect(Rect2(Vector2(arrow_x, mid), Vector2(5.0, 1.0)), MUTED)
	for depth in 3:
		draw_rect(Rect2(Vector2(arrow_x + 5.0 - float(depth), mid - float(depth)), Vector2(1.0, float(depth * 2 + 1))), MUTED)
	var merged_x: float = arrow_x + 9.0
	_icon(icon, Vector2(merged_x, y))
	var level: int = int(pair.get("level", 2))
	for pip in level:
		draw_rect(Rect2(Vector2(merged_x + 1.0 + float(pip) * 3.0, y + ICON - 1.0), Vector2(2.0, 2.0)), GOLD)
	var font: Font = UiText.font()
	var name_size: int = UiText.size_of(ROLE)
	var price_size: int = UiText.size_of(PRICE_ROLE)
	var x: float = merged_x + ICON + 4.0
	var name_height: float = ceilf(font.get_height(name_size))
	var top: float = floorf((size.y - name_height - 1.0 - ceilf(font.get_height(price_size))) * 0.5)
	draw_string(font, Vector2(x, top + font.get_ascent(name_size)).round(), words(), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - PAD, name_size, TEXT)
	var afford: bool = bool(pair.get("afford", true))
	var price_at := Vector2(x, top + name_height + 1.0 + font.get_ascent(price_size)).round()
	var price: String = price_words()
	draw_string(font, price_at, price, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - PAD, price_size, GOLD if afford else RED)
	if not afford:
		var after: float = font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, price_size).x + 4.0
		draw_string(font, price_at + Vector2(after, 0.0), SHORT_TEXT, HORIZONTAL_ALIGNMENT_LEFT, maxf(size.x - x - PAD - after, 1.0), UiText.size_of(SHORT_ROLE), RED)


func _icon(icon: Texture2D, at: Vector2) -> void:
	var box := Rect2(at, Vector2(ICON, ICON))
	draw_rect(box.grow(1.0), OUTLINE)
	if icon != null:
		draw_texture_rect(icon, box, false)
	else:
		draw_rect(box, RIM)

extends Control
## One pair a seat may merge at a Spellmerger, a row of its merge menu (hud/menus/merge; docs/
## milestones/run-loop.md, RL6b): the card's icon twice, overlapping (the two copies), an arrow, the
## card a level up with its level's gold pips, its name, and the price in coins under it (red when the
## seat has too few). As the Rewards area's view says it (`merger_near_changed`'s pair: `icon`,
## `name`, `level`, `from`, `price`, `afford`). A UIFocus control: focus and A are the menu's. Drawn
## by itself, in the palette, by whole pixels.

const HudArt := preload("res://hud/widgets/hud_art.gd")

const FONT_SIZE: int = 8
## Its height and width, the icons' size and the air inside its frame.
const HEIGHT: float = 22.0
const WIDTH: float = 168.0
const ICON: float = 16.0
const PAD: float = 3.0
## How far the second copy sits from the first.
const OVERLAP: float = 6.0
const BODY: Color = Color("#2b2840")
const RIM: Color = Color("#4a4663")
const RIM_LIGHT: Color = Color("#7a7694")
const TEXT: Color = Color("#f4f1ea")
const MUTED: Color = Color("#a39fb8")
const GOLD: Color = Color("#f2c230")
const RED: Color = Color("#e0592f")
const OUTLINE: Color = Color("#14121f")
const PRICE_TEXT: String = "%d coins"

## The pair shown (the Rewards area's view).
var pair: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size = Vector2(WIDTH, HEIGHT)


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
	var body := Rect2(Vector2.ZERO, size)
	draw_rect(HudArt.inside_cut(body), BODY)
	HudArt.tile(self, body, RIM_LIGHT, RIM)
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
	var font: Font = get_theme_default_font()
	var x: float = merged_x + ICON + 4.0
	var ascent: float = font.get_ascent(FONT_SIZE)
	draw_string(font, Vector2(x, 2.0 + ascent).round(), words(), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - PAD, FONT_SIZE, TEXT)
	draw_string(font, Vector2(x, 11.0 + ascent).round(), price_words(), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - PAD, FONT_SIZE, GOLD if bool(pair.get("afford", true)) else RED)


func _icon(icon: Texture2D, at: Vector2) -> void:
	var box := Rect2(at, Vector2(ICON, ICON))
	draw_rect(box.grow(1.0), OUTLINE)
	if icon != null:
		draw_texture_rect(icon, box, false)
	else:
		draw_rect(box, RIM)

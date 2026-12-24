extends Control
## One card of a seat's bag it may give the Magician, a row of the card trick's menu (`card_hat_menu.gd`): its
## icon with its level's pips, its name, and how many the bag holds. As the Rewards area's view says it
## (`card_hat_near_changed`). A flat "Rail" row, as tall as the text size wants; focus and A are the menu's.

const HudArt := preload("res://hud/widgets/hud_art.gd")
const LevelPips := preload("res://hud/widgets/level_pips.gd")

const ROLE: UiText.Role = UiText.Role.BODY
const WIDTH: float = 216.0
const HEIGHT: float = 20.0
const ICON: float = 16.0
const PAD: float = 2.0
const COUNT_TEXT: String = "x%d"

## The card shown (the Rewards area's view).
var card: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit()


static func row_height() -> float:
	return maxf(HEIGHT, ceilf(UiText.font().get_height(UiText.size_of(ROLE))) + PAD * 2.0)


func _fit() -> void:
	custom_minimum_size = Vector2(WIDTH, row_height())
	size = custom_minimum_size


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_fit()
		queue_redraw()


## Show `view`, one card; an empty one hides it.
func show_card(view: Dictionary) -> void:
	card = view
	visible = not view.is_empty()
	queue_redraw()


## Its words (for tests).
func words() -> String:
	return name_of(card)


## A card's own name in its view, without how many there are of it.
static func name_of(view: Dictionary) -> String:
	return String(view.get("name", "")).trim_suffix(" x%d" % int(view.get("count", 1)))


## A card's icon in a tile of ICON at `at`, its level's pips on it.
static func draw_icon(on: Control, view: Dictionary, at: Vector2) -> void:
	var box := Rect2(at, Vector2(ICON, ICON))
	var icon: Texture2D = view.get("icon") as Texture2D
	on.draw_rect(box, HudArt.OUTLINE)
	if icon != null:
		on.draw_texture_rect(icon, box, false)
	LevelPips.draw(on, at, int(view.get("level", CardLevels.FIRST)))


func _draw() -> void:
	if card.is_empty():
		return
	HudArt.flat_tile(self, Rect2(Vector2.ZERO, size))
	draw_icon(self, card, Vector2(PAD, floorf((size.y - ICON) * 0.5)))
	var font: Font = UiText.font()
	var words_size: int = UiText.size_of(ROLE)
	var y: float = floorf((size.y - font.get_height(words_size)) * 0.5) + font.get_ascent(words_size)
	var count: int = int(card.get("count", 1))
	var held: String = COUNT_TEXT % count if count > 1 else ""
	var held_wide: float = ceilf(font.get_string_size(held, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size).x)
	var x: float = PAD + ICON + 5.0
	draw_string(font, Vector2(x, y).round(), words(), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - held_wide - PAD * 4.0, words_size, HudArt.TEXT)
	draw_string(font, Vector2(size.x - held_wide - PAD * 2.0, y).round(), held, HORIZONTAL_ALIGNMENT_LEFT, -1, words_size, HudArt.TEXT_MUTED)

extends "res://hud/menus/rack/rack_row.gd"
## A row of a seat's menu at the Staffsmith (hud/menus/smith; docs/milestones/staffsmith.md): a staff or one thing to do
## with it as the rack's (`rack_row.gd`), or a place for a card (a view with `at`): the card's icon in the gold frame a
## built-in card has everywhere, its name (glowing gold when it was just drawn) and what another costs. While it is drawn
## the icons run past (`card_reel.gd`) and its name waits.

const ReelScript := preload("res://hud/menus/smith/card_reel.gd")
const CARD: float = 16.0
const WAITS: String = "..."

## The draw it shows now (null: none).
var reel: ReelScript = null


func words() -> String:
	return super() if reel == null else WAITS


func _draw() -> void:
	if not view.has("at"):
		super()
		return
	HudArt.flat_tile(self, Rect2(Vector2.ZERO, size))
	var cell := Rect2(PAD * 2.0, floorf((size.y - CARD) * 0.5), CARD, CARD)
	var card: SpellComponent = view.get("card") as SpellComponent
	BuiltInTiles.draw_one(self, cell, IconDetail.fitting(card.icon, card.icon_small, CARD) if card != null and reel == null else null)
	if reel != null:
		reel.draw(self, cell)
	var font: Font = UiText.font()
	var title_size: int = UiText.size_of(NAME_ROLE)
	var detail_size: int = UiText.size_of(NUMBERS_ROLE)
	var title_height: float = ceilf(font.get_height(title_size))
	var said: String = detail_words()
	var top: float = floorf((size.y - title_height - (ceilf(font.get_height(detail_size)) if said != "" else 0.0)) * 0.5)
	var left: float = cell.end.x + PAD * 2.0
	var width: float = size.x - left - PAD * 2.0 - (_draw_price(font) if reel == null else 0.0)
	draw_string(font, Vector2(left, top + font.get_ascent(title_size)).round(), words(), HORIZONTAL_ALIGNMENT_LEFT, width, title_size, HudArt.TEXT.lerp(HudArt.GOLD, glow))
	if reel == null and said != "":
		draw_string(font, Vector2(left, top + title_height + font.get_ascent(detail_size)).round(), said, HORIZONTAL_ALIGNMENT_LEFT, width, detail_size, HudArt.TEXT_MUTED)

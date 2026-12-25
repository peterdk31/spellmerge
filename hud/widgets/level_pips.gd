extends RefCounted
## A card's level as pips (run loop RL6a, docs/milestones/run-loop.md, "Card levels and the
## Spellmerger"): one small gold pip for each level, drawn in a row from a tile's top-left corner, so a
## level 2 bolt reads apart from a level 1 one wherever a card is shown (the builder's ring and slots,
## the inventory's ring). A card at the first level has none, so the cards as they drop look as before.
##
## Each pip is three layout pixels square at the art's detail (`HudArt`): an Outline round a Spark
## pip lit along its top-left, the pips touching so their outlines share a line. Static, display
## only: a call draws a few rects on `target` and allocates nothing.
##
##     LevelPips.draw(self, rect.position, level)

const HudArt := preload("res://hud/widgets/hud_art.gd")

## One pip's side, and the step from one pip to the next (their outlines shared), in layout pixels.
const SIDE: float = 3.0
const STEP: float = SIDE - HudArt.A


## How wide `level`'s pips are (0 for the first level).
static func width(level: int) -> float:
	var count: int = pips(level)
	return 0.0 if count == 0 else SIDE + STEP * float(count - 1)


## How many pips `level` shows: one a level from the second on (none at the first).
static func pips(level: int) -> int:
	var at: int = CardLevels.clamp_level(level)
	return 0 if at <= CardLevels.FIRST else at


## Draw `level`'s pips on `target` from `corner` (a tile's top-left). They are a part of the card's
## tile, so they come and go with it (a card flying into a slot lands with them).
static func draw(target: Object, corner: Vector2, level: int) -> void:
	var count: int = pips(level)
	if count == 0:
		return
	var a: float = HudArt.A
	var spark: PackedColorArray = HudArt.SPARK
	target.call(&"draw_rect", Rect2(corner, Vector2(SIDE + STEP * float(count - 1), SIDE)), HudArt.OUTLINE)
	for at in count:
		var pip := Rect2(corner + Vector2(STEP * float(at) + a, a), Vector2(SIDE - 2.0 * a, SIDE - 2.0 * a))
		target.call(&"draw_rect", pip, spark[HudArt.BASE])
		target.call(&"draw_rect", Rect2(pip.position, Vector2(pip.size.x, a)), spark[HudArt.LIGHT])
		target.call(&"draw_rect", Rect2(pip.position, Vector2(a, pip.size.y)), spark[HudArt.LIGHT])
		target.call(&"draw_rect", Rect2(pip.end - Vector2(pip.size.x - a, a), Vector2(pip.size.x - a, a)), spark[HudArt.SHADOW])

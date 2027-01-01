extends RefCounted
## A staff's built-in cards as the HUD draws them wherever a staff is shown (`BuiltInLook.icons_of`): each its card's icon
## on a flat tile in a gold hairline frame, as a card a relic adds has in the builder's tree: it came by itself, and nobody
## takes it out. Static only.

const HudArt := preload("res://hud/widgets/hud_art.gd")
const FRAME: Color = HudArt.GOLD
const GAP: float = 3.0


## How wide `count` of them are at `side` pixels each, their frames within, and never over `room`: a staff may have any
## number, and what does not fit beside one another overlaps, as cards in a hand.
static func width(count: int, side: float, room: float = INF) -> float:
	return minf(float(count) * (side + GAP) - GAP + HudArt.ACCENT * 2.0, maxf(room, side + HudArt.ACCENT * 2.0)) if count > 0 else 0.0


## Draws them on `target` in a row within `room`, the first one's icon at `at`, `side` pixels each.
static func draw(target: CanvasItem, at: Vector2, icons: Array[Texture2D], side: float, room: float = INF) -> void:
	var stride: float = (width(icons.size(), side, room) - HudArt.ACCENT * 2.0 - side) / maxf(float(icons.size() - 1), 1.0)
	for n in icons.size():
		draw_one(target, Rect2(at + Vector2(floorf(float(n) * stride), 0.0), Vector2(side, side)), icons[n])


static func draw_one(target: CanvasItem, cell: Rect2, icon: Texture2D) -> void:
	HudArt.flat_tile(target, cell)
	if icon != null:
		target.draw_texture_rect(icon, cell, false)
	HudArt.cut_ring(target, cell.grow(HudArt.ACCENT), FRAME)

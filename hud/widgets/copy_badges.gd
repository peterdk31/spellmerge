extends RefCounted
## What each copy card (`CopyBase`) of a shown staff became, as a small icon in its tile's lower right corner, over its kind bar
## (docs/milestones/copy-cards.md, "What the builder shows"): the builder's slots and its tree. What it stands
## for is the staff view's (`copies`, `Spells.staff_view`); a copy with nothing to copy has none. An icon that
## changes crosses over from the one look to the next (docs/STYLE.md, "Smooth"). Display only.
##
##     _badges.take(plan, clock)                       # as a plan is shown
##     _badges.draw(self, _spells, slot, rect, clock)  # over the slot's tile
##     if _badges.fading(clock - delta): queue_redraw()  # the step before, so the last look is drawn whole

const HudArt := preload("res://hud/widgets/hud_art.gd")

## Its side in layout pixels: a 1x icon at one art pixel a pixel of the picture.
const SIDE: float = 8.0
## Seconds an icon takes to come, go or change.
const FADE: float = 0.15

## Slot -> the card its badge shows, and showed before, and the clock when it changed.
var _now: Dictionary = {}
var _before: Dictionary = {}
var _since: Dictionary = {}


## Shows the copies of the staff view `plan` from `clock` on.
func take(plan: Dictionary, clock: float) -> void:
	var copies: Dictionary = plan.get("copies", {})
	for slot: int in _now.keys():
		if not copies.has(slot):
			_change(slot, &"", clock)
	for slot: int in copies:
		var cards: Array = copies[slot]
		_change(slot, StringName(cards[cards.size() - 1]) if not cards.is_empty() else &"", clock)


## The card slot `slot`'s badge shows (`&""` for none).
func card_at(slot: int) -> StringName:
	return _now.get(slot, &"")


## Whether an icon is still changing at `clock`.
func fading(clock: float) -> bool:
	for slot: int in _since:
		if clock - float(_since[slot]) < FADE:
			return true
	return false


## Draws slot `slot`'s badge over its tile `rect`.
func draw(target: CanvasItem, spells: Node, slot: int, rect: Rect2, clock: float) -> void:
	if not _since.has(slot):
		return
	var share: float = clampf((clock - float(_since[slot])) / FADE, 0.0, 1.0)
	# Inside the tile's frame and over its kind bar.
	var box := Rect2(rect.end - Vector2(SIDE, SIDE + HudArt.ACCENT) - Vector2(HudArt.A, HudArt.A), Vector2(SIDE, SIDE))
	var now: StringName = _now.get(slot, &"")
	var before: StringName = _before.get(slot, &"")
	var ground: float = 1.0 if now != &"" and before != &"" else (share if now != &"" else (1.0 - share if before != &"" else 0.0))
	if ground <= 0.0:
		return
	HudArt.flat_tile(target, box.grow(HudArt.A), Color(HudArt.OUTLINE, ground))
	_draw_icon(target, spells, before, box, 1.0 - share)
	_draw_icon(target, spells, now, box, share)


func _change(slot: int, card: StringName, clock: float) -> void:
	var shown: StringName = _now.get(slot, &"")
	if shown == card:
		return
	_before[slot] = shown
	_now[slot] = card
	_since[slot] = clock


static func _draw_icon(target: CanvasItem, spells: Node, card: StringName, box: Rect2, alpha: float) -> void:
	if card == &"" or alpha <= 0.0 or spells == null:
		return
	var icon: Texture2D = spells.call(&"component_icon_for", card, SIDE)
	if icon != null:
		target.draw_texture_rect(icon, box, false, Color(1.0, 1.0, 1.0, alpha))

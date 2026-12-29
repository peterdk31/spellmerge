extends RefCounted
## A room kind's icon as the view draws it (`RoomKind.icon`; the owner, 2026-12-29: "The icons for the
## doors in the chamber run needs to be easier to decode"): on a chamber run's door signs
## (`chamber_door_signs.gd`) and on its Y map (`chamber_map_look.gd`). One sheet, `tools/kind_icon_art.py`'s, holds each kind's
## picture at the sizes of `SIDES`, one under the other, and the mark of a fight first; everything here is
## drawn from it, so icons drawn one after another are one draw call. Static only; nothing is allocated.

const SHEET: Texture2D = preload("res://art/room_kinds/icons@2x.png")
## The sizes a picture is drawn at on the sheet, in art pixels, and where each lies under the first.
const SIDES: Array[float] = [64.0, 32.0, 16.0]
const TOPS: Array[float] = [0.0, 64.0, 96.0]
## A door sign's icon, in layout pixels: the largest size, whole.
const SIDE: float = 32.0
## The fight mark's side on the sheet; it stands after the last icon.
const MARK_ART: float = 30.0
const MARK: float = 15.0


## Where `kind`'s largest picture lies on the sheet (no area: it has none there).
static func region_of(kind: RoomKind) -> Rect2:
	var icon: AtlasTexture = kind.icon as AtlasTexture if kind != null else null
	return icon.region if icon != null and icon.atlas == SHEET else Rect2()


## True when a sign says with the mark that a fight comes first: there is one, and the icon does not
## show it itself.
static func wears_mark(kind: RoomKind) -> bool:
	return kind != null and kind.holds_fight() and not kind.icon_shows_fight


## The side, in layout pixels, of the largest picture that fits in `room` layout pixels with none of its
## pixels lost: whole times a size of the sheet at two art pixels a layout pixel (the smallest: never less).
static func side_for(room: float) -> float:
	for size: float in SIDES:
		var side: float = size / ArtDetail.DETAIL
		if room >= side:
			return side * floorf(room / side)
	return SIDES[SIDES.size() - 1] / ArtDetail.DETAIL


## Draw the picture whose largest lies at `region`, `side` layout pixels a side (`side_for`), its corner at `at`.
static func draw(canvas: CanvasItem, region: Rect2, at: Vector2, side: float, modulate: Color = Color.WHITE) -> void:
	if not region.has_area():
		return
	var size: int = 0
	while size < SIDES.size() - 1 and SIDES[size] / ArtDetail.DETAIL > side:
		size += 1
	canvas.draw_texture_rect_region(SHEET, Rect2(at, Vector2(side, side)), Rect2(region.position + Vector2(0.0, TOPS[size]), Vector2(SIDES[size], SIDES[size])), modulate)


## Draw its top `tall` layout pixels (of SIDE) on a foot at `foot` (its left end), as it rises out of it.
static func draw_rising(canvas: CanvasItem, region: Rect2, foot: Vector2, tall: float, modulate: Color) -> void:
	if tall > 0.0 and region.has_area():
		canvas.draw_texture_rect_region(SHEET, Rect2(foot - Vector2(0.0, tall), Vector2(SIDE, tall)), Rect2(region.position, Vector2(SIDES[0], tall * ArtDetail.DETAIL)), modulate)


## Draw the fight mark's top `tall` layout pixels (of MARK), its corner at `at`, `times` as large.
static func draw_mark(canvas: CanvasItem, at: Vector2, tall: float, modulate: Color, times: float = 1.0) -> void:
	if tall > 0.0:
		canvas.draw_texture_rect_region(SHEET, Rect2(at, Vector2(MARK, tall) * times), Rect2(SHEET.get_width() - MARK_ART, 0.0, MARK_ART, tall * ArtDetail.DETAIL), modulate)

extends RefCounted
## What the view shows a kind of room as: its icon (`RoomKind.icon`; the owner, 2026-12-29: "The icons for
## the doors in the chamber run needs to be easier to decode", and of the world run "Yes, the same icons":
## "You learn them once and know them everywhere"), when it is done, and its light's shades. Shown on a
## chamber run's door signs (`chamber_door_signs.gd`) and a world run's bridges (`mouth_symbols.gd`), and on
## the Y map of either (`chamber_map_look.gd`, `party_map_view.gd`). One sheet, `tools/kind_icon_art.py`'s,
## holds each kind's picture drawn for each size of `SIDES`, one under the other, then the tick of a room
## done and the mark of a fight first; everything here is drawn from it, so icons drawn one after another
## are one draw call. Static only; nothing is allocated.
##
## **Rising:** `rows` of ROWS shown, out of its foot (the bottom of its box): at 1 only its top shows, at its
## foot, so an icon comes in and goes by steps, never at once (docs/STYLE.md, "Smooth").
##
## **The done look** (the owner, 2026-11-20, #883; "cleared" until #888): a fight's, a challenge's or
## a boss's room once cleared, and (the owner's answers on #888) a treasure room and a secret room once
## every reward in it is taken and a fountain once drawn dry (`done_by`), tells it calmly: its icon dimmed
## (DIMMED) and a tick over its lower right. It comes in by DONE_STAGES, a stage a frame (`done`): the icon a
## step darker each, and the tick further along its stroke.

const SHEET: Texture2D = preload("res://art/room_kinds/icons@2x.png")
## The sizes a picture is drawn at on the sheet, in art pixels, and where each lies under the first.
const SIDES: Array[float] = [64.0, 48.0, 32.0, 24.0]
const TOPS: Array[float] = [0.0, 64.0, 112.0, 144.0]
## A sign's icon, in layout pixels: the largest size, whole.
const SIDE: float = 32.0
## The fight mark's side on the sheet, where it stands last; and drawn beside an icon SIDE large, its corner
## MARK_AT from the icon's.
const MARK_ART: float = 30.0
const MARK: float = 15.0
const MARK_AT: Vector2 = Vector2(-3.0, -3.0)
## The steps an icon rises by, and the done look's stages (0 none ... all).
const ROWS: int = 7
const DONE_STAGES: int = 7
## What a done room's icon is dimmed by, and where along its picture the tick's stroke begins.
const DIMMED: Color = Color(0.62, 0.62, 0.7)
const TICK_FROM: float = 0.3
## The light when a kind names none (the mouths' own).
const DEFAULT_LIGHT: StringName = &"spark"

## What makes a room of a kind done (`done_by`): nothing (it never shows the done look), its clear
## (a fight's), its fountain drawn dry (nothing left to give), its rewards taken (entered, and every
## reward item that lay in it opened).
const DONE_NEVER: int = 0
const DONE_CLEARED: int = 1
const DONE_DRY: int = 2
const DONE_TAKEN: int = 3


## What makes a room of `kind` done, for its done look (the owner's answers on #888): a room with a
## fight (enemies, elites, a boss, a mini boss) once cleared; a fountain once drawn dry; a room of no fill that
## rewards its entering (a reward room, a treasure room, a secret room) once everything in it is
## taken. The rest (the start, a shop: the owner's "not shops") never.
static func done_by(kind: RoomKind) -> int:
	if kind == null:
		return DONE_NEVER
	if kind.holds_fight():
		return DONE_CLEARED
	if kind.fill == RoomKind.FILL_FOUNTAIN:
		return DONE_DRY
	if kind.fill == RoomKind.FILL_NONE and kind.rewards != &"":
		return DONE_TAKEN
	return DONE_NEVER


## True when a room of `kind` keeps its icon hidden until its door is found open (a secret room,
## the owner's answer on #888: unmarked until discovered, its rock broken).
static func hidden_until_opened(kind: RoomKind) -> bool:
	return kind != null and kind.door == RoomKind.DOOR_SECRET


## True when a room of `kind` shows the done look once done (`done_by`).
static func shows_done(kind: RoomKind) -> bool:
	return done_by(kind) != DONE_NEVER


## The shades of a kind's light (shadow, base, light), else the spark's: its sign's rim and light.
static func shades_of(kind: RoomKind) -> PackedColorArray:
	var material: StringName = kind.light if kind != null and kind.light != &"" else DEFAULT_LIGHT
	var shades: PackedColorArray = Palette.shades_of(material)
	return shades if shades.size() == 3 else Palette.shades_of(DEFAULT_LIGHT)



## Where `kind`'s largest picture lies on the sheet (no area: it has none there).
static func region_of(kind: RoomKind) -> Rect2:
	var icon: AtlasTexture = kind.icon as AtlasTexture if kind != null else null
	return icon.region if icon != null and icon.atlas == SHEET else Rect2()


## True when a sign says with the mark that a fight comes first: there is one, and the icon does not
## show it itself.
static func wears_mark(kind: RoomKind) -> bool:
	return kind != null and kind.holds_fight() and not kind.icon_shows_fight


## The side, in layout pixels, of the largest picture that fits in `room` layout pixels with none of its
## pixels lost: a size of the sheet at two art pixels a layout pixel, the largest whole times (the smallest:
## never less).
static func side_for(room: float) -> float:
	for size: float in SIDES:
		var side: float = size / ArtDetail.DETAIL
		if room >= side:
			return side * floorf(room / side) if size == SIDES[0] else side
	return SIDES[SIDES.size() - 1] / ArtDetail.DETAIL


## Draw the picture whose largest lies at `region` in a box `side` layout pixels a side (`side_for`), its
## corner at `at`, in `light`: its top `tall` layout pixels, on the box's foot (all of it: `side` or more).
static func draw(canvas: CanvasItem, region: Rect2, at: Vector2, side: float, light: Color = Color.WHITE, tall: float = INF) -> void:
	_draw_part(canvas, region, at, side, light, minf(tall, side), 1.0)


## Draw it as a room in play tells it: `rows` of ROWS risen, its done look at stage `done`, and the mark of a
## fight first (`marked`) where the icon is as large as a sign's (any smaller, the mark would be lost).
static func draw_told(canvas: CanvasItem, region: Rect2, at: Vector2, side: float, rows: int, done: int = 0, marked: bool = false) -> void:
	var light: Color = light_at(done)
	# In whole art pixels, so each step's picture is as crisp as the one at rest.
	var tall: float = snappedf(side * float(clampi(rows, 0, ROWS)) / float(ROWS), 1.0 / ArtDetail.DETAIL)
	if tall <= 0.0:
		return
	_draw_part(canvas, region, at, side, light, tall, 1.0)
	if marked and side >= SIDE:
		# It stands over the icon's corner and rises with it, out of the same foot.
		var times: float = side / SIDE
		var top: float = side - tall + MARK_AT.y * times
		draw_mark(canvas, at + Vector2(MARK_AT.x * times, top), minf(MARK, (side - top) / times), light, times)
	if done > 0:
		var tick := Rect2(SHEET.get_width() - MARK_ART - SIDES[0], 0.0, SIDES[0], SIDES[0])
		_draw_part(canvas, tick, at, side, Color.WHITE, tall, tick_at(done))


## An icon's light at the done look's stage `done`, and how much of its tick's picture is drawn, from its left.
static func light_at(done: int) -> Color:
	return Color.WHITE.lerp(DIMMED, float(done) / float(DONE_STAGES))


static func tick_at(done: int) -> float:
	return lerpf(TICK_FROM, 1.0, float(done) / float(DONE_STAGES)) if done > 0 else 0.0


## Draw the top `tall` layout pixels and the left `wide` share (in whole art pixels) of a picture, on its
## box's foot.
static func _draw_part(canvas: CanvasItem, region: Rect2, at: Vector2, side: float, light: Color, tall: float, wide: float) -> void:
	if not region.has_area():
		return
	var size: int = 0
	while size < SIDES.size() - 1 and SIDES[size] / ArtDetail.DETAIL > side:
		size += 1
	if tall <= 0.0:
		return
	var pixel: float = side / SIDES[size]
	var part := Vector2(roundf(SIDES[size] * wide), tall / pixel)
	canvas.draw_texture_rect_region(SHEET, Rect2(at + Vector2(0.0, side - tall), part * pixel), Rect2(region.position + Vector2(0.0, TOPS[size]), part), light)


## Draw the fight mark's top `tall` layout pixels (of MARK), its corner at `at`, `times` as large.
static func draw_mark(canvas: CanvasItem, at: Vector2, tall: float, light: Color, times: float = 1.0) -> void:
	if tall > 0.0:
		canvas.draw_texture_rect_region(SHEET, Rect2(at, Vector2(MARK, tall) * times), Rect2(SHEET.get_width() - MARK_ART, 0.0, MARK_ART, tall * ArtDetail.DETAIL), light)

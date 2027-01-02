extends RefCounted
## The HUD's frames, tiles and lines at the art's detail (ART4, the owner's decision of 2026-11-21:
## all art at 64×64 a cell; docs/STYLE.md, "The picture and the art's detail" and "UI"). The HUD
## is laid out in layout pixels and drawn at the picture's scale, so one layout pixel is two picture
## pixels; what these draw is in **art pixels**, half a layout pixel (`A`), so an outline is one
## picture pixel and a frame has room for a lit edge and a shade beside it, as the redrawn sprites
## do. Every place and size the callers pass is in whole layout pixels, as before: the layouts, the
## hit boxes and the steps of a shade or a fill keep their numbers, and only the drawing inside them
## is finer.
##
## The shape and light rules of each part are here, once (docs/STYLE.md: a 1 px Outline, its outer
## corners cut by one pixel, light from the top-left, at most three shades a material, palette colours only):
##
## - `frame`: a panel's thin frame (a player's corner panel): one art pixel of the player's ramp,
##   cut at the corners, lit on the top and left.
## - `tile`: a slot's edge two art pixels deep (a cast's frame round its cards, a quick-use cell):
##   the Outline, cut at the corners, then a lit top and left edge and a base bottom and right one.
##   `dashed_tile` is the same with its lit edge broken every other art pixel pair (a recharge).
## - `trough`: a line's sunken track (the health and mana lines): its top art row in the Outline,
##   the rest the track's colour; `line_fill`: the fill in it under that lip (`under_lip`), its
##   bottom art row in its shade; and a hard `drop_shadow` one art pixel under the trough.
## - `corner_mark`: a player's small L in its ramp, for a panel with no frame and no background.
## - `meter`: a whole line, its trough and its fill to a share (the menus' and the boss's lines);
##   `rule`: a one-art-pixel line under a heading or a note, in place of a box round it.
##
## **The flat look** (the owner's decisions of 2026-12-07: "more modern and sharp"; corner panels flush
## in their corners, centred glass menus, flat button chips). Shapes in one material and a hairline
## light edge, no bevel; their lines one art pixel (one picture pixel), which a theme's StyleBoxFlat
## cannot draw (its borders are whole layout pixels), so the hairlines come from here:
##
## - `glass`: a see-through dark panel (`GLASS_CORNER` for a corner panel, `GLASS_MENU` for a menu
##   card), a one-art-pixel light edge (brightest on top), its closed corners cut, an optional stretch
##   of an owner's colour along its top (`owner`), and a two-step hard shadow under it. Sides that
##   meet the screen's edge are left open (`open`, `OPEN_*`): no edge, no cut, no shadow there.
## - `flush_panel`: a corner panel flush in its screen corner (`Corner`): `glass` open on the two
##   screen-edge sides, the player's colour along the screen's edge (`OWNER_BAND` deep), and the seat
##   told at the inner corner by `seat_mark` (an L) and `seat_pips` (1-4), never by colour alone.
## - `flat_tile`: a quiet see-through cell, its corners cut (a staff's tile on a corner panel; brighter
##   while it holds something, `TILE_FILL`, than empty, `TILE_EMPTY`); `gapped_meter`: a `meter` broken
##   by a gap at each of its marks (the boss bar's phases), told by shape, not colour.
## - `hairline` (one art pixel, either way) and `accent_bar` (two: a tab's gold underline, a focused
##   row's bar); `segment`: one cell of a segmented choice (Off | On), the chosen one filled with a
##   gold foot when focused; `focus_ring`: a gold ring one art pixel just outside a rect, its
##   strength eased by `focus_ease` (Smooth: it fades in and out, never pops); `chip`: a flat
##   keycap for a word (the button glyphs' look, `action_glyph.gd`).
##
## What these draw past their rect stays within `HudArt.REACH` layout pixels (the shadow, the focus
## ring), under a cached panel's pad (`cached_view.gd`, `PAD`). Callers draw shapes, then icons, then
## text over them (the README, "Draw calls and glyphs").
##
## Static, display only: each call draws a handful of rects on `target` and allocates nothing.
## `target` is the CanvasItem drawn on, or anything with its `draw_rect(rect, color)` (the tests'
## pixel recorder, `tests/hud/test_hud_art.gd`, which reads every art pixel a part sets).

## One art pixel, in layout pixels.
const A: float = 0.5

## The palette's Outline: every frame's outer line and the deepest shadow.
const OUTLINE: Color = Color("#14121f")
## A scroll arrow's.
const ARROW: Color = Color("#d4d0e0")

## A material's three shades, lightest first (docs/STYLE.md, "Palette"): index LIGHT, BASE, SHADOW.
const LIGHT: int = 0
const BASE: int = 1
const SHADOW: int = 2
const STONE: PackedColorArray = [Color("#7a7694"), Color("#4a4663"), Color("#2b2840")]
const SPARK: PackedColorArray = [Color("#fff3a6"), Color("#f2c230"), Color("#b8801f")]
const FIRE: PackedColorArray = [Color("#ffa23c"), Color("#e0592f"), Color("#8f2d2a")]
const MANA: PackedColorArray = [Color("#6f86f0"), Color("#2c3aa8"), Color("#161c55")]
## The four players' ramps, by seat (the panels' and the markers' colours).
const PLAYER_1: PackedColorArray = [Color("#7fc0f0"), Color("#3b73c9"), Color("#1d3a6b")]
const PLAYER_2: PackedColorArray = [Color("#f59ab8"), Color("#d9477a"), Color("#7a2347")]
const PLAYER_3: PackedColorArray = [Color("#8fd46a"), Color("#3f8f4f"), Color("#1f4a3a")]
const PLAYER_4: PackedColorArray = [Color("#c99af0"), Color("#8a4fc4"), Color("#4a2a6b")]
const PLAYERS: Array[PackedColorArray] = [PLAYER_1, PLAYER_2, PLAYER_3, PLAYER_4]
## How deep `frame` and `tile` are, in layout pixels.
const FRAME_DEPTH: float = A
const TILE_DEPTH: float = 2.0 * A
## How long each arm of `corner_mark` is, in layout pixels.
const MARK_ARM: float = 6.0


## Seat `seat`'s ramp (clamped to the four).
static func player_ramp(seat: int) -> PackedColorArray:
	return PLAYERS[clampi(seat, 0, PLAYERS.size() - 1)]


## A panel's frame round `rect` (layout pixels): one art pixel of `ramp`, its corners cut, lit on
## the top and left (the ramp's light) and its base on the bottom and right. A thin line, not a
## border (the owner, 2026-11-27: "The border is too much"): the corner and the colour say whose
## panel it is, the quiet fill inside holds it together over a busy floor.
static func frame(target: Object, rect: Rect2, ramp: PackedColorArray) -> void:
	if rect.size.x < FRAME_DEPTH * 2.0 + A or rect.size.y < FRAME_DEPTH * 2.0 + A:
		return
	cut_ring(target, rect, ramp[BASE])
	target.draw_rect(Rect2(rect.position.x + A, rect.position.y, rect.size.x - 2.0 * A, A), ramp[LIGHT])
	target.draw_rect(Rect2(rect.position.x, rect.position.y + A, A, rect.size.y - 2.0 * A), ramp[LIGHT])
	target.draw_rect(Rect2(rect.position + Vector2(A, A), Vector2(A, A)), ramp[LIGHT])


## A slot's edge round `rect` (layout pixels), `TILE_DEPTH` deep: the Outline cut at the corners,
## then `lit` on the top and left and `base` on the bottom and right. What it holds is drawn
## inside `rect.grow(-TILE_DEPTH)`; a fill under the whole tile goes in `inside_cut(rect)`, so its
## cut corners stay open.
static func tile(target: Object, rect: Rect2, lit: Color, base: Color) -> void:
	if rect.size.x < TILE_DEPTH * 2.0 or rect.size.y < TILE_DEPTH * 2.0:
		return
	bevel(target, rect.grow(-A), lit, base, base)
	cut_ring(target, rect, OUTLINE)


## `tile`'s edge with its coloured line broken: two art pixels drawn, two left out, along each
## side from inside the cut corners (the recharge's dashed frame; the same pitch as the layout pixel's dashes
## it replaces). The Outline stays whole, so the slot keeps its shape.
static func dashed_tile(target: Object, rect: Rect2, lit: Color, base: Color) -> void:
	if rect.size.x < TILE_DEPTH * 2.0 or rect.size.y < TILE_DEPTH * 2.0:
		return
	var edge: Rect2 = rect.grow(-A)
	var x: float = edge.position.x + A
	while x < edge.end.x - A:
		var wide: float = minf(2.0 * A, edge.end.x - A - x)
		target.draw_rect(Rect2(x, edge.position.y, wide, A), lit)
		target.draw_rect(Rect2(x, edge.end.y - A, wide, A), base)
		x += 4.0 * A
	var y: float = edge.position.y + A
	while y < edge.end.y - A:
		var tall: float = minf(2.0 * A, edge.end.y - A - y)
		target.draw_rect(Rect2(edge.position.x, y, A, tall), lit)
		target.draw_rect(Rect2(edge.end.x - A, y, A, tall), base)
		y += 4.0 * A
	cut_ring(target, rect, OUTLINE)


## The part of `rect` a fill under a `tile` covers: all but its outer art pixel, so the cut corners
## show what is under the tile, as a sprite's do.
static func inside_cut(rect: Rect2) -> Rect2:
	return rect.grow(-A)


## A line's sunken track over `rect` (layout pixels): its top art row in the Outline (the trough's
## shade, under the light from the top-left), the rest in `track`.
static func trough(target: Object, rect: Rect2, track: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	target.draw_rect(rect, track)
	target.draw_rect(Rect2(rect.position, Vector2(rect.size.x, A)), OUTLINE)
	drop_shadow(target, rect)


## A hard shadow one art pixel deep under `rect` (layout pixels), in the Outline: what sits straight
## on the game with no box behind it (the owner, 2026-11-27: no HUD background) keeps its edge over a
## bright floor. Whole pixels, never a blur.
static func drop_shadow(target: Object, rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	target.draw_rect(Rect2(rect.position.x + A, rect.end.y, rect.size.x, A), OUTLINE)


## A player's corner mark with its top-left corner at `at` (layout pixels): an L, each arm `MARK_ARM`
## long, its band two art pixels (the ramp's light on the top and left, its base under and right)
## in an Outline, the outer corner cut. A panel with no frame and no background is told as the
## player's by it (and by its corner and its coloured words).
static func corner_mark(target: Object, at: Vector2, ramp: PackedColorArray) -> void:
	var thick: float = 4.0 * A
	target.draw_rect(Rect2(at + Vector2(A, 0.0), Vector2(MARK_ARM - A, thick)), OUTLINE)
	target.draw_rect(Rect2(at + Vector2(0.0, A), Vector2(thick, MARK_ARM - A)), OUTLINE)
	target.draw_rect(Rect2(at + Vector2(A, A), Vector2(MARK_ARM - 2.0 * A, 2.0 * A)), ramp[BASE])
	target.draw_rect(Rect2(at + Vector2(A, A), Vector2(2.0 * A, MARK_ARM - 2.0 * A)), ramp[BASE])
	target.draw_rect(Rect2(at + Vector2(A, A), Vector2(MARK_ARM - 2.0 * A, A)), ramp[LIGHT])
	target.draw_rect(Rect2(at + Vector2(A, A), Vector2(A, MARK_ARM - 2.0 * A)), ramp[LIGHT])


## A line over `rect` (layout pixels) filled to `share` (0 to 1) of its width, by whole layout
## pixels: its `trough` in `track`, and in it the `line_fill` in `color` with its `shade` row.
static func meter(target: Object, rect: Rect2, share: float, color: Color, shade: Color, track: Color = OUTLINE) -> void:
	trough(target, rect, track)
	var fill: Rect2 = under_lip(rect)
	fill.size.x = roundf(fill.size.x * clampf(share, 0.0, 1.0))
	line_fill(target, fill, color, shade)


## A rule one art pixel tall from `at` (layout pixels), `width` long, in `color`: what marks a
## heading or a note where a box round it was (the owner, 2026-11-27: "The border is too much").
static func rule(target: Object, at: Vector2, width: float, color: Color) -> void:
	if width <= 0.0:
		return
	target.draw_rect(Rect2(at, Vector2(width, A)), color)


## The part of a trough's `rect` under its Outline lip, where its fill goes. A line one layout pixel
## tall shows its lip and one fill row, no shade (`line_fill`); a rect no taller than the lip (never
## a HUD line, which is whole layout pixels) is returned whole rather than emptied.
static func under_lip(rect: Rect2) -> Rect2:
	if rect.size.y <= A:
		return rect
	return Rect2(rect.position.x, rect.position.y + A, rect.size.x, rect.size.y - A)


## A line's fill over `rect` (layout pixels) in its trough: `color`, its bottom art row in `shade`
## (a fill one art pixel tall is all `color`).
static func line_fill(target: Object, rect: Rect2, color: Color, shade: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	target.draw_rect(rect, color)
	if rect.size.y > A:
		target.draw_rect(Rect2(rect.position.x, rect.end.y - A, rect.size.x, A), shade)


## A ring one art pixel wide just inside `rect`, in `color`.
static func ring(target: Object, rect: Rect2, color: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	target.draw_rect(Rect2(rect.position, Vector2(rect.size.x, A)), color)
	target.draw_rect(Rect2(rect.position.x, rect.end.y - A, rect.size.x, A), color)
	target.draw_rect(Rect2(rect.position.x, rect.position.y + A, A, rect.size.y - 2.0 * A), color)
	target.draw_rect(Rect2(rect.end.x - A, rect.position.y + A, A, rect.size.y - 2.0 * A), color)


## A ring one art pixel wide just inside `rect` with its corners cut by one pixel: each side stops
## an art pixel short of the corner, and the art pixel diagonally inside the corner closes it, so
## the line steps round the corner one pixel at a time (docs/STYLE.md, "Outline").
static func cut_ring(target: Object, rect: Rect2, color: Color) -> void:
	var left: float = rect.position.x
	var top: float = rect.position.y
	var right: float = rect.end.x - A
	var bottom: float = rect.end.y - A
	target.draw_rect(Rect2(left + A, top, rect.size.x - 2.0 * A, A), color)
	target.draw_rect(Rect2(left + A, bottom, rect.size.x - 2.0 * A, A), color)
	target.draw_rect(Rect2(left, top + A, A, rect.size.y - 2.0 * A), color)
	target.draw_rect(Rect2(right, top + A, A, rect.size.y - 2.0 * A), color)
	# Each corner closed by the art pixel diagonally inside it (four calls, no array: drawn a frame).
	target.draw_rect(Rect2(left + A, top + A, A, A), color)
	target.draw_rect(Rect2(right - A, top + A, A, A), color)
	target.draw_rect(Rect2(left + A, bottom - A, A, A), color)
	target.draw_rect(Rect2(right - A, bottom - A, A, A), color)


## A ring one art pixel wide just inside `rect`: `lit` on the top and left, `shade` on the bottom
## and right, and `corner` at the top-right and bottom-left art pixels, where the two meet.
static func bevel(target: Object, rect: Rect2, lit: Color, shade: Color, corner: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var right: float = rect.end.x - A
	var bottom: float = rect.end.y - A
	target.draw_rect(Rect2(rect.position, Vector2(rect.size.x - A, A)), lit)
	target.draw_rect(Rect2(rect.position.x, rect.position.y + A, A, rect.size.y - 2.0 * A), lit)
	target.draw_rect(Rect2(rect.position.x + A, bottom, rect.size.x - A, A), shade)
	target.draw_rect(Rect2(right, rect.position.y + A, A, rect.size.y - 2.0 * A), shade)
	target.draw_rect(Rect2(right, rect.position.y, A, A), corner)
	target.draw_rect(Rect2(rect.position.x, bottom, A, A), corner)


# --- The flat look (the owner's decisions of 2026-12-07) -------------------------------------------

## Which sides of a `glass` panel are open (meet the screen's edge): a sum of these.
const OPEN_LEFT: int = 1
const OPEN_TOP: int = 2
const OPEN_RIGHT: int = 4
const OPEN_BOTTOM: int = 8
## The screen corner a `flush_panel` sits in, in the seats' order (seat 0 top left ... 3 bottom right).
enum Corner { TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT }

## The glass's ink and how much of the game shows through it: a corner panel over play, a menu card.
const INK: Color = OUTLINE
const GLASS_CORNER: float = 0.74
const GLASS_MENU: float = 0.88
## The glass's light edge, one art pixel: brightest on top, quieter at the sides, faint at the foot.
const EDGE_TOP: Color = Color(1.0, 1.0, 1.0, 0.2)
const EDGE_SIDE: Color = Color(1.0, 1.0, 1.0, 0.11)
const EDGE_BOTTOM: Color = Color(1.0, 1.0, 1.0, 0.07)
## Its hard shadow: two steps of two art pixels, each stepped in two at the ends.
const SHADOW_NEAR: Color = Color(0.0, 0.0, 0.0, 0.3)
const SHADOW_FAR: Color = Color(0.0, 0.0, 0.0, 0.13)
## The flat look's words and its one accent: text, muted text, dim text and gold.
const TEXT: Color = Color("#f4f1ea")
const TEXT_MUTED: Color = Color("#a39fb8")
const TEXT_DIM: Color = Color("#6d6987")
const GOLD: Color = Color("#f2c230")
## A flat chip (a keycap, a bumper, the mouse, a PlayStation button's disc): its fill, its lit top
## and left inner edge and its word, in the Outline; and a word chip's fill when active.
const CHIP_FILL: Color = Color("#2b2840")
const CHIP_EDGE: Color = Color("#7a7694")
const CHIP_TEXT: Color = TEXT
## A segmented choice's cells: the chosen one's fill (brighter while the row has focus), the others'
## ring, and the chosen one's foot when not focused.
const SEGMENT_CHOSEN: Color = Color(1.0, 1.0, 1.0, 0.12)
const SEGMENT_CHOSEN_FOCUSED: Color = Color(1.0, 1.0, 1.0, 0.18)
const SEGMENT_RING: Color = Color(1.0, 1.0, 1.0, 0.08)
const SEGMENT_FOOT: Color = Color(0.956863, 0.945098, 0.917647, 0.5)
## How deep the owner's band along a flush panel's screen edge is, an accent bar is, and a seat pip
## is square, in layout pixels; the gap before the pips and their pitch.
const OWNER_BAND: float = 2.0 * A
const ACCENT: float = 2.0 * A
const PIP: float = 2.0 * A
const PIP_GAP: float = 3.0 * A
const PIP_STEP: float = 4.0 * A
## How long a glass's owner stretch is when not given, in layout pixels.
const OWNER_STRETCH: float = 20.0
## A flat tile's fill holding something, and empty.
const TILE_FILL: Color = Color(1.0, 1.0, 1.0, 0.09)
const TILE_EMPTY: Color = Color(1.0, 1.0, 1.0, 0.04)
## How wide a `gapped_meter`'s gap is, in layout pixels.
const METER_GAP: float = 1.0
## How far past its rect anything here draws (the shadow's two steps), in layout pixels.
const REACH: float = 4.0 * A
## How long the focus ring takes to fade in or out, in seconds.
const FOCUS_FADE: float = 0.12


## A glass panel over `rect` (layout pixels): `INK` at `opacity`, its light edge one art pixel on its
## closed sides, the corners between two closed sides cut, and under a closed bottom its hard shadow.
## `owner` (alpha 0: none) runs `stretch` layout pixels (0: `OWNER_STRETCH`; the whole top with
## `stretch` >= its width) along its top from the left, two art pixels deep: a menu's accent, or whose
## panel it is. `alpha` multiplies everything it draws (a panel cross-fading to another corner).
static func glass(target: Object, rect: Rect2, opacity: float, open: int = 0, owner: Color = Color(0.0, 0.0, 0.0, 0.0), stretch: float = 0.0, alpha: float = 1.0) -> void:
	if rect.size.x < 4.0 * A or rect.size.y < 4.0 * A:
		return
	var left: bool = open & OPEN_LEFT == 0
	var top: bool = open & OPEN_TOP == 0
	var right: bool = open & OPEN_RIGHT == 0
	var bottom: bool = open & OPEN_BOTTOM == 0
	if bottom:
		target.draw_rect(Rect2(rect.position.x + 2.0 * A, rect.end.y, rect.size.x - 4.0 * A, 2.0 * A), _faded(SHADOW_NEAR, alpha))
		target.draw_rect(Rect2(rect.position.x + 4.0 * A, rect.end.y + 2.0 * A, rect.size.x - 8.0 * A, 2.0 * A), _faded(SHADOW_FAR, alpha))
	var fill := Color(INK, opacity * alpha)
	_cut_fill(target, rect, fill, left and top, right and top, left and bottom, right and bottom)
	var from_x: float = rect.position.x + (A if left else 0.0)
	var to_x: float = rect.end.x - (A if right else 0.0)
	var from_y: float = rect.position.y + (A if top else 0.0)
	var to_y: float = rect.end.y - (A if bottom else 0.0)
	if top:
		target.draw_rect(Rect2(from_x, rect.position.y, to_x - from_x, A), _faded(EDGE_TOP, alpha))
	if bottom:
		target.draw_rect(Rect2(from_x, rect.end.y - A, to_x - from_x, A), _faded(EDGE_BOTTOM, alpha))
	if left:
		target.draw_rect(Rect2(rect.position.x, from_y, A, to_y - from_y), _faded(EDGE_SIDE, alpha))
	if right:
		target.draw_rect(Rect2(rect.end.x - A, from_y, A, to_y - from_y), _faded(EDGE_SIDE, alpha))
	if owner.a > 0.0:
		var length: float = OWNER_STRETCH if stretch <= 0.0 else stretch
		target.draw_rect(Rect2(from_x, rect.position.y, minf(length, to_x - from_x), OWNER_BAND), _faded(owner, alpha))


## `color` with its alpha multiplied by `alpha`.
static func _faded(color: Color, alpha: float) -> Color:
	return Color(color, color.a * alpha)


## `rect` filled in `color`, each corner asked for cut by one art pixel.
static func _cut_fill(target: Object, rect: Rect2, color: Color, top_left: bool, top_right: bool, bottom_left: bool, bottom_right: bool) -> void:
	target.draw_rect(Rect2(rect.position.x, rect.position.y + A, rect.size.x, rect.size.y - 2.0 * A), color)
	var top_from: float = rect.position.x + (A if top_left else 0.0)
	var top_to: float = rect.end.x - (A if top_right else 0.0)
	target.draw_rect(Rect2(top_from, rect.position.y, top_to - top_from, A), color)
	var bottom_from: float = rect.position.x + (A if bottom_left else 0.0)
	var bottom_to: float = rect.end.x - (A if bottom_right else 0.0)
	target.draw_rect(Rect2(bottom_from, rect.end.y - A, bottom_to - bottom_from, A), color)


## The sides of a panel in `corner` that meet the screen's edge (`OPEN_*`).
static func open_sides(corner: int) -> int:
	var right: bool = corner == Corner.TOP_RIGHT or corner == Corner.BOTTOM_RIGHT
	var bottom: bool = corner == Corner.BOTTOM_LEFT or corner == Corner.BOTTOM_RIGHT
	return (OPEN_RIGHT if right else OPEN_LEFT) | (OPEN_BOTTOM if bottom else OPEN_TOP)


## A corner panel over `rect` (layout pixels) flush in its screen `corner` (`Corner`): `glass` at
## `opacity`, open on the screen-edge sides, the seat's colour (`player_ramp(seat)`'s light) along
## the screen's edge `OWNER_BAND` deep, and at the inner corner the seat's `seat_mark` with its
## `seat_pips` along the edge-wise arm. A `seat` below 0 draws the glass alone. `alpha` multiplies
## everything it draws (a panel cross-fading from one corner's look to another's).
static func flush_panel(target: Object, rect: Rect2, corner: int, seat: int, opacity: float = GLASS_CORNER, alpha: float = 1.0) -> void:
	glass(target, rect, opacity, open_sides(corner), Color(0.0, 0.0, 0.0, 0.0), 0.0, alpha)
	if seat < 0:
		return
	var color: Color = _faded(player_ramp(seat)[LIGHT], alpha)
	var bottom: bool = corner == Corner.BOTTOM_LEFT or corner == Corner.BOTTOM_RIGHT
	var right: bool = corner == Corner.TOP_RIGHT or corner == Corner.BOTTOM_RIGHT
	target.draw_rect(Rect2(rect.position.x, rect.end.y - OWNER_BAND if bottom else rect.position.y, rect.size.x, OWNER_BAND), color)
	# The inner corner, an accent's depth in from the panel's inner edges; the arms point back in.
	var inner := Vector2(rect.position.x + ACCENT if right else rect.end.x - ACCENT, rect.position.y + ACCENT if bottom else rect.end.y - ACCENT)
	var arms := Vector2(1.0 if right else -1.0, 1.0 if bottom else -1.0)
	seat_mark(target, inner, arms, seat, color)


## A seat's mark: an L `ACCENT` thick in `color`, its outer corner at `corner` (layout pixels), each
## arm `MARK_ARM` long going the way of `arms` (each -1 or 1), and the seat's `seat_pips` along the
## horizontal arm past its end. Says the seat by its pips as well as its colour.
static func seat_mark(target: Object, corner: Vector2, arms: Vector2, seat: int, color: Color) -> void:
	var x: float = corner.x if arms.x > 0.0 else corner.x - MARK_ARM
	var y: float = corner.y if arms.y > 0.0 else corner.y - ACCENT
	target.draw_rect(Rect2(x, y, MARK_ARM, ACCENT), color)
	var stem_x: float = corner.x if arms.x > 0.0 else corner.x - ACCENT
	var stem_y: float = corner.y if arms.y > 0.0 else corner.y - MARK_ARM
	target.draw_rect(Rect2(stem_x, stem_y, ACCENT, MARK_ARM), color)
	var first: float = corner.x + MARK_ARM + PIP_GAP if arms.x > 0.0 else corner.x - MARK_ARM - PIP_GAP - PIP
	seat_pips(target, Vector2(first, y), seat, color, arms.x < 0.0)


## Seat `seat`'s pips (seat 0 one, ... seat 3 four), `PIP` square each `PIP_STEP` apart, the first
## with its top left at `at` (layout pixels), the rest going right (or left with `leftward`).
static func seat_pips(target: Object, at: Vector2, seat: int, color: Color, leftward: bool = false) -> void:
	var step: float = -PIP_STEP if leftward else PIP_STEP
	for pip in clampi(seat, 0, PLAYERS.size() - 1) + 1:
		target.draw_rect(Rect2(at.x + step * pip, at.y, PIP, PIP), color)


## A line one art pixel thick from `at` (layout pixels), `length` long, across (or down, `vertical`).
static func hairline(target: Object, at: Vector2, length: float, color: Color, vertical: bool = false) -> void:
	if length <= 0.0:
		return
	target.draw_rect(Rect2(at, Vector2(A, length) if vertical else Vector2(length, A)), color)


## A bar `ACCENT` thick from `at` (layout pixels), `length` long, across (or down, `vertical`): a
## selected tab's underline, a focused row's bar, an owner's stretch.
static func accent_bar(target: Object, at: Vector2, length: float, color: Color, vertical: bool = false) -> void:
	if length <= 0.0:
		return
	target.draw_rect(Rect2(at, Vector2(ACCENT, length) if vertical else Vector2(length, ACCENT)), color)


## One cell of a segmented choice over `rect` (layout pixels): the `chosen` one filled (brighter
## while `focused`) with a foot one art pixel high, gold while `focused`; any other a faint ring. Its
## word is the caller's, `TEXT` on the chosen cell and `TEXT_DIM` on the others: the chosen one is told
## by its fill, its foot and its brighter word, never by colour alone.
static func segment(target: Object, rect: Rect2, chosen: bool, focused: bool) -> void:
	if rect.size.x < 2.0 * A or rect.size.y < 2.0 * A:
		return
	if not chosen:
		ring(target, rect, SEGMENT_RING)
		return
	_cut_fill(target, rect, SEGMENT_CHOSEN_FOCUSED if focused else SEGMENT_CHOSEN, true, true, true, true)
	hairline(target, Vector2(rect.position.x + A, rect.end.y - A), rect.size.x - 2.0 * A, GOLD if focused else SEGMENT_FOOT)


## The focus ring round `rect` (layout pixels): one art pixel of gold just outside it, its corners
## cut, at `strength` (0 to 1, `focus_ease`'s; 0 draws nothing), so it fades rather than pops.
static func focus_ring(target: Object, rect: Rect2, strength: float) -> void:
	if strength <= 0.0:
		return
	var t: float = clampf(strength, 0.0, 1.0)
	cut_ring(target, rect.grow(A), Color(GOLD, t * t * (3.0 - 2.0 * t)))


## The focus ring's strength `delta` seconds on from `strength`, toward 1 while `on` and toward 0
## while not, over `FOCUS_FADE` (the view's own time: drawing, never the simulation).
static func focus_ease(strength: float, on: bool, delta: float) -> float:
	return move_toward(strength, 1.0 if on else 0.0, delta / FOCUS_FADE)


## A flat chip over `rect` (layout pixels): `CHIP_FILL` in its Outline with the corners cut, its
## inner top and left edge `CHIP_EDGE` (the button glyphs' keycap, `action_glyph.gd`, the same), and
## while `active` a gold foot one art pixel high. Its word is the caller's, in `CHIP_TEXT`.
static func chip(target: Object, rect: Rect2, active: bool = false) -> void:
	if rect.size.x < 4.0 * A or rect.size.y < 4.0 * A:
		return
	var inside: Rect2 = rect.grow(-A)
	target.draw_rect(inside, CHIP_FILL)
	bevel(target, inside, CHIP_EDGE, CHIP_FILL, CHIP_FILL)
	cut_ring(target, rect, OUTLINE)
	if active:
		hairline(target, Vector2(inside.position.x + A, inside.end.y - A), inside.size.x - 2.0 * A, GOLD)


## A flat tile over `rect` (layout pixels): `fill` (`TILE_FILL`, or `TILE_EMPTY` for an empty one) with
## its corners cut by one art pixel. No edge: the tile is told by its fill and what it holds.
static func flat_tile(target: Object, rect: Rect2, fill: Color = TILE_FILL) -> void:
	if rect.size.x < 2.0 * A or rect.size.y < 2.0 * A:
		return
	_cut_fill(target, rect, fill, true, true, true, true)


## A `meter` over `rect` (layout pixels) filled to `share`, broken at each of `marks` (shares of its
## width) by a gap `METER_GAP` wide in the Outline, its whole height: a boss's phases, told by the
## bar's shape.
static func gapped_meter(target: Object, rect: Rect2, share: float, color: Color, shade: Color, marks: PackedFloat32Array, track: Color = OUTLINE) -> void:
	meter(target, rect, share, color, shade, track)
	for mark in marks:
		var x: float = minf(rect.position.x + roundf(rect.size.x * clampf(mark, 0.0, 1.0)), rect.end.x - METER_GAP)
		target.draw_rect(Rect2(x, rect.position.y, METER_GAP, rect.size.y), OUTLINE)


## A small arrow that says more lies that way, 3 px deep, its point at `tip` toward `way` (-1 left, 1 right),
## in an outline one art pixel wide, as it sits on the game.
static func scroll_arrow(target: Object, tip: Vector2, way: int, alpha: float = 1.0) -> void:
	for grown: float in [A, 0.0]:
		for depth in 3:
			var column := Rect2(Vector2(tip.x - float(way * depth), tip.y - float(depth)), Vector2(1.0, float(depth * 2 + 1)))
			target.call(&"draw_rect", column.grow(grown), _faded(OUTLINE if grown > 0.0 else ARROW, alpha))


## Health `amount` as its panel says it: rounded up, so a wizard with part of a point left reads 1, never 0 (which is
## down); what a raised stat's multiplication leaves over a whole number (110.00000000000001) is none.
static func health_points(amount: float) -> int:
	return maxi(ceili(amount - 0.001), 1) if amount > 0.0 else 0

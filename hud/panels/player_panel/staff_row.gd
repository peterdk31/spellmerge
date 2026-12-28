extends Control
## One staff's tile on the corner panel, and its cast sequence's strip under it (HUD redesign H3, the
## owner's decisions of 2026-12-07, B "Dock"; before, a row of glyph and cards, owner 2026-10-27).
##
## **The tile** (`tile_rect`, a `HudArt.flat_tile`): the staff's button as a slim chip (`ActionGlyph`,
## `Size.SLIM`) at its top left; the card of the cast it fires next, large, at its top right; one pip a
## cast of the cycle under them (`pips`), the next one gold and a pixel taller (told by shape as well
## as colour); and along its foot a thin line of the staff's own mana (`set_mana`, `meter_line.gd`).
##
## - The next cast's card has a gold frame when a press fires it; a red one when the mana pays no cast
##   left (cast-timing T3: the casts it skips have red pips); during the recharge after the last
##   cast its gold frame is dashed (a recharge reads apart by shape as well as colour).
## - The staff's delay shows one of two ways, `style` (the pause menu's Settings page switches it for
##   every tile; owner, 2026-10-27):
##   - `BUTTON` (the default): a shade falls from the tile's top after a cast and pulls back up as the
##     delay runs, its lower edge cyan for a delay and orange for the recharge.
##   - `NEXT_CAST`: the shade lies over the next card only and pulls back left to right; the chip greys
##     while the staff is not ready.
##   A cast that winds up (docs/milestones/cast-timing.md) charges the other way: a shade rising from
##   the tile's foot (`BUTTON`) or over the card from the left (`NEXT_CAST`), its edge gold.
##   Either way the tile gets a white rim for a few frames when the staff is ready again, and a red rim
##   when a press found no cast its mana pays (`fizzle`).
##
## **Its cast sequence** (`draw_sequence_onto`), for the panel's one strip under the tiles
## (`cast_strip.gd`; the owner, 2026-12-07: "It should be linked (like an open tab) to the staff that is
## casting. And it should simply show the last cast staff's list of casts"): the cards in read order,
## one group per cast, the next cast framed in gold (dashed in a recharge), a cast the mana does not pay
## framed red, a wasted card greyed and struck through, the staff's sigils (staff-language L4) at the
## right end, glowing in stages while one holds. A sequence longer than the strip (`strip_width`)
## scrolls by whole pixels to keep the next cast in view, a small arrow at an end that hides cards (gold
## when the next cast is among them), sliding in over ARROW_FRAMES frames. A cast (the delay rising, a
## wind-up starting) is told by `cast_seen`, so the strip's tab moves to this staff.
##
## **Drawn once** (`player_panel.gd`, `CachedView`): the tile, its chip, its card and its pips are in
## the panel's cached picture, drawn again only when they change (a cast); what moves most frames of a
## fight (the shade, the rims, the mana line, and the strip) is drawn by the panel's live layer
## (`draw_live_onto`, `draw_sequence_onto`) while `live`, told by `live_changed`.
##
## Display only: no input, no focus. `set_plan` takes the plain `Spells.staff_view` and an icon per card
## (it allocates, once per plan); `set_timing` takes the cursor and the seconds left each frame and only
## redraws when what it shows changed, allocating nothing.
##
## **A copied spell** (a plan with `copied`, a staff whose sigil copies a foe's; the owner, 2026-12-24): a
## plan to or from one fades (docs/STYLE.md, "Smooth"): what the tile and the sequence show of the old
## spell (its card with two small signs: the sigil that copies and the spell's element) fades out over LOOK_FRAMES frames, the new plan is taken, and it fades in; the chip, the mana
## line, the shade and the sigils stay as they are. The delay runs on through it.
##
## **A staff that nods off** (a plan whose staff has `StaffBase.nods_off`; the Favourite): through its recharge a sign of
## three z's lies over the tile, fading in and out, and the shade that goes back over it is how long it still sleeps.
##
## **Work only on change** (the HUD's performance pass of 2026-12-14, Audit B): a `set_timing` whose
## numbers are the last one's returns at once while the row is at rest (`_at_rest`: no rim or fizzle
## counting down, the strip on its target, the arrows and the sigils' glow at their ends), since its
## work would change nothing; a delay counting down, a rim, a slide or a glow still steps every frame
## it moves. Anything else that changes what a frame works out wakes it: `_redraw_all` (a new plan,
## width or style, a fizzle) and `set_sigils_live`. `every_frame` does the whole work every call, as
## before (the twin `tests/hud/test_hud_on_change.gd` compares it with, frame by frame).

const GlyphScript := preload("res://hud/widgets/action_glyph.gd")
const MeterScript := preload("res://hud/widgets/meter_line.gd")
const IconAtlasScript := preload("res://hud/widgets/icon_atlas.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const ClipPen := preload("res://hud/widgets/clip_pen.gd")

## The tile's next card (panels.gd asks each card's icon at this size).
const ICON: float = 8.0
## Room round what the tile holds, and between its chip and its card.
const PAD: float = 2.0
const HEAD_GAP: float = 2.0
## The narrowest a tile is (a short chip still leaves its card room to breathe).
const TILE_MIN_WIDTH: float = 22.0
## The pips: a cast's pip square, the next one's height, their pitch, and the room above and below.
const PIP: float = 1.0
const NEXT_PIP: float = 2.0
const PIP_STEP: float = 2.0
const PIP_GAP: float = 2.0
## The mana line along the tile's foot, its inset from the tile's sides and from its foot.
const MANA_HEIGHT: float = 1.0
const MANA_INSET: float = 1.0
## The sequence on the panel's strip: its card icons (as the tile's), one icon plus the 1 px between
## two, a cast's box (its icons in a one-pixel frame) and the gap between two casts.
const STRIP_ICON: float = 8.0
const STRIP_STEP: float = 9.0
const STRIP_BOX: float = STRIP_ICON + 2.0
const CAST_GAP: float = 2.0
## The arrow at an end of a strip with cards hidden that way: its width with its dark backing and its
## columns, an art pixel each.
const ARROW_WIDTH: float = 4.0
const ARROW_COLUMNS: int = 6
## Frames an arrow takes to slide in from its end of the strip, or back out (docs/STYLE.md, "Smooth").
const ARROW_FRAMES: int = 3
## How much of the cards before the next cast stays in view: one card.
const LEAD: float = STRIP_STEP
## How many frames (`set_timing` calls) the white rim stays on a tile whose staff became ready.
const RIM_FRAMES: int = 7

## Frames a copied spell takes to fade out, and the next to fade in.
const LOOK_FRAMES: int = 4
## A sleeper's sign: its colour, the sides of its z's (left to right), and the seconds it fades in and out.
const SLEEP: Color = Color("#d4d0e0")
const SLEEP_SIDES: Array[float] = [3.0, 4.0, 6.0]
const SLEEP_FADE: float = 0.3
## The side of a copied spell's small signs (half an icon, so its pixels are taken evenly): the sigil that copies at its card's upper left, its element at
## the lower right, each over the card's corner.
const SIGN: float = 4.0

## A sigil's glow round its icons while one holds (staff-language L4): grown and shrunk a stage a
## frame, by whole pixels (docs/STYLE.md, "Smooth").
const GLOW_STAGES: int = 3
const SIGIL_GLOW: Color = Color("#e08ad8")

## How the staff's delay shows (see the top).
enum Style { BUTTON, NEXT_CAST }
## The live layer's passes, each a run of one kind across every tile of a panel (`draw_live_onto`), so
## the layer is a few draw calls however many tiles move: the shapes (mana lines, shades, rims), the
## icons (the strips' cards, the sigils), then the marks over them (frames, strikes, arrows, glow).
enum Pass { SHAPES, ICONS, MARKS }
## `set_timing`'s `firing` when the tile is not told what the mana pays.
const FIRING_UNKNOWN: int = -2

const FILL: Color = Color(0.11, 0.1, 0.16, 0.85)
const GOLD: Color = HudArt.GOLD
const MUTED: Color = HudArt.TEXT_MUTED
const PIP_COLOR: Color = Color(0.956863, 0.945098, 0.917647, 0.35)
const WASTE_TINT: Color = Color(0.45, 0.45, 0.5, 0.55)
const STRIKE: Color = Color("#e0592f")
const OTHER_TINT: Color = Color(0.72, 0.72, 0.78, 1.0)
const SHADE: Color = Color(0.04, 0.03, 0.07, 0.74)
const EDGE_DELAY: Color = Color("#7fd6f5")
const EDGE_RECHARGE: Color = Color("#f08a3c")
## And of a staff shut because its body is a sheep: wool (docs/STYLE.md, Bone), two pixels of it.
const EDGE_SHUT: Color = Color("#f4f1ea")
## The edge of a wind-up's charge.
const EDGE_WIND: Color = Color("#f2c230")
## Short of mana: the palette's Fire base (the owner's decision of 2026-11-27, ART4).
const SHORT: Color = HudArt.FIRE[HudArt.BASE]
const SHORT_TINT: Color = Color(0.6, 0.5, 0.55, 0.8)
const RIM: Color = Color.WHITE
const GLYPH_DIM: Color = Color(0.5, 0.5, 0.58, 1.0)
const PLACEHOLDER: Color = Color("#7a7694")

## The player index 0-3 and the staff 0-3, set before adding the node.
var player: int = 0
## The staff 0-3, set before adding the node.
var staff: int = 0
## Drawn live over a cached panel's picture (`player_panel.gd`; see the top). Off: the cover and the
## mana line draw themselves (the screenshots' comparison).
var live: bool = false:
	set(value):
		if value != live:
			live = value
			if _mana != null:
				_mana.live = value
			if _cover != null:
				_cover.queue_redraw()
			live_changed.emit()

## What the live layer draws changed (while `live`).
signal live_changed
## The staff cast (its delay rose) or began to wind up a cast: the panel's strip shows its sequence.
signal cast_seen
## A plan that waited for a copied spell's fade is shown now: the strip may have to show another staff.
signal plan_taken

## The width of the panel's strip this staff's sequence is shown on (`cast_strip.gd`); its sequence
## scrolls when longer.
var strip_width: float = 0.0:
	set(value):
		if not is_equal_approx(value, strip_width):
			strip_width = value
			_measure()

## How the delay shows; `BUTTON` by default (owner, 2026-10-27).
var style: Style = Style.BUTTON:
	set(value):
		if value != style:
			style = value
			_redraw_all()

## The plan shown: its cards, and whether they are a copied spell's.
var _cards: Array = []
## Whether its staff nods off as it recharges.
var _sleeps: bool = false
var _is_copy: bool = false
## The plan that waits for the last one to fade out (`_waits`), with its icons.
var _coming: Dictionary = {}
var _coming_icons: Array[Texture2D] = []
var _coming_sigils: Array[Texture2D] = []
var _coming_signs: Array[Texture2D] = []
var _waits: bool = false
## The small signs on a copied spell's card: the sigil that copies, its element (null for none).
var _signs: Array[Texture2D] = []
## How far what is shown has faded in, 0 to LOOK_FRAMES, and whether the fade is to or from no card (the
## tile's own fill and its chip then fade with it).
var _look: int = LOOK_FRAMES
var _look_empty: bool = false
## Per card shown, in read order: its icon (null draws a plain square) and whether it is wasted.
var _icons: Array[Texture2D] = []
## The staff's sigils' icons (staff-language L4), drawn at the lane's right end, and their glow.
var _sigil_icons: Array[Texture2D] = []
var _sigils_live: bool = false
var _glow: int = 0
var _wasted: PackedByteArray = PackedByteArray()
## Per cast: the index in `_icons` of its first card, how many cards it read, and the card the tile
## shows for it (its last card not wasted).
var _cast_first: PackedInt32Array = PackedInt32Array()
var _cast_size: PackedInt32Array = PackedInt32Array()
var _cast_face: PackedInt32Array = PackedInt32Array()
## Per cast: where its box starts in the strip, before the scroll; and the strip's whole width.
var _cast_x: PackedFloat32Array = PackedFloat32Array()
var _content_width: float = 0.0
## How far the strip is scrolled, in whole pixels, and where it slides to.
var _scroll: int = 0
var _scroll_target: int = 0
## How far each end's arrow has slid in, 0 (out) to ARROW_FRAMES (in).
var _left_in: int = 0
var _right_in: int = 0
## The cast fired next (`Spells.cast_index`), the delay left and the delay it started from.
var _cursor: int = 0
var _left: float = 0.0
var _total: float = 0.0
var _recharging: bool = false
## Over 0 while the staff is shut (its body is a sheep): the whole of that time; `_left` is what is left of it.
var _shut: float = 0.0
## True while the staff winds up a cast (`Spells.is_winding`).
var _winding: bool = false
## The cast a press would fire with the staff's mana (`Spells.firing_cast`): -1 when the mana pays
## none left in the cycle, FIRING_UNKNOWN when no mana was given (then the cursor's).
var _firing: int = FIRING_UNKNOWN
## Frames left of the red rim of a fizzle, and of the white rim of a staff ready again.
var _fizzle_frames: int = 0
var _rim_frames: int = 0
var _glyph: GlyphScript = null
## The tile's fill, card and pips; the mana line; the cover that draws the live parts while not
## `live`; and the strip's pen the sequence is drawn through, while it draws.
var _tile: Control = null
var _mana: MeterScript = null
var _cover: Control = null
var _pen: ClipPen = null
## The pen the tile's card, frame and pips are drawn through (a copied spell's fade).
var _tile_pen: ClipPen = ClipPen.new()
## The tile's size as laid out last (`_measure`).
var _size_now: Vector2 = Vector2(TILE_MIN_WIDTH, ICON)
## What the last draw showed (for tests): the cast whose card has the solid gold frame and the one
## with the dashed one (-1 for none), and the shade (empty for none), in the tile's coordinates.
var _drawn_outline: int = -1
var _drawn_dashed: int = -1
var _drawn_shade: Rect2 = Rect2()
## The last `set_timing` left nothing moving (`_settled`): one with the same numbers changes nothing.
var _at_rest: bool = false
## Off by default: every `set_timing` does its whole work, at rest or not (the tests' twin).
var every_frame: bool = false
## How many `set_timing` calls returned at rest (for tests).
var rests: int = 0
## What the tile and the live parts drew last (`_tile_looks`, `_cover_looks`, `_strip_looks`).
var _tile_drawn: int = -1
var _cover_drawn: int = -1
var _strip_drawn: int = -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	_tile = Control.new()
	_tile.name = "Tile"
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile.draw.connect(_draw_tile)
	add_child(_tile)
	_glyph = GlyphScript.new()
	_glyph.name = "Glyph"
	_glyph.set_chip_size(GlyphScript.Size.SLIM)
	_glyph.position = Vector2(PAD, PAD)
	add_child(_glyph)
	_glyph.show_action(player, StringName("staff_%d" % (staff + 1)))
	_glyph.minimum_size_changed.connect(_measure)
	_mana = MeterScript.new()
	_mana.name = "Mana"
	_mana.fill_color = MeterScript.MANA_COLOR
	_mana.fill_shade = MeterScript.MANA_SHADE
	_mana.visible = false
	_mana.live = live
	_mana.looks_changed.connect(live_changed.emit)
	_mana.visibility_changed.connect(live_changed.emit)
	add_child(_mana)
	_cover = Control.new()
	_cover.name = "Cover"
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.draw.connect(_draw_cover)
	add_child(_cover)
	_measure()


func _notification(what: int) -> void:
	# The text size changed: the chip grows, and the tile with it.
	if what == NOTIFICATION_THEME_CHANGED and _glyph != null:
		_measure()


## Show the plan of `Spells.staff_view` (`cards`, `casts` with `slots` and `wasted`, the staff's
## `wasted`); `icons` holds the icon of each card id of `plan["cards"]` by slot (null for none).
## A plan with no cast but cards (every card unknown) shows them as one wasted group. One to or from a
## copied spell (`copied`) is taken once the last has faded out (`plan_taken`). `signs`: a copied spell's
## two small signs on the tile's card, the sigil that copies and the spell's element (null for none).
func set_plan(plan: Dictionary, icons: Array[Texture2D], sigil_icons: Array[Texture2D] = [], signs: Array[Texture2D] = []) -> void:
	var copy: bool = plan.get("copied", false)
	if (copy or _is_copy) and (copy != _is_copy or plan.get("cards", []) != _cards) and _tile != null:
		_coming = plan
		_coming_icons = icons
		_coming_sigils = sigil_icons
		_coming_signs = signs
		_waits = true
		_look_empty = (_look_empty and _look < LOOK_FRAMES) or not has_cards() or (plan.get("cards", []) as Array).is_empty()
		_at_rest = false
		return
	_waits = false
	_take_plan(plan, icons, sigil_icons, signs)


## One frame of a copied spell's fade: the old one out, the plan that waits taken (its staff's delay runs
## on), the new one in.
func _step_look() -> void:
	if not _waits:
		_look = mini(_look + 1, LOOK_FRAMES)
		return
	_look -= 1
	if _look > 0:
		return
	_look = 0
	_waits = false
	var left: float = _left
	var total: float = _total
	var recharging: bool = _recharging
	var winding: bool = _winding
	var fizzles: int = _fizzle_frames
	var rims: int = _rim_frames
	var shut: float = _shut
	_take_plan(_coming, _coming_icons, _coming_sigils, _coming_signs)
	_left = left
	_total = total
	_recharging = recharging
	_winding = winding
	_fizzle_frames = fizzles
	_rim_frames = rims
	_shut = shut
	plan_taken.emit()


## How much of what is shown is there, 0 to 1 (a copied spell's fade), and of the tile's own fill and chip:
## a tile of no card has the quiet ones.
func look_share() -> float:
	return float(_look) / float(LOOK_FRAMES)


func _held_share() -> float:
	if not has_cards():
		return 0.0
	return look_share() if _look_empty else 1.0


func _take_plan(plan: Dictionary, icons: Array[Texture2D], sigil_icons: Array[Texture2D], signs: Array[Texture2D]) -> void:
	_signs.clear()
	for sign: Texture2D in signs:
		_signs.append(IconAtlasScript.region_of(sign))
	_cards = plan.get("cards", [])
	_is_copy = plan.get("copied", false)
	var base := plan.get("staff") as StaffBase
	_sleeps = base != null and base.nods_off
	_sigil_icons.clear()
	for icon: Texture2D in sigil_icons:
		_sigil_icons.append(IconAtlasScript.region_of(icon))
	_icons.clear()
	_wasted.clear()
	_cast_first.clear()
	_cast_size.clear()
	_cast_face.clear()
	var casts: Array = plan.get("casts", [])
	for cast: Dictionary in casts:
		var slots: PackedInt32Array = cast.get("slots", PackedInt32Array())
		var wasted: Dictionary = cast.get("wasted", {})
		_cast_first.append(_icons.size())
		_cast_size.append(slots.size())
		for slot in slots:
			_icons.append(IconAtlasScript.region_of(icons[slot]) if slot >= 0 and slot < icons.size() else null)
			_wasted.append(1 if wasted.has(slot) else 0)
	if casts.is_empty():
		var cards: Array = plan.get("cards", [])
		for slot in cards.size():
			if StringName(cards[slot]) != &"":
				_icons.append(IconAtlasScript.region_of(icons[slot]) if slot < icons.size() else null)
				_wasted.append(1)
		if not _icons.is_empty():
			_cast_first.append(0)
			_cast_size.append(_icons.size())
	_cast_x.clear()
	var x: float = 0.0
	for c in _cast_size.size():
		_cast_x.append(x)
		x += _cast_size[c] * STRIP_STEP + 1.0 + CAST_GAP
		_cast_face.append(_face_of(c))
	_content_width = maxf(x - CAST_GAP, 0.0)
	_cursor = 0
	_left = 0.0
	_total = 0.0
	_recharging = false
	_shut = 0.0
	_winding = false
	_firing = FIRING_UNKNOWN
	_fizzle_frames = 0
	_rim_frames = 0
	# A strip open as a new plan comes rolls back up from where it is (Smooth), never vanishing at once.
	_measure()


## The card the tile shows for cast `c`: its last card not wasted (a carrier is read last), else its
## last; -1 for a cast of no card.
func _face_of(c: int) -> int:
	var first: int = _cast_first[c]
	for i in range(_cast_size[c] - 1, -1, -1):
		if _wasted[first + i] == 0:
			return first + i
	return first + _cast_size[c] - 1 if _cast_size[c] > 0 else -1


## The staff's next cast and its delay left, from `Spells.cast_index` and `cooldown_left`. A rise in
## the delay is a cast: the shade starts full from there, and it is a recharge when the cycle started
## over (the cursor is back at 0). It redraws whenever anything it shows changed, compared exactly: a
## delay counted down in float steps can end on a sliver (1e-7 s) for one frame, and the step from
## that sliver to 0 is the one that ends the recharge look. Reaching 0 starts the white rim, which
## this call counts down a frame at a time; the strip unrolls and scrolls a step a call.
##
## `winding`: the staff winds up a cast (`Spells.is_winding`; the seconds left are its wind-up's).
## `firing`: the cast a press would fire with the staff's mana (`Spells.firing_cast`, -1 for none).
## `shut`: over 0 while the staff is shut (`staffs_shut`), the whole of the time `left` is left of: the shade runs as a
## delay's, its edge wool.
func set_timing(cursor: int, left: float, winding: bool = false, firing: int = FIRING_UNKNOWN, shut: float = 0.0) -> void:
	left = maxf(left, 0.0)
	if _at_rest and not every_frame and cursor == _cursor and left == _left and winding == _winding and firing == _firing and shut == _shut:
		rests += 1
		return
	_step_look()
	var was_waiting: bool = _left > 0.0
	var opened: bool = shut <= 0.0 and _shut > 0.0
	var cast: bool = shut <= 0.0 and not opened and ((left > _left + 0.0001 and not winding) or (winding and not _winding))
	_shut = shut
	if shut > 0.0:
		_total = shut
		_recharging = false
	elif left > _left + 0.0001 or winding != _winding or opened:
		_total = left
		_recharging = cursor == 0 and not winding
	if left <= 0.0:
		_recharging = false
	_cursor = cursor
	_left = left
	_winding = winding
	_firing = firing
	if _rim_frames > 0:
		_rim_frames -= 1
	if _fizzle_frames > 0:
		_fizzle_frames -= 1
	if was_waiting and left <= 0.0:
		_rim_frames = RIM_FRAMES
	_scroll_target = _wanted_scroll()
	_step_scroll()
	_step_arrows()
	_glow = clampi(_glow + (1 if _sigils_live and not _sigil_icons.is_empty() else -1), 0, GLOW_STAGES)
	_redraw_changed()
	_at_rest = _settled()
	if cast:
		cast_seen.emit()


## Nothing of the row steps by itself any more: no rim or fizzle counting down, the strip on its
## target, each arrow and the sigils' glow at its end (`set_timing` with the same numbers is a no-op).
func _settled() -> bool:
	return not _waits and _look == LOOK_FRAMES and _rim_frames == 0 and _fizzle_frames == 0 and _scroll == _scroll_target \
		and _left_in == (ARROW_FRAMES if hides_left() else 0) and _right_in == (ARROW_FRAMES if hides_right() else 0) \
		and _glow == (GLOW_STAGES if _sigils_live and not _sigil_icons.is_empty() else 0)


## True while one of the staff's sigils holds, so it casts by itself (staff-language L4): its icons
## glow, grown a stage a `set_timing` frame.
func set_sigils_live(on: bool) -> void:
	if on != _sigils_live:
		_at_rest = false
	_sigils_live = on


## How far the sigils' glow has grown, 0 to GLOW_STAGES (for tests).
func glow() -> int:
	return _glow


## How many sigil icons the lane shows (for tests).
func sigil_count() -> int:
	return _sigil_icons.size()


## The room the sigils take at the lane's right end.
func _sigils_room() -> float:
	return 0.0 if _sigil_icons.is_empty() else _sigil_icons.size() * STRIP_STEP + 2.0


## Show the staff's whole mana `mana` of its pool `most` on the line along the tile's foot; a mana not
## told (not finite) hides the line until it is.
func set_mana(mana: float, most: float) -> void:
	if _mana == null:
		return
	var known: bool = is_finite(mana) and most > 0.0
	if not known:
		_mana.reset()
		_mana.visible = false
		return
	_mana.visible = true
	_mana.set_value(mana, most)


## The mana line (for tests and screenshots).
func mana_line() -> MeterScript:
	return _mana


## The button chip (for tests and screenshots).
func glyph() -> GlyphScript:
	return _glyph


## True when the staff has a card: its tile shows a card, pips and the mana line; an empty staff's tile
## is a quiet empty cell with its chip.
func has_cards() -> bool:
	return not _icons.is_empty()


## The cards shown in read order (for tests): how many, and how many are greyed.
func card_count() -> int:
	return _icons.size()


## The texture card `index` of the staff (in read order) is drawn with: its icon's copy on the shared
## icon page (`IconAtlas`), so the panel's icons are one draw call (null for none; tests).
func card_texture(index: int) -> Texture2D:
	return _icons[index] if index >= 0 and index < _icons.size() else null


func wasted_count() -> int:
	return _wasted.count(1)


## How many casts the cycle has, and which one is marked as next.
func cast_count() -> int:
	return _cast_size.size()


func next_cast() -> int:
	var at: int = _firing if _firing >= 0 else _cursor
	return clampi(at, 0, maxi(_cast_size.size() - 1, 0))


## The index (read order) of the card the tile shows large: the next cast's (-1 for none).
func face_card() -> int:
	return _cast_face[next_cast()] if next_cast() < _cast_face.size() else -1


## True when the mana does not pay cast `c` of the cycle and a press would skip it: a cast from the
## cursor up to the one that fires, or every one left when none does.
func is_short(c: int) -> bool:
	if _firing == FIRING_UNKNOWN or c < _cursor:
		return false
	return _firing < 0 or c < _firing


## A press found no cast its mana pays (`cast_fizzled`): a red rim on the tile for a few frames.
func fizzle() -> void:
	_fizzle_frames = RIM_FRAMES
	_redraw_all()


func is_fizzling() -> bool:
	return _fizzle_frames > 0


func is_winding() -> bool:
	return _winding and _left > 0.0


## The share of the delay still to run, 1 just after a cast and 0 when ready.
func cooldown_fill() -> float:
	return clampf(_left / _total, 0.0, 1.0) if _total > 0.0 else 0.0


## How much a sleeper's sign shows (0: it is awake).
func sleep_share() -> float:
	if not _sleeps or not is_recharging():
		return 0.0
	return clampf(minf(_total - _left, _left) / SLEEP_FADE, 0.0, 1.0)


func is_recharging() -> bool:
	return _recharging and _left > 0.0


## The cast whose card had the solid gold frame when the tile was last drawn, -1 for none (for tests:
## it is what the player saw, not what the tile knows); the dashed frame of a recharge is
## `drawn_dashed`.
func drawn_outline() -> int:
	return _drawn_outline


func drawn_dashed() -> int:
	return _drawn_dashed


## The shade at the last draw, in the tile's coordinates (empty for none): over the tile for `BUTTON`,
## over its card for `NEXT_CAST`.
func drawn_shade() -> Rect2:
	return _drawn_shade


## Whether the tile has the white rim of a staff that just became ready.
func is_rimmed() -> bool:
	return _rim_frames > 0


## The tile's rect in the row's coordinates, and where its card and its pips are.
func tile_rect() -> Rect2:
	return Rect2(Vector2.ZERO, _tile_size())


func card_rect() -> Rect2:
	return Rect2(Vector2(_tile_size().x - PAD - ICON, PAD), Vector2(ICON, ICON))


## The pips drawn (for tests): the first cast shown and how many (a long cycle shows a window of it
## round its next cast).
func pips() -> Vector2i:
	var room: int = maxi(floori((_tile_size().x - 2.0 * PAD + PIP_STEP - PIP) / PIP_STEP), 1)
	var count: int = mini(_cast_size.size(), room)
	var first: int = clampi(next_cast() - count / 2, 0, _cast_size.size() - count)
	return Vector2i(first, count)


## The width this tile wants: its chip, its card and their room.
func wanted_width() -> float:
	var chip: float = _glyph.custom_minimum_size.x if _glyph != null else 0.0
	return maxf(TILE_MIN_WIDTH, ceilf(PAD + chip + HEAD_GAP + ICON + PAD))


## The tile's size as laid out last (`_measure`): read every frame, worked out only on a change.
func _tile_size() -> Vector2:
	return _size_now


## The tile's size: as wide as it wants (`wanted_width`), and its height from its chip's.
func _wanted_size() -> Vector2:
	var chip: float = _glyph.glyph_height() if _glyph != null else ICON
	var head: float = maxf(chip, ICON)
	var tall: float = PAD + head + PIP_GAP + NEXT_PIP + PIP_GAP + MANA_HEIGHT + MANA_INSET
	return Vector2(wanted_width(), tall)


## How far the strip is scrolled and where it slides to, in pixels (0: the first cast at the start).
func scroll() -> int:
	return _scroll


func scroll_target() -> int:
	return _scroll_target


## The width the sequence's cards show in: the strip less its sigils.
func view_width() -> float:
	return maxf(strip_width - _sigils_room(), 0.0)


## Whether cards are hidden left of the strip, or right of it.
func hides_left() -> bool:
	return _scroll > 0


func hides_right() -> bool:
	return _content_width - float(_scroll) > view_width() + 0.5


## Whether cast `c`'s whole box is in the strip now.
func is_cast_in_view(c: int) -> bool:
	if c < 0 or c >= _cast_x.size():
		return false
	var start: float = _cast_x[c] - float(_scroll)
	return start >= 0.0 and start + _cast_size[c] * STRIP_STEP + 1.0 <= view_width() + 0.5


## Lay the tile, its card, its mana line and the strip out, and start the strip where it should be
## for this width (a new width is a new layout, not a move).
func _measure() -> void:
	if _tile == null:
		return
	_size_now = _wanted_size()
	var tile: Vector2 = _size_now
	custom_minimum_size = tile
	size = custom_minimum_size
	_tile.position = Vector2.ZERO
	_tile.size = tile
	_glyph.position = Vector2(PAD, PAD + floorf((maxf(_glyph.glyph_height(), ICON) - _glyph.glyph_height()) * 0.5))
	_mana.position = Vector2(MANA_INSET, tile.y - MANA_INSET - MANA_HEIGHT)
	_mana.size = Vector2(tile.x - 2.0 * MANA_INSET, MANA_HEIGHT)
	_scroll_target = _wanted_scroll()
	_scroll = _scroll_target
	_left_in = ARROW_FRAMES if hides_left() else 0
	_right_in = ARROW_FRAMES if hides_right() else 0
	_redraw_all()


## One frame of each arrow's slide toward in (cards hidden that way) or out.
func _step_arrows() -> void:
	_left_in = clampi(_left_in + (1 if hides_left() else -1), 0, ARROW_FRAMES)
	_right_in = clampi(_right_in + (1 if hides_right() else -1), 0, ARROW_FRAMES)


## How far an arrow has slid in, 0 to ARROW_FRAMES: the left one (`way` -1) or the right (for tests).
func arrow_in(way: int) -> int:
	return _left_in if way < 0 else _right_in


## Where the strip should be: the next cast's box in view with LEAD of the cards before it and clear
## of the arrows, never past either end; 0 when everything fits.
func _wanted_scroll() -> int:
	var view: float = view_width()
	if _content_width <= view or _cast_x.is_empty():
		return 0
	var c: int = next_cast()
	var start: float = _cast_x[c]
	var end: float = start + _cast_size[c] * STRIP_STEP + 1.0
	var at: float = start - LEAD
	if end - at > view - ARROW_WIDTH:
		at = end - view + ARROW_WIDTH
	if at > start - ARROW_WIDTH:
		# A cast wider than the strip: its start shows.
		at = start - ARROW_WIDTH
	return clampi(floori(at), 0, ceili(_content_width - view))


## One frame of the strip's slide to its target, a third of the way (at least a pixel).
func _step_scroll() -> void:
	var gap: int = _scroll_target - _scroll
	if gap != 0:
		_scroll += mini(maxi(1, ceili(absi(gap) / 3.0)), absi(gap)) * signi(gap)


## The tile: its fill, then its next card in its frame, then its pips (shapes, icons, shapes: the
## frame's and the pips' rects are one batch with the fill's; the card one icon off the shared page).
func _draw_tile() -> void:
	var tile: Rect2 = tile_rect()
	_drawn_outline = -1
	_drawn_dashed = -1
	if not has_cards():
		HudArt.flat_tile(_tile, tile, HudArt.TILE_EMPTY)
		return
	HudArt.flat_tile(_tile, tile, HudArt.TILE_EMPTY.lerp(HudArt.TILE_FILL, _held_share()))
	_tile_pen.begin(_tile, Vector2.ZERO, tile, look_share())
	var next: int = next_cast()
	var card: Rect2 = card_rect()
	var face: int = face_card()
	var short: bool = is_short(next)
	var tint: Color = SHORT_TINT if short else Color.WHITE
	if face >= 0 and _icons[face] != null:
		_tile_pen.draw_texture_rect(_icons[face], card, false, tint)
	elif face >= 0:
		_tile_pen.draw_rect(card.grow(-1.0), PLACEHOLDER * tint)
	var frame: Rect2 = card.grow(HudArt.TILE_DEPTH)
	if _firing == -1 or short:
		HudArt.tile(_tile_pen, frame, HudArt.FIRE[HudArt.BASE], HudArt.FIRE[HudArt.SHADOW])
	elif is_recharging():
		HudArt.dashed_tile(_tile_pen, frame, HudArt.SPARK[HudArt.LIGHT], GOLD)
		_drawn_dashed = next
	else:
		HudArt.tile(_tile_pen, frame, HudArt.SPARK[HudArt.LIGHT], GOLD)
		_drawn_outline = next
	_draw_signs(frame)
	var window: Vector2i = pips()
	var width: float = window.y * PIP_STEP - (PIP_STEP - PIP)
	var x: float = floorf((tile.size.x - width) * 0.5)
	var low: float = PAD + maxf(_glyph.glyph_height(), ICON) + PIP_GAP + NEXT_PIP
	for i in window.y:
		var c: int = window.x + i
		var color: Color = PIP_COLOR
		var tall: float = PIP
		if c == next and _firing != -1:
			color = GOLD
			tall = NEXT_PIP
		elif is_short(c):
			color = SHORT
		_tile_pen.draw_rect(Rect2(x + i * PIP_STEP, low - tall, PIP, tall), color)


## A copied spell's signs over the corners of its card's `frame`.
func _draw_signs(frame: Rect2) -> void:
	for i in _signs.size():
		if _signs[i] != null:
			var at: Vector2 = frame.position if i == 0 else frame.end - Vector2(SIGN, SIGN)
			var box := Rect2(at, Vector2(SIGN, SIGN))
			HudArt.flat_tile(_tile_pen, box.grow(HudArt.A), HudArt.OUTLINE)
			_tile_pen.draw_texture_rect(_signs[i], box)


## The sequence through `pen` (begun by the strip on its room, `STRIP_BOX` tall, at its own alpha while it
## cross-fades): each cast's box from its place less the scroll, the arrows over the ends that hide
## cards and the sigils at its right end. Its `icons` (all one page of `IconAtlas`), or its marks over
## them (the strikes, the frames, the arrows and the sigils' glow): two passes of the live layer (`Pass`).
func draw_sequence_onto(pen: ClipPen, icons: bool) -> void:
	_pen = pen
	_draw_sigils(icons)
	# The sigils stay; the spell fades (a copied one's change).
	_pen.set_alpha(_pen.alpha() * look_share())
	var next: int = next_cast()
	var recharging: bool = is_recharging()
	var view: float = view_width()
	if icons:
		_draw_strip_icons(next, view)
		return
	for c in _cast_size.size():
		var box: Rect2 = _cast_box(c, view)
		if box.size.x <= 0.0:
			continue
		var first: int = _cast_first[c]
		for i in _cast_size[c]:
			if _wasted[first + i] == 1:
				_draw_strike(Vector2(box.position.x + 1.0 + i * STRIP_STEP, 1.0))
		if c == next and _firing != -1:
			if recharging:
				HudArt.dashed_tile(_pen, box, HudArt.SPARK[HudArt.LIGHT], GOLD)
			else:
				HudArt.tile(_pen, box, HudArt.SPARK[HudArt.LIGHT], GOLD)
		elif is_short(c):
			HudArt.tile(_pen, box, HudArt.FIRE[HudArt.BASE], HudArt.FIRE[HudArt.SHADOW])
	var next_left: bool = next < _cast_x.size() and _cast_x[next] - float(_scroll) < 0.0
	var next_right: bool = next < _cast_x.size() and not next_left and not is_cast_in_view(next)
	# An arrow slides in from past its end, a pixel a frame, never popping in whole.
	if _left_in > 0:
		_draw_arrow(-_arrow_out(_left_in), -1, GOLD if next_left else MUTED)
	if _right_in > 0:
		_draw_arrow(view - ARROW_WIDTH + _arrow_out(_right_in), 1, GOLD if next_right else MUTED)


## The strip's cards, each in its tint (wasted greyed, short of mana reddened, other than the next dimmer).
func _draw_strip_icons(next: int, view: float) -> void:
	for c in _cast_size.size():
		var box: Rect2 = _cast_box(c, view)
		if box.size.x <= 0.0:
			continue
		var first: int = _cast_first[c]
		var is_next: bool = c == next and _firing != -1
		var short: bool = is_short(c)
		for i in _cast_size[c]:
			var icon_at := Rect2(box.position.x + 1.0 + i * STRIP_STEP, 1.0, STRIP_ICON, STRIP_ICON)
			var tint: Color = Color.WHITE
			if _wasted[first + i] == 1:
				tint = WASTE_TINT
			elif short:
				tint = SHORT_TINT
			elif not is_next:
				tint = OTHER_TINT
			var icon: Texture2D = _icons[first + i]
			if icon != null:
				_pen.draw_texture_rect(icon, icon_at, false, tint)
			else:
				_pen.draw_rect(icon_at, PLACEHOLDER * tint)


## A wasted card's strike over its icon at `at` (the strip's coordinates): a diagonal from its lower left
## to its upper right, an art pixel a step.
func _draw_strike(at: Vector2) -> void:
	var a: float = HudArt.A
	for step in int(STRIP_ICON / a):
		_pen.draw_rect(Rect2(at.x + step * a, at.y + STRIP_ICON - (step + 1) * a, a, a), STRIKE)


## Cast `c`'s box on the strip as it is scrolled now (empty when it is out of the strip's `view`).
func _cast_box(c: int, view: float) -> Rect2:
	var box := Rect2(_cast_x[c] - float(_scroll), 0.0, _cast_size[c] * STRIP_STEP + 1.0, STRIP_BOX)
	if box.end.x <= 0.0 or box.position.x >= view:
		return Rect2()
	return box


## How far past its end an arrow `slid` frames in is still, in whole pixels.
func _arrow_out(slid: int) -> float:
	return floorf(ARROW_WIDTH * float(ARROW_FRAMES - slid) / float(ARROW_FRAMES))


## A small arrow at `x` of the strip pointing `way` (-1 left, 1 right), on a dark backing over the cards
## it hides, in art pixels: ARROW_COLUMNS columns stepping out from the tip an art pixel up and down at
## a time.
func _draw_arrow(x: float, way: int, color: Color) -> void:
	_pen.draw_rect(Rect2(x, 0.0, ARROW_WIDTH, STRIP_BOX), FILL)
	var a: float = HudArt.A
	for step in ARROW_COLUMNS:
		var column: float = x + a + (float(step) * a if way < 0 else ARROW_WIDTH - 2.0 * a - float(step) * a)
		var half: float = float(step + 1) * a
		_pen.draw_rect(Rect2(column, STRIP_BOX * 0.5 - half, a, half * 2.0), color)


## The live parts, drawn by the cover itself while not `live` (the mana line draws itself then).
func _draw_cover() -> void:
	if not live:
		for layer in Pass.size():
			_draw_pass(_cover, Vector2.ZERO, layer)


## Pass `layer` (`Pass`) of what the live layer draws of this tile, on `target` with the row's top left
## at `at` (a cached panel's live layer, drawn over its picture every frame they change: `live`): the
## panel draws each pass for all its tiles before the next.
func draw_live_onto(target: CanvasItem, at: Vector2, layer: int) -> void:
	if layer == Pass.SHAPES and _mana != null and _mana.visible:
		_mana.draw_onto(target, at + _mana.position)
	_draw_pass(target, at, layer)


func _draw_pass(target: CanvasItem, at: Vector2, layer: int) -> void:
	if layer == Pass.SHAPES:
		_draw_shade_onto(target, at)


## The shade and its edge, and a rim round the tile (a fizzle's red, a staff ready again's white).
func _draw_shade_onto(target: CanvasItem, at: Vector2) -> void:
	var tile := Rect2(at, _tile_size())
	_drawn_shade = Rect2()
	var shade: Rect2 = _shade_rect()
	if shade.size.x > 0.0 and shade.size.y > 0.0:
		var edge: Rect2
		var edge_color: Color
		var thick: float = HudArt.A * (2.0 if _shut > 0.0 else 1.0)
		if style == Style.BUTTON:
			if is_winding():
				edge = Rect2(shade.position.x, shade.position.y, shade.size.x, HudArt.A)
				edge_color = EDGE_WIND
			else:
				edge = Rect2(shade.position.x, shade.end.y - thick, shade.size.x, thick)
				edge_color = _edge_color()
		elif is_winding():
			edge = Rect2(shade.end.x - HudArt.A, shade.position.y, HudArt.A, shade.size.y)
			edge_color = EDGE_WIND
		else:
			edge = Rect2(shade.position, Vector2(thick, shade.size.y))
			edge_color = _edge_color()
		target.draw_rect(Rect2(shade.position + at, shade.size), SHADE)
		target.draw_rect(Rect2(edge.position + at, edge.size), edge_color)
		_drawn_shade = shade
	_draw_sleep(target, tile)
	if _fizzle_frames > 0:
		HudArt.cut_ring(target, tile, SHORT)
	elif _rim_frames > 0:
		HudArt.cut_ring(target, tile, RIM)


## A sleeper's z's over its tile, each bigger and higher than the last, rising an art pixel as it breathes.
func _draw_sleep(target: CanvasItem, tile: Rect2) -> void:
	var share: float = sleep_share()
	if share <= 0.0:
		return
	var a: float = HudArt.A
	var x: float = tile.get_center().x - 8.0
	for n in SLEEP_SIDES.size():
		var side: float = SLEEP_SIDES[n]
		var y: float = tile.position.y + 13.0 - n * 3.5 + roundf(sin(_left * 5.0 + n) * 1.0) * a
		for edge in 2:
			var colour := Color(SLEEP if edge == 1 else HudArt.OUTLINE, share)
			var grow: float = 0.0 if edge == 1 else a
			target.draw_rect(Rect2(x, y, side, a * 2.0).grow(grow), colour)
			target.draw_rect(Rect2(x, y + side - a * 2.0, side, a * 2.0).grow(grow), colour)
			for step in int((side - 2.0) / a):
				target.draw_rect(Rect2(x + side - a * 2.0 - step * a, y + a * 2.0 + step * a, a * 2.0, a).grow(grow), colour)
		x += side + 1.5


## The colour of the edge of a shade that goes back: why the staff waits.
func _edge_color() -> Color:
	if _shut > 0.0:
		return EDGE_SHUT
	return EDGE_RECHARGE if is_recharging() else EDGE_DELAY


## The shade in the tile's coordinates (empty for none): `BUTTON` over the whole tile, falling from its
## top by what is still to wait (or rising from its foot by a wind-up's charge); `NEXT_CAST` over its
## card, what is still to wait on the right (a wind-up's charge from the left). Whole pixels, so most
## frames of a delay draw the same.
func _shade_rect() -> Rect2:
	if not has_cards():
		return Rect2()
	var fill: float = cooldown_fill()
	if not is_winding() and fill <= 0.0:
		return Rect2()
	var share: float = (1.0 - fill) if is_winding() else fill
	if style == Style.BUTTON:
		var tile: Rect2 = tile_rect()
		var tall: float = maxf(1.0, ceilf(tile.size.y * share))
		if is_winding():
			return Rect2(tile.position.x, tile.end.y - tall, tile.size.x, tall)
		return Rect2(tile.position, Vector2(tile.size.x, tall))
	var card: Rect2 = card_rect()
	var wide: float = maxf(1.0, floorf(card.size.x * share))
	if is_winding():
		return Rect2(card.position, Vector2(wide, card.size.y))
	return Rect2(card.end.x - wide, card.position.y, wide, card.size.y)


## The sigils' icons at the sequence's right end (`icons`), or while one holds the glow round them:
## stage 1 its corners, 2 a whole rim, 3 a rim two pixels wide (whole pixels, a stage a frame).
func _draw_sigils(icons: bool) -> void:
	if _sigil_icons.is_empty():
		return
	var x: float = strip_width - _sigils_room() + 2.0
	var box := Rect2(Vector2(x - 1.0, 0.0), Vector2(_sigil_icons.size() * STRIP_STEP + 1.0, STRIP_BOX))
	if icons:
		for icon: Texture2D in _sigil_icons:
			if icon != null:
				_pen.draw_texture_rect(icon, Rect2(Vector2(x, 1.0), Vector2(STRIP_ICON, STRIP_ICON)), false)
			x += STRIP_STEP
		return
	if _glow >= 2:
		_ring(box, 1.0)
	elif _glow == 1:
		_pen.draw_rect(Rect2(box.position, Vector2.ONE), SIGIL_GLOW)
		_pen.draw_rect(Rect2(box.end.x - 1.0, box.position.y, 1.0, 1.0), SIGIL_GLOW)
		_pen.draw_rect(Rect2(box.position.x, box.end.y - 1.0, 1.0, 1.0), SIGIL_GLOW)
		_pen.draw_rect(Rect2(box.end - Vector2.ONE, Vector2.ONE), SIGIL_GLOW)
	if _glow >= 3:
		_ring(box.grow(1.0), 1.0)


## A ring `wide` thick just inside `rect` in the sigils' glow, through the pen (filled rects only).
func _ring(rect: Rect2, wide: float) -> void:
	_pen.draw_rect(Rect2(rect.position, Vector2(rect.size.x, wide)), SIGIL_GLOW)
	_pen.draw_rect(Rect2(rect.position.x, rect.end.y - wide, rect.size.x, wide), SIGIL_GLOW)
	_pen.draw_rect(Rect2(rect.position.x, rect.position.y + wide, wide, rect.size.y - 2.0 * wide), SIGIL_GLOW)
	_pen.draw_rect(Rect2(rect.end.x - wide, rect.position.y + wide, wide, rect.size.y - 2.0 * wide), SIGIL_GLOW)


## What the tile draws, as one number: its card, its frame and its pips (and so the strip's marks).
func _tile_looks() -> int:
	return next_cast() | (_cursor << 8) | ((_firing + 2) << 16) | (int(is_recharging()) << 24) | (int(has_cards()) << 25) | (_look << 48)


## What the sequence draws, as one number: its marks, its scroll, its arrows and its sigils' glow.
func _strip_looks() -> int:
	return _tile_looks() | (_left_in << 26) | (_right_in << 28) | (_scroll << 30) | (_glow << 42)


## What the live layer draws of this tile, as one number (its shade, its rims, its sigils' glow, the
## chip's grey; the strip's is `_strip_looks`): two frames with the same numbers draw the same pixels.
func _cover_looks() -> int:
	var shade: Rect2 = _shade_rect()
	var dim: bool = style == Style.NEXT_CAST and _left > 0.0
	var looks: int = (int(shade.position.x) & 0x7f) | (int(shade.position.y) & 0x7f) << 7 | (int(shade.size.x) & 0x7f) << 14 | (int(shade.size.y) & 0x7f) << 21
	# A sleeper's sign fades and breathes: thirty pictures a second.
	if sleep_share() > 0.0:
		looks |= (int(_left * 30.0) & 0x3ff) << 40
	return looks | (int(_held_share() * LOOK_FRAMES) << 34) | (int(style == Style.BUTTON) << 28) | (int(is_winding()) << 29) | (int(is_recharging()) << 30) | (int(_fizzle_frames > 0) << 31) | (int(_rim_frames > 0) << 32) | (int(dim) << 33) | (int(_shut > 0.0) << 50)


## Redraw only what looks other than it was drawn (`set_timing`'s frames: a delay counted down draws
## again only as its shade moves a pixel).
func _redraw_changed() -> void:
	var tile: int = _tile_looks()
	if tile != _tile_drawn:
		_tile_drawn = tile
		_tile.queue_redraw()
	var cover: int = _cover_looks()
	var strip: int = _strip_looks()
	if cover != _cover_drawn or strip != _strip_drawn:
		_cover_drawn = cover
		_strip_drawn = strip
		_redraw_cover()
	_dim_glyph()


## Redraw the tile, the strip and the cover, and grey the chip while a `NEXT_CAST` staff is not ready.
func _redraw_all() -> void:
	_at_rest = false
	if _tile == null:
		return
	_tile_drawn = _tile_looks()
	_strip_drawn = _strip_looks()
	_cover_drawn = _cover_looks()
	_tile.queue_redraw()
	_redraw_cover()
	_dim_glyph()


func _redraw_cover() -> void:
	if live:
		live_changed.emit()
	elif _cover != null:
		_cover.queue_redraw()


func _dim_glyph() -> void:
	if _glyph != null:
		var dim: bool = style == Style.NEXT_CAST and _left > 0.0
		var tint: Color = GLYPH_DIM if dim else GLYPH_DIM.lerp(Color.WHITE, _held_share())
		if _glyph.modulate != tint:
			_glyph.modulate = tint
			# A modulate draws nothing by itself: the redraw tells a cached panel the glyph changed.
			_glyph.queue_redraw()

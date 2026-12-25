extends Control
## The corner panel's one strip of casts under its staff tiles, linked like an open tab to the staff
## cast last (HUD redesign H3; the owner, 2026-12-07: "It can fill out the space below the staffs. It
## should be linked (like an open tab) to the staff that is casting. And it should simply show the last
## cast staff's list of casts"). As wide as the tiles' row, a quiet see-through band (`HudArt.flat_tile`,
## `TILE_EMPTY`) and the tab: the shown staff's tile's own fill carried down from its foot through the
## band under it (the neck, as wide as the tile), so the tile and the strip read as one shape; in
## it, that staff's whole cast sequence (`StaffRow.draw_sequence_onto`: its cards by cast, the next
## framed gold as on the tile), scrolling only when it truly overflows.
##
## It shows the staff a cast was last seen on (`show_staff`, told by each tile's `cast_seen`), and keeps
## showing it until another casts; before any cast, the first staff with cards. **Smooth**
## (docs/STYLE.md): a new staff's neck slides there by whole pixels, a third of the way a frame (at least
## one), and its sequence cross-fades in over FADE_FRAMES frames as the last one fades out (`step`, once a
## frame, from the panel's frame of staff timing).
##
## A spacer in the panel's cached content: it holds the room, and draws nothing into the picture; the
## panel's live layer draws it (`draw_onto`, a pass at a time with the tiles: `StaffRow.Pass`), again
## when `looks_changed` says it moved or the shown staff's sequence did. Display only; allocates
## nothing a frame.

const StaffRowScript := preload("res://hud/panels/player_panel/staff_row.gd")
const ClipPen := preload("res://hud/widgets/clip_pen.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

## The neck's height over the strip (the gap between the tiles and it), and the strip's own height.
const NECK: float = 1.0
const BAND: float = StaffRowScript.STRIP_BOX
## Room inside the band before the first card.
const INSET: float = 1.0
## Frames a sequence takes to cross-fade in (and the last one out).
const FADE_FRAMES: int = 4

## The neck's place or the cross-fade moved (the panel's live layer draws again).
signal looks_changed

## The staff tiles, by staff (set by the panel before the first frame).
var rows: Array = []

## The staff shown, the one fading out (-1 for none), and how far the fade is, 0 to FADE_FRAMES.
var _shown: int = -1
var _fading: int = -1
var _fade: int = FADE_FRAMES
## The neck as drawn now (its left and its width, whole pixels; width 0 before it is placed).
var _neck: Vector2 = Vector2.ZERO
var _pen: ClipPen = ClipPen.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0.0, NECK + BAND)


## Show staff `staff`'s sequence (a cast was seen on it): the neck slides to its tile and its sequence
## cross-fades in. `at_once`: placed as it stands (the first staff shown).
func show_staff(staff: int, at_once: bool = false) -> void:
	if staff == _shown:
		return
	_fading = -1 if at_once else _shown
	_shown = staff
	_fade = FADE_FRAMES if at_once or _fading < 0 else 0
	if at_once:
		_neck = _goal()
	looks_changed.emit()


## The staff shown (-1 for none) and the one fading out (for tests).
func shown() -> int:
	return _shown


func fading() -> int:
	return _fading if _fade < FADE_FRAMES else -1


## The neck as drawn now: its left and its width in the strip's coordinates (for tests).
func neck() -> Vector2:
	return _neck


## The sequence's room in the strip: the band less its inset at each end.
func room_width() -> float:
	return maxf(size.x - 2.0 * INSET, 0.0)


## One frame on: the neck a step toward the shown staff's tile, the cross-fade a step on.
func step() -> void:
	var moved: bool = false
	var goal: Vector2 = _goal()
	if _neck.y <= 0.0:
		moved = _neck != goal
		_neck = goal
	elif _neck != goal:
		_neck = Vector2(_toward(_neck.x, goal.x), _toward(_neck.y, goal.y))
		moved = true
	if _fade < FADE_FRAMES:
		_fade += 1
		moved = true
	if moved:
		looks_changed.emit()


## Pass `layer` (`StaffRow.Pass`) of the strip on `target` with its top left at `at`: the band and the
## neck, then the sequences' icons, then their marks (the shown one at the fade's share, the one fading
## out at the rest).
func draw_onto(target: CanvasItem, at: Vector2, layer: int) -> void:
	if _shown < 0 or _shown >= rows.size():
		return
	if layer == StaffRowScript.Pass.SHAPES:
		# A quiet band, and the tab: the shown tile's own fill carried down from its foot through the band
		# under it, so the tile and its strip read as one shape.
		HudArt.flat_tile(target, Rect2(at + Vector2(0.0, NECK), Vector2(size.x, BAND)), HudArt.TILE_EMPTY)
		if _neck.y > 0.0:
			target.draw_rect(Rect2(at.x + _neck.x, at.y, _neck.y, NECK + BAND), HudArt.TILE_FILL)
		return
	var icons: bool = layer == StaffRowScript.Pass.ICONS
	var share: float = float(_fade) / float(FADE_FRAMES)
	var origin: Vector2 = at + Vector2(INSET, NECK)
	var room := Rect2(0.0, 0.0, room_width(), BAND)
	if share < 1.0 and _fading >= 0 and _fading < rows.size():
		_pen.begin(target, origin, room, 1.0 - share)
		(rows[_fading] as StaffRowScript).draw_sequence_onto(_pen, icons)
	_pen.begin(target, origin, room, share)
	(rows[_shown] as StaffRowScript).draw_sequence_onto(_pen, icons)


## Where the neck goes: under the shown staff's tile, as wide as it (whole pixels).
func _goal() -> Vector2:
	if _shown < 0 or _shown >= rows.size():
		return Vector2.ZERO
	var row: StaffRowScript = rows[_shown]
	var left: float = roundf(row.get_global_transform().origin.x - get_global_transform().origin.x)
	return Vector2(left, row.tile_rect().size.x)


## `from` a third of the way to `to`, at least a pixel, never past it.
static func _toward(from: float, to: float) -> float:
	var gap: float = to - from
	if absf(gap) <= 1.0:
		return to
	return from + signf(gap) * maxf(1.0, ceilf(absf(gap) / 3.0))

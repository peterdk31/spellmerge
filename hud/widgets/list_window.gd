extends RefCounted
## A window of `visible` rows over a list of `rows` (the owner, 2026-12-16: "make them easier to
## navigate using a controller"): which row has focus, which rows are shown, how far the list is
## scrolled as drawn, and a slim scroll cue beside it. Pure logic but `draw_cue`; it knows nothing of
## what a row is, and takes no input: a menu hands it moves ("step by n", "page") from its own focus
## handling (core/ui_focus), and draws its rows where it says.
##
##     const ListWindow := preload("res://hud/widgets/list_window.gd")
##     var window := ListWindow.new()
##     window.set_rows(cards.size(), 8)       # 8 rows shown
##     window.step_by(1, fresh_press)         # down: wraps at the end only on a fresh press
##     window.page(1)                         # RT: a screen on
##     window.step(delta)                     # each frame while `moving()`: the scroll eases
##     for at in window.drawn_range(): row at y = window.row_y(at, ROW_HEIGHT)
##
## **Focus stays in view, with context:** focus moving off the window scrolls it just enough that the
## focused row and CONTEXT rows past it show (fewer at the list's ends; none in a window under three
## rows). **Wrap:** `step_by` and `page` wrap from one end to the other only when focus is already at
## that end and the caller says so (a fresh press, never a held repeat: the owner's of 2026-12-16), so
## a held press stops at the end and a new press goes round; a long step stops at the end first.
##
## **Smooth** (docs/STYLE.md, "Smooth"): the scroll never jumps. `top()` is where the window is going
## (a whole row); `offset()` is where it is drawn, easing there in `step` (a share of the way a frame,
## EASE_RATE, and at once within SNAP); a list that opens (`snap`) starts where it is.
##
## **A remembered pick:** `remember()` keeps the focused row, `recall()` hands it back (-1 if none or
## no longer in the list), `forget()` drops it, and `restore()` puts focus back on it with the window
## snapped round it. The pick is a row's place, not what is in it: a menu whose rows change between
## visits (a card merged away) forgets, or focuses the row it finds by its own key with `focus_to`.
## A list swapped for another wants `snap()` after `set_rows`. One column; a grid is the menu's. A menu keeps one window a seat and forgets at the run's end (the owner's of
## 2026-12-16: menus remember focus per seat until the run ends).
##
## Allocates nothing as it steps or draws.

const HudArt := preload("res://hud/widgets/hud_art.gd")

## Rows past the focused one kept in view, where the list goes on and the window has room.
const CONTEXT: int = 1
## How fast the drawn scroll closes on its target, a rate a second: a frame of `delta` seconds closes
## 1 - exp(-EASE_RATE * delta) of the gap (about a fifth at 60 fps), so a page settles in a few tenths
## of a second.
const EASE_RATE: float = 14.0
## Within this many rows of its target the drawn scroll stops there.
const SNAP: float = 0.01
## The scroll cue: a slim trough the window's height, this many layout pixels wide, its thumb the
## shown share of the list at the drawn scroll; at least CUE_MIN_THUMB high. Drawn only while the list
## is longer than its window.
const CUE_WIDTH: float = 2.0
const CUE_MIN_THUMB: float = 4.0
const CUE_TRACK: Color = Color(1.0, 1.0, 1.0, 0.08)
const CUE_THUMB: Color = HudArt.TEXT_MUTED

var _rows: int = 0
var _visible: int = 1
var _focus: int = -1
var _top: int = 0
var _offset: float = 0.0
var _remembered: int = -1


## The list is `rows` long, `visible` rows shown (at least one). Focus stays where it was, kept in
## the list (the first row for a list that had none; -1 for an empty list), and in view.
func set_rows(rows: int, visible: int) -> void:
	_rows = maxi(rows, 0)
	_visible = maxi(visible, 1)
	if _rows == 0:
		_focus = -1
	else:
		_focus = clampi(_focus, 0, _rows - 1)
	_follow()
	# The rows the drawn scroll showed past the new end are gone: it comes back by that much at once,
	# so the window never stands over nothing while it eases.
	_offset = clampf(_offset, 0.0, float(maxi(_rows - _visible, 0)))


func rows() -> int:
	return _rows


func visible() -> int:
	return _visible


## The focused row; -1 for an empty list.
func focus() -> int:
	return _focus


## Focus `row` (kept in the list), the window scrolling to show it.
func focus_to(row: int) -> void:
	if _rows == 0:
		return
	_focus = clampi(row, 0, _rows - 1)
	_follow()


## Move focus `n` rows (down for more than 0). With `wrap` (a fresh press) a move from the last row
## on goes to the first, and from the first back to the last; otherwise, and for any move from
## elsewhere, it stops at the end. Answers the focused row.
func step_by(n: int, wrap: bool = false) -> int:
	if _rows == 0 or n == 0:
		return _focus
	if wrap and n > 0 and _focus == _rows - 1:
		_focus = 0
	elif wrap and n < 0 and _focus == 0:
		_focus = _rows - 1
	else:
		_focus = clampi(_focus + n, 0, _rows - 1)
	_follow()
	return _focus


## Move focus a window's rows on (`direction` above 0) or back, as `step_by`.
func page(direction: int, wrap: bool = false) -> int:
	return step_by(signi(direction) * _visible, wrap)


## The first row the window is going to show (a whole row).
func top() -> int:
	return _top


## The scroll as drawn, in rows from the list's top: eases to `top()` in `step`.
func offset() -> float:
	return _offset


## True while the drawn scroll is on its way (a menu steps the window then; it redraws then and when
## focus moves).
func moving() -> bool:
	return absf(_offset - float(_top)) > 0.0


## Ease the drawn scroll `delta` seconds on. Answers `moving()`.
func step(delta: float) -> bool:
	if not moving() or not (delta > 0.0):
		return moving()
	var share: float = 1.0 - exp(-EASE_RATE * delta)
	_offset = lerpf(_offset, float(_top), share)
	if absf(float(_top) - _offset) <= SNAP:
		_offset = float(_top)
	return moving()


## Draw the scroll where it is going at once (a list that opens, or one shown anew).
func snap() -> void:
	_offset = float(_top)


## The rows to draw at the drawn scroll, a row partly in view included: first (inclusive) to end
## (exclusive), as `range(x, y)`.
func drawn_range() -> Vector2i:
	var first: int = clampi(floori(_offset), 0, _rows)
	var end: int = clampi(ceili(_offset + _visible), first, _rows)
	return Vector2i(first, end)


## Where `row` is drawn, from the window's top, its rows `row_height` high (layout pixels; part of a
## row above 0 or below the window is out of it, for the menu to clip).
func row_y(row: int, row_height: float) -> float:
	return (float(row) - _offset) * row_height


## True if the list is longer than its window (the cue is drawn).
func scrolls() -> bool:
	return _rows > _visible


## Keep the focused row (nothing for an empty list: an earlier pick stays).
func remember() -> void:
	if _focus >= 0:
		_remembered = _focus


## The remembered row, or -1 when none is remembered or the list no longer has it.
func recall() -> int:
	return _remembered if _remembered >= 0 and _remembered < _rows else -1


func forget() -> void:
	_remembered = -1


## Focus the remembered row (the first if none), the window snapped round it. Answers the focus.
func restore() -> int:
	focus_to(maxi(recall(), 0))
	snap()
	return _focus


## The cue's thumb in `track` (layout pixels): the shown share of the list, at the drawn scroll, its
## place and height on whole art pixels. An empty rect when the list fits its window.
func thumb_rect(track: Rect2) -> Rect2:
	if not scrolls():
		return Rect2()
	var art: float = HudArt.A
	var height: float = roundf(track.size.y * float(_visible) / float(_rows) / art) * art
	height = minf(maxf(height, CUE_MIN_THUMB), track.size.y)
	var travel: float = track.size.y - height
	var share: float = clampf(_offset / float(_rows - _visible), 0.0, 1.0)
	var y: float = minf(roundf(travel * share / art) * art, travel)
	return Rect2(track.position.x, track.position.y + y, track.size.x, height)


## Draw the slim scroll cue in `track` on `target` (anything with `draw_rect`): its trough and its
## thumb; nothing while the list fits its window.
func draw_cue(target: Object, track: Rect2) -> void:
	if not scrolls():
		return
	target.draw_rect(track, CUE_TRACK)
	target.draw_rect(thumb_rect(track), CUE_THUMB)


## Scroll the target so the focused row shows with its context.
func _follow() -> void:
	var most: int = maxi(_rows - _visible, 0)
	if _focus >= 0:
		var context: int = CONTEXT if _visible >= 2 * CONTEXT + 1 else 0
		if _focus - context < _top:
			_top = _focus - context
		elif _focus + context > _top + _visible - 1:
			_top = _focus + context - _visible + 1
	_top = clampi(_top, 0, most)

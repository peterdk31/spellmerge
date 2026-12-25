extends Control
## A scrolled list of row nodes (the owner's gamepad pass of 2026-12-16): a clip over a `ListWindow`
## that keeps a few row nodes (one more than the window shows, for a row half in view) and moves them
## to the window's drawn scroll. The merge and place menus' list; what a row shows is the menu's.
##
##     var list := ScrolledRows.new()
##     list.setup(rows, _fill_row)         # rows: Array[Control], already built; _fill_row(row, at)
##     list.lay(items.size(), fit, pitch)  # the list's length changed: window refitted, rows refilled
##     list.step(FRAME, pitch)             # each drawn frame; true while it moved (the menu redraws)
##     list.window.step_by(1, fresh)       # moves, pages and the remembered pick are the window's
##     list.draw_cue(self, CUE_GAP)        # in the menu's `_draw`: the cue beside the clip
##
## `fill(row, at)` is called with the list index `at` the row now shows, or -1 for a row past the end
## of the list (it shows nothing; the widget hides it too). Rows are refilled only when the window's
## first row changes (or after `invalidate()`: the items behind them changed); every frame of a scroll
## they only move, at `window.row_y` rounded to a whole pixel (docs/STYLE.md, "Smooth").
## `pitch` is a row's height and the gap under it, asked of the menu at each call since it follows
## the text size. Allocates nothing as it steps.

const ListWindow := preload("res://hud/widgets/list_window.gd")

## The scroll and focus (UIFocus holds this control as the list's one control).
var window: ListWindow = ListWindow.new()

var _rows: Array[Control] = []
var _fill: Callable = Callable()
var _first: int = -1


func _init() -> void:
	name = "List"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## Take `rows` (already built, one more than the window will ever show) as children, `fill` called as
## `fill(row, at)` for each row's list index, or -1 where it shows nothing.
func setup(rows: Array[Control], fill: Callable) -> void:
	_rows = rows
	_fill = fill
	for row in _rows:
		add_child(row)


## The row nodes (a copy; for tests and screenshots).
func rows() -> Array[Control]:
	return _rows.duplicate()


## The first list index the rows show now (-1 before any is laid).
func first() -> int:
	return _first


## The items behind the rows changed: they are filled again at the next `place`.
func invalidate() -> void:
	_first = -1


## The list is `count` long with `fit` rows in its window: the window set, the rows filled and placed.
func lay(count: int, fit: int, pitch: float) -> void:
	window.set_rows(count, fit)
	invalidate()
	place(pitch)


## The window refitted to `fit` rows over the list as it is.
func refit(fit: int, pitch: float) -> void:
	lay(window.rows(), fit, pitch)


## The rows at the drawn scroll: each its item, at its place, those past the list hidden.
func place(pitch: float) -> void:
	if _rows.is_empty():
		return
	var drawn: Vector2i = window.drawn_range()
	if drawn.x != _first:
		_first = drawn.x
		for at in _rows.size():
			var item: int = _first + at
			_fill.call(_rows[at], item if item < drawn.y else -1)
	for at in _rows.size():
		_rows[at].position = Vector2(0.0, roundf(window.row_y(_first + at, pitch)))
		_rows[at].visible = _first + at < drawn.y


## Ease the scroll a frame of `delta` seconds on and move the rows with it. Answers whether it
## moved (the menu redraws what follows the scroll then).
func step(delta: float, pitch: float) -> bool:
	if not window.moving():
		return false
	window.step(delta)
	place(pitch)
	return true


## The scroll cue in its slim track `gap` right of the clip, as tall as the clip.
func draw_cue(target: Object, gap: float) -> void:
	window.draw_cue(target, Rect2(Vector2(position.x + size.x + gap, position.y), Vector2(ListWindow.CUE_WIDTH, size.y)))

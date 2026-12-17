extends "res://tests/support/suite.gd"
## Tests for the scrolled rows widget (hud/widgets/scrolled_rows.gd): a clip over a list window with a
## pool of row nodes, refilled when the window's first row changes, placed at the drawn scroll on
## whole pixels, hidden past the list's end, and eased a frame at a time.
const ScrolledRows := preload("res://hud/widgets/scrolled_rows.gd")

const FRAME: float = 1.0 / 60.0
const PITCH: float = 10.0
const SHOWN: int = 4

## What each row was last filled with (list index, -1 for none), by row; and how often rows were filled.
var _shows: Dictionary = {}
var _fills: int = 0


func _fill(row: Control, at: int) -> void:
	_shows[row] = at
	_fills += 1


func _list(count: int) -> ScrolledRows:
	_shows = {}
	_fills = 0
	# Owned: freed (with its rows, its children) after the test, so nothing is left at exit.
	var list := own(ScrolledRows.new()) as ScrolledRows
	var rows: Array[Control] = []
	for at in SHOWN + 1:
		rows.append(Control.new())
	list.setup(rows, _fill)
	list.lay(count, SHOWN, PITCH)
	list.window.snap()
	list.place(PITCH)
	return list


func _settle(list: ScrolledRows) -> void:
	for frame in 600:
		if not list.step(FRAME, PITCH):
			return


func test_it_clips_and_holds_the_window() -> void:
	var list: ScrolledRows = _list(10)
	check(list.clip_contents, "a clip")
	check_equal(list.window.rows(), 10, "ten rows")
	check_equal(list.window.visible(), SHOWN, "four shown")
	check_equal(list.get_child_count(), SHOWN + 1, "one more row node than shown")


func test_rows_show_the_first_items_at_their_places() -> void:
	var list: ScrolledRows = _list(10)
	var rows: Array[Control] = list.rows()
	for at in rows.size():
		check_equal(_shows[rows[at]], at if at < SHOWN else -1, "row %d shows its item, the spare none" % at)
		check_equal(rows[at].position, Vector2(0.0, float(at) * PITCH), "at its place")
		check_equal(rows[at].visible, at < SHOWN, "the window's rows shown, the spare hidden")
	check_equal(list.first(), 0, "from the first")


func test_a_short_list_hides_the_rows_past_its_end() -> void:
	var list: ScrolledRows = _list(2)
	var rows: Array[Control] = list.rows()
	check(rows[0].visible and rows[1].visible, "the two items")
	check(not rows[2].visible and not rows[3].visible and not rows[4].visible, "the rest hidden")
	check_equal(_shows[rows[2]], -1, "filled with none")


func test_a_page_scrolls_by_easing_and_refills_only_as_the_first_row_changes() -> void:
	var list: ScrolledRows = _list(20)
	list.window.page(1)
	var fills: int = _fills
	check(list.step(FRAME, PITCH), "it moved")
	check(list.window.moving(), "on its way")
	var first: int = list.first()
	_settle(list)
	check(list.first() > first or first > 0, "scrolled on")
	check_equal(list.first(), list.window.top(), "settled with its first row at the top")
	check(_fills > fills, "refilled as it went")
	var rows: Array[Control] = list.rows()
	for at in rows.size():
		check_equal(_shows[rows[at]], list.first() + at if at < SHOWN else -1, "row %d follows the scroll" % at)
		check_equal(rows[at].position.y, float(at) * PITCH, "settled on whole rows")
	check(not list.step(FRAME, PITCH), "still once settled")


func test_rows_between_whole_rows_sit_on_whole_pixels() -> void:
	var list: ScrolledRows = _list(20)
	list.window.page(1)
	list.step(FRAME, PITCH)
	var rows: Array[Control] = list.rows()
	check(list.window.offset() != float(list.window.top()), "mid-scroll")
	for at in rows.size():
		check_equal(rows[at].position.y, roundf(list.window.row_y(list.first() + at, PITCH)), "row %d on a whole pixel" % at)


func test_a_frame_of_scroll_within_the_same_first_row_only_moves_the_rows() -> void:
	var list: ScrolledRows = _list(20)
	list.window.page(1)
	list.step(FRAME, PITCH)
	var first: int = list.first()
	var fills: int = _fills
	list.step(FRAME, PITCH)
	if list.first() == first:
		check_equal(_fills, fills, "moved, not refilled")


func test_nothing_is_refilled_while_the_first_row_stays() -> void:
	var list: ScrolledRows = _list(20)
	var fills: int = _fills
	list.place(PITCH)
	check_equal(_fills, fills, "no refill")
	list.invalidate()
	list.place(PITCH)
	check_equal(_fills, fills + SHOWN + 1, "invalidated: every row refilled")


func test_lay_and_refit_set_the_window() -> void:
	var list: ScrolledRows = _list(10)
	list.lay(3, SHOWN, PITCH)
	check_equal(list.window.rows(), 3, "a shorter list")
	check(not list.window.scrolls(), "it fits")
	list.lay(10, SHOWN, PITCH)
	list.refit(2, PITCH)
	check_equal(list.window.rows(), 10, "the same list")
	check_equal(list.window.visible(), 2, "in a smaller window")


func test_the_cue_sits_beside_the_clip_while_the_list_scrolls() -> void:
	var list: ScrolledRows = _list(10)
	list.position = Vector2(5.0, 7.0)
	list.size = Vector2(40.0, 39.0)
	var canvas := own(CueCanvas.new()) as CueCanvas
	list.draw_cue(canvas, 3.0)
	check_equal(canvas.rects.size(), 2, "trough and thumb")
	check_equal(canvas.rects[0], Rect2(48.0, 7.0, ScrolledRows.ListWindow.CUE_WIDTH, 39.0), "beside the clip")
	var fits: ScrolledRows = _list(2)
	var empty := own(CueCanvas.new()) as CueCanvas
	fits.draw_cue(empty, 3.0)
	check(empty.rects.is_empty(), "no cue when the list fits")


class CueCanvas:
	extends Object
	var rects: Array[Rect2] = []

	func draw_rect(rect: Rect2, _color: Color) -> void:
		rects.append(rect)

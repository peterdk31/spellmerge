extends "res://tests/support/suite.gd"
## Tests for the list window (hud/widgets/list_window.gd): a window of N rows over M keeps focus in
## view with a row of context, pages by a window, wraps only on a fresh press at an end, eases its
## scroll (never a jump), hands back a remembered pick, and draws a slim scroll cue.
const ListWindow := preload("res://hud/widgets/list_window.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const FRAME: float = 1.0 / 60.0


func _window(rows: int, visible: int) -> ListWindow:
	var window := ListWindow.new()
	window.set_rows(rows, visible)
	window.snap()
	return window


## Steps the drawn scroll until it settles (at most `frames` frames); answers the frames it took.
func _settle(window: ListWindow, frames: int = 600) -> int:
	for frame in frames:
		if not window.step(FRAME):
			return frame + 1
	return frames


func _in_view(window: ListWindow, row: int) -> bool:
	return row >= window.top() and row < window.top() + window.visible()


func test_a_new_window_focuses_the_first_row_at_the_top() -> void:
	var window: ListWindow = _window(20, 6)
	check_equal(window.focus(), 0, "the first row")
	check_equal(window.top(), 0, "at the top")
	check_equal(window.offset(), 0.0, "drawn there")
	check(not window.moving(), "still")
	check_equal(window.drawn_range(), Vector2i(0, 6), "six rows drawn")


func test_an_empty_list_has_no_focus_and_takes_moves() -> void:
	var window: ListWindow = _window(0, 6)
	check_equal(window.focus(), -1, "no focus")
	check_equal(window.step_by(1, true), -1, "a step does nothing")
	check_equal(window.page(1), -1, "nor a page")
	check_equal(window.drawn_range(), Vector2i(0, 0), "nothing drawn")
	check(not window.scrolls(), "nothing to scroll")
	window.set_rows(3, 6)
	check_equal(window.focus(), 0, "rows come: the first focused")


## Every row stays reachable: stepping down a long list reaches its last row with the window over it.
func test_stepping_reaches_every_row_and_keeps_it_in_view() -> void:
	var window: ListWindow = _window(87, 16)
	for row in range(1, 87):
		check_equal(window.step_by(1), row, "down to row %d" % row)
		check(_in_view(window, row), "row %d in view (top %d)" % [row, window.top()])
	check_equal(window.top(), 87 - 16, "the window at the list's end")
	for row in range(85, -1, -1):
		window.step_by(-1)
		check(_in_view(window, row), "back up: row %d in view" % row)
	check_equal(window.top(), 0, "the window at the list's top")


## A row of context: the window scrolls before focus reaches its edge, so the next row shows.
func test_focus_keeps_a_row_of_context_past_it() -> void:
	var window: ListWindow = _window(20, 6)
	window.focus_to(4)
	check_equal(window.top(), 0, "row 4 of 6 shown with row 5 past it: no scroll")
	window.step_by(1)
	check_equal(window.top(), 1, "row 5: scrolls one so row 6 shows")
	window.focus_to(10)
	check_equal(window.top(), 6, "row 10 jumped to: rows 6 to 11, row 11 past it")
	window.step_by(-1)
	window.step_by(-1)
	window.step_by(-1)
	check_equal(window.focus(), 7, "row 7")
	check_equal(window.top(), 6, "row 6 still shows above it")
	window.step_by(-1)
	check_equal(window.top(), 5, "row 6: scrolls up one so row 5 shows")


## No context past the list's ends, and none in a window too small for it.
func test_context_stops_at_the_ends_and_in_a_tiny_window() -> void:
	var window: ListWindow = _window(10, 4)
	window.focus_to(9)
	check_equal(window.top(), 6, "the last row: the window at the end, no row past it")
	window.focus_to(0)
	check_equal(window.top(), 0, "the first row: at the top")
	var tiny: ListWindow = _window(10, 2)
	tiny.step_by(1)
	check_equal(tiny.top(), 0, "two rows: row 1 shows with no context")
	tiny.step_by(1)
	check_equal(tiny.top(), 1, "row 2 scrolls one")
	var one: ListWindow = _window(5, 1)
	one.step_by(1)
	check_equal(one.top(), 1, "a one-row window follows focus")


## Wrap on a fresh press, a held repeat stops at the end (the owner, 2026-12-16).
func test_a_fresh_press_wraps_at_an_end_and_a_held_one_stops() -> void:
	var window: ListWindow = _window(8, 4)
	window.focus_to(7)
	check_equal(window.step_by(1, false), 7, "a held press stops at the last row")
	check_equal(window.step_by(1, true), 0, "a fresh press goes round to the first")
	check_equal(window.top(), 0, "the window back at the top")
	check_equal(window.step_by(-1, false), 0, "a held press up stops at the first")
	check_equal(window.step_by(-1, true), 7, "a fresh press up goes round to the last")
	check_equal(window.top(), 4, "the window at the end")
	window.focus_to(5)
	check_equal(window.step_by(1, true), 6, "a fresh press from the middle just steps")
	check_equal(window.step_by(5, true), 7, "a long step stops at the end first")


## LT / RT page by the window's rows (the owner, 2026-12-16).
func test_a_page_moves_focus_by_the_rows_shown() -> void:
	var window: ListWindow = _window(87, 16)
	check_equal(window.page(1), 16, "a page down: 16 rows on")
	check(_in_view(window, 16), "in view")
	check_equal(window.page(1), 32, "and again")
	check_equal(window.page(-1), 16, "a page up")
	window.focus_to(80)
	check_equal(window.page(1), 86, "the last page stops at the last row")
	check_equal(window.page(1), 86, "held: stays")
	check_equal(window.page(1, true), 0, "a fresh press at the end goes round")
	check_equal(window.page(-1), 0, "a page up from the top stays")
	check_equal(window.page(0), 0, "no direction, no move")


## Smooth (docs/STYLE.md): the drawn scroll eases to its target over several frames, each frame
## nearer, never past it, and ends exactly there; the list never jumps.
func test_the_scroll_eases_and_never_jumps() -> void:
	var window: ListWindow = _window(87, 16)
	window.page(1)
	var target: float = float(window.top())
	check(target > 0.0, "the window goes down")
	check(window.moving(), "on its way")
	check_equal(window.offset(), 0.0, "still drawn at the top")
	var last: float = 0.0
	var frames: int = 0
	while window.moving() and frames < 600:
		window.step(FRAME)
		frames += 1
		check(window.offset() > last or window.offset() == target, "nearer each frame (frame %d: %s)" % [frames, window.offset()])
		check(window.offset() <= target, "never past it")
		check(window.offset() == target or window.offset() - last <= (target - last) * 0.25, "a share of the gap a frame, never a leap (frame %d)" % frames)
		last = window.offset()
	check_equal(window.offset(), target, "ends where it was going")
	check(frames >= 3 and frames <= 60, "settles in a few frames to a second (%d frames)" % frames)
	check(not window.step(FRAME), "and then stays")


func test_a_long_frame_still_eases_and_a_zero_frame_holds() -> void:
	var window: ListWindow = _window(40, 8)
	window.focus_to(39)
	window.step(0.0)
	check_equal(window.offset(), 0.0, "no time, no move")
	window.step(0.1)
	check(window.offset() > 0.0 and window.offset() < float(window.top()), "a long frame moves most of the way, not all")


## The rows drawn while the scroll is between rows: the row partly in view at each end too.
func test_the_rows_drawn_follow_the_drawn_scroll() -> void:
	var window: ListWindow = _window(20, 5)
	window.focus_to(10)
	window.step(FRAME)
	var offset: float = window.offset()
	check(offset > 0.0 and offset != floorf(offset), "between rows: %s" % offset)
	var drawn: Vector2i = window.drawn_range()
	check_equal(drawn.x, floori(offset), "from the row partly in view above")
	check_equal(drawn.y, ceili(offset + 5.0), "to the row partly in view below")
	check_equal(window.row_y(drawn.x + 1, 10.0), (float(drawn.x + 1) - offset) * 10.0, "a row drawn at its place less the scroll")
	_settle(window)
	check_equal(window.drawn_range(), Vector2i(window.top(), window.top() + 5), "settled: just the window's rows")
	check_equal(window.row_y(window.top(), 10.0), 0.0, "its top row at the window's top")


func test_snap_draws_the_scroll_where_it_is_going() -> void:
	var window: ListWindow = _window(30, 6)
	window.focus_to(20)
	check(window.moving(), "on its way")
	window.snap()
	check_equal(window.offset(), float(window.top()), "drawn there at once")
	check(not window.moving(), "still")


## A list that shrinks under its focus keeps focus in the list and the window inside it.
func test_a_list_that_shrinks_keeps_focus_and_window_inside_it() -> void:
	var window: ListWindow = _window(30, 6)
	window.focus_to(29)
	window.snap()
	window.set_rows(10, 6)
	check_equal(window.focus(), 9, "focus on the new last row")
	check_equal(window.top(), 4, "the window at the new end")
	check_equal(window.offset(), 4.0, "the rows gone past the end: the drawn scroll comes back by them at once")
	check_equal(window.drawn_range(), Vector2i(4, 10), "never a window over nothing")
	window.focus_to(0)
	for frame in 600:
		check(window.drawn_range().y > window.drawn_range().x, "rows drawn on frame %d" % frame)
		if not window.step(FRAME):
			break
	check_equal(window.offset(), 0.0, "focus back at the top: the scroll eased there, rows drawn all the way")
	window.set_rows(4, 6)
	check_equal(window.top(), 0, "a list that fits: at the top")
	check(not window.scrolls(), "and no scroll")


## The remembered pick (the owner, 2026-12-16: menus remember focus per seat until the run ends).
func test_it_hands_back_the_remembered_pick() -> void:
	var window: ListWindow = _window(40, 8)
	check_equal(window.recall(), -1, "nothing remembered yet")
	window.focus_to(25)
	window.remember()
	window.focus_to(0)
	check_equal(window.recall(), 25, "row 25 remembered")
	check_equal(window.restore(), 25, "restored")
	check(_in_view(window, 25), "in view")
	check(not window.moving(), "the window snapped round it, no scroll as the menu opens")
	window.set_rows(20, 8)
	check_equal(window.recall(), -1, "a row the list no longer has is not handed back")
	check_equal(window.restore(), 0, "restore then focuses the first row")
	window.set_rows(40, 8)
	check_equal(window.recall(), 25, "kept while the list was short, handed back when it has it again")
	window.forget()
	check_equal(window.recall(), -1, "forgotten (the run's end)")


## Notes each rect drawn.
class Pen extends RefCounted:
	var rects: Array = []
	var colors: Array = []

	func draw_rect(rect: Rect2, color: Color) -> void:
		rects.append(rect)
		colors.append(color)


## The slim scroll cue: drawn only for a list longer than its window; its thumb the shown share of
## the trough, at the top for the top, at the foot for the end, on whole art pixels, moving with the
## drawn scroll.
func test_the_scroll_cue_shows_where_the_window_is() -> void:
	var track := Rect2(100.0, 20.0, ListWindow.CUE_WIDTH, 80.0)
	var fits: ListWindow = _window(5, 8)
	var pen := Pen.new()
	fits.draw_cue(pen, track)
	check_equal(pen.rects.size(), 0, "no cue for a list that fits")
	var window: ListWindow = _window(40, 10)
	var thumb: Rect2 = window.thumb_rect(track)
	check_equal(thumb.position.y, track.position.y, "at the top for the top")
	check_equal(thumb.size.y, 20.0, "a quarter of the trough for a quarter shown")
	check_equal(thumb.size.x, track.size.x, "as wide as the trough")
	pen = Pen.new()
	window.draw_cue(pen, track)
	check_equal(pen.rects, [track, thumb], "the trough, then the thumb")
	check_equal(pen.colors, [ListWindow.CUE_TRACK, ListWindow.CUE_THUMB], "in their colours")
	window.focus_to(39)
	check_equal(window.thumb_rect(track).position.y, track.position.y, "the thumb follows the drawn scroll, not the target")
	var last: float = track.position.y
	for frame in 600:
		if not window.step(FRAME):
			break
		var y: float = window.thumb_rect(track).position.y
		check(y >= last, "the thumb moves down, never back")
		check_equal(fmod(y, HudArt.A), 0.0, "on a whole art pixel: %s" % y)
		last = y
	check_equal(window.thumb_rect(track).end.y, track.end.y, "at the foot for the end")
	var long: ListWindow = _window(1000, 10)
	check_equal(long.thumb_rect(track).size.y, ListWindow.CUE_MIN_THUMB, "a long list's thumb is still seen")


func test_a_window_bigger_than_its_list_steps_and_pages_to_the_ends() -> void:
	var window: ListWindow = _window(5, 8)
	check_equal(window.page(1), 4, "a page goes to the last row")
	check_equal(window.top(), 0, "the window never scrolls")
	check_equal(window.step_by(-99), 0, "a long step up stops at the first")
	check_equal(window.step_by(-99, true), 4, "a fresh one there goes round")
	check_equal(window.step_by(99), 4, "a long step down stops at the last")


func test_a_bad_frame_leaves_the_scroll_where_it_is() -> void:
	var window: ListWindow = _window(40, 8)
	window.focus_to(39)
	window.step(NAN)
	window.step(-1.0)
	check_equal(window.offset(), 0.0, "no move")
	_settle(window)
	check_equal(window.offset(), float(window.top()), "and it still settles")


func test_an_empty_list_keeps_the_pick_it_had() -> void:
	var window: ListWindow = _window(10, 4)
	window.focus_to(6)
	window.remember()
	window.set_rows(0, 4)
	window.remember()
	window.set_rows(10, 4)
	check_equal(window.recall(), 6, "remembering nothing kept the pick")


func test_the_thumb_stays_in_a_track_of_any_height() -> void:
	var window: ListWindow = _window(33, 7)
	var track := Rect2(0.0, 0.0, ListWindow.CUE_WIDTH, 37.3)
	window.focus_to(32)
	window.snap()
	var thumb: Rect2 = window.thumb_rect(track)
	check(thumb.end.y <= track.end.y, "at the end, inside the track: %s in %s" % [thumb, track])
	check(thumb.size.y >= ListWindow.CUE_MIN_THUMB, "at least the least thumb")

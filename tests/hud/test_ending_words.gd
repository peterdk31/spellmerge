extends "res://tests/support/suite.gd"
## The words over the run's ending (`hud/panels/ending/ending_words.gd`) and the clock they and Feel's show go by
## (`EndingClock`), on a bus of the test's own: the clock never enters a beat not told, hurries after one it is behind,
## and starts where the game is for a late joiner; the HUD fades out under it and back; his lines and the credits show in
## their time; accept skips only for one who has seen it, once, for a seat of this machine, never under the pause menu nor
## in its first moment; seen is told as its last picture comes.

const EventsScript := preload("res://core/events/events.gd")
const WordsScript := preload("res://hud/panels/ending/ending_words.gd")
const DT: float = 1.0 / 60.0


class Here:
	extends Node
	var mask: int = 0b0011

	func screen_seats() -> int:
		return mask


var bus: EventsScript
var words: WordsScript
var over: Control
var here: Here
var skips: Array[int] = []
var told: int = 0
var seen: bool = false
var menu_up: bool = false


func before_each() -> void:
	skips.clear()
	told = 0
	seen = false
	menu_up = false
	bus = own(EventsScript.new()) as EventsScript
	here = own(Here.new()) as Here
	var holder := own(Control.new()) as Control
	root.add_child(holder)
	over = Control.new()
	over.modulate = Color(1.0, 1.0, 1.0, 0.8)
	holder.add_child(over)
	words = WordsScript.new()
	words.frames = here
	words.menu_open = func() -> bool: return menu_up
	words.was_seen = func(_farewell: bool) -> bool: return seen
	words.tell_seen = func(_farewell: bool) -> void: told += 1
	holder.add_child(words)
	words.bind(bus)
	bus.ending_skip_requested.connect(func(seat: int) -> void: skips.append(seat))


## The game tells every beat as it comes, for `seconds` from `from`.
func _play(from: float, seconds: float) -> void:
	var at: float = from
	while at < from + seconds:
		var was: int = EndingBeats.beat_at(at)
		at += DT
		if EndingBeats.beat_at(at) != was:
			bus.ending_beat_told.emit(EndingBeats.beat_at(at))
		words.step(DT)


func test_clock_waits_hurries_and_joins_late() -> void:
	var clock := EndingClock.new()
	clock.bind(bus)
	bus.ending_opened.emit(1, Vector2(40.0, 50.0), 0, true, false)
	for i in 600:
		clock.step(DT)
	check_equal(clock.beat(), EndingBeats.FALLS, "it never enters a beat not told")
	bus.ending_beat_told.emit(EndingBeats.SHADOW)
	clock.step(DT)
	check_equal(clock.beat(), EndingBeats.SHADOW, "told, it goes on")
	var before: float = clock.seconds
	bus.ending_beat_told.emit(EndingBeats.FEELS)
	clock.seconds = EndingBeats.start_of(EndingBeats.FEELS) - 1.0
	before = clock.seconds
	clock.step(DT)
	check(clock.seconds - before > DT * 1.5, "behind the game it hurries")
	check(clock.seconds - before <= DT * EndingClock.HURRIES_MOST + 0.0001, "but not past its most")
	bus.ending_closed.emit()
	check(not clock.open, "closed")
	var late: int = int((EndingBeats.start_of(EndingBeats.CREDITS) + 4.0) * 60.0)
	bus.ending_opened.emit(2, Vector2.ZERO, late, false, false)
	check_equal(clock.beat(), EndingBeats.CREDITS, "one who joins late starts where the game is")
	check_equal(clock.openings, 2, "a new opening")


func test_the_hud_leaves_and_the_words_come() -> void:
	bus.ending_opened.emit(0, Vector2.ZERO, 0, true, false)
	_play(0.0, 2.0)
	check(not words.is_showing(), "while the Favourite falls the HUD stays")
	_play(2.0, 3.0)
	check(words.is_showing(), "the shadow comes: the picture is the ending's")
	check_equal(words._gone, 1.0, "the HUD is gone")
	check(is_equal_approx(over.modulate.a, 0.8), "a panel's own look is not written")
	_play(5.0, EndingBeats.start_of(EndingBeats.FACE) + EndingBeats.HE_SAYS + 1.0 - 5.0)
	check_equal(words.line_shown(0), 1.0, "Huh. Still works.")
	_play(words.clock.seconds, EndingBeats.start_of(EndingBeats.CREDITS) + 8.0 - words.clock.seconds)
	check_equal(words.line_shown(0), 0.0, "said")
	check_equal(words.page_shown(0), 1.0, "who made it")
	check_equal(words.page_shown(1), 0.0, "the licences after")
	_play(words.clock.seconds, 9.0)
	check_equal(words.page_shown(1), 1.0, "the licences")
	check_equal(told, 0, "not seen yet")
	_play(words.clock.seconds, EndingBeats.start_of(EndingBeats.BOTTOM) + 1.8 - words.clock.seconds)
	check_equal(words.line_shown(1), 1.0, "Oops.")
	check_equal(told, 1, "now it was seen")
	bus.ending_closed.emit()
	for i in 200:
		words.step(DT)
	check(not words.is_showing(), "over")
	check_equal(words._gone, 0.0, "the HUD is back")


func test_only_who_has_seen_it_skips() -> void:
	bus.ending_opened.emit(0, Vector2.ZERO, 0, true, false)
	_play(0.0, 6.0)
	check(not words.press(0), "the first time nobody skips")
	bus.ending_closed.emit()
	words.step(DT)
	seen = true
	bus.ending_opened.emit(0, Vector2.ZERO, 0, true, false)
	_play(0.0, 3.2)
	check(not words.press(0), "an accept mashed at the Favourite skips nothing")
	_play(3.2, 1.5)
	check(not words.press(2), "a seat of another machine")
	menu_up = true
	check(not words.press(1), "under the pause menu")
	menu_up = false
	check(words.press(1), "any seat here")
	check(not words.press(0), "once")
	check_equal(skips, [1], "told once, by who pressed")


## The farewell, after the wizard's own fall: he is dead and says nothing; the credits are the same; it is seen on its own.
func test_the_farewell_has_the_credits_and_no_word_of_his() -> void:
	var asked: Array[bool] = []
	var kept: Array[bool] = []
	words.was_seen = func(farewell: bool) -> bool:
		asked.append(farewell)
		return false
	words.tell_seen = func(farewell: bool) -> void: kept.append(farewell)
	var from: float = EndingBeats.start_of(EndingBeats.FAREWELL)
	bus.ending_opened.emit(0, Vector2.ZERO, ceili(from * 60.0) + 1, true, true)
	_play(from, 1.0)
	check(words.is_showing(), "the picture is the farewell's at once")
	check(not words.press(0), "the first time nobody skips it")
	_play(words.clock.seconds, EndingBeats.start_of(EndingBeats.CREDITS) + 8.0 - words.clock.seconds)
	check_equal(words.page_shown(0), 1.0, "who made it")
	_play(words.clock.seconds, EndingBeats.start_of(EndingBeats.BOTTOM) + 1.8 - words.clock.seconds)
	check_equal([words.line_shown(0), words.line_shown(1)], [0.0, 0.0], "no Oops.")
	check(not asked.is_empty() and not asked.has(false), "asked for the farewell")
	check_equal(kept, [true] as Array[bool], "and kept as seen, once")
	bus.ending_closed.emit()
	words.step(DT)
	bus.ending_opened.emit(0, Vector2.ZERO, ceili(from * 60.0) + 1, true, true)
	_play(from, 0.3)
	check(not words.press(0), "an accept mashed as it opens skips nothing")
	_play(from + 0.3, 2.0)
	check(words.press(0), "seen once, it is skipped")


func test_a_pause_holds_the_picture() -> void:
	bus.ending_opened.emit(0, Vector2.ZERO, 0, true, false)
	_play(0.0, 5.0)
	var at: float = words.clock.seconds
	for i in 60:
		words.step(0.0)
	check_equal(words.clock.seconds, at, "still")

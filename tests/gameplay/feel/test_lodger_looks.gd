extends "res://tests/support/suite.gd"
## How a lodger of the castle's cup moves and talks (gameplay/feel/lodger_moves.gd): eyes first, a peek, out when somebody
## is near, down when something passes, a goodbye, and nothing of it in one jump.

const MovesScript := preload("res://gameplay/feel/lodger_moves.gd")
const DT: float = 1.0 / 60.0
const NEAR := Vector2(-40.0, 30.0)
const FAR := Vector2(400.0, 30.0)
## The most any of its numbers may change in a frame: its look, from one side to the other (2 wide), eases by a ninth of
## the way (LOOKS_AT_RATE), 0.22: half a pixel of a pupil.
const MOST: float = 0.25

var moves: MovesScript
var lodger: LodgerBase
var heard: Array[String] = []
var _was: Array[float] = []


func before_each() -> void:
	lodger = root.get_node("Registry").call("get_resource", LodgerBase.FOLDER, &"stirrer") as LodgerBase
	moves = MovesScript.new(lodger, 3)
	heard.clear()
	_was = []


func _run(seconds: float, to: Vector2, alarmed: bool = false) -> void:
	for i in roundi(seconds / DT):
		moves.step(DT, to, alarmed)
		if moves.speaks:
			heard.append(moves.line)
			moves.speaks = false
		var now: Array[float] = [moves.rise, moves.shown, moves.look.x, moves.look.y, moves.lean, moves.bend, moves.stretch, moves.startle]
		for at in _was.size():
			check(absf(now[at] - _was[at]) < MOST, "nothing jumps (%d: %.2f to %.2f)" % [at, _was[at], now[at]])
		_was = now


func test_eyes_then_a_peek_then_out() -> void:
	_run(1.0, FAR)
	check_equal(moves.open, 0.0, "nothing is seen of it yet")
	_run(1.2, FAR)
	check(moves.open > 0.0 and moves.rise < 0.1, "its eyes in the dark")
	_run(4.0, FAR)
	check(absf(moves.rise - MovesScript.PEEKS) < 0.05, "it peeks and comes no further")
	check_equal(heard, [] as Array[String], "and talks to nobody")
	_run(3.0, NEAR)
	check(moves.rise > 0.9, "out to somebody near")
	check(lodger.greeting.has(heard[0]), "and greets")


func test_it_ducks_and_comes_back() -> void:
	_run(9.0, NEAR)
	_run(0.5, NEAR, true)
	check(moves.rise < 0.3, "down (%.2f)" % moves.rise)
	_run(3.5, NEAR)
	check(moves.rise > 0.9, "and up again")


func test_somebody_where_it_leans_out_has_it_talk_from_its_rim() -> void:
	_run(9.0, NEAR)
	for i in 240:
		moves.step(DT, NEAR, false, true)
		if moves.speaks:
			heard.append(moves.line)
			moves.speaks = false
	check(absf(moves.rise - MovesScript.PEEKS) < 0.05, "back at its rim (%.2f)" % moves.rise)
	var said: int = heard.size()
	for i in 600:
		moves.step(DT, NEAR, false, true)
		said += int(moves.speaks)
		moves.speaks = false
	check(said > heard.size(), "and it talks on")


func test_it_talks_a_while_with_a_hint_now_and_then_and_says_goodbye() -> void:
	_run(40.0, NEAR)
	check(heard.filter(func(line: String) -> bool: return lodger.talk.has(line)).size() >= 3, "it talks")
	check_equal(heard.filter(func(line: String) -> bool: return lodger.hint.has(line)).size(), 1, "one hint, in this run")
	var once: Array[String] = []
	for line: String in heard:
		check(not once.has(line), "'%s' only once" % line)
		once.append(line)
	_run(8.0, FAR)
	check(lodger.parting.has(heard.back()), "a goodbye")
	check(moves.rise < 0.6, "and back to its rim")
	var hints: int = 0
	for run in 30:
		hints += int(MovesScript.new(lodger, run).has_hint())
	check_equal(hints, 10, "a run of three has one")


func test_a_gift_has_its_line() -> void:
	_run(5.0, NEAR)
	moves.give()
	_run(6.0, NEAR)
	check(heard.any(func(line: String) -> bool: return lodger.giving.has(line)), "said as it gives")


func test_one_restored_late_is_at_its_rim() -> void:
	moves = MovesScript.new(lodger, 3, CupLodger.COMES_OUT)
	check_equal([moves.rise, moves.open], [MovesScript.PEEKS, 1.0], "no waiting for its eyes again")


func test_a_slow_frame_does_not_throw_it() -> void:
	for i in 200:
		moves.step(0.05, NEAR, i % 40 == 0)
		check(moves.rise >= 0.0 and moves.rise < 1.2, "within its bounds")

extends "res://tests/support/suite.gd"
## The gates' need marks the Y map draws (open-world OW4; gameplay/feel/gate_marks.gd): a mark over each
## room behind a gate not passed, lit while any seat holds what passes it (a key in its currency bag;
## the element's card in its card bag or on a staff it owns), dimmed while none does, gone once passed;
## a body announced anew forgets what was said of the one before. On a bus of its own.

const GateMarksScript := preload("res://gameplay/feel/gate_marks.gd")

var bus: EventBus
var marks: GateMarksScript


func before_each() -> void:
	super.before_each()
	bus = own(EventBus.new()) as EventBus
	marks = GateMarksScript.new()
	marks.bind(bus)


func _flush() -> void:
	ViewLater.run()


func _show(passed: PackedByteArray = PackedByteArray([0, 0, 0])) -> void:
	bus.gates_shown.emit([&"", GateRule.GATE_KEY, GateRule.GATE_ROCK] as Array[StringName], [&"", GateRule.NEED_KEY, &"frost"] as Array[StringName], passed, false)
	_flush()


func test_a_mark_shows_over_each_gate_not_passed() -> void:
	_show()
	check(not marks.shows(0), "no gate, no mark")
	check(marks.shows(1) and marks.shows(2), "a key door's and a rock's")
	check_equal(marks.pixels_of(1).size(), GateMarksScript.MARK_SIDE * GateMarksScript.MARK_SIDE, "a whole picture")
	check(marks.pixels_of(1) != marks.pixels_of(2), "a key and a gem")
	check(marks.shades_of(1, 0) != marks.shades_of(1, GateMarksScript.LIT), "dimmed shades are not its own")
	bus.gate_passed.emit(1, GateRule.GATE_KEY)
	_flush()
	check(not marks.shows(1) and marks.shows(2), "passed: its mark goes, the other stays")
	_show(PackedByteArray([0, 0, 1]))
	check(not marks.shows(2), "told passed (a restore): no mark")
	bus.gates_shown.emit([] as Array[StringName], [] as Array[StringName], PackedByteArray(), false)
	_flush()
	check(not marks.shows(1) and not marks.shows(2), "the biome gone: none")


func test_a_mark_is_lit_while_any_seat_holds_the_answer() -> void:
	_show()
	check(not marks.held(1) and not marks.held(2), "nobody holds a key or frost: dimmed")
	bus.bag_changed.emit(2, &"currency", [&"coin", KeyBase.ID] as Array[StringName], PackedInt32Array([5, 1]), -1, PackedInt32Array([1, 1]))
	_flush()
	check(marks.held(1) and not marks.held(2), "seat 2's key lights the key door's mark")
	bus.bag_changed.emit(2, &"currency", [&"coin"] as Array[StringName], PackedInt32Array([5]), -1, PackedInt32Array([1]))
	_flush()
	check(not marks.held(1), "its key spent: dimmed again")
	bus.owned_staff_changed.emit(1, 0, {"cards": [&"bolt", &"frost"]})
	_flush()
	check(marks.held(2), "frost on seat 1's staff lights the rock's mark")
	bus.owned_staff_changed.emit(1, 0, {})
	_flush()
	check(not marks.held(2), "the staff no longer owned")
	bus.bag_changed.emit(0, &"cards", [&"frost"] as Array[StringName], PackedInt32Array([1]), -1, PackedInt32Array([1]))
	_flush()
	check(marks.held(2), "frost in seat 0's card bag")
	bus.inventory_announced.emit(0, 7)
	_flush()
	check(not marks.held(2), "a body announced anew: what was said before is gone")

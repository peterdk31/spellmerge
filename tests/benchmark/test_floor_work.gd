extends "res://tests/support/suite.gd"
## What the benchmark's rows do to the floor (bench/floor_work.gd): the oil is poured and lit again before a cell of it
## has burnt out, so the row measures a fire all through, and the row that burns is at the web's settings.

const FloorWorkScript := preload("res://bench/floor_work.gd")
const RunnerScript := preload("res://bench/play_frames_runner.gd")
const DT: float = 1.0 / 60.0
## A cell burns this long (content/cover/floor: `burning_after`).
const BURNS: float = 6.0

var _touched: Array[Array] = []


func _on_touched(_caster: int, element: StringName, at: Vector2, radius: float, _tag: int) -> void:
	_touched.append([element, at, radius])


func _of(element: StringName) -> int:
	return _touched.filter(func(one: Array) -> bool: return one[0] == element).size()


func test_the_slick_is_poured_and_lit_again_before_it_has_burnt_out() -> void:
	_touched.clear()
	var events := EventBus.new()
	events.floor_touched.connect(_on_touched)
	var floor_work := FloorWorkScript.new()
	floor_work.oil_fire(events, Vector2(10.0, 20.0), DT)
	check_equal(_touched, [[&"oil", Vector2(10.0, 20.0), FloorWorkScript.SLICK_RADIUS]] as Array[Array], "poured first")
	for i in roundi(BURNS / DT):
		floor_work.oil_fire(events, Vector2(10.0, 20.0), DT)
	check(_of(&"oil") >= 4 and _of(&"fire") >= 3 * FloorWorkScript.LIT_AT.size(), "poured %d times, lit at %d places while a cell burns" % [_of(&"oil"), _of(&"fire")])


func test_the_lake_is_wetted_and_struck_beside_each_wizard() -> void:
	_touched.clear()
	var events := EventBus.new()
	events.floor_touched.connect(_on_touched)
	var wizards: Array = [own(Node2D.new()), own(Node2D.new())]
	(wizards[1] as Node2D).position = Vector2(500.0, 0.0)
	var floor_work := FloorWorkScript.new()
	floor_work.lake(events, wizards, DT)
	check_equal(_touched.map(func(one: Array) -> Variant: return one[1]), [FloorWorkScript.LAKE_OFFSET, Vector2(500.0, 0.0) + FloorWorkScript.LAKE_OFFSET], "wetted beside each")
	for i in roundi((FloorWorkScript.LAKE_STRIKE + 0.1) / DT):
		floor_work.lake(events, wizards, DT)
	check_equal(_of(&"lightning"), 2, "struck beside each")


func test_one_row_burns_at_the_webs_settings() -> void:
	var burning: Array[Dictionary] = RunnerScript.play_rows().filter(func(row: Dictionary) -> bool: return bool(row.get(RunnerScript.OIL_FIRE, false)))
	check_equal(burning.map(func(row: Dictionary) -> String: return row["label"]), ["4p oil fire web"], "the row that burns")
	check_equal(int(burning[0]["motes"]), MoteCap.DEFAULT_WEB, "at the web's motes")

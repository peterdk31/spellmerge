extends "res://tests/support/suite.gd"
## What the benchmark's rows do to the floor (bench/floor_work.gd): the oil burns all through, so the row measures a
## fire in every second of it, and the row that burns is at the web's settings.

const FloorWorkScript := preload("res://bench/floor_work.gd")
const CoverKit := preload("res://tests/gameplay/cover/cover_kit.gd")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")
const RunnerScript := preload("res://bench/play_frames_runner.gd")
const DT: float = 1.0 / 60.0

var _touched: Array[Array] = []


func _on_touched(_caster: int, element: StringName, at: Vector2, radius: float, _tag: int) -> void:
	_touched.append([element, at, radius])


func _of(element: StringName) -> int:
	return _touched.filter(func(one: Array) -> bool: return one[0] == element).size()


## The real floor under the touches: from its first seconds on a good share of the oil burns in every second, though a
## cell burns out in 6.
func test_the_oil_burns_all_through() -> void:
	var kit := CoverKit.new(tree.root, FLOOR)
	var floor_work := FloorWorkScript.new()
	var laid: CoverLayout = kit.cover.layout
	var middle: Vector2 = CoverKit.FIELD.get_center()
	var slick_cells: int = 0
	for cell in laid.cells.size():
		var at: Vector2 = laid.cell_rect(cell).get_center()
		if laid.cells[cell] != 0 and FloorWorkScript.SLICKS.any(func(off: Vector2) -> bool: return at.distance_to(middle + off) < FloorWorkScript.SLICK_RADIUS):
			slick_cells += 1
	for second in 14:
		for i in 60:
			floor_work.oil_fire(kit.world.bus, middle, DT)
			kit.cover.step(DT)
		var burning: int = 0
		for cell in laid.cells.size():
			burning += 1 if kit.cover.cover_state_at(cell) != null and kit.cover.cover_state_at(cell).state_id == &"burning" else 0
		if second >= 2:
			check(burning >= slick_cells / 4, "second %d: %d of %d cells burn" % [second + 1, burning, slick_cells])
	kit.free_all()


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


func test_the_floor_keeps_the_fixed_clocks_time_however_slow_the_frame() -> void:
	var runner: RunnerScript = own(RunnerScript.new()) as RunnerScript
	runner.fixed_frames = true
	check_equal(runner.floor_seconds(0.4), 1.0 / 60.0, "a frame's game time on the fixed clock")
	runner.fixed_frames = false
	check_equal(runner.floor_seconds(0.4), 0.4, "the real time without it")


func test_the_runner_burns_the_oil_of_its_row_alone() -> void:
	var events := EventBus.new()
	events.floor_touched.connect(_on_touched)
	for burns: bool in [true, false]:
		_touched.clear()
		var runner: RunnerScript = own(RunnerScript.new()) as RunnerScript
		runner.fixed_frames = true
		runner.rows = [{RunnerScript.OIL_FIRE: burns}] as Array[Dictionary]
		runner.scenarios = [0] as Array[int]
		runner._current = 0
		runner._floor = FloorWorkScript.new()
		runner.work_floor(events, 0.4)
		check_equal(_of(&"oil"), 1 if burns else 0, "poured in its first frame" if burns else "no oil in another row")

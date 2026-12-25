extends "res://tests/support/suite.gd"
## The room grid's layers' writers in the native module (open-world OW10c, the relay: `BodyKernel`'s
## `relay_marks`, `relay_rect`, `relay_rects`, `relay_middles`, `relay_drop`, native/src/grid_relay.cpp)
## lay the bytes of their GDScript twins (`RoomGrid._marks_box`, `gd_lay_one`, `gd_middle_runs`,
## `_drop_marks`' window), byte for byte: two grids are told the same long seeded run of layings (walls
## built and the void's, mouths, cuts, holes, the dark outside, the unlaid built, doors shut and
## opened, solid shots' stones, relay windows opened and closed over random cells, whole and edge on), one
## by the native writers, one by the GDScript, and every layer is compared after each laying: the marks
## and counts, the void, the shut mouths' cells in their order, the holes, the walking and ground grids
## and the flags (`has_walls`, `has_mouths`, `has_holes`).
## The real game's layings are compared too (tests/gameplay/flow/test_relay_window.gd: each windowed
## laying, native, against the whole grid laid by the GDScript).
##
## Without the native module the GDScript is still run (SPELLMERGE_NATIVE=required fails instead).

const RelayWindow := preload("res://tests/gameplay/flow/test_relay_window.gd")
const CELL: float = RoomGrid.WALL_CELL
const SEEDS: Array[int] = [1, 7, 23, 51, 99, 314]
## Layings a seed's run tells both grids.
const STEPS: int = 1500


func after_each() -> void:
	RoomGrid.use_native_relay(true)
	super.after_each()


## Whether the relay runs in the native kernel (a failure when the module is required but not loaded).
func _native() -> bool:
	if not RoomGrid.native_relay_on() and OS.get_environment("SPELLMERGE_NATIVE") == "required":
		check(false, "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	return RoomGrid.native_relay_on()


## Every layer `RelayWindow.layers` compares, the shut mouths' cells in their own order (a dictionary
## keeps its order), and the flags the writers raise.
static func _layers(grid: RoomGrid) -> Dictionary:
	var out: Dictionary = RelayWindow.layers(grid)
	out["shut order"] = (grid.get(&"_shut_cells") as Dictionary).keys()
	out["has walls"] = grid.has_walls()
	out["has mouths"] = grid.has_mouths()
	return out


## A random world rectangle of `rng` over `area`: whole cells or not, now and then reaching past the
## grid or of no size.
static func _rect(rng: RandomNumberGenerator, area: Rect2) -> Rect2:
	var at := Vector2(rng.randf_range(area.position.x - 48.0, area.end.x), rng.randf_range(area.position.y - 48.0, area.end.y))
	var size := Vector2(rng.randf_range(-4.0, 200.0), rng.randf_range(-4.0, 160.0))
	if rng.randi_range(0, 2) == 0:
		at = (at / CELL).floor() * CELL
		size = (size / CELL).ceil() * CELL
	return Rect2(at, size)


static func _rects(rng: RandomNumberGenerator, area: Rect2, most: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for n in rng.randi_range(0, most):
		out.append(_rect(rng, area))
	return out


## One laying of `rng` told `grid` (the same numbers drawn for both grids: `rng` seeded the same).
static func _lay(grid: RoomGrid, rng: RandomNumberGenerator, area: Rect2) -> String:
	var kind: int = rng.randi_range(0, 13)
	match kind:
		0:
			grid.add_wall(_rect(rng, area), rng.randi_range(0, 1) == 0)
		1:
			grid.add_mouth(_rect(rng, area))
		2:
			grid.cut(_rect(rng, area))
		3, 4:
			# Holes twice as often (4 was still water's, removed by the owner, 2026-12-11).
			grid.add_hole(_rect(rng, area))
		5:
			grid.lay_rects(rng.randi_range(RoomGrid.LAY_WALL, RoomGrid.LAY_HOLE), _rects(rng, area, 8), Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-40.0, 40.0)))
		6:
			grid.wall_outside(_rects(rng, area, 5))
		7:
			grid.build_unlaid(_rects(rng, area, 4), _rects(rng, area, 4))
		8:
			grid.shut_mouth(_rect(rng, area), rng.randi_range(0, 1) == 0)
		9:
			var cells := PackedInt32Array()
			for n in rng.randi_range(1, 12):
				cells.append(rng.randi_range(-4, grid.get(&"_wall_cells").size() + 4))
			grid.relay_solid(cells)
		10:
			if grid.relay_open():
				grid.close_relay()
			else:
				grid.open_relay(_rects(rng, area, 4))
		11:
			grid.lay_solid(area.position + Vector2(rng.randf_range(0.0, area.size.x), rng.randf_range(0.0, area.size.y)), area.position + Vector2(rng.randf_range(0.0, area.size.x), rng.randf_range(0.0, area.size.y)), rng.randf_range(2.0, 20.0), PackedInt32Array())
		12:
			grid.settle_holes()
		13:
			if rng.randi_range(0, 3) == 0:
				grid.clear_layers()
			else:
				# A window over most of the grid: the whole grid, as one box of whole rows.
				grid.close_relay()
				grid.open_relay([area.grow(8.0)] as Array[Rect2])
	return "laying %d" % kind


func test_the_native_writers_lay_the_bytes_of_the_gdscript() -> void:
	if not _native():
		return
	for seed_value: int in SEEDS:
		# A grid of odd size and origin (rows not a multiple of eight; a box's end mid-run).
		var area := Rect2(-37.0 - seed_value, 21.0, 8.0 * (60 + seed_value % 13), 8.0 * (37 + seed_value % 7))
		var native := RoomGrid.new()
		var script := RoomGrid.new()
		for grid: RoomGrid in [native, script]:
			grid.size_to(area)
		var rng_native := RandomNumberGenerator.new()
		var rng_script := RandomNumberGenerator.new()
		rng_native.seed = seed_value
		rng_script.seed = seed_value
		var wrong := PackedStringArray()
		var shut_seen: bool = false
		var holes_seen: bool = false
		var mouths_seen: bool = false
		var windows_seen: int = 0
		for step in STEPS:
			RoomGrid.use_native_relay(true)
			var told: String = _lay(native, rng_native, area)
			RoomGrid.use_native_relay(false)
			_lay(script, rng_script, area)
			RoomGrid.use_native_relay(true)
			shut_seen = shut_seen or not (native.get(&"_shut_cells") as Dictionary).is_empty()
			holes_seen = holes_seen or native.has_holes()
			mouths_seen = mouths_seen or native.has_mouths()
			windows_seen += 1 if native.relay_open() else 0
			var found: PackedStringArray = RelayWindow.differences(_layers(native), _layers(script))
			if not found.is_empty():
				wrong = found
				wrong.insert(0, "step %d, %s" % [step, told])
				break
		check_equal(wrong, PackedStringArray(), "seed %d: every laying lays the same bytes, native and GDScript" % seed_value)
		check(shut_seen and holes_seen and mouths_seen and windows_seen > STEPS / 10, "seed %d: the run lays shut mouths, holes and mouths, much of it through a window (%d)" % [seed_value, windows_seen])


## Each writer refuses (-1) a grid whose arrays do not fit its size, or a layer that is none, writing
## nothing (the grid then runs its GDScript: `_lay_one`).
func test_a_grid_that_does_not_fit_is_refused_and_laid_by_the_gdscript() -> void:
	if not _native():
		return
	var kernel: Object = RoomGrid._relay_kernel
	var grid := RoomGrid.new()
	grid.size_to(Rect2(0.0, 0.0, 160.0, 160.0))
	grid.set(&"_wall_w", 30)
	check_equal(kernel.call(&"relay_rect", grid, RoomGrid.LAY_WALL, Rect2(0.0, 0.0, 32.0, 32.0)), -1, "a wall is refused")
	check_equal(kernel.call(&"relay_marks", grid, 0, 0, 4, 4, RoomGrid.ROOM_CELL, 0, 0, 0), -1, "marks are refused")
	check_equal(kernel.call(&"relay_middles", grid, [] as Array[Rect2], [] as Array[Rect2], 0, RoomGrid.ROOM_CELL), -1, "the runs are refused")
	check_equal(kernel.call(&"relay_drop", grid), -1, "the window's drop is refused")
	check_equal(kernel.call(&"relay_rect", grid, 9, Rect2(0.0, 0.0, 32.0, 32.0)), -1, "a layer that is none is refused")
	check_equal((grid.get(&"_wall_cells") as PackedByteArray).count(0), 400, "nothing was written")
	# A window or a box reaching past the grid (its writes are raw in the kernel): refused.
	grid.set(&"_wall_w", 20)
	check_equal(kernel.call(&"relay_marks", grid, 0, 0, 21, 4, RoomGrid.ROOM_CELL, 0, 0, 0), -1, "marks past the grid are refused")
	check_equal(kernel.call(&"relay_marks", grid, 0, 0, 20, 4, RoomGrid.ROOM_CELL, 0, 0, 0), 1, "marks inside it are laid")
	grid.set(&"_window", [Rect2i(18, 0, 4, 4)] as Array[Rect2i])
	check_equal(kernel.call(&"relay_drop", grid), -1, "a window past the grid is refused")
	check_equal(kernel.call(&"relay_rect", grid, RoomGrid.LAY_HOLE, Rect2(0.0, 0.0, 32.0, 32.0)), -1, "and every writer with it")
	grid.set(&"_window", [Rect2i()] as Array[Rect2i])
	check_equal(kernel.call(&"relay_drop", grid), 0, "an empty window is no box past it")


## The kernel holds the grid's numbers (`relay_configure`): one that differs is refused, and the writers
## with it.
func test_the_grid_s_numbers_are_the_kernel_s() -> void:
	if not _native():
		return
	var numbers := {"WALL_CELL": RoomGrid.WALL_CELL, "ROOM_CELL": RoomGrid.ROOM_CELL, "MOUTH_CELL": RoomGrid.MOUTH_CELL, "BUILT_CELL": RoomGrid.BUILT_CELL, "LAY_WALL": RoomGrid.LAY_WALL, "LAY_VOID": RoomGrid.LAY_VOID, "LAY_MOUTH": RoomGrid.LAY_MOUTH, "LAY_CUT": RoomGrid.LAY_CUT, "LAY_HOLE": RoomGrid.LAY_HOLE, "LAID_WALLS": RoomGrid.LAID_WALLS, "LAID_MOUTHS": RoomGrid.LAID_MOUTHS, "LAID_HOLES": RoomGrid.LAID_HOLES}
	var kernel: Object = RoomGrid._native_relay()
	check(kernel.call(&"relay_configure", numbers), "the grid's numbers are the kernel's")
	for key: String in numbers:
		var other: Dictionary = numbers.duplicate()
		other[key] = 99
		check(not kernel.call(&"relay_configure", other), "a %s not the kernel's is refused" % key)
	var grid := RoomGrid.new()
	grid.size_to(Rect2(0.0, 0.0, 160.0, 160.0))
	check_equal(kernel.call(&"relay_rect", grid, RoomGrid.LAY_WALL, Rect2(0.0, 0.0, 32.0, 32.0)), -1, "and the writers refuse")
	check(kernel.call(&"relay_configure", numbers), "and taken again")

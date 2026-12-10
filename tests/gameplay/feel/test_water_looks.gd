extends "res://tests/support/suite.gd"
## Still water's look (open-world OW5, gameplay/feel/water_looks.gd): it draws the grid's water cells
## as laid, each in the look the grid's ice gives it (through the grid's view, attached or detached),
## and an arc along the water in stepped frames that then fades and goes.
const WaterLooksScript := preload("res://gameplay/feel/water_looks.gd")
const EventsScript := preload("res://core/events/events.gd")


func _grid() -> RoomGrid:
	var grid := RoomGrid.new()
	grid.size_to(Rect2(0.0, 0.0, 160.0, 96.0))
	grid.add_water(Rect2(32.0, 16.0, 32.0, 24.0))
	return grid


func test_it_draws_the_laid_water_and_follows_a_new_laying() -> void:
	var looks: WaterLooksScript = own(WaterLooksScript.new()) as WaterLooksScript
	var grid: RoomGrid = _grid()
	looks.step(0.016, grid)
	check_equal(looks.cells(), 12, "the pool's 4 x 3 cells")
	check(looks.visible, "shown while there is water")
	grid.clear_walls()
	looks.step(0.016, grid)
	check_equal(looks.cells(), 0, "the water gone with the room")
	check(not looks.visible, "and nothing drawn")


func test_a_detached_view_shows_the_ice_as_its_last_copy_held_it() -> void:
	var grid: RoomGrid = _grid()
	var cell: int = grid.cell_of(Vector2(40.0, 20.0))
	grid.detach_view()
	grid.freeze(Vector2(40.0, 20.0), 0.0)
	for _i in 30:
		grid.step_ice(1.0 / 60.0)
	check_equal(grid.view.water_look(cell), RoomWater.LOOK_WATER, "the copy not handed yet: water")
	grid.hand_view()
	check_equal(grid.view.water_look(cell), RoomWater.LOOK_ICE, "handed: ice")
	grid.view.attach(grid)


func test_an_arc_is_revealed_in_steps_then_fades_and_goes() -> void:
	var looks: WaterLooksScript = own(WaterLooksScript.new()) as WaterLooksScript
	var events: EventsScript = own(EventsScript.new()) as EventsScript
	looks.bind(events)
	events.water_arced.emit(0, PackedVector2Array([Vector2(36.0, 20.0), Vector2(44.0, 20.0)]))
	check_equal(looks.arcs(), 1, "the arc is heard")
	check_equal(WaterLooksScript.arc_frame(0.0), 0, "its first frame at once")
	check_equal(WaterLooksScript.arc_frame(1.0 / WaterLooksScript.ARC_FPS), 1, "a frame a step")
	var seconds: float = float(WaterLooksScript.ARC_FRAMES + WaterLooksScript.FADE_FRAMES) / WaterLooksScript.ARC_FPS + 0.01
	looks.step(seconds, null)
	check_equal(looks.arcs(), 0, "gone once faded")


func test_a_new_laying_of_as_many_cells_elsewhere_is_drawn_anew() -> void:
	var looks: WaterLooksScript = own(WaterLooksScript.new()) as WaterLooksScript
	var grid: RoomGrid = _grid()
	looks.step(0.016, grid)
	var first: int = grid.water.layings()
	grid.clear_walls()
	grid.add_water(Rect2(96.0, 48.0, 32.0, 24.0))
	check(grid.water.layings() != first, "the layer moved on")
	looks.step(0.016, grid)
	check_equal(looks.cells(), 12, "the same count, laid again")
	check(looks._cells.has(grid.cell_of(Vector2(100.0, 52.0))), "at the new place")

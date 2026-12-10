extends "res://tests/support/suite.gd"
## The room grid's still water (open-world OW5, `RoomWater`, `RoomGrid.add_water`): a walk stops at
## its edge, shots and sight fly over it; frost freezes it from the touch outward in stepped frames to
## ice that is walked on and melts back in frames; lightning floods along the joined water and ice;
## the ice is state through a snapshot, the water the room's layer.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

const DT: float = 1.0 / 60.0
const ROOM: Rect2 = Rect2(0.0, 0.0, 320.0, 200.0)
## A pool across the middle of the room, 32 px wide: x 144 to 176, every row.
const POOL: Rect2 = Rect2(144.0, 0.0, 32.0, 200.0)


func _manager() -> ManagerScript:
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	mgr.set_bounds(ROOM)
	mgr.grid().add_water(POOL)
	return mgr


## Step the grid's ice `seconds` on.
func _melt(grid: RoomGrid, seconds: float) -> void:
	for _i in roundi(seconds / DT):
		grid.step_ice(DT)


func test_a_walk_stops_at_the_water_and_shots_fly_over_it() -> void:
	var mgr: ManagerScript = _manager()
	var grid: RoomGrid = mgr.grid()
	check(grid.has_water() and grid.is_water(Vector2(160.0, 100.0)) and grid.is_open_water(Vector2(160.0, 100.0)), "the pool is open water")
	var walked: Vector2 = grid.slide_body(Vector2(120.0, 100.0), Vector2(60.0, 0.0), 6.0)
	check(walked.x <= 144.0 - 6.0 + 0.01, "a walk stops at the water's edge: %s" % walked)
	var dashed: Vector2 = grid.slide_body(Vector2(120.0, 100.0), Vector2(60.0, 0.0), 6.0, true)
	check(dashed.x <= 144.0 - 6.0 + 0.01, "a dash (crossing holes) stops there too: %s" % dashed)
	check(grid.fly_body(Vector2(120.0, 100.0), Vector2(60.0, 0.0), 6.0) == Vector2(180.0, 100.0), "a body in the air crosses it")
	check(grid.line_clear(Vector2(120.0, 100.0), Vector2(200.0, 100.0)) and grid.sight_clear(Vector2(120.0, 100.0), Vector2(200.0, 100.0)), "shots and sight fly over it")
	check(not grid.walk_clear(Vector2(120.0, 100.0), Vector2(200.0, 100.0)) and not grid.ground_clear(Vector2(120.0, 100.0), Vector2(200.0, 100.0)), "an AI's walk checks go round it")
	check(grid.walk_blocked(19, 12) and not grid.walk_blocked(16, 12), "way-finding reads water as blocked")
	check(grid.circle_blocked(Vector2(160.0, 100.0), 6.0), "nothing stands on it")
	var dry: Vector2 = grid.nearest_ground(Vector2(150.0, 100.0), 6.0)
	check(not grid.is_water(dry) and not grid.circle_blocked(dry, 6.0, true), "the nearest ground is dry: %s" % dry)


func test_frost_freezes_from_the_touch_outward_in_frames_and_the_ice_melts_in_frames() -> void:
	var grid: RoomGrid = _manager().grid()
	var reached: int = grid.freeze(Vector2(160.0, 100.0), 24.0)
	check(reached > 0, "the frost reaches water cells: %d" % reached)
	var middle: int = grid.cell_of(Vector2(160.0, 100.0))
	var edge: int = grid.cell_of(Vector2(160.0, 116.0))
	check_equal(grid.water.look_of(middle), RoomWater.LOOK_FREEZING, "the touch's own cell shows its first frame at once")
	var looks: Array[int] = []
	var edge_first_frame: float = -1.0
	var time: float = 0.0
	while time < 1.0:
		grid.step_ice(DT)
		time += DT
		var look: int = grid.water.look_of(middle)
		if looks.is_empty() or looks[-1] != look:
			looks.append(look)
		if edge_first_frame < 0.0 and grid.water.look_of(edge) != RoomWater.LOOK_WATER:
			edge_first_frame = time
	check_equal(looks, [RoomWater.LOOK_FREEZING, RoomWater.LOOK_FREEZING + 1, RoomWater.LOOK_FREEZING + 2, RoomWater.LOOK_ICE] as Array[int], "the middle freezes in 3 stepped frames to ice")
	check(edge_first_frame > RoomWater.RING_SECONDS, "a cell further out begins later: %s s" % edge_first_frame)
	check(grid.water.is_ice(middle) and not grid.is_open_water(Vector2(160.0, 100.0)), "the middle is ice")
	var walked: Vector2 = grid.slide_body(Vector2(160.0, 92.0), Vector2(0.0, 16.0), 4.0)
	check_equal(walked, Vector2(160.0, 108.0), "a walk crosses the ice")
	check(not grid.walk_blocked(middle % 40, middle / 40), "way-finding reads ice as walkable")
	_melt(grid, RoomWater.ICE_SECONDS - RoomWater.MELT_SECONDS - 1.6)
	check_equal(grid.water.look_of(middle), RoomWater.LOOK_ICE, "still ice before its melt")
	var melt_looks: Array[int] = []
	for _i in roundi(3.0 / DT):
		grid.step_ice(DT)
		var look: int = grid.water.look_of(middle)
		if melt_looks.is_empty() or melt_looks[-1] != look:
			melt_looks.append(look)
	check_equal(melt_looks, [RoomWater.LOOK_ICE, RoomWater.LOOK_MELTING, RoomWater.LOOK_MELTING + 1, RoomWater.LOOK_MELTING + 2, RoomWater.LOOK_WATER] as Array[int], "it melts in 3 stepped frames to water")
	check(grid.is_open_water(Vector2(160.0, 100.0)) and grid.circle_blocked(Vector2(160.0, 100.0), 4.0), "open water again: a wall's foot to a walk")


func test_frost_renews_ice_and_ice_counts_in_a_sleeping_place_too() -> void:
	var grid: RoomGrid = _manager().grid()
	grid.freeze(Vector2(160.0, 100.0), 0.0)
	var cell: int = grid.cell_of(Vector2(160.0, 100.0))
	_melt(grid, 10.0)
	grid.freeze(Vector2(160.0, 100.0), 0.0)
	check_equal(grid.water.ice_age[grid.water.ice_index(cell)], 0.0, "a touch on ice renews it to its first moment of ice")
	grid.add_place(ROOM)
	grid.set_awake(0, false)
	var age: float = grid.water.ice_age[grid.water.ice_index(cell)]
	_melt(grid, 1.0)
	check(grid.water.ice_age[grid.water.ice_index(cell)] > age, "ice on a sleeping place counts (a gate's band lies on a sleeping bridge)")


func test_lightning_floods_the_joined_water_and_ice_only() -> void:
	var mgr: ManagerScript = _manager()
	var grid: RoomGrid = mgr.grid()
	# A second pool, apart from the first.
	grid.add_water(Rect2(240.0, 40.0, 16.0, 16.0))
	grid.freeze(Vector2(160.0, 100.0), 16.0)
	_melt(grid, 1.0)
	var cells: PackedInt32Array = grid.water_flood(Vector2(150.0, 10.0), 0.0, PackedInt32Array())
	check_equal(cells.size(), 4 * 25, "the whole first pool, ice too: %d cells" % cells.size())
	check_equal(cells[0], grid.cell_of(Vector2(150.0, 10.0)), "from the touch outward")
	check(not cells.has(grid.cell_of(Vector2(244.0, 44.0))), "not the pool apart")
	check(grid.water_flood(Vector2(100.0, 100.0), 4.0, PackedInt32Array()).is_empty(), "a touch on dry ground runs nowhere")
	check_equal(grid.water_flood(Vector2(150.0, 10.0), 0.0, PackedInt32Array()), cells, "the same order every time")


func test_the_ice_is_state_and_the_water_is_the_rooms_layer() -> void:
	var mgr: ManagerScript = _manager()
	var grid: RoomGrid = mgr.grid()
	check(StateWalk.listed(RoomWater, "DERIVED").has("_cells"), "the water's layer is DERIVED")
	check(not StateWalk.listed(RoomWater, "DERIVED").has("ice_cells"), "the ice is state")
	grid.freeze(Vector2(160.0, 100.0), 16.0)
	_melt(grid, 1.0)
	var ice: PackedInt32Array = grid.water.ice_cells.duplicate()
	var snapshot := Snapshot.take({"projectiles": mgr})
	_melt(grid, RoomWater.ICE_SECONDS)
	check(grid.water.ice_cells.is_empty(), "melted after the snapshot")
	check_equal(snapshot.restore({"projectiles": mgr}), PackedStringArray(), "restored without problems")
	check_equal(grid.water.ice_cells, ice, "the ice is back")
	check(not grid.is_open_water(Vector2(160.0, 100.0)) and grid.is_open_water(Vector2(160.0, 20.0)), "the ground grid follows it: ice walked on, water not")
	check_equal(grid.slide_body(Vector2(160.0, 92.0), Vector2(0.0, 16.0), 4.0), Vector2(160.0, 108.0), "a walk crosses the restored ice")
	grid.clear_ice()
	check(grid.is_open_water(Vector2(160.0, 100.0)), "a new world's ice is cleared")
	grid.clear_walls()
	check(not grid.has_water() and not grid.circle_blocked(Vector2(160.0, 100.0), 4.0), "the walls cleared take the water with them")


func test_another_grid_size_drops_the_ice_and_the_same_size_keeps_it() -> void:
	var mgr: ManagerScript = _manager()
	var grid: RoomGrid = mgr.grid()
	grid.freeze(Vector2(160.0, 100.0), 8.0)
	grid.size_to(ROOM)
	check(not grid.water.ice_cells.is_empty(), "sized again the same (a restore): the ice kept")
	grid.size_to(Rect2(0.0, 0.0, 400.0, 200.0))
	check(grid.water.ice_cells.is_empty(), "another grid: its ice is not this one's")

extends "res://tests/support/suite.gd"
## A bridge's mouth in the room grid (connected biomes CB2, docs/milestones/connected-biomes.md,
## "Cells"; `RoomGrid.MOUTH_CELL`): shots stop at it, on the GDScript's hit pass and the native
## kernel's alike, so an AI's line of fire is not clear through it; sight sees through it; a wizard's walk goes through it and any other body's stops
## there, by who drives the body, never its team; what stands or runs up stops at it; a cut opens a
## room's lip and the dark between pieces is a wall. Real actors for the walks (the actor fixture).
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const DT: float = 1.0 / 60.0
const ROOM: Rect2 = Rect2(0.0, 0.0, 320.0, 200.0)
## The mouth: one cell deep, across the whole room, at x 160 to 168.
const MOUTH: Rect2 = Rect2(160.0, 0.0, 8.0, 200.0)


func _manager() -> ManagerScript:
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	mgr.set_bounds(ROOM)
	mgr.grid().add_mouth(MOUTH)
	return mgr


func test_a_mouth_is_its_own_mark_and_stays_apart_from_the_stones_count() -> void:
	var mgr: ManagerScript = _manager()
	var grid: RoomGrid = mgr.grid()
	check(grid.has_mouths() and grid.has_walls(), "a mouth lies in the wall grid")
	check(grid.is_mouth(Vector2(164.0, 100.0)) and not grid.is_mouth(Vector2(150.0, 100.0)), "on its cells only")
	check_equal(grid.cell_at(Vector2(164.0, 100.0)), RoomGrid.MOUTH_CELL, "its mark alone")
	check_equal(RoomGrid.SOLID_MOST & RoomGrid.MOUTH_CELL, 0, "the stones' count never reaches the mouth's bit")
	check_equal(RoomGrid.SOLID_MOST & RoomGrid.ROOM_CELL, 0, "nor a wall's")
	# A Wall card's stones piled on a mouth cell: counted up to SOLID_MOST, the mouth kept.
	var cells := PackedInt32Array()
	for i in RoomGrid.SOLID_MOST + 5:
		cells = grid.lay_solid(Vector2(164.0, 100.0), Vector2(164.0, 100.0), 2.0, cells)
	check_equal(grid.cell_at(Vector2(164.0, 100.0)), RoomGrid.MOUTH_CELL | RoomGrid.SOLID_MOST, "the count stops below the mark")
	grid.rebuild_derived()
	check_equal(grid.cell_at(Vector2(164.0, 100.0)), RoomGrid.MOUTH_CELL, "a rebuild takes the stones out and keeps the mouth")


func test_a_shot_stops_at_a_mouth_on_either_side() -> void:
	for native: bool in [false, true]:
		var mgr: ManagerScript = _manager()
		mgr.native = native
		var shot: int = mgr.spawn(0, Vector2(50.0, 100.0), Vector2(240.0, 0.0), 3.0)
		var below: int = mgr.spawn(0, Vector2(200.0, 100.0), Vector2(240.0, 0.0), 3.0)
		for _i in 30:
			mgr.step(DT)
		check(not mgr.is_alive(shot), "native %s: a shot that reaches a mouth ends there" % native)
		check(mgr.is_alive(below), "native %s: a shot past it flies on" % native)
		check_equal(mgr.wall_hits, 1, "native %s: as at a wall" % native)


func test_sight_sees_through_a_mouth_and_a_line_of_fire_does_not() -> void:
	var mgr: ManagerScript = _manager()
	var grid: RoomGrid = mgr.grid()
	check(grid.wall_hit(Vector2(100.0, 100.0), Vector2(250.0, 100.0)) >= 0.0, "a shot's way meets the mouth")
	check(not grid.line_clear(Vector2(100.0, 100.0), Vector2(250.0, 100.0)), "so an AI's line of fire is not clear through it")
	check(grid.sight_clear(Vector2(100.0, 100.0), Vector2(250.0, 100.0)), "sight goes through it")
	grid.add_wall(Rect2(200.0, 80.0, 8.0, 40.0))
	check(not grid.sight_clear(Vector2(100.0, 100.0), Vector2(250.0, 100.0)), "a wall beyond it still blocks sight")
	check(grid.sight_clear(Vector2(100.0, 40.0), Vector2(250.0, 40.0)), "past the wall it sees on")
	var plain: RoomGrid = RoomGrid.new()
	plain.size_to(ROOM)
	plain.add_wall(Rect2(200.0, 80.0, 8.0, 40.0))
	check_equal(plain.sight_clear(Vector2(100.0, 100.0), Vector2(250.0, 100.0)), plain.line_clear(Vector2(100.0, 100.0), Vector2(250.0, 100.0)), "with no mouths sight is the line of fire")


func test_what_stands_or_runs_up_stops_at_a_mouth() -> void:
	var grid: RoomGrid = _manager().grid()
	check(grid.circle_blocked(Vector2(164.0, 100.0), 4.0), "nothing stands on a mouth")
	check(not grid.circle_blocked(Vector2(140.0, 100.0), 4.0), "beside it, it does")
	check(absf(grid.clear_run(Vector2(100.0, 100.0), Vector2.RIGHT, 200.0) - 60.0) < 0.01, "a run-up stops at it")


func test_a_slide_goes_through_a_mouth_only_past_mouths() -> void:
	for native: bool in [false, true]:
		WallSlide.use_native(native)
		var grid: RoomGrid = _manager().grid()
		check_equal(grid.slide_body(Vector2(100.0, 100.0), Vector2(100.0, 0.0), 6.0), Vector2(154.0, 100.0), "native %s: a body that minds it stops at it" % WallSlide.native_on())
		check_equal(grid.slide_body(Vector2(100.0, 100.0), Vector2(100.0, 0.0), 6.0, false, true), Vector2(200.0, 100.0), "native %s: a wizard's walk goes through" % WallSlide.native_on())
		check_equal(grid.slide_body(Vector2(100.0, 100.0), Vector2(100.0, 0.0), 6.0, true, false), Vector2(154.0, 100.0), "native %s: a crossing move of a free body stops too" % WallSlide.native_on())
	WallSlide.use_native(true)


func test_a_cut_opens_a_lip_and_the_dark_between_pieces_is_a_wall() -> void:
	var mgr: ManagerScript = _manager()
	var grid: RoomGrid = mgr.grid()
	grid.add_wall(Rect2(40.0, 0.0, 16.0, 200.0))
	grid.add_hole(Rect2(80.0, 0.0, 16.0, 200.0))
	grid.cut(Rect2(32.0, 64.0, 144.0, 64.0))
	check(grid.line_clear(Vector2(30.0, 96.0), Vector2(150.0, 96.0)), "the wall is cut through")
	check(not grid.is_hole(Vector2(88.0, 96.0)) and grid.is_hole(Vector2(88.0, 20.0)), "the hole only where it was cut")
	check(not grid.is_mouth(Vector2(164.0, 96.0)) and grid.is_mouth(Vector2(164.0, 20.0)), "and the mouth")
	check(not grid.line_clear(Vector2(30.0, 20.0), Vector2(70.0, 20.0)), "the wall beside the cut stands")
	grid.wall_outside([Rect2(0.0, 0.0, 200.0, 200.0)] as Array[Rect2])
	check(not grid.line_clear(Vector2(150.0, 96.0), Vector2(250.0, 96.0)), "the dark past the pieces is a wall")
	check_equal(grid.cell_at(Vector2(250.0, 96.0)), RoomGrid.ROOM_CELL, "a room wall's mark")


## By who drives the body (decision "Who passes a mouth"): a seat's controller walks through, a free
## body's (no seat) stops, whatever its team.
func test_a_wizard_crosses_a_mouth_and_a_free_enemy_does_not() -> void:
	var world := Fixture.new(root)
	world.projectiles.set_bounds(ROOM)
	world.projectiles.grid().add_mouth(MOUTH)
	var wizard_mind := Fixture.Scripted.new()
	wizard_mind.team = ActorsScript.TEAM_WIZARDS
	wizard_mind.seat = 0
	var wizard: Actor = world.actor(Vector2(100.0, 60.0), [&"mover"], wizard_mind)
	var enemy_mind := Fixture.Scripted.new()
	enemy_mind.team = ActorsScript.TEAM_WIZARDS
	var free: Actor = world.actor(Vector2(100.0, 140.0), [&"mover"], enemy_mind)
	check(wizard.passes_mouths() and not free.passes_mouths(), "the seat's body passes, the free one does not")
	wizard_mind.move = Vector2.RIGHT
	enemy_mind.move = Vector2.RIGHT
	for _i in 40:
		for body: Actor in [wizard, free]:
			body.tick_step(Fixture.STEP)
	check(wizard.global_position.x > MOUTH.end.x + 20.0, "the wizard walked through the mouth: %s" % wizard.global_position)
	check(absf(free.global_position.x - (MOUTH.position.x - free.wall_radius())) < 0.01, "the free body stopped at it, its team a wizard's: %s" % free.global_position)
	world.free_all()


func test_a_shut_mouth_is_a_wall_to_everything_and_opens_again() -> void:
	# A gather door (connected biomes CB7): shut, a wall to a wizard's walk, a teleport and sight;
	# open, a mouth again. Only mouth cells change.
	for native: bool in [false, true]:
		WallSlide.use_native(native)
		var grid: RoomGrid = _manager().grid()
		grid.shut_mouth(Rect2(0.0, 0.0, 320.0, 200.0), true)
		check(grid.is_shut_mouth(Vector2(164.0, 100.0)), "native %s: shut" % native)
		check_equal(grid.cell_at(Vector2(150.0, 100.0)), 0, "native %s: a cell that is no mouth is left open" % native)
		check_equal(grid.slide_body(Vector2(100.0, 100.0), Vector2(100.0, 0.0), 6.0, false, true), Vector2(154.0, 100.0), "native %s: a wizard's walk stops at a shut mouth" % native)
		check_equal(grid.clip_past_mouths(Vector2(100.0, 100.0), Vector2(250.0, 100.0)).x, 160.0, "native %s: a teleport stops at it" % native)
		check(not grid.sight_clear(Vector2(100.0, 100.0), Vector2(250.0, 100.0)), "native %s: sight too" % native)
		grid.shut_mouth(Rect2(0.0, 0.0, 320.0, 200.0), false)
		check_equal(grid.cell_at(Vector2(164.0, 100.0)), RoomGrid.MOUTH_CELL, "native %s: open, a mouth again" % native)
		check_equal(grid.slide_body(Vector2(100.0, 100.0), Vector2(100.0, 0.0), 6.0, false, true), Vector2(200.0, 100.0), "native %s: a wizard walks through again" % native)
	WallSlide.use_native(true)


## The readers of a whole world's walls read eight cells at once (a run's start, 2026-12-27): the mouths of a
## rectangle and the walls' image are what each cell answers by itself, also at odd widths and past the edge.
func test_the_whole_grid_readers_say_what_each_cell_says() -> void:
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	# 43 by 29 cells: no row a whole number of eights.
	mgr.set_bounds(Rect2(-40.0, 24.0, 344.0, 232.0))
	var grid: RoomGrid = mgr.grid()
	mgr.set_walls([Rect2(0.0, 24.0, 200.0, 40.0), Rect2(120.0, 120.0, 8.0, 8.0), Rect2(200.0, 200.0, 104.0, 56.0)] as Array[Rect2])
	mgr.set_holes([Rect2(40.0, 80.0, 24.0, 56.0), Rect2(192.0, 192.0, 24.0, 24.0)] as Array[Rect2])
	grid.add_mouth(Rect2(72.0, 80.0, 8.0, 64.0))
	grid.add_mouth(Rect2(-40.0, 160.0, 96.0, 8.0))
	grid.add_mouth(Rect2(288.0, 80.0, 16.0, 24.0))
	for holes in [false, true]:
		var image: Image = grid.wall_image(holes)
		var differs: int = 0
		for cell in image.get_width() * image.get_height():
			var at: Vector2 = grid.cell_middle(cell)
			var masked: bool = (grid.cell_at(at) & RoomGrid.ROOM_CELL) != 0 or (holes and grid._hole_cells[cell] != 0)
			if (image.get_data()[cell] == 255) != masked or (image.get_data()[cell] != 0) != masked:
				differs += 1
		check_equal(differs, 0, "the walls' image, holes %s: each cell as the grid has it" % holes)
	for rect: Rect2 in [grid.bounds(), Rect2(64.0, 72.0, 136.0, 100.0), Rect2(-80.0, 0.0, 240.0, 400.0), Rect2(240.0, 60.0, 200.0, 60.0)]:
		var w: int = ceili(rect.size.x / RoomGrid.WALL_CELL)
		var h: int = ceili(rect.size.y / RoomGrid.WALL_CELL)
		var mask: PackedByteArray = grid.mouth_mask(rect, w, h)
		var wrong: int = 0
		var mouths: int = 0
		for y in h:
			for x in w:
				var is_one: bool = grid.is_mouth(rect.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * RoomGrid.WALL_CELL)
				mouths += 1 if is_one else 0
				if is_one != (mask[y * w + x] != 0):
					wrong += 1
		check(mouths > 0, "%s has mouths" % rect)
		check_equal(wrong, 0, "the mouths in %s: each cell as `is_mouth` says" % rect)

extends "res://tests/support/suite.gd"
## The dark and dim over the rooms (gameplay/feel/unseen_dark.gd) read by the places near the views
## (gameplay/feel/near_places.gd; the owner, 2026-12-13: far views throttled): a near room's dim lifts
## at the dark's FPS, a far one's a stage on its turn alone (once in NearPlaces.EVERY frames), and a
## far one that comes near steps on from the stage it stood at, never jumping (docs/STYLE.md,
## "Smooth"). On a grid laid by hand: one room in view, one far past it, both dim until entered.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")

## A view's box (a picture at the shipped size).
const VIEW := Rect2(0.0, 0.0, 640.0, 360.0)
const NEAR_PLACE := Rect2(0.0, 0.0, 320.0, 192.0)
const FAR_PLACE := Rect2(3008.0, 0.0, 320.0, 192.0)
## A frame of the dark's own clock: one stage of a near room.
const FRAME: float = 1.0 / UnseenDarkScript.FPS


func _grid() -> RoomGrid:
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 3400.0, 200.0))
	var grid: RoomGrid = mgr.grid()
	grid.add_place(NEAR_PLACE)
	grid.add_place(FAR_PLACE)
	return grid


func _boxes(box: Rect2) -> ViewBoxesScript:
	var seen := ViewBoxesScript.new()
	seen.set_one(box)
	return seen


## The dark over `grid`'s rooms read by `near`, laid (both rooms dim whole) and then both entered.
func _dark(grid: RoomGrid, near: NearPlacesScript) -> UnseenDarkScript:
	var dark: UnseenDarkScript = own(UnseenDarkScript.new()) as UnseenDarkScript
	root.add_child(dark)
	dark.near_places = near
	near.gather(grid, _boxes(VIEW))
	dark.step(0.0, grid)
	check_equal(dark.places(), 2, "a room in view and one far")
	check(dark.is_dim(0) and dark.is_dim(1), "both dim whole, nobody in them yet")
	dark._on_rooms_seen(PackedByteArray([UnseenDarkScript.ENTERED, UnseenDarkScript.ENTERED]), false)
	return dark


func test_a_near_room_lifts_at_the_darks_pace_and_a_far_one_on_its_turn() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	var dark: UnseenDarkScript = _dark(grid, near)
	var near_steps: Array[int] = []
	var far_moves: int = 0
	var last_far: int = dark.lift_of(1)
	for frame in NearPlacesScript.EVERY * 3:
		near.gather(grid, _boxes(VIEW))
		dark.step(FRAME, grid)
		near_steps.append(dark.lift_of(0))
		if dark.lift_of(1) != last_far:
			far_moves += 1
			check(near.due(1), "frame %d: the far room stepped on its turn alone" % frame)
			last_far = dark.lift_of(1)
	check_equal(near_steps.slice(0, 3), [1, 2, 3] as Array[int], "the near room a stage a frame of the dark's clock")
	check_equal(far_moves, 3, "the far room a stage once in EVERY frames")


func test_a_far_room_still_lifts_whole() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	var dark: UnseenDarkScript = _dark(grid, near)
	var frames: int = 0
	while dark.is_moving() and frames < 2000:
		near.gather(grid, _boxes(VIEW))
		dark.step(FRAME, grid)
		frames += 1
	check(not dark.is_moving(), "every room lit in time (%d frames)" % frames)
	check(not dark.is_dim(1) and dark.lift_of(1) == dark.lift_at(1), "the far room lit whole")


func test_a_far_room_coming_near_steps_on_from_where_it_stood() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	var dark: UnseenDarkScript = _dark(grid, near)
	# Far for a few turns: it lifts a little.
	for _frame in NearPlacesScript.EVERY * 2:
		near.gather(grid, _boxes(VIEW))
		dark.step(FRAME, grid)
	var stood: int = dark.lift_of(1)
	check(stood > 0 and stood < dark.lift_at(1), "partly lifted while far (%d of %d)" % [stood, dark.lift_at(1)])
	# The view comes to it: it steps on, a stage a frame, from where it stood.
	var steps: Array[int] = []
	for _frame in 3:
		near.gather(grid, _boxes(FAR_PLACE))
		check(near.is_near(1), "(near now)")
		dark.step(FRAME, grid)
		steps.append(dark.lift_of(1))
	check_equal(steps, [stood + 1, stood + 2, stood + 3] as Array[int], "no jump: a stage a frame from where it stood")


func test_with_no_near_places_every_room_steps_together() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	var dark: UnseenDarkScript = _dark(grid, near)
	dark.near_places = null
	dark.step(FRAME, grid)
	check_equal([dark.lift_of(0), dark.lift_of(1)], [1, 1], "both a stage on")


## The dark that looks at no place once every far place was found settled on its turn (the
## performance pass of 2026-12-14, `UnseenDark._quiet_turns`) stands as the one that looks every
## frame (`asks_every_frame`), stage for stage, frame after frame: both rooms entered and lifting, then
## settled a while, then shown unentered again (dim again), then entered again, the view going to the
## far room and back meanwhile. And once settled it looks at nothing.
func test_the_settled_dark_stands_as_looking_every_frame() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	var darks: Array[UnseenDarkScript] = [_dark(grid, near), _dark(grid, near)]
	darks[1].asks_every_frame = true
	var skipped: int = 0
	for frame in 400:
		if frame == 150 or frame == 300:
			for dark in darks:
				dark._on_rooms_seen(PackedByteArray([0, 0]), false)
		if frame == 200 or frame == 340:
			for dark in darks:
				dark._on_rooms_seen(PackedByteArray([UnseenDarkScript.ENTERED, UnseenDarkScript.ENTERED]), false)
		near.gather(grid, _boxes(FAR_PLACE if frame >= 250 and frame < 280 else VIEW))
		var stood: Array = []
		for dark in darks:
			dark.step(FRAME, grid)
			stood.append([dark.lift_of(0), dark.lift_of(1), dark.is_dim(0), dark.is_dim(1), dark.stage_of(0), dark.stage_of(1)])
		if stood[0] != stood[1]:
			check(false, "frame %d: settled %s, every frame %s" % [frame, stood[0], stood[1]])
			return
		if darks[0]._quiet_turns == (1 << NearPlacesScript.EVERY) - 1:
			skipped += 1
	check(skipped > 100, "settled frames look at nothing (%d of 400)" % skipped)

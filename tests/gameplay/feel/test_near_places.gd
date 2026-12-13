extends "res://tests/support/suite.gd"
## The places near the views (gameplay/feel/near_places.gd; the owner, 2026-12-13: "Yes, throttle
## them"): the per-place looks read a place near a view every frame, a far one only on its turn (once
## in EVERY frames), and a far place that comes near is read that frame and steps on from where it
## stood, never jumping (docs/STYLE.md, "Smooth"). Played on the bridge mouths' looks
## (gameplay/feel/mouth_looks.gd), on a grid laid by hand: one mouth in a place in view, one in a
## place far past it.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const MouthLooksScript := preload("res://gameplay/feel/mouth_looks.gd")

## A view's box (a picture at the shipped size).
const VIEW := Rect2(0.0, 0.0, 640.0, 360.0)
## The place in view and the one far past it (each with a mouth across its middle).
const NEAR_PLACE := Rect2(0.0, 0.0, 320.0, 200.0)
const FAR_PLACE := Rect2(3000.0, 0.0, 320.0, 200.0)
const NEAR_MOUTH := Rect2(160.0, 0.0, 8.0, 200.0)
const FAR_MOUTH := Rect2(3160.0, 0.0, 8.0, 200.0)
## A seal's last step (its bars down, its rune lit).
const SEALED: int = MouthLooksScript.SEAL_FRAMES + MouthLooksScript.RUNE_STAGES


func _grid() -> RoomGrid:
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 3400.0, 200.0))
	var grid: RoomGrid = mgr.grid()
	grid.add_place(NEAR_PLACE)
	grid.add_place(FAR_PLACE)
	grid.add_mouth(NEAR_MOUTH)
	grid.add_mouth(FAR_MOUTH)
	return grid


func _boxes(box: Rect2) -> ViewBoxesScript:
	var seen := ViewBoxesScript.new()
	seen.set_one(box)
	return seen


## The mouths' looks on `grid`, read by `near`, found and stood as they are.
func _looks(grid: RoomGrid, near: NearPlacesScript) -> MouthLooksScript:
	var looks: MouthLooksScript = own(MouthLooksScript.new()) as MouthLooksScript
	looks.near_places = near
	looks.laid(grid)
	check_equal(looks.mouths(), 2, "a mouth in each place")
	return looks


## The mouth in place `place`.
func _mouth_on(looks: MouthLooksScript, place: int) -> int:
	return looks.first_on(place)


func test_a_place_is_near_within_its_margin_of_a_view_and_far_past_it() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	near.gather(grid, _boxes(VIEW))
	check(near.is_near(0), "the place in the view is near")
	check(not near.is_near(1), "the place far past the margin is far")
	near.gather(grid, _boxes(Rect2(FAR_PLACE.position.x - NearPlacesScript.MARGIN - VIEW.size.x + 8.0, 0.0, VIEW.size.x, VIEW.size.y)))
	check(near.is_near(1), "a view within the margin of it: near")
	near.gather(grid, _boxes(Rect2()))
	check(near.is_near(0) and near.is_near(1), "with no view box every place is near")


func test_a_far_place_is_due_once_in_every_few_frames_and_a_near_one_every_frame() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	var far_due: int = 0
	for frame in NearPlacesScript.EVERY * 3:
		near.gather(grid, _boxes(VIEW))
		check(near.due(0), "frame %d: the near place is due" % frame)
		if near.due(1):
			far_due += 1
	check_equal(far_due, 3, "the far place: once in EVERY frames")


func test_a_near_mouth_is_read_every_frame() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	near.gather(grid, _boxes(VIEW))
	var looks: MouthLooksScript = _looks(grid, near)
	var mouth: int = _mouth_on(looks, 0)
	for frame in NearPlacesScript.EVERY * 2:
		# Sealed and opened again frame by frame: each frame's read turns its seal the new way.
		var sealed: bool = frame % 2 == 0
		grid.set_sealed(0, sealed)
		near.gather(grid, _boxes(VIEW))
		looks.step(0.0, grid)
		looks.advance()
		check_equal(looks.seal_of(mouth), 1 if sealed else 0, "frame %d: read the same frame" % frame)


func test_a_far_mouth_still_reaches_its_state() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	near.gather(grid, _boxes(VIEW))
	var looks: MouthLooksScript = _looks(grid, near)
	var mouth: int = _mouth_on(looks, 1)
	check_equal(looks.way_of(mouth), 1, "(the far place's mouth)")
	grid.set_sealed(1, true)
	var frames: int = 0
	var read: bool = false
	while frames < NearPlacesScript.EVERY * 2:
		near.gather(grid, _boxes(VIEW))
		looks.step(0.0, grid)
		frames += 1
		if looks.is_moving():
			read = true
			break
	check(read, "the far mouth was read")
	check(frames <= NearPlacesScript.EVERY, "within EVERY frames (%d)" % frames)
	var steps: Array[int] = []
	while looks.is_moving() and steps.size() < 100:
		looks.advance()
		steps.append(looks.seal_of(mouth))
	check_equal(steps.slice(0, SEALED), [1, 2, 3, 4, 5, 6, 7, 8] as Array[int], "it steps to its state as a near one does")
	check_equal(looks.seal_of(mouth), SEALED, "it reaches its state")


func test_a_far_mouth_coming_near_is_read_at_once_and_steps_from_where_it_stood() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	near.gather(grid, _boxes(VIEW))
	var looks: MouthLooksScript = _looks(grid, near)
	var mouth: int = _mouth_on(looks, 1)
	# Sealed while far, on a frame that is not its turn: not read yet.
	grid.set_sealed(1, true)
	while near.due(1):
		near.gather(grid, _boxes(VIEW))
	looks.step(0.0, grid)
	check(not looks.is_moving(), "(far and not its turn: not read)")
	# The view comes to it: read that frame, its seal stepping from open.
	near.gather(grid, _boxes(FAR_PLACE))
	check(near.is_near(1), "(near now)")
	looks.step(0.0, grid)
	check(looks.is_moving(), "read the frame it comes near")
	check_equal(looks.seal_of(mouth), 0, "nothing jumped")
	looks.advance()
	check_equal(looks.seal_of(mouth), 1, "it steps from where it stood")


func test_places_not_gathered_for_this_world_read_every_mouth() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	# Gathered for no grid yet (a world laid since the last gather): every mouth read, each frame.
	near.gather(null, _boxes(VIEW))
	var looks: MouthLooksScript = _looks(grid, near)
	check_equal(looks.first_on(0), 0, "the near place's mouth first")
	check_equal(looks.first_on(1), 1, "then the far place's: the mouths kept in place order")
	grid.set_sealed(1, true)
	looks.step(0.0, grid)
	check(looks.is_moving(), "the far place's mouth read at once")


## The near places as `near_list` lists them.
func _listed(near: NearPlacesScript) -> Array[int]:
	var out: Array[int] = []
	for at in near.near_count:
		out.append(near.near_list[at])
	return out


func test_the_near_list_follows_the_views_and_a_grid_laid_again() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	near.gather(grid, _boxes(VIEW))
	check_equal(_listed(near), [0] as Array[int], "the place in view listed")
	near.gather(grid, _boxes(FAR_PLACE))
	check_equal(_listed(near), [1] as Array[int], "the view moved: the far place listed, the other gone")
	check(not near.is_near(0) and near.is_near(1), "the bytes with it")
	var both := ViewBoxesScript.new()
	both.set_one(VIEW)
	both.boxes[1] = FAR_PLACE
	both.count = 2
	near.gather(grid, both)
	check_equal(_listed(near), [0, 1] as Array[int], "two views: both listed, lowest first")
	# The same number of places laid again elsewhere (a new world): worked out from the new ones.
	grid.clear_places()
	grid.add_place(FAR_PLACE)
	grid.add_place(NEAR_PLACE)
	near.gather(grid, _boxes(VIEW))
	check_equal(_listed(near), [1] as Array[int], "the grid's places as laid now")
	check(not near.is_near(0), "the place now far, far")


func test_the_places_gone_far_are_listed_for_one_gather() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	near.gather(grid, _boxes(VIEW))
	check_equal(near.left_count, 0, "none gone far yet")
	near.gather(grid, _boxes(FAR_PLACE))
	check_equal(near.left_count, 1, "the place left behind")
	check_equal(near.left_list[0], 0, "(the one that was in view)")
	near.gather(grid, _boxes(FAR_PLACE))
	check_equal(near.left_count, 0, "listed for the gather it went far in alone")


func test_a_grid_of_another_size_counts_as_a_missed_gather() -> void:
	var grid: RoomGrid = _grid()
	var near := NearPlacesScript.new()
	near.gather(grid, _boxes(VIEW))
	var before: int = near.gathers
	grid.add_place(Rect2(6000.0, 0.0, 320.0, 200.0))
	near.gather(grid, _boxes(VIEW))
	check_equal(near.gathers, before + 2, "a follower of the places gone far walks every place once")

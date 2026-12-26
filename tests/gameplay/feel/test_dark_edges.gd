extends "res://tests/support/suite.gd"
## What is drawn over the dark of a hall (gameplay/feel/dark_halls.gd) where the hall shares a world with lit rooms:
## it fades over the hall's edge as the dark does (`DarkEdges`), and a warning on the floor is raised only where it
## lies in the hall, a landing at a time, a ring at a time.

const DarkHallsScript := preload("res://gameplay/feel/dark_halls.gd")
const DarkEdgesScript := preload("res://gameplay/feel/dark_edges.gd")
const NearestRoomsScript := preload("res://gameplay/feel/nearest_rooms.gd")
const LobLooksScript := preload("res://gameplay/feel/lob_looks.gd")
const FloorRingsScript := preload("res://gameplay/feel/floor_rings.gd")

## A lit room (its light LIT) with a dark hall on its right, sharing an edge at x 640.
const LIT: float = 0.3
const HALL: float = 0.01
const LIT_ROOM: Rect2 = Rect2(0, 0, 640, 384)
const DARK_ROOM: Rect2 = Rect2(640, 0, 640, 384)
const EDGE: float = 640.0


func _edges() -> DarkEdgesScript:
	return DarkEdgesScript.new(NearestRoomsScript.new([LIT_ROOM, DARK_ROOM], PackedInt32Array([0, 1])), PackedFloat32Array([LIT, HALL]), PackedByteArray([0, 1]))


func _halls() -> DarkHallsScript:
	var halls := own(DarkHallsScript.new()) as DarkHallsScript
	halls._edges = _edges()
	halls.any = true
	halls._on = true
	return halls


func test_the_dark_runs_over_the_edge_without_a_jump() -> void:
	var edges: DarkEdgesScript = _edges()
	check(absf(edges.at(LIT_ROOM.get_center()).x - 0.0) < 0.001, "no dark in the lit room")
	check(absf(edges.at(LIT_ROOM.get_center()).y - LIT) < 0.001, "its own light")
	check(absf(edges.at(DARK_ROOM.get_center()).x - 1.0) < 0.001, "all of it in the hall")
	check(absf(edges.at(DARK_ROOM.get_center()).y - HALL) < 0.001, "and the hall's light")
	var was: float = 0.0
	for x in range(int(EDGE) - 200, int(EDGE) + 200):
		var dark: float = edges.at(Vector2(x, 190)).x
		check(dark >= was - 0.0001 and dark - was < 0.02, "a step on, at %d: %.3f from %.3f" % [x, dark, was])
		was = dark
	check(edges.at(Vector2(EDGE, 190)).x > 0.2 and edges.at(Vector2(EDGE, 190)).x < 0.8, "half way at the edge")
	check(edges.at(Vector2(-9000, 9000)).is_finite(), "past the map too")


func test_a_warning_is_raised_where_it_lies_in_the_hall() -> void:
	var halls: DarkHallsScript = _halls()
	check(halls.holds(DARK_ROOM.get_center()) and not halls.holds(LIT_ROOM.get_center()), "the hall holds its own")
	check(not halls.holds(Vector2.INF), "nowhere is in no hall")
	halls._on = false
	check(not halls.holds(DARK_ROOM.get_center()), "with no dark drawn there is nothing to be over")


func test_a_floor_ring_goes_over_the_dark_and_back_with_its_body() -> void:
	var rings := own(FloorRingsScript.new()) as FloorRingsScript
	root.add_child(rings)
	rings.dark_halls = _halls()
	rings._begin_rings()
	rings._ring(DARK_ROOM.get_center(), 20.0, 0.5, Color.WHITE)
	rings._ring(LIT_ROOM.get_center(), 20.0, 0.5, Color.WHITE)
	rings._end_rings()
	check(not rings.ring(0).z_as_relative and rings.ring(0).z_index == DarkHallsScript.WARNING_Z, "over the hall's dark")
	check(rings.ring(1).z_as_relative and rings.ring(1).z_index == 0, "the lit room's lies on its floor, in the same frame")
	rings._begin_rings()
	rings._ring(LIT_ROOM.get_center(), 20.0, 0.5, Color.WHITE)
	rings._end_rings()
	check(rings.ring(0).z_as_relative and rings.ring(0).z_index == 0, "and one that left the hall is back on it")


func test_the_lobs_landings_are_over_the_dark_only_in_a_world_with_a_hall() -> void:
	var looks := own(LobLooksScript.new()) as LobLooksScript
	root.add_child(looks)
	var view := LobView.new()
	view.hold(2)
	view.lobs = 2
	for r in 2:
		view.id[r] = r + 1
		view.caster[r] = -1
		view.core[r] = Color.WHITE
		view.to[r] = (DARK_ROOM if r == 0 else LIT_ROOM).get_center()
		view.share[r] = 0.5
	var ramp_of: Callable = func(_caster: int) -> int: return 0
	looks.step(view, ramp_of, null)
	check(not looks._dark_floor.visible, "no hall: nothing is raised")
	looks.dark_halls = _halls()
	looks.step(view, ramp_of, null)
	check(looks._dark_floor.visible and looks._dark_floor.z_index == DarkHallsScript.WARNING_Z and not looks._dark_floor.z_as_relative, "over the dark")
	check_equal(looks.z_index, LobLooksScript.FLOOR_Z, "the rest stay on the floor")
	check(looks.lands_in_dark(0) and not looks.lands_in_dark(1), "each by where it lands")
	view.lobs = 0
	looks.step(view, ramp_of, null)
	check(not looks._dark_floor.visible, "gone with the last lob")

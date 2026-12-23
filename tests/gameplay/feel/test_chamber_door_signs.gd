extends "res://tests/support/suite.gd"
## The signs of a chamber run's doors (docs/milestones/chamber-runs.md, CH3;
## gameplay/feel/chamber_door_signs.gd): every lit door's on every view, whole inside its view, clear of
## the HUD's corner panels and of each other, and never jumping.

const LooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const SignsScript := preload("res://gameplay/feel/chamber_door_signs.gd")
const EventsScript := preload("res://core/events/events.gd")
const FRAME: float = 1.0 / 60.0
const SCREEN: Vector2 = Vector2(640.0, 360.0)
const PANEL: Vector2 = Vector2(138.0, 56.0)

var _bus: EventsScript = null
var _looks: LooksScript = null
var _signs: SignsScript = null
var _views: ScreenViews = null
var _panels: SeatPanels = null
var _dark: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = LooksScript.new()
	root.add_child(own(_looks))
	_looks.set_process(false)
	_looks.bind(_bus)
	_signs = SignsScript.new()
	_signs.looks = _looks
	root.add_child(own(_signs))
	_views = ScreenViews.new()
	_views.set_single(SCREEN, Transform2D.IDENTITY, 0b1111)
	# The four corner panels, in the picture's pixels.
	_panels = SeatPanels.new()
	for seat in 4:
		var at := Vector2(0.0 if seat % 2 == 0 else SCREEN.x - PANEL.x, 0.0 if seat < 2 else SCREEN.y - PANEL.y)
		_panels.boxes[seat] = _signs.transform * Rect2(at, PANEL)


## Door `door` lit, its doorway's middle at `at`, leading `way`.
func _light(door: int, at: Vector2, way: Vector2) -> void:
	var area := Rect2(Vector2.ZERO, Vector2(40.0, 64.0) if way.x != 0.0 else Vector2(64.0, 40.0))
	area.position = at - LooksScript.doorway_of(area, way)
	_bus.chamber_door_shown.emit(door, area, way, &"fight", true, 0)


func _step(frames: int = 1) -> void:
	for _frame in frames:
		_looks.advance(FRAME)
		_signs.step(FRAME, _views, _panels, _dark)


func _box(door: int, view: int = 0) -> Rect2:
	return Rect2(_signs.place_of(door, view) + Vector2(0.0, SignsScript.UNDER) - SignsScript.HALF, SignsScript.HALF * 2.0)


func test_a_sign_hangs_in_a_doorway_the_view_shows() -> void:
	var doorway := Vector2(300.0, 180.0)
	_light(0, doorway, Vector2.RIGHT)
	_step(60)
	check_equal(_signs.signs(), 1, "one door, one sign")
	check(_signs.place_of(0).distance_to(doorway) < 0.01, "in its doorway")


func test_a_shut_door_has_none() -> void:
	_bus.chamber_door_shown.emit(0, Rect2(100.0, 100.0, 40.0, 64.0), Vector2.RIGHT, &"fight", false, 0)
	_step()
	check_equal(_signs.signs(), 0, "no sign")


## Doors off the picture on every side, one under a corner panel and two far off the same way.
func test_every_sign_is_whole_in_the_picture_and_clear() -> void:
	_light(0, Vector2(320.0, -300.0), Vector2.UP)
	_light(1, Vector2(1500.0, 180.0), Vector2.RIGHT)
	_light(2, Vector2(330.0, -500.0), Vector2.UP)
	_light(3, Vector2(60.0, 20.0), Vector2.UP)
	_light(4, Vector2(600.0, 900.0), Vector2.DOWN)
	_step(120)
	check_equal(_signs.signs(), 5, "a sign a door")
	for door in 5:
		var box: Rect2 = _box(door)
		check(Rect2(Vector2.ZERO, SCREEN).grow(0.1).encloses(box), "door %d's is in the picture: %s" % [door, box])
		for seat in 4:
			var panel: Rect2 = _signs.transform.affine_inverse() * _panels.boxes[seat]
			check(not panel.grow(-0.1).intersects(box), "door %d's clears panel %d" % [door, seat])
		for other in door:
			check(not _box(other).grow(-0.1).intersects(box), "door %d's clears door %d's" % [door, other])


func test_a_split_screen_shows_every_door_in_each_view() -> void:
	var half: float = SCREEN.x * 0.5
	_views.count = 2
	for view in 2:
		var left: float = half * float(view)
		_views.set_view(view, 1 << view, Transform2D(0.0, Vector2(left, 0.0)), Vector2(left + half * 0.5, 180.0))
		_views.set_corner(view, 0, Vector2(left, 0.0))
		_views.set_corner(view, 1, Vector2(left + half, 0.0))
		_views.set_corner(view, 2, Vector2(left + half, SCREEN.y))
		_views.set_corner(view, 3, Vector2(left, SCREEN.y))
		_views.set_corners(view, 4)
	_light(0, Vector2(900.0, 180.0), Vector2.RIGHT)
	_step(120)
	check(_signs.has_sign(0, 0) and _signs.has_sign(0, 1), "in both views")
	for view in 2:
		check(Rect2(half * float(view), 0.0, half, SCREEN.y).grow(0.1).encloses(_box(0, view)), "inside view %d's own cell" % view)


## A camera going over the door: the sign follows the doorway or slides, never a jump.
func test_a_sign_never_jumps_as_the_camera_moves() -> void:
	_light(0, Vector2(300.0, 180.0), Vector2.UP)
	_step(60)
	var was: Vector2 = _signs.place_of(0)
	var most: float = 0.0
	for frame in 200:
		_views.set_single(SCREEN, Transform2D(0.0, Vector2(-3.0 * float(frame), -2.0 * float(frame))), 0b1111)
		_step()
		most = maxf(most, _signs.place_of(0).distance_to(was))
		was = _signs.place_of(0)
	check(most < 20.0, "at most %.1f pixels a frame" % most)


func test_a_sign_folds_down_with_its_view() -> void:
	_light(0, Vector2(300.0, 180.0), Vector2.RIGHT)
	_step(60)
	check_equal(_signs.up_of(0), 1.0, "up")
	_dark[2] = 0.75
	_step()
	check_equal(_signs.up_of(0), 0.25, "going down with the dark")


func test_forgotten_doors_leave_no_sign() -> void:
	_light(0, Vector2(300.0, 180.0), Vector2.RIGHT)
	_step(5)
	_bus.chamber_door_shown.emit(-1, Rect2(), Vector2.ZERO, &"", false, 0)
	_step()
	check_equal([_signs.signs(), _signs.place_of(0)], [0, Vector2.INF], "none")


func test_a_tip_grows_only_far_from_its_doorway() -> void:
	check_equal(SignsScript.tip_of(0.0), 0.0, "none in the doorway")
	check_equal(SignsScript.tip_of(200.0), 1.0, "whole far off")

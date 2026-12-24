extends "res://tests/support/suite.gd"
## The signs of a chamber run's doors (docs/milestones/chamber-runs.md, CH3;
## gameplay/feel/chamber_door_signs.gd): every lit door's on every view, whole inside its view, clear of
## the HUD's corner panels and of each other, and never jumping.

const LooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const FrameScript := preload("res://gameplay/feel/chamber_door_frame.gd")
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
	_dark.fill(0.0)
	# The four corner panels, in the picture's pixels.
	_panels = SeatPanels.new()
	for seat in 4:
		var at := Vector2(0.0 if seat % 2 == 0 else SCREEN.x - PANEL.x, 0.0 if seat < 2 else SCREEN.y - PANEL.y)
		_panels.boxes[seat] = _signs.transform * Rect2(at, PANEL)


## Door `door` lit, its doorway's middle at `at`, leading `way`.
func _light(door: int, at: Vector2, way: Vector2) -> void:
	var area := Rect2(Vector2.ZERO, Vector2(40.0, 64.0) if way.x != 0.0 else Vector2(64.0, 40.0))
	area.position = at - FrameScript.doorway_of(area, way)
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


## Four wizards apart, a quarter of the screen each with its own corner panel: three doors, twelve signs.
func test_four_views_each_show_every_door_whole_and_clear() -> void:
	_quarter()
	_light(0, Vector2(-400.0, 90.0), Vector2.LEFT)
	_light(1, Vector2(160.0, -300.0), Vector2.UP)
	_light(2, Vector2(900.0, 90.0), Vector2.RIGHT)
	_step(120)
	check_equal(_signs.signs(), 12, "every door in every view")
	for view in 4:
		var cell := Rect2(Vector2(float(view % 2), float(view / 2)) * SCREEN * 0.5, SCREEN * 0.5)
		for door in 3:
			var box: Rect2 = _box(door, view)
			check(cell.grow(0.1).encloses(box), "door %d's inside view %d: %s" % [door, view, box])
			for other in door:
				check(not _box(other, view).grow(-0.1).intersects(box), "door %d's clears door %d's in view %d" % [door, other, view])
			for seat in 4:
				check(not (_signs.transform.affine_inverse() * _panels.boxes[seat]).grow(-0.1).intersects(box), "door %d's clears panel %d in view %d" % [door, seat, view])


## The screen split in four quarters, each view drawing the world from its quarter's corner.
func _quarter() -> void:
	_views.count = 4
	for view in 4:
		var from: Vector2 = Vector2(float(view % 2), float(view / 2)) * SCREEN * 0.5
		var to: Vector2 = from + SCREEN * 0.5
		_views.set_view(view, 1 << view, Transform2D(0.0, from), (from + to) * 0.5)
		_views.set_corner(view, 0, from)
		_views.set_corner(view, 1, Vector2(to.x, from.y))
		_views.set_corner(view, 2, to)
		_views.set_corner(view, 3, Vector2(from.x, to.y))
		_views.set_corners(view, 4)


## Regression (review): a view that went took its sign with it at once, and a new view's snapped into place.
func test_a_split_and_a_merge_move_and_fold_the_signs_never_at_once() -> void:
	_light(0, Vector2(300.0, 180.0), Vector2.RIGHT)
	_step(60)
	var stood: Vector2 = _signs.place_of(0)
	# Split down the middle, both views still drawing the one picture, the first under a number of its own.
	_views.count = 2
	for view in 2:
		var left: float = SCREEN.x * 0.5 * float(view)
		_views.set_view(view, 1 << view, Transform2D.IDENTITY, Vector2(left + 160.0, 180.0))
		_views.ids[view] = view + 1
		_views.set_corner(view, 0, Vector2(left, 0.0))
		_views.set_corner(view, 1, Vector2(left + SCREEN.x * 0.5, 0.0))
		_views.set_corner(view, 2, Vector2(left + SCREEN.x * 0.5, SCREEN.y))
		_views.set_corner(view, 3, Vector2(left, SCREEN.y))
		_views.set_corners(view, 4)
	_step()
	for id: int in [1, 2]:
		check(_signs.place_of(0, id).distance_to(stood) < 12.0, "view %d's starts where the one stood" % id)
	var up: float = _signs.up_of(0, 0)
	check(up > 0.5 and up < 1.0, "the one picture's folds down, %.2f a frame on" % up)
	_step(60)
	check(not _signs.has_sign(0, 0) and _signs.place_of(0, 0) == Vector2.INF, "and is gone")
	var side: Vector2 = _signs.place_of(0, 2)
	check(side.x > SCREEN.x * 0.5, "the right view's stands in its own cell")
	_views.set_single(SCREEN, Transform2D.IDENTITY, 0b1111)
	_step()
	check(_signs.has_sign(0, 2) and _signs.place_of(0, 2).distance_to(side) < 0.01, "merged, it folds where it stood")
	check_equal(_signs.up_of(0, 0), 1.0, "the one picture's stands")
	_step(60)
	check_equal(_signs.signs(), 1, "one again")


## Regression (review): rising, the symbol stood out over the top of its board.
func test_a_symbol_never_stands_over_its_board() -> void:
	for tall in int(SignsScript.BOARD) + 1:
		check(SignsScript.rows_of(float(tall)) * SignsScript.SYMBOL_SCALE + SignsScript.PAD <= maxf(float(tall), SignsScript.PAD), "a board %d high" % tall)
	check_equal(SignsScript.rows_of(SignsScript.BOARD), RoomKind.SYMBOL_SIDE, "a whole board, the whole symbol")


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


## Regression (the first pictures): the sign of a door in the picture's top wall lay over its voter.
func test_a_sign_kept_out_of_its_doorway_stands_beside_the_voting_floor() -> void:
	_light(0, Vector2(300.0, 0.0), Vector2.UP)
	_step(120)
	var floor_box: Rect2 = _looks.find_door(0).area
	check(floor_box.position.y < 60.0, "the floor lies just under the picture's top: %s" % floor_box)
	check(not _box(0).grow(-0.1).intersects(floor_box), "the sign is not over it: %s" % _box(0))
	check(Rect2(Vector2.ZERO, SCREEN).grow(0.1).encloses(_box(0)), "and whole in the picture")


## A wizard walking under a sign: it moves aside over frames and comes back.
func test_no_sign_lies_over_a_wizard() -> void:
	_light(0, Vector2(300.0, 180.0), Vector2.RIGHT)
	_step(60)
	var was: Vector2 = _signs.place_of(0)
	var wizards: PackedVector2Array = _looks.get("_wizards")
	wizards[2] = Vector2(295.0, 185.0)
	_looks.set("_wizards", wizards)
	var most: float = 0.0
	for _frame in 120:
		_step()
		most = maxf(most, _signs.place_of(0).distance_to(was))
		was = _signs.place_of(0)
	var body := Rect2(wizards[2] + SignsScript.WIZARD.position, SignsScript.WIZARD.size)
	check(not _box(0).grow(-0.1).intersects(body), "clear of the wizard: %s and %s" % [_box(0), body])
	check(most < 20.0, "never in one jump (%.1f)" % most)
	wizards[2] = Vector2.INF
	_looks.set("_wizards", wizards)
	_step(120)
	check(_signs.place_of(0).distance_to(Vector2(300.0, 180.0)) < 0.1, "back in its doorway")


## Regression (review): a wizard going to and fro under a sign had it swap sides over it each time.
func test_a_sign_standing_aside_stays_on_its_side() -> void:
	_light(0, Vector2(300.0, 0.0), Vector2.UP)
	_step(120)
	var was: Vector2 = _signs.place_of(0)
	var wizards: PackedVector2Array = _looks.get("_wizards")
	for turn in 4:
		wizards[1] = Vector2(290.0 if turn % 2 == 0 else 310.0, 30.0)
		_looks.set("_wizards", wizards)
		_step(30)
		check(_signs.place_of(0).distance_to(was) < 1.0, "still at %s, turn %d" % [was, turn])


## Regression (review): the sign of a view that went followed another view's picture as it folded.
func test_a_folding_sign_stays_where_it_stood() -> void:
	_quarter()
	_light(0, Vector2(160.0, 90.0), Vector2.RIGHT)
	_step(120)
	var stood: Vector2 = _signs.place_of(0, 3)
	_views.set_single(SCREEN, Transform2D(0.0, Vector2(-200.0, 60.0)), 0b1111)
	for _frame in 5:
		_step()
		check_equal(_signs.place_of(0, 3), stood, "where it stood")


## Told apart by shape alone, whatever the colours: of any two kinds a chamber run's doors can show, the
## silhouettes share at most four pixels in five, laid over each other a pixel any way.
func test_the_door_symbols_differ_in_shape() -> void:
	var kinds: Array[StringName] = [&"chamber_cards", &"chamber_coins", &"chamber_elements", &"chamber_fire", &"chamber_melee", &"chamber_relic", &"chamber_staff", &"chamber_triggers", &"shop", &"spellmerger", &"rest", &"challenge", &"rune_hollow", &"chamber_mini_boss", &"boss"]
	for n in kinds.size():
		for other in n:
			var share: float = _shared(_symbol(kinds[n]), _symbol(kinds[other]))
			check(share <= 0.8, "%s and %s share %.2f" % [kinds[n], kinds[other], share])


func _symbol(kind: StringName) -> PackedByteArray:
	var pixels: PackedByteArray = (root.get_node("Registry").call(&"get_resource", &"room_kinds", kind) as RoomKind).symbol_pixels()
	check_equal(pixels.size(), RoomKind.SYMBOL_SIDE * RoomKind.SYMBOL_SIDE, "%s has a symbol" % kind)
	return pixels


func _shared(a: PackedByteArray, b: PackedByteArray) -> float:
	var side: int = RoomKind.SYMBOL_SIDE
	var most: float = 0.0
	for shift in 9:
		var both: int = 0
		var all: int = 0
		for y in range(-1, side + 1):
			for x in range(-1, side + 1):
				var from := Vector2i(x + shift % 3 - 1, y + shift / 3 - 1)
				var in_a: bool = _drawn(a, Vector2i(x, y))
				var in_b: bool = _drawn(b, from)
				both += int(in_a and in_b)
				all += int(in_a or in_b)
		most = maxf(most, float(both) / float(maxi(all, 1)))
	return most


func _drawn(pixels: PackedByteArray, at: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, Vector2i.ONE * RoomKind.SYMBOL_SIDE).has_point(at) and pixels[at.y * RoomKind.SYMBOL_SIDE + at.x] != RoomKind.SYMBOL_NONE


func test_forgotten_doors_leave_no_sign() -> void:
	_light(0, Vector2(300.0, 180.0), Vector2.RIGHT)
	_step(5)
	_bus.chamber_door_shown.emit(-1, Rect2(), Vector2.ZERO, &"", false, 0)
	_step()
	check_equal([_signs.signs(), _signs.place_of(0)], [0, Vector2.INF], "none")


func test_a_tip_grows_only_far_from_its_doorway() -> void:
	check_equal(SignsScript.tip_of(0.0), 0.0, "none in the doorway")
	check_equal(SignsScript.tip_of(200.0), 1.0, "whole far off")

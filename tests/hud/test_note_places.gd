extends "res://tests/support/suite.gd"
## A note by a wizard hides no player's face (hud/panels/note_places.gd; 2026-12-24: four wizards
## standing together after a chamber, each one's "Open reward" over the eyes of who stood behind).

const NotePlacesScript := preload("res://hud/panels/note_places.gd")
const Side := NotePlacesScript.Side

const DT: float = 1.0 / 60.0
const SCREEN := Vector2(1280, 720)
const SIZE := Vector2(100, 32)
const ZOOM: float = 2.0
const PANEL := Vector2(140, 150)

var _places: NotePlacesScript
var _spots: SeatSpots
var _feet: Dictionary[int, Vector2] = {}


func before_each() -> void:
	_places = NotePlacesScript.new()
	_spots = SeatSpots.new()
	_feet.clear()


func _stand(seat: int, feet: Vector2) -> void:
	_feet[seat] = feet
	_spots.set_spot(seat, feet - Vector2(0.0, SeatSpots.OVER_FEET * ZOOM), ZOOM)


## `frames` frames with a note for each of `seats`; their boxes at the last, by seat.
func _run(frames: int, seats: Array[int], views: ScreenViews = null) -> Dictionary[int, Rect2]:
	var boxes: Dictionary[int, Rect2] = {}
	for i in frames:
		_places.begin(_spots, SCREEN)
		for seat in seats:
			var foot: Vector2 = _places.foot_of(DT, seat, SIZE, _spots.at[seat], ZOOM, views, PANEL)
			boxes[seat] = Rect2(foot - Vector2(SIZE.x * 0.5, SIZE.y), SIZE)
	return boxes


func _covers_a_face(box: Rect2) -> bool:
	for seat: int in _feet:
		if box.intersects(SeatSpots.face_under(_spots.at[seat], ZOOM)):
			return true
	return false


func test_alone_it_stands_over_its_wizard() -> void:
	_stand(0, Vector2(600, 400))
	var box: Rect2 = _run(1, [0])[0]
	check_equal(_places.side_of(0), Side.OVER, "over it")
	check_equal(_places.seen(0), 1.0, "there from the first frame")
	check(not _covers_a_face(box), "clear of its own face")


func test_a_teammate_behind_keeps_its_face() -> void:
	_stand(0, Vector2(600, 400))
	_stand(1, Vector2(610, 330))
	check(not _covers_a_face(_run(1, [0])[0]), "P1's note is off P2's face")
	check_equal(_places.side_of(0), Side.UNDER, "under P1")


func test_by_the_views_top_it_is_not_pushed_over_its_own_face() -> void:
	_stand(0, Vector2(600, 70))
	var box: Rect2 = _run(1, [0])[0]
	check(not _covers_a_face(box), "off its own face (%s)" % box)
	check(Rect2(Vector2.ZERO, SCREEN).encloses(box), "and on the screen")


func test_four_together_hide_no_face_and_no_note_wherever_they_stand() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var shown: int = 0
	for turn in 300:
		_places = NotePlacesScript.new()
		var middle := Vector2(rng.randf_range(40, 1240), rng.randf_range(60, 700))
		for seat in 4:
			_stand(seat, middle + Vector2(rng.randf_range(-90, 90), rng.randf_range(-90, 90)))
		var boxes: Dictionary[int, Rect2] = _run(1, [0, 1, 2, 3])
		for seat in 4:
			if _places.seen(seat) <= 0.0:
				continue
			shown += 1
			check(not _covers_a_face(boxes[seat]), "turn %d: P%d's note is off every face" % [turn, seat + 1])
			for other in seat:
				check(_places.seen(other) <= 0.0 or not boxes[seat].intersects(boxes[other]), "turn %d: P%d's note is off P%d's" % [turn, seat + 1, other + 1])
	check(shown > 1100, "nearly every note finds a place (%d of 1200)" % shown)


func test_it_changes_place_by_fading_never_across_a_face() -> void:
	_stand(0, Vector2(600, 400))
	_run(1, [0])
	_stand(1, Vector2(610, 330))
	var last: float = 1.0
	var foot: Vector2 = _run(1, [0])[0].get_center()
	for i in 30:
		var at: Vector2 = _run(1, [0])[0].get_center()
		check(absf(_places.seen(0) - last) <= DT / NotePlacesScript.FADE_SECONDS * 2.0 + 0.001, "it fades, no jump")
		check(at == foot or last <= 0.15, "it moves only once faded out")
		last = _places.seen(0)
		foot = at
	check_equal(_places.side_of(0), Side.UNDER, "then stands under its wizard")
	check_equal(_places.seen(0), 1.0, "fully shown")


func test_it_goes_back_only_once_the_better_place_stays_free() -> void:
	_stand(0, Vector2(600, 400))
	_stand(1, Vector2(610, 330))
	_run(1, [0])
	for i in 10:
		# P2 steps away and back, over and over.
		_stand(1, Vector2(900, 330))
		_run(12, [0])
		_stand(1, Vector2(610, 330))
		_run(2, [0])
		check_equal(_places.side_of(0), Side.UNDER, "it stays put")
		check_equal(_places.seen(0), 1.0, "and never flickers")
	_stand(1, Vector2(900, 330))
	_run(60, [0])
	check_equal(_places.side_of(0), Side.OVER, "P2 gone for good: back over its wizard")


func test_with_no_place_free_it_is_not_seen() -> void:
	_stand(0, Vector2(600, 400))
	# A view zoomed so far in that one face fills the screen.
	_spots.set_spot(1, Vector2(640, -2000), 100.0)
	_run(1, [0])
	check_equal(_places.side_of(0), Side.NONE, "nowhere")
	check_equal(_places.seen(0), 0.0, "not seen")
	_spots.set_spot(1, Vector2(1200, 700), ZOOM)
	_run(30, [0])
	check_equal(_places.seen(0), 1.0, "back once there is room")


func test_in_a_split_screen_it_stays_in_its_own_view() -> void:
	var views := ScreenViews.new()
	views.screen = SCREEN
	views.count = 2
	for view in 2:
		var left: float = 640.0 * view
		views.set_view(view, 1 << view, Transform2D.IDENTITY, Vector2(left + 320.0, 360.0))
		var cell: Array[Vector2] = [Vector2(left, 0), Vector2(left + 640.0, 0), Vector2(left + 640.0, 720), Vector2(left, 720)]
		for at in 4:
			views.set_corner(view, at, cell[at])
		views.set_corners(view, 4)
	for feet: Vector2 in [Vector2(646, 400), Vector2(660, 74), Vector2(1270, 700), Vector2(900, 60)]:
		_places.forget(1)
		_stand(1, feet)
		var box: Rect2 = _run(1, [1], views)[1]
		check(_places.seen(1) > 0.0 and Rect2(640, 0, 640, 720).encloses(box), "in P2's view (%s)" % box)
		check(not _covers_a_face(box), "off P2's face (%s)" % box)

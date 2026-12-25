extends "res://tests/support/suite.gd"
## Which body each seat's picture follows (gameplay/feel/followed_bodies.gd): the one it drives, and a far
## change of body made in the dark, by both cameras and the fades as Feel steps them.

const ActorsScript := preload("res://core/actors/actors.gd")
const PartyCameraScript := preload("res://gameplay/feel/party_camera.gd")
const SplitCameraScript := preload("res://gameplay/feel/split_camera.gd")
const ViewFadesScript := preload("res://gameplay/feel/view_fades.gd")

const FRAME: float = 1.0 / 60.0
const HOME := Vector2(300.0, 300.0)
const FAR := Vector2(300.0, 1500.0)
## The most an eased zoom changes in a frame (a tenth of the way from 1 to MIN_ZOOM, in this screen's pixels).
const ZOOM_STEP: float = 0.1

var _table: ActorsScript
var _party: PartyCameraScript
var _split: SplitCameraScript
var _fades: ViewFadesScript


func before_each() -> void:
	_table = own(ActorsScript.new()) as ActorsScript
	root.add_child(_table)
	var camera := own(Camera2D.new()) as Camera2D
	root.add_child(camera)
	_party = PartyCameraScript.new()
	_party.follow(camera)
	_split = SplitCameraScript.new()
	_split.followed = _party.followed
	_fades = own(ViewFadesScript.new()) as ViewFadesScript
	root.add_child(_fades)


## A body at `at`: seat `seat`'s own wizard, or with -1 an actor no seat drives.
func _body(at: Vector2, seat: int = -1) -> int:
	var node := own(Node2D.new()) as Node2D
	root.add_child(node)
	node.global_position = at
	var id: int = _table.open(ActorsScript.TEAM_WIZARDS if seat >= 0 else ActorsScript.TEAM_ENEMIES, maxi(seat, 0), seat)
	_table.set_node(id, node)
	if seat >= 0:
		_table.set_home(id, seat)
	return id


func _node(id: int) -> Node2D:
	return _table.node_of(id) as Node2D


## Seat 0 drives `id` from now on.
func _drive(id: int, before: int) -> void:
	_table.set_driver(before, ActorsScript.TEAM_ENEMIES, ActorsScript.NONE)
	_table.set_driver(id, ActorsScript.TEAM_WIZARDS, 0)


## A drawn frame, in Feel's order.
func _frame(seats: int = 0b0001) -> void:
	var dark: int = _fades.dark_seats()
	_party.hidden_seats = dark
	_party.followed.step(_table, dark, seats, _split.views, _party.visible_rect())
	_party.look(_table, seats)
	_party.step(FRAME)
	_fades.asked = _party.followed.cut_seats
	_fades.advance(FRAME)
	_split.hidden_seats = dark
	_split.step(FRAME, _table, seats, _party.camera, Vector2(1280.0, 720.0))


## Frames until seat 0's view is clear again (at most 60), checked: the picture stands still while it
## darkens, moves to `to` only once dark, and lightens there.
func _check_cut(to: Vector2, what: String) -> void:
	var from: Vector2 = _party.camera.position
	var was_dark: bool = false
	for n in 60:
		var dark_before: bool = _fades.darkness[0] >= 1.0
		var last: float = _fades.darkness[0]
		_frame()
		check(absf(_fades.darkness[0] - last) < 0.55, "%s: the dark never comes in one jump (Smooth)" % what)
		if dark_before:
			was_dark = true
		if was_dark:
			check(_party.camera.position.distance_to(to) < 1.0, "%s: once dark, the picture is at the next body" % what)
		else:
			check(_party.camera.position.distance_to(from) < 1.0, "%s: while it darkens the picture stands" % what)
		if was_dark and _fades.darkness[0] <= 0.0:
			return
	check(false, "%s: it goes dark, and lightens again" % what)


func test_a_possession_that_ends_far_away_goes_home_in_the_dark() -> void:
	var home: int = _body(HOME, 0)
	var foe: int = _body(HOME + Vector2(0.0, 100.0))
	_frame()
	_drive(foe, home)
	for n in 30:
		_frame()
	check_equal(_fades.darkness[0], 0.0, "a foe in the picture is eased to, no dark")
	while _node(foe).global_position.y < FAR.y:
		_node(foe).global_position.y += 5.0
		_frame()
	check_equal(_fades.darkness[0], 0.0, "walking away darkens nothing")
	for n in 120:
		_frame()
	check(_party.camera.position.distance_to(FAR) < 5.0, "the picture is the foe's")
	_drive(home, foe)
	_check_cut(HOME, "home again")


func test_a_body_taken_far_away_is_cut_to_in_the_dark() -> void:
	var home: int = _body(HOME, 0)
	var foe: int = _body(FAR)
	for n in 5:
		_frame()
	_drive(foe, home)
	_check_cut(FAR, "a foe taken out of the picture")


func test_a_foe_dead_far_away_leaves_the_picture_where_it_was_until_dark() -> void:
	var home: int = _body(HOME, 0)
	var foe: int = _body(FAR)
	_drive(foe, home)
	for n in 5:
		_frame()
	_table.close(foe)
	_table.set_driver(home, ActorsScript.TEAM_WIZARDS, 0)
	_check_cut(HOME, "the foe died")


func test_an_end_in_the_picture_is_eased() -> void:
	var home: int = _body(HOME, 0)
	var foe: int = _body(HOME + Vector2(200.0, 0.0))
	_drive(foe, home)
	for n in 60:
		_frame()
	_drive(home, foe)
	_frame()
	check(_party.camera.position.x > HOME.x + 50.0, "not jumped")
	for n in 120:
		_frame()
		check_equal(_fades.darkness[0], 0.0, "no dark")
	check(_party.camera.position.distance_to(HOME) < 1.0, "eased home")


func test_a_wizard_moved_far_or_a_new_room_asks_for_no_dark_of_its_own() -> void:
	var home: int = _body(HOME, 0)
	_frame()
	_node(home).global_position = FAR
	_frame()
	check_equal(_party.followed.cut_seats, 0, "a wizard's own far move is Flow's fade")
	var foe: int = _body(HOME)
	_party.room_entered()
	_drive(foe, home)
	_frame()
	check_equal(_party.followed.cut_seats, 0, "a new room is jumped to")
	check(_party.camera.position.distance_to(HOME) < 1.0, "at the body driven")


func test_a_wizard_left_far_behind_splits_no_screen() -> void:
	var home: int = _body(HOME, 0)
	var foe: int = _body(FAR)
	var mate: int = _body(FAR + Vector2(100.0, 0.0), 1)
	_drive(foe, home)
	for n in 60:
		_frame(0b0011)
	check_equal(_split.views.count, 0, "seat 0's foe and seat 1's wizard stand together: one picture")
	check(_party.visible_rect().has_point(FAR) and _party.visible_rect().has_point(_node(mate).global_position), "holding both")
	_node(foe).global_position = FAR + Vector2(100.0, 900.0)
	for n in 120:
		_frame(0b0011)
	check_equal(_split.views.count, 2, "the foe walked off: a view each")
	for view in _split.views.count:
		var seen: Vector2 = _node(foe).global_position if _split.views.seats[view] & 1 != 0 else _node(mate).global_position
		check(_split.views.view_world_box(view).has_point(seen), "view %d holds the body its seat drives" % view)


func test_two_players_far_apart_each_cut_home_in_their_own_view() -> void:
	var home: int = _body(HOME, 0)
	var foe: int = _body(FAR)
	_body(HOME + Vector2(60.0, 0.0), 1)
	_drive(foe, home)
	for n in 120:
		_frame(0b0011)
	check_equal(_split.views.count, 2, "a view each")
	_drive(home, foe)
	var darkest: float = 0.0
	for n in 120:
		_frame(0b0011)
		darkest = maxf(darkest, _fades.darkness[0])
		check_equal(_fades.darkness[1], 0.0, "seat 1's view is never dark")
	check_equal(darkest, 1.0, "seat 0's goes dark, though seat 1's view shows its wizard")
	check_equal(_split.views.count, 0, "together again: one picture")
	check(_party.visible_rect().has_point(HOME), "at home")


func test_a_wizard_out_of_the_picture_comes_back_without_a_jump() -> void:
	var home: int = _body(HOME, 0)
	var foe: int = _body(FAR)
	_drive(foe, home)
	for n in 60:
		_frame()
	check(not _party.visible_rect().has_point(HOME), "out of it")
	var zoom: float = _party.camera.zoom.x
	while _node(foe).global_position.y > HOME.y + 100.0:
		_node(foe).global_position.y -= 2.0
		_frame()
		check(_party.visible_rect().has_point(_node(foe).global_position), "the foe is always in it")
		check(absf(_party.camera.zoom.x - zoom) < ZOOM_STEP, "the zoom never jumps (%f to %f)" % [zoom, _party.camera.zoom.x])
		zoom = _party.camera.zoom.x
	check(_party.visible_rect().has_point(HOME), "and both are held again")


func test_a_shared_picture_takes_a_wizard_back_in_without_a_jump() -> void:
	var home: int = _body(HOME, 0)
	var foe: int = _body(HOME + Vector2(1000.0, 0.0))
	var mate: int = _body(HOME + Vector2(1000.0, 40.0), 1)
	_drive(foe, home)
	for n in 60:
		_frame(0b0011)
	check(not _party.visible_rect().has_point(HOME), "out of it")
	var zoom: float = _party.camera.zoom.x
	while _node(foe).global_position.x > HOME.x + 400.0:
		_node(foe).global_position.x -= 2.0
		_node(mate).global_position.x -= 2.0
		_frame(0b0011)
		check(absf(_party.camera.zoom.x - zoom) < ZOOM_STEP, "the zoom never jumps (%f to %f)" % [zoom, _party.camera.zoom.x])
		zoom = _party.camera.zoom.x
	check(_party.visible_rect().has_point(HOME), "all three are held again")
	check_equal(_split.views.count, 0, "in one picture")


## Two players in one picture, seat 0 taking a body `away` from them: the picture never moves in the light,
## and no part of the screen goes from dark to lit at once.
func _check_shared_cut(away: Vector2, views: int) -> void:
	var home: int = _body(HOME, 0)
	_body(HOME + Vector2(60.0, 0.0), 1)
	for n in 5:
		_frame(0b0011)
	var foe: int = _body(HOME + away)
	_drive(foe, home)
	var darkest: float = 0.0
	for n in 60:
		var at: Vector2 = _party.camera.position
		var before: PackedFloat32Array = _fades.darkness.duplicate()
		_frame(0b0011)
		if _split.views.count == 0 and _party.camera.position.distance_to(at) > 1.0:
			check(_fades.darkness[0] >= 1.0 and _fades.darkness[1] >= 1.0, "the one picture moves in the dark only")
		for seat in 2:
			check(before[seat] - _fades.darkness[seat] < 0.55, "seat %d's view lightens step by step" % seat)
		if _split.views.count == 0:
			check(is_equal_approx(_fades.darkness[0], _fades.darkness[1]), "one picture: both seats as dark")
		darkest = maxf(darkest, _fades.darkness[1])
	check_equal(darkest, 1.0, "seat 1's part of the screen went dark too")
	check_equal(_fades.darkness[0] + _fades.darkness[1], 0.0, "both clear again")
	check_equal(_split.views.count, views, "the views in the end")


func test_a_shared_picture_jumps_for_everyone_in_the_dark() -> void:
	_check_shared_cut(Vector2(480.0, 0.0), 0)


func test_a_shared_picture_that_splits_for_a_far_body_lightens_as_two() -> void:
	_check_shared_cut(Vector2(0.0, 1200.0), 2)


func test_a_small_room_does_not_change_its_mind_at_the_edge() -> void:
	var camera: Camera2D = _party.camera
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 3000
	camera.limit_bottom = 380
	var home: int = _body(Vector2(300.0, 190.0), 0)
	var foe: int = _body(Vector2(400.0, 190.0))
	_drive(foe, home)
	# As wide as a picture as tall as the room holds, less its margins.
	var edge: float = 300.0 + 640.0 * 380.0 / 360.0 - PartyCameraScript.CAMERA_MARGIN * 2.0
	var changes: int = 0
	var was: bool = false
	for n in 200:
		_node(foe).global_position.x = edge + 12.0 * sin(n * 0.3)
		_frame()
		if _party._left_out != was:
			changes += 1
			was = _party._left_out
	check_equal(changes, 1, "a foe pacing at the edge changes the picture once")

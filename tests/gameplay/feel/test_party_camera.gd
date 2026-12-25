extends "res://tests/support/suite.gd"
## Whose wizards Feel's party camera holds (gameplay/feel/party_camera.gd; owner, 2026-11-13):
## the ones of this machine's seats, each seat's own body and the actor it drives, and everyone's
## when no seat here has a body. How it zooms and eases with a whole party is checked in the game
## (tests/gameplay/coop/test_coop.gd).
const PartyCameraScript := preload("res://gameplay/feel/party_camera.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

var _table: ActorsScript
var _party: PartyCameraScript
var _camera: Camera2D


func before_each() -> void:
	_table = own(ActorsScript.new()) as ActorsScript
	root.add_child(_table)
	_camera = own(Camera2D.new()) as Camera2D
	root.add_child(_camera)
	_party = PartyCameraScript.new()
	_party.follow(_camera)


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


func test_it_holds_only_this_machines_seats() -> void:
	_body(Vector2(100.0, 100.0), 0)
	_body(Vector2(2000.0, 900.0), 1)
	_party.look(_table, 0b0001)
	check_equal(_party.target_position, Vector2(100.0, 100.0), "seat 0 plays here: the camera is on its wizard")
	check_equal(_party.target_zoom, PartyCameraScript.MAX_ZOOM, "and no zoom out for the wizard played elsewhere")
	_party.look(_table, 0b0010)
	check_equal(_party.target_position, Vector2(2000.0, 900.0), "seat 1 plays here: on its wizard")


func test_two_seats_on_one_machine_share_the_picture() -> void:
	_body(Vector2(100.0, 100.0), 0)
	_body(Vector2(900.0, 100.0), 1)
	_body(Vector2(5000.0, 5000.0), 2)
	_party.look(_table, 0b0011)
	check_equal(_party.target_position, Vector2(500.0, 100.0), "between the two played here")
	check(_party.target_zoom < PartyCameraScript.MAX_ZOOM, "zoomed out to hold both (%f)" % _party.target_zoom)
	check(_party.visible_rect().has_area(), "a picture")
	_party.snap()
	check(_party.visible_rect().has_point(Vector2(100.0, 100.0)) and _party.visible_rect().has_point(Vector2(900.0, 100.0)), "both are in it")
	check(not _party.visible_rect().has_point(Vector2(5000.0, 5000.0)), "the third machine's wizard need not be")


func test_with_no_seat_here_it_holds_everyone() -> void:
	_body(Vector2(100.0, 100.0), 0)
	_body(Vector2(500.0, 300.0), 1)
	_party.look(_table, 0)
	check_equal(_party.target_position, Vector2(300.0, 200.0), "nobody plays here (a recording): everyone is held")
	_party.look(_table, 0b1000)
	check_equal(_party.target_position, Vector2(300.0, 200.0), "this machine's seat has no wizard yet: everyone is held")


func test_it_holds_the_actor_a_seat_here_drives_too() -> void:
	var home: int = _body(Vector2(100.0, 100.0), 0)
	var puppet: int = _body(Vector2(300.0, 100.0))
	_body(Vector2(900.0, 900.0), 1)
	_table.set_driver(puppet, ActorsScript.TEAM_WIZARDS, 0)
	check_equal([_table.home_of_seat(0), _table.actor_of_seat(0)], [home, puppet], "the seat drives another actor than its own body")
	_party.look(_table, 0b0001)
	check_equal(_party.target_position, Vector2(200.0, 100.0), "its own body and the actor it drives are both held")


## A possession has no leash: far enough apart, no picture holds the wizard left standing and the foe
## the seat drives, and the picture showed neither.
func test_the_picture_stays_with_the_driven_foe_when_it_walks_far_from_its_wizard() -> void:
	var home := Vector2(100.0, 100.0)
	_body(home, 0)
	var foe: int = _body(Vector2(100.0, 200.0))
	_table.set_driver(foe, ActorsScript.TEAM_WIZARDS, 0)
	var body := _table.node_of(foe) as Node2D
	_party.look(_table, 0b0001)
	var seen_together: bool = false
	for step in 300:
		body.global_position += Vector2(0.0, 4.0)
		_party.look(_table, 0b0001)
		_party.step(1.0 / 60.0)
		if not _party.visible_rect().has_point(body.global_position):
			check(false, "%d px away the driven foe is out of the picture" % int(body.global_position.y - home.y))
			return
		if body.global_position.y - home.y > 400.0 and _party.visible_rect().has_point(home):
			seen_together = true
	check(seen_together, "while a picture can hold both, it does")
	check(not _party.visible_rect().has_point(home), "far off, its wizard is out of it")
	check(is_equal_approx(_party.target_zoom, PartyCameraScript.MAX_ZOOM), "and the picture is close again")


func test_a_seat_joining_here_is_eased_to_and_never_out_of_the_picture() -> void:
	_body(Vector2(100.0, 100.0), 0)
	_body(Vector2(700.0, 100.0), 1)
	_party.look(_table, 0b0001)
	check_equal(_camera.position, Vector2(100.0, 100.0), "the first view is jumped to")
	_party.look(_table, 0b0011)
	_party.step(0.016)
	check(_camera.position.x > 100.0 and _camera.position.x < 400.0, "the camera eases towards both (%f)" % _camera.position.x)
	check(_party.visible_rect().has_point(Vector2(700.0, 100.0)) and _party.visible_rect().has_point(Vector2(100.0, 100.0)), "and both are in the picture meanwhile")


## A far move's picture (2026-12-25): the camera zoomed out to hold the wizard while it eased after it, up to
## 11,840 px of the world wide after a chamber's door, and still thousands as the view lightened.
func test_a_far_move_is_jumped_to_in_the_dark() -> void:
	var id: int = _body(Vector2(100.0, 100.0), 0)
	_party.look(_table, 0b0001)
	_party.step(0.016)
	(_table.node_of(id) as Node2D).global_position = Vector2(7000.0, 300.0)
	_party.hidden_seats = 0b0001
	_party.look(_table, 0b0001)
	_party.step(0.016)
	check_equal(_camera.position, Vector2(7000.0, 300.0), "its view dark: the camera is on it at once")
	check(is_equal_approx(_zoom(_camera), PartyCameraScript.MAX_ZOOM), "at the default zoom (%f)" % _zoom(_camera))


func test_it_jumps_only_when_everyone_it_holds_is_in_the_dark() -> void:
	_body(Vector2(100.0, 100.0), 0)
	var id: int = _body(Vector2(100.0, 100.0), 1)
	_party.look(_table, 0b0011)
	(_table.node_of(id) as Node2D).global_position = Vector2(500.0, 100.0)
	_party.hidden_seats = 0b0010
	_party.look(_table, 0b0011)
	_party.step(0.016)
	check(_camera.position.x < 200.0, "one seat still sees it: eased (%f)" % _camera.position.x)
	# A seat joined with no wizard in the world yet has no view to go dark.
	_party.hidden_seats = 0b0011
	_party.look(_table, 0b1011)
	_party.step(0.016)
	check_equal(_camera.position, Vector2(300.0, 100.0), "both in the dark: jumped to, whoever else waits for a wizard")


func test_it_never_zooms_out_past_its_widest_after_a_far_move() -> void:
	var id: int = _body(Vector2(100.0, 100.0), 0)
	_party.look(_table, 0b0001)
	(_table.node_of(id) as Node2D).global_position = Vector2(7000.0, 300.0)
	var widest: float = 0.0
	var jump: float = 0.0
	for frame in 120:
		var before: float = _zoom(_camera)
		_party.look(_table, 0b0001)
		_party.step(0.016)
		jump = maxf(jump, absf(_zoom(_camera) - before))
		widest = maxf(widest, _party.visible_rect().size.x)
	check(widest <= 640.0 / PartyCameraScript.MIN_ZOOM + 0.5, "in the light too, no wider than MIN_ZOOM (%f px)" % widest)
	check(jump < 0.05, "and never by a jump, not as the wizard comes within reach either (%f)" % jump)
	check(_camera.position.distance_to(Vector2(7000.0, 300.0)) < 1.0, "and it gets there")


## A seat here with no wizard yet sees the others' (online): its own view is lit, whatever goes dark for them.
func test_it_never_jumps_for_others_in_the_dark() -> void:
	var id: int = _body(Vector2(100.0, 100.0), 1)
	_party.look(_table, 0b0001)
	(_table.node_of(id) as Node2D).global_position = Vector2(500.0, 100.0)
	_party.hidden_seats = 0b0010
	_party.look(_table, 0b0001)
	_party.step(0.016)
	check(_camera.position.x > 100.0 and _camera.position.x < 300.0, "eased (%f)" % _camera.position.x)


func test_a_new_room_is_jumped_to() -> void:
	var id: int = _body(Vector2(100.0, 100.0), 0)
	_party.look(_table, 0)
	(_table.node_of(id) as Node2D).global_position = Vector2(800.0, 500.0)
	_party.room_entered()
	_party.look(_table, 0)
	check_equal(_camera.position, Vector2(800.0, 500.0), "no easing across a new room")


## The default zoom (the owner, 2026-11-25 on ART0; 0.8 from 2026-11-23): one wizard is seen at 1, and an enemy body in the
## table is no wizard: only the seats' own bodies and the actors they drive are held.
func test_one_wizard_is_seen_at_the_default_zoom_and_an_enemy_is_not_held() -> void:
	_body(Vector2(100.0, 100.0), 0)
	_body(Vector2(1400.0, 100.0))
	_party.look(_table, 0b0001)
	_party.snap()
	check(is_equal_approx(PartyCameraScript.MAX_ZOOM, 1.0), "the default zoom is 1: every art pixel shows")
	check(is_equal_approx(_zoom(_camera), PartyCameraScript.MAX_ZOOM), "one wizard: the default zoom (%f)" % _zoom(_camera))
	check_equal(_camera.position, Vector2(100.0, 100.0), "on the wizard, not between it and the enemy")
	_party.look(_table, 0)
	check_equal(_party.target_position, Vector2(100.0, 100.0), "nor with no seat here: everyone held is every seat's wizard")


## A room smaller than the default picture (640 x 360 at PictureGrid.SIZE) is seen closer: never
## past its edge.
func test_a_room_smaller_than_the_default_picture_is_seen_closer() -> void:
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = 512
	_camera.limit_bottom = 288
	_body(Vector2(100.0, 100.0), 0)
	_party.look(_table, 0b0001)
	_party.snap()
	check(is_equal_approx(_zoom(_camera), 1.25), "a room 512 x 288 fills the picture (%f)" % _zoom(_camera))
	check(Rect2(0.0, 0.0, 512.0, 288.0).grow(0.01).encloses(_party.visible_rect()), "nothing past the room is shown: %s" % _party.visible_rect())


## The camera's zoom as the cameras count it: the world SIZE of a picture shows at zoom 1
## (core/display/picture_grid.gd), whatever the picture's size.
func _zoom(camera: Camera2D) -> float:
	return camera.zoom.x / float(PictureGrid.scale_in(camera.get_viewport() if camera.is_inside_tree() else null))


## The pull-out Feel may ask for a while (hub awakening HA5's reveal): the view eases out to at least
## `pull_zoom`, never past the camera's limits, and back once it is let go.
func test_a_pull_out_eases_out_within_the_limits_and_back() -> void:
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = 1600
	_camera.limit_bottom = 1088
	_body(Vector2(800.0, 450.0), 0)
	_party.look(_table, 0b0001)
	_party.snap()
	check(is_equal_approx(_zoom(_camera), PartyCameraScript.MAX_ZOOM), "one wizard: the default zoom")
	_party.pull_zoom = 0.6
	_party.look(_table, 0b0001)
	check(is_equal_approx(_party.target_zoom, 0.6), "heads out to the pull (%f)" % _party.target_zoom)
	var zooms: Array[float] = []
	for i in 120:
		_party.step(1.0 / 60.0)
		zooms.append(_zoom(_camera))
		check(Rect2(0.0, 0.0, 1600.0, 1088.0).grow(0.01).encloses(_party.visible_rect()), "never past the limits: %s" % _party.visible_rect())
	check(zooms[1] < zooms[0] and zooms[0] < PartyCameraScript.MAX_ZOOM, "eased, not jumped: %s" % [zooms.slice(0, 3)])
	check(absf(zooms[-1] - 0.6) < 0.01, "out to about 0.6 (%f)" % zooms[-1])
	_party.pull_zoom = 0.3
	_party.look(_table, 0b0001)
	check(_party.target_zoom >= PartyCameraScript.MIN_ZOOM, "never past its floor (%f)" % _party.target_zoom)
	_party.pull_zoom = PartyCameraScript.MAX_ZOOM
	for i in 120:
		_party.step(1.0 / 60.0)
	check(absf(_zoom(_camera) - PartyCameraScript.MAX_ZOOM) < 0.01, "and back once let go (%f)" % _zoom(_camera))


## A scene Feel asks it to hold (the Magician's stage): the view moves over to it at the same zoom, and
## never so far that the wizards lose their margin.
func test_a_scene_is_held_too_as_far_as_the_party_allows() -> void:
	_body(Vector2(1000.0, 1000.0), 0)
	_party.scene = Rect2(890.0, 760.0, 220.0, 230.0)
	_party.look(_table, 0b0001)
	# The picture is 640 x 360 of the world at that zoom.
	check_equal(_party.target_zoom, PartyCameraScript.MAX_ZOOM, "no zoom for it")
	check(_party.target_position.y - 180.0 <= 760.0 and _party.target_position.y < 1000.0, "the stage is in the picture: %s" % _party.target_position)
	_party.scene = Rect2(890.0, 0.0, 220.0, 230.0)
	_party.look(_table, 0b0001)
	check(absf(_party.target_position.y + 180.0 - 1000.0 - PartyCameraScript.CAMERA_MARGIN) < 0.1, "one far off is leaned to only as far as the wizard's margin: %s" % _party.target_position)
	_party.scene = Rect2()
	_party.look(_table, 0b0001)
	check_equal(_party.target_position, Vector2(1000.0, 1000.0), "without one, on the wizard")

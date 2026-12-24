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


func test_a_seat_joining_here_is_eased_to_and_never_out_of_the_picture() -> void:
	_body(Vector2(100.0, 100.0), 0)
	_body(Vector2(700.0, 100.0), 1)
	_party.look(_table, 0b0001)
	check_equal(_camera.position, Vector2(100.0, 100.0), "the first view is jumped to")
	_party.look(_table, 0b0011)
	_party.step(0.016)
	check(_camera.position.x > 100.0 and _camera.position.x < 400.0, "the camera eases towards both (%f)" % _camera.position.x)
	check(_party.visible_rect().has_point(Vector2(700.0, 100.0)) and _party.visible_rect().has_point(Vector2(100.0, 100.0)), "and both are in the picture meanwhile")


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


func test_it_leans_up_to_a_tall_boss_and_never_off_the_party() -> void:
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = 1600
	_camera.limit_bottom = 1088
	_body(Vector2(800.0, 500.0), 0)
	_party.look(_table, 0b0001)
	var level: Vector2 = _party.target_position
	_party.lean_to = 400.0
	_party.look(_table, 0b0001)
	check_equal(_party.target_position, level, "a head in the picture already: no lean")
	var half: float = _party.visible_rect().size.y * 0.5
	_party.lean_to = level.y - half
	_party.look(_table, 0b0001)
	check(is_equal_approx(level.y - _party.target_position.y, PartyCameraScript.BAR / _party.target_zoom), "a head at the edge comes out from under the bar (%s)" % _party.target_position)
	_party.lean_to = -5000.0
	_party.look(_table, 0b0001)
	check(500.0 <= _party.target_position.y + half - PartyCameraScript.CAMERA_MARGIN / _party.target_zoom + 0.01, "the wizard keeps its margin (%s)" % _party.target_position)
	_party.lean_to = INF
	_party.look(_table, 0b0001)
	check_equal(_party.target_position, level, "no boss: level")

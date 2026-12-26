extends "res://tests/support/suite.gd"
## The skulls of the last place's door (gameplay/feel/boss_skulls.gd): one a boss told, dark while it stands;
## a boss fallen lights its own with a small flare, the last one makes all of them blaze once; what is told
## again (a restore, a late joiner) stands as it is. Nothing changes in one jump, and the row is as long as
## the list told, along any door. On a bus of its own.

const SkullsScript := preload("res://gameplay/feel/boss_skulls.gd")
const MouthLooksScript := preload("res://gameplay/feel/mouth_looks.gd")
const DT: float = 1.0 / 60.0
const ROOM: int = 7
const MOUTH: Rect2 = Rect2(100.0, 200.0, 80.0, 8.0)

var bus: EventBus
var skulls: SkullsScript


func before_each() -> void:
	super.before_each()
	bus = own(EventBus.new()) as EventBus
	skulls = SkullsScript.new()
	skulls.bind(bus)


func _tell(down: Array[int], again: bool = false, way: Vector2 = Vector2.UP, mouth: Rect2 = MOUTH) -> void:
	bus.last_door_shown.emit(ROOM, mouth, way, PackedByteArray(down), again)
	ViewLater.run()


## Every look of every skull now: how lit, how flared, how large the blaze.
func _looks() -> PackedFloat32Array:
	var out := PackedFloat32Array([skulls.blaze()])
	for skull in skulls.count():
		out.append_array([skulls.light_of(skull), skulls.flare_of(skull)])
	return out


## Stepped until still: the most any look changed in a frame, and the largest blaze seen.
func _play() -> Vector2:
	var most := Vector2.ZERO
	var was: PackedFloat32Array = _looks()
	for frame in 600:
		if not skulls.is_moving():
			return most
		skulls.step(DT)
		var now: PackedFloat32Array = _looks()
		for at in now.size():
			most.x = maxf(most.x, absf(now[at] - was[at]))
		most.y = maxf(most.y, now[0])
		was = now
	check(false, "it comes to rest")
	return most


func test_one_dark_skull_a_boss_until_it_falls() -> void:
	_tell([0, 0, 0], true)
	check_equal(skulls.count(), 3, "one a boss")
	for skull in 3:
		check_equal(skulls.light_of(skull), 0.0, "dark")
	check(not skulls.is_moving(), "still")
	_tell([0, 1, 0])
	check(skulls.is_moving(), "the second boss fell: its skull lights")
	check_equal(skulls.light_of(1), 0.0, "from the dark look")
	var most: Vector2 = _play()
	check(most.x > 0.0 and most.x < 0.15, "eased, never a jump (%.3f a frame)" % most.x)
	check_equal(most.y, 0.0, "no blaze while one stands")
	check_equal([skulls.light_of(0), skulls.light_of(1), skulls.light_of(2)], [0.0, 1.0, 0.0], "its own alone is lit")
	check_equal(skulls.flare_of(1), 0.0, "its flare over")


func test_the_last_one_makes_them_all_blaze_once() -> void:
	_tell([1, 0, 1, 1], true)
	_tell([1, 1, 1, 1])
	var most: Vector2 = _play()
	check(most.x < 0.15, "eased (%.3f a frame)" % most.x)
	check(most.y > 0.95, "a whole blaze")
	check_equal(skulls.blaze(), 0.0, "and over")
	check_equal(skulls.light_of(0), 1.0, "still lit after it")


func test_told_again_they_stand_as_they_are() -> void:
	_tell([1, 1, 0, 1], true)
	check_equal([skulls.light_of(0), skulls.light_of(2)], [1.0, 0.0], "a late joiner sees who is down at once")
	check(not skulls.is_moving(), "with no flare")
	_tell([1, 1, 1, 1], true)
	check(not skulls.is_moving(), "nor a blaze for a door open already")
	_tell([1, 1, 0, 1], true)
	check_equal(skulls.light_of(2), 0.0, "restored to before it fell: dark again")
	_tell([], true)
	check_equal(skulls.count(), 0, "a world without a last place has none")


func test_settled_nothing_plays() -> void:
	_tell([0, 0], true)
	_tell([1, 1])
	skulls.settle()
	check(not skulls.is_moving(), "a shut map plays nothing later")
	check_equal(skulls.light_of(1), 1.0, "it is lit")


func test_the_row_stands_past_the_door_along_it() -> void:
	for many in [1, 3, 4, 6]:
		var down: Array[int] = []
		down.resize(many)
		_tell(down, true)
		var first: Vector2 = skulls.middle_of(0)
		var last: Vector2 = skulls.middle_of(many - 1)
		check_equal((first + last) * 0.5, Vector2(MOUTH.get_center().x, MOUTH.position.y - SkullsScript.PAST), "%d: centred past the door" % many)
		check_equal(last.x - first.x, (many - 1) * (SkullsScript.SIDE + SkullsScript.GAP), "%d: beside each other" % many)
	_tell([0, 0, 0, 0], true, Vector2.LEFT, Rect2(100.0, 200.0, 8.0, 80.0))
	check(skulls.middle_of(3).y > skulls.middle_of(0).y and skulls.middle_of(3).x == 100.0 - SkullsScript.PAST, "a side wall's: up and down it")


func test_at_a_place_of_their_own_they_stand_left_to_right() -> void:
	_tell([0, 0, 0], true, Vector2.LEFT, Rect2(100.0, 200.0, 8.0, 80.0))
	skulls.spot = Vector2(500.0, 40.0)
	check_equal(skulls.middle_of(1), Vector2(500.0, 40.0), "the row's middle there")
	check_equal(skulls.middle_of(2) - skulls.middle_of(0), Vector2(SkullsScript.SPOT_PITCH * 2.0, 0.0), "side by side, whatever way the door faces")


func test_on_a_map_they_rise_in_and_sink_by_rows() -> void:
	_tell([0, 1], true)
	check(not skulls.is_map_moving(false), "the room before the door not drawn: none")
	for row in SkullsScript.MAP_SIDE:
		check(skulls.is_map_moving(true), "drawn now")
		skulls.step_map(DT, true)
		check_equal(skulls.map_rows, row + 1, "a row a step")
	check(not skulls.is_map_moving(true), "whole")
	_tell([], true)
	skulls.settle_map(true)
	check_equal(skulls.map_rows, 0, "no door: none")


func test_the_picture_is_whole() -> void:
	check_equal(SkullsScript.HALF.size(), int(SkullsScript.SIDE) * ArtDetail.DETAIL, "its height at the art's detail")
	for line: String in SkullsScript.HALF:
		check_equal(line.length() * 2, SkullsScript.HALF.size(), "a half as wide")
		for at in line.length():
			check("Osblec.".contains(line[at]), "a known pixel (%s)" % line[at])


func test_the_map_s_picture_is_a_square_of_its_side() -> void:
	check_equal(SkullsScript.MAP_PICTURE.size(), SkullsScript.MAP_SIDE, "its rows")
	for line: String in SkullsScript.MAP_PICTURE:
		check_equal(line.length(), SkullsScript.MAP_SIDE, "its columns")


## The place a room keeps for them is found as they are drawn, and let go with the room.
func test_the_world_s_row_goes_to_the_room_s_own_place() -> void:
	var looks := own(MouthLooksScript.new()) as MouthLooksScript
	root.add_child(looks)
	looks.bind(bus)
	_tell([0, 1], true)
	var marker := own(Marker2D.new()) as Marker2D
	marker.position = Vector2(320.0, 64.0)
	marker.add_to_group(SkullsScript.SPOT_GROUP)
	root.add_child(marker)
	looks.call(&"_place_skulls")
	check_equal(looks.skulls().spot, marker.position, "at the marker")
	marker.remove_from_group(SkullsScript.SPOT_GROUP)
	looks.call(&"_place_skulls")
	check(not looks.skulls().spot.is_finite(), "gone: past the mouth")


## The world's own, on the mouths' look: told and stepped by it, without any mouth on a grid.
func test_the_door_in_the_world_plays_them() -> void:
	var looks := own(MouthLooksScript.new()) as MouthLooksScript
	root.add_child(looks)
	looks.bind(bus)
	_tell([0, 1], true)
	_tell([1, 1])
	check(looks.skulls().is_moving(), "the last one lights")
	for frame in 180:
		looks.step(DT, null)
	check(not looks.skulls().is_moving() and looks.skulls().light_of(0) == 1.0, "and is lit")

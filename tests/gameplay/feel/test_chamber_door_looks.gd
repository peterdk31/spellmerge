extends "res://tests/support/suite.gd"
## A chamber run's doors as the view draws them (docs/milestones/chamber-runs.md, CH1d;
## gameplay/feel/chamber_door_looks.gd): from the bus alone, every change over frames, never in one jump.

const LooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const FrameScript := preload("res://gameplay/feel/chamber_door_frame.gd")
const EventsScript := preload("res://core/events/events.gd")

const AREA: Rect2 = Rect2(Vector2(200.0, 40.0), Vector2(40.0, 64.0))
const EAST: Vector2 = Vector2.RIGHT
const FRAME: float = 1.0 / 60.0

var _bus: EventsScript = null
var _looks: LooksScript = null


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = LooksScript.new()
	root.add_child(own(_looks))
	_looks.set_process(false)
	_looks.bind(_bus)


func _tell(lit: bool, seats: int = 0) -> void:
	_bus.chamber_door_shown.emit(0, AREA, EAST, &"fight", lit, seats)


func _until_still(most: int = 120) -> int:
	var frames: int = 0
	while frames < most and _looks.advance(FRAME):
		frames += 1
	return frames


func test_a_door_lights_over_frames() -> void:
	_tell(false)
	check_equal(_looks.doors(), 1, "the door is drawn")
	check_equal(_looks.light_of(0), 0.0, "shut and dark")
	_tell(true)
	check_equal(_looks.light_of(0), 0.0, "no jump as it is told")
	check(_until_still() >= 10, "it lights over many frames")
	check_equal(_looks.light_of(0), 1.0, "lit")


func test_each_wizard_at_it_has_a_lamp() -> void:
	_tell(true)
	_until_still()
	_tell(true, 0b101)
	_looks.advance(FRAME)
	check(_looks.lamp_of(0, 0) > 0.0 and _looks.lamp_of(0, 0) < 1.0, "a lamp grows in")
	_until_still()
	check_equal([_looks.lamp_of(0, 0), _looks.lamp_of(0, 1), _looks.lamp_of(0, 2)], [1.0, 0.0, 1.0], "the seats' at it, no other's")


func test_only_the_leading_door_fills_with_the_count() -> void:
	_tell(true)
	_bus.chamber_door_shown.emit(1, AREA, -EAST, &"shop", true, 0)
	_bus.chamber_vote_shown.emit(0, 0.5, false)
	_until_still()
	check_equal([_looks.fill_of(0), _looks.fill_of(1)], [0.5, 0.0], "the first leads")
	_bus.chamber_vote_shown.emit(1, 0.75, false)
	_until_still()
	check_equal([_looks.fill_of(0), _looks.fill_of(1)], [0.0, 0.75], "then the second")
	_bus.chamber_vote_shown.emit(-1, 0.0, false)
	_until_still()
	check_equal([_looks.fill_of(0), _looks.fill_of(1)], [0.0, 0.0], "the count stopped")


func test_a_held_count_goes_over_to_the_held_shade_over_frames() -> void:
	_tell(true)
	_bus.chamber_vote_shown.emit(0, 0.5, false)
	_until_still()
	_bus.chamber_vote_shown.emit(0, 0.5, true)
	_looks.advance(FRAME)
	check(_looks.hold() > 0.0 and _looks.hold() < 1.0, "no jump")
	_until_still()
	check_equal(_looks.hold(), 1.0, "held")


func test_told_again_after_a_restore_it_is_drawn_as_it_stands() -> void:
	_bus.chamber_door_shown.emit(-1, Rect2(), Vector2.ZERO, &"", true, 0)
	_tell(true, 0b1)
	_bus.chamber_vote_shown.emit(0, 0.5, false)
	check_equal([_looks.light_of(0), _looks.lamp_of(0, 0), _looks.fill_of(0)], [1.0, 1.0, 0.5], "at once, as it stood")


func test_door_minus_one_forgets_them_all() -> void:
	_tell(true)
	_bus.chamber_door_shown.emit(-1, Rect2(), Vector2.ZERO, &"", false, 0)
	check_equal(_looks.doors(), 0, "none left")


func test_a_frame_stands_on_the_lip() -> void:
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var box: Rect2 = FrameScript.box_of(AREA, way)
		check(box.intersection(AREA).get_area() < AREA.get_area() * 0.4, "it leaves most of the floor to vote on free: %s" % way)
		check((box.get_center() - AREA.get_center()).dot(way) > 0.0, "on the door's way: %s" % way)


## A world as Flow's: its bodies sorted by where they stand.
func _world() -> Node2D:
	var world := own(Node2D.new()) as Node2D
	world.y_sort_enabled = true
	root.add_child(world)
	return world


## Every body on the floor of a door leading `way`: over its frame (true) or behind it.
func _over(way: Vector2, at: Vector2) -> bool:
	return at.y > FrameScript.stand_of(AREA, way).y


func test_a_frame_stands_among_the_bodies() -> void:
	var world: Node2D = _world()
	_tell(true)
	_looks.stand_in(world)
	_looks.stand_in(world)
	check_equal(world.get_child_count(), 1, "one frame a door, once")
	var frame := world.get_child(0) as Node2D
	check_equal([frame.z_index, frame.top_level, frame.y_sort_enabled], [0, false, false], "sorted with them")
	check_equal(frame.position, FrameScript.stand_of(AREA, EAST), "by where it stands")
	_bus.chamber_door_shown.emit(-1, Rect2(), Vector2.ZERO, &"", false, 0)
	check(frame.is_queued_for_deletion(), "gone with its door")


func test_a_frame_comes_to_the_wizards_world_as_the_frame_sees_them() -> void:
	var game := Fixture.new(root)
	var body: Actor = game.prop(Vector2(150.0, 60.0))
	game.table.set_driver(body.id, ActorsScript.TEAM_WIZARDS, 0)
	game.table.set_home(body.id, 0)
	_tell(true)
	_looks.see(game.table)
	var frame: Node2D = _looks.find_door(0).frame
	check(frame != null and frame.get_parent() == body.get_parent(), "it stands where the wizard does")
	_looks.see(game.table)
	check(_looks.find_door(0).frame == frame, "once")
	frame.free()
	game.free_all()


func test_a_frame_nobody_has_seen_is_not_drawn() -> void:
	_looks.unseen = UnseenMaskScript.new()
	_looks.unseen.lay([AREA] as Array[Rect2])
	_tell(true)
	_looks.stand_in(_world())
	check(not _looks.find_door(0).frame.visible, "hidden with its place")
	_looks.unseen.lay([] as Array[Rect2])
	_looks._draw()
	check(_looks.find_door(0).frame.visible, "drawn once its place is seen")


func test_a_frame_whose_world_went_stands_in_the_next() -> void:
	var first := Node2D.new()
	root.add_child(first)
	_tell(true)
	_looks.stand_in(first)
	first.free()
	_until_still()
	var world: Node2D = _world()
	_looks.stand_in(world)
	check_equal(world.get_child_count(), 1, "it stands again")


func test_who_is_over_whom_at_a_frame() -> void:
	var middle: Vector2 = AREA.get_center()
	for corner: Vector2 in [AREA.position, AREA.end, middle]:
		check(_over(Vector2.UP, corner), "a door up: everybody on its floor is before it (%s)" % corner)
		check(not _over(Vector2.DOWN, corner), "a door down: everybody on its floor is behind it (%s)" % corner)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		check(_over(way, middle), "a door at a side: who is in its doorway is over it")
		check(not _over(way, Vector2(middle.x, AREA.position.y - 8.0)), "who stands farther up than its lintel is behind it")


func test_a_door_down_covers_no_more_than_feet() -> void:
	check(FrameScript.box_of(AREA, Vector2.DOWN).position.y >= AREA.end.y, "its lintel is at the floor's edge")


func test_the_leading_door_stands_out_and_the_others_step_back() -> void:
	_tell(true)
	_bus.chamber_door_shown.emit(1, AREA, -EAST, &"shop", true, 0)
	_bus.chamber_vote_shown.emit(0, 0.1, false)
	_looks.advance(FRAME)
	check(_looks.find_door(0).lead > 0.0 and _looks.find_door(0).lead < 1.0, "no jump")
	_until_still()
	check_equal([_looks.find_door(0).lead, _looks.find_door(0).dim], [1.0, 0.0], "the leader")
	check_equal([_looks.find_door(1).lead, _looks.find_door(1).dim], [0.0, 1.0], "the other")


func test_the_doors_sound_once_as_they_light_and_at_each_vote() -> void:
	var heard: Array[StringName] = []
	_looks.sound = func(id: StringName, _at: Vector2 = Vector2.INF) -> void: heard.append(id)
	_tell(false)
	check_equal(heard, [] as Array[StringName], "shut: nothing")
	_tell(true)
	_bus.chamber_door_shown.emit(1, AREA, -EAST, &"shop", true, 0)
	check_equal(heard, [LooksScript.LIT_SOUND] as Array[StringName], "one sound for the room's doors")
	_tell(true, 0b1)
	_tell(true, 0b11)
	_tell(true, 0b10)
	check_equal(heard.count(LooksScript.VOTE_SOUND), 2, "one a wizard stepping up, none stepping away")
	heard.clear()
	_bus.chamber_door_shown.emit(-1, Rect2(), Vector2.ZERO, &"", true, 0)
	_tell(true, 0b1)
	check_equal(heard, [] as Array[StringName], "nothing told after a restore")

extends "res://tests/support/suite.gd"
## The nap of a staff that nods off after its row (`StaffNap`), and the Favourite as a staff (content/wizard/staffs/
## favourite_staff): its face rides its own head whichever way it points, and it sleeps just as long as it cannot cast.
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const FAVOURITE := preload("res://content/wizard/staffs/favourite_staff/favourite_staff.tres")
const CURL := preload("res://content/wizard/staffs/curl/curl.tres")
const STEP: float = 1.0 / 60.0

var _world: WizardFixture


func before_each() -> void:
	LookCues.clear()
	_world = WizardFixture.new(root)


func after_each() -> void:
	_world.free_all()
	LookCues.clear()


func _wizard(cards: Array[StringName] = [&"bolt"]) -> Actor:
	return _world.wizard(0, Vector2(100.0, 100.0), [cards, [&"bolt"], [], []], null, true, [FAVOURITE, CURL, CURL, CURL] as Array[StaffBase])


func test_it_goes_down_and_up_without_a_jump_and_is_up_before_its_rest_is_over() -> void:
	var nap := StaffNap.new()
	var last: float = 0.0
	var falls: int = 0
	var wakes: int = 0
	for tick in 200:
		var rest: float = maxf(3.0 - tick * STEP, 0.0)
		nap.step(STEP, rest)
		falls += int(nap.fell)
		wakes += int(nap.woke)
		check(absf(nap.sunk() - last) < 0.15, "no jump (%.2f to %.2f)" % [last, nap.sunk()])
		last = nap.sunk()
		if rest > StaffNap.UP and rest < 3.0 - StaffNap.DOWN - STEP:
			check(nap.is_shut() and nap.sunk() == 1.0, "asleep with %.2f s left" % rest)
	check_equal([falls, wakes], [1, 1], "once each")
	check(nap.is_awake(), "and awake at the end")


func test_it_says_how_much_of_its_rest_is_left() -> void:
	var nap := StaffNap.new()
	nap.step(STEP, 3.0)
	check_equal(nap.left(), 1.0, "all of it")
	nap.step(STEP, 1.5)
	check(is_equal_approx(nap.left(), 0.5), "half of it (%.2f)" % nap.left())
	nap.step(STEP, 0.0)
	check_equal(nap.left(), 0.0, "none")
	nap.step(STEP, 2.0)
	check_equal(nap.left(), 1.0, "and all of the next")


func test_its_head_sinks_to_the_floor_whichever_way_it_points() -> void:
	var nap := StaffNap.new()
	nap.settle(2.0)
	for left: bool in [false, true]:
		for column in 16:
			var way := Vector2.from_angle(column * TAU / 16.0)
			var turned: Vector2 = way.rotated(nap.turn(way, left))
			check(turned.y >= way.y - 0.001, "pointing %s it sinks, never rises (%s)" % [way, turned])
	check(Vector2.UP.rotated(nap.turn(Vector2.UP, false)).x > 0.3, "straight up it sinks to the side it faces")
	check(Vector2.UP.rotated(nap.turn(Vector2.UP, true)).x < -0.3, "either side")


func test_its_face_rides_its_head_and_no_other_staff_s_does() -> void:
	var body: Actor = _wizard()
	var face := body.get_node(^"Face") as Face
	var sprite := body.get_node(^"Sprite") as Sprite2D
	for column in 16:
		_world.input.send_virtual_aim(0, Vector2.from_angle(column * TAU / 16.0))
		_run(1.0)
		var head: Vector2 = sprite.transform * ArtDetail.to_art(sprite.texture, StaffLook.tip_of(column, FAVOURITE.face_at))
		check(face.eyes_box().get_center().distance_to(head) < 2.0, "aimed %d its eyes are on its head (%s, %s)" % [column, face.eyes_box().get_center(), head])
	check_equal(face.rides_at, FAVOURITE.face_at, "it rides")
	_cast(&"staff_2")
	check_equal(face.rides_at, 0.0, "the curl's floats beside it")


func test_it_sleeps_while_it_rests_and_wakes_to_cast_and_another_staff_goes_on() -> void:
	var body: Actor = _wizard()
	var look: StaffLook = WizardFixture.look(body)
	var face := body.get_node(^"Face") as Face
	_run(0.2)
	_cast(&"staff_1")
	_run(1.0)
	check(_world.spells.cooldown_left(body.id, 0) > 1.0, "its cooldown runs")
	check(face.asleep and look._nap.sunk() > 0.9, "after its last card it sleeps")
	_run(3.0)
	check(not face.asleep and look._nap.is_awake(), "and it is awake again once it can cast")
	var heard: Array[StringName] = []
	LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: heard.append(cue))
	check_equal(heard, [&"favourite_nods", &"favourite_wakes"] as Array[StringName], "each heard once")
	_cast(&"staff_1")
	_run(1.0)
	var shots: int = _world.projectiles.get_count()
	_cast(&"staff_2")
	check(look.shown_staff() == 1 and not face.asleep, "while it sleeps another staff is drawn, awake")
	check(_world.projectiles.get_count() > shots, "and casts")
	_run(1.0)
	check(look._marks._dial_shown == 0.0, "and no ring of beads is left under it")


func test_the_ring_of_beads_goes_when_it_wakes_and_goes_on_where_it_was() -> void:
	var marks := own(StaffMarks.new()) as StaffMarks
	marks.dial(0.5, 1.0)
	marks.step(0.05, Vector2.ZERO)
	check(marks.playing and marks._dial_shown == 1.0, "told, it shows")
	marks.step(0.05, Vector2.ZERO)
	check(marks._dial_shown > 0.0 and marks._dial_shown < 1.0, "untold, it fades")
	for step in 6:
		marks.step(0.05, Vector2.ZERO)
	check(not marks.playing, "and plays no more")
	var nap := StaffNap.new()
	nap.settle(1.5, 3.0)
	check_equal(nap.left(), 0.5, "back in the hand it is half way through its rest")


## Press `button` until its cast has left, and let it go.
func _cast(button: StringName) -> void:
	_world.hold(0, button)
	_run(0.5)
	_world.release(0, button)


func _run(seconds: float) -> void:
	_world.run(ceili(seconds / WizardFixture.STEP), false)

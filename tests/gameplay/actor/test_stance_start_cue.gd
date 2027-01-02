extends "res://tests/support/suite.gd"
## The cue a stance asks for as its moment begins (`StaffStance.start_cue`, `StancePlayer`): once a moment, and never
## again for one that was under way as a snapshot gave the body its state back. Drawn and heard only.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = 1.0 / 60.0
const CUE: StringName = &"test_begins"

var _world: AiFixture
var _body: Actor
var _player: StancePlayer
var _motion: StaffMotion


func before_each() -> void:
	_world = AiFixture.new(root)
	_body = _world.imp()
	var stance := StaffStance.new()
	stance.when = StaffStance.When.WINDS
	stance.start_cue = CUE
	stance.cue_ahead = 6.0
	stance.cue_up = 20.0
	_player = StancePlayer.new([stance] as Array[StaffStance])
	_motion = StaffMotion.new(StaffManner.new())
	LookCues.clear()


func after_each() -> void:
	LookCues.clear()
	_world.free_all()


## `count` frames in its moment (`on`) or out of it; where its cue was asked for meanwhile.
func _asked(count: int, on: bool) -> Array[Vector2]:
	for i in count:
		_player.step(STEP, _body, _motion, on, 0.5)
	var out: Array[Vector2] = []
	LookCues.play(func(cue: StringName, actor: int, at: Vector2, _way: Vector2, _size: float) -> void:
		if cue == CUE and actor == _body.id:
			out.append(at))
	return out


func test_it_is_asked_for_once_as_each_moment_begins() -> void:
	check_equal(_asked(5, false).size(), 0, "none before")
	var first: Array[Vector2] = _asked(1, true)
	check_equal(first.size(), 1, "as it begins")
	if not first.is_empty():
		check(first[0].is_equal_approx(BodyView.drawn_of(_body) + _body.seen.aim * 6.0 - Vector2(0.0, 20.0)), "along its aim and at its height (%s)" % first[0])
	check_equal(_asked(30, true).size(), 0, "not again while it lasts")
	check_equal(_asked(60, false).size(), 0, "nor as it ends")
	check_equal(_asked(10, true).size(), 1, "and once at the next")


func test_one_that_begins_while_the_last_eases_out_is_heard() -> void:
	_asked(5, false)
	check_equal(_asked(30, true).size(), 1, "the first")
	_asked(2, false)
	check_equal(_asked(10, true).size(), 1, "and the next, right after it")


func test_a_moment_under_way_is_not_heard_again_after_a_restore() -> void:
	_asked(5, false)
	check_equal(_asked(10, true).size(), 1, "it began")
	_player.forget()
	check_equal(_asked(30, true).size(), 0, "restored in the middle of it, it is silent")
	_asked(60, false)
	check_equal(_asked(10, true).size(), 1, "the next one is heard")


func test_a_body_first_drawn_in_its_moment_is_silent() -> void:
	check_equal(_asked(10, true).size(), 0, "it began before anybody saw it")

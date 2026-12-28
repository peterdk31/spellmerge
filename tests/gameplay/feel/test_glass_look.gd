extends "res://tests/support/suite.gd"
## The Singing Glass over its user's head (gameplay/feel/glass_look.gd): it comes up, goes with its user, breaks as the
## shots burst and is gone; two at once are two; and it never follows another body that took its user's id.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const LookScript := preload("res://gameplay/feel/glass_look.gd")
const FRAME: float = 1.0 / 60.0
## As the relic's own (content/relics/singing_glass/shatter.tres).
const STANDS: float = 0.45
## The farthest it may come up in a frame.
const STEP: float = 2.5

var fx: Fixture
var _look: LookScript
var _broke: Array[Vector2] = []


func before_each() -> void:
	fx = Fixture.new(root)
	_look = LookScript.new()
	_look.play_cue = func(cue: StringName, _actor: int, at: Vector2, _way: Vector2, _size: float) -> void:
		if cue == LookScript.BREAKS_CUE:
			_broke.append(at)
	root.add_child(_look)
	_broke.clear()


func after_each() -> void:
	_look.free()
	fx.free_all()


func _frames(seconds: float) -> void:
	for n in roundi(seconds / FRAME):
		_look.step(fx.actors, FRAME)


func test_it_stands_over_its_user_and_breaks_once() -> void:
	var body: Actor = fx.imp(Vector2(200.0, 200.0), Fixture.staffed([]))
	_look.show_glass(body.id, body.place(), STANDS)
	check_equal(_look.count(), 1, "a glass is up")
	var last: Vector2 = _look.place_of(0)
	for n in roundi(STANDS / FRAME) - 1:
		_look.step(fx.actors, FRAME)
		check(_look.place_of(0).distance_to(last) < STEP, "it comes up without a jump")
		last = _look.place_of(0)
	check(last.y < body.place().y - 20.0 and absf(last.x - body.place().x) < 1.0, "over its user's head: %s" % last)
	check(_broke.is_empty(), "whole until the shots burst")
	_frames(0.1)
	check_equal(_broke.size(), 1, "it breaks once")
	check_equal(_look.count(), 0, "and nothing of it is left")


func test_two_at_once_are_two_and_a_gone_user_s_breaks_where_it_stood() -> void:
	var one: Actor = fx.imp(Vector2(200.0, 200.0), Fixture.staffed([]))
	_look.show_glass(one.id, one.place(), STANDS)
	_look.show_glass(-1, Vector2(50.0, 50.0), STANDS)
	check_equal(_look.count(), 2, "one each")
	_frames(STANDS + 0.1)
	check_equal(_broke.size(), 2, "both break")
	check(_broke.any(func(at: Vector2) -> bool: return at.distance_to(Vector2(50.0, 50.0 - LookScript.UP)) < 1.0), "one with no body, where it was shown")

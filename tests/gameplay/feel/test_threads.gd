extends "res://tests/support/suite.gd"
## The thread between a body and the one it is tied to (gameplay/feel/threads.gd; the owner,
## 2026-12-22): it grows out, takes the colour of the element lent, and as its body falls or is let go
## it snaps over frames, the others staying; nothing appears or goes in one jump.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ThreadsScript := preload("res://gameplay/feel/threads.gd")

const FRAME: float = 1.0 / 60.0

var _world: Fixture
var _threads: ThreadsScript
var _near: NearBodiesScript


func before_each() -> void:
	_world = Fixture.new(root)
	_threads = own(ThreadsScript.new()) as ThreadsScript
	_threads.registry = root.get_node("Registry")
	_near = NearBodiesScript.new()
	root.add_child(_threads)


func after_each() -> void:
	_world.free_all()


func _imp(at: Vector2) -> Actor:
	return _world.actor(at, [&"health", &"hurtbox"], Fixture.Scripted.new())


func _run(frames: int) -> void:
	for i in frames:
		_near.gather(_world.table.view, null)
		_threads.step(FRAME, _world.table.view, _near)


func test_it_grows_and_snaps_over_frames_and_the_others_stay() -> void:
	var boss: Actor = _imp(Vector2(100.0, 50.0))
	var one: Actor = _imp(Vector2(0.0, 0.0))
	var two: Actor = _imp(Vector2(200.0, 0.0))
	_run(1)
	check_equal(_threads.count, 0, "nobody is tied")
	check(not _threads.visible, "and nothing is drawn")
	one.tie(boss.id, &"fire")
	two.tie(boss.id, &"frost")
	_run(1)
	check_equal(_threads.count, 2, "one thread each")
	check(_threads.shown_of(one.id) > 0.0 and _threads.shown_of(one.id) < 0.2, "it grows, not in one frame: %s" % _threads.shown_of(one.id))
	_run(60)
	check_equal(_threads.shown_of(one.id), 1.0, "then it is whole")
	check(not _threads.color_of(one.id).is_equal_approx(_threads.color_of(two.id)), "each in its element's colour")
	one.tie(ActorsScript.NONE, &"")
	_run(1)
	check(_threads.shown_of(one.id) > 0.8 and _threads.shown_of(one.id) < 1.0, "it snaps over frames: %s" % _threads.shown_of(one.id))
	check_equal(_threads.shown_of(two.id), 1.0, "the other stays")
	_run(60)
	check_equal([_threads.count, _threads.shown_of(two.id)], [1, 1.0], "then it is gone")


func test_a_body_that_only_holds_has_a_pale_thread_and_changes_colour_slowly() -> void:
	var boss: Actor = _imp(Vector2(100.0, 50.0))
	var one: Actor = _imp(Vector2(0.0, 0.0))
	one.tie(boss.id, &"")
	_run(40)
	check(_threads.color_of(one.id).is_equal_approx(ThreadsScript.HOLD_COLOR), "pale")
	one.tie(boss.id, &"fire")
	_run(1)
	var after: Color = _threads.color_of(one.id)
	check(not after.is_equal_approx(ThreadsScript.HOLD_COLOR) and after.g > 0.6, "on its way to the element's: %s" % after)
	check_equal(_threads.count, 1, "the same thread")


## It moves a little a frame, whole or as it snaps, however long the game has run.
func test_it_never_jumps() -> void:
	var boss: Actor = _imp(Vector2(100.0, 50.0))
	var one: Actor = _imp(Vector2(0.0, 0.0))
	one.tie(boss.id, &"fire")
	_threads._clock = 5000.0
	_run(60)
	var most: float = 0.0
	for frame in 40:
		if frame == 10:
			one.tie(ActorsScript.NONE, &"")
		var before: Vector2 = _threads.point_of(one.id, 0.4)
		_run(1)
		var after: Vector2 = _threads.point_of(one.id, 0.4)
		if after.is_finite():
			most = maxf(most, before.distance_to(after))
	check(most > 0.0 and most < 4.0, "at most a few pixels a frame: %.1f" % most)


## The id of the body it was tied to goes to another as it snaps: it does not jump there.
func test_a_snapping_thread_does_not_follow_a_new_body_under_the_old_id() -> void:
	var boss: Actor = _imp(Vector2(100.0, 50.0))
	var one: Actor = _imp(Vector2(0.0, 0.0))
	one.tie(boss.id, &"fire")
	_run(60)
	var id: int = boss.id
	var end: Vector2 = _threads.point_of(one.id, 1.0)
	boss.leave_play()
	one.tie(ActorsScript.NONE, &"")
	var other: Actor = _imp(Vector2(900.0, 900.0))
	check_equal(other.id, id, "the id is handed on")
	_run(5)
	check(_threads.point_of(one.id, 1.0).distance_to(end) < 1.0, "it stays where it was")


## A body that fades away to elsewhere takes its thread along: it is not seen as its end jumps.
func test_it_fades_with_a_body_that_fades_away_to_elsewhere() -> void:
	var boss: Actor = _imp(Vector2(100.0, 50.0))
	var one: Actor = _imp(Vector2(0.0, 0.0))
	boss.fade = FadeAway.new()
	boss.add_child(boss.fade)
	boss.fade.move = FadeMove.new()
	one.tie(boss.id, &"fire")
	_run(60)
	boss.fade.stage = FadeAway.Stage.OUT
	boss.fade.left = boss.fade.move.out_seconds * 0.5
	_run(1)
	check_equal(_threads.shown_of(one.id), 0.5, "as clear as its body")
	boss.fade.stage = FadeAway.Stage.GONE
	boss.set_place(Vector2(400.0, 50.0))
	_run(1)
	check_equal([_threads.count, _threads.shown_of(one.id)], [1, 0.0], "unseen while it is gone")
	boss.fade.stage = FadeAway.Stage.NONE
	_run(1)
	check_equal(_threads.shown_of(one.id), 1.0, "whole with it again, not grown anew")


## Let go as the other body fades out, it follows that one to its new place unseen.
func test_one_that_snaps_as_its_far_body_fades_away_is_not_seen_to_jump() -> void:
	var boss: Actor = _imp(Vector2(100.0, 50.0))
	var one: Actor = _imp(Vector2(0.0, 0.0))
	boss.fade = FadeAway.new()
	boss.add_child(boss.fade)
	boss.fade.move = FadeMove.new()
	one.tie(boss.id, &"fire")
	_run(60)
	boss.fade.stage = FadeAway.Stage.OUT
	boss.fade.left = boss.fade.move.out_seconds * 0.5
	one.tie(ActorsScript.NONE, &"")
	_run(1)
	check(_threads.shown_of(one.id) > 0.3 and _threads.shown_of(one.id) < 0.5, "it snaps, as clear as the body that fades: %s" % _threads.shown_of(one.id))
	var end: Vector2 = _threads.point_of(one.id, 1.0)
	boss.fade.stage = FadeAway.Stage.GONE
	boss.set_place(Vector2(400.0, 50.0))
	_run(1)
	check_equal([_threads.count, _threads.shown_of(one.id)], [1, 0.0], "unseen while that body is gone")
	check(_threads.point_of(one.id, 1.0).is_equal_approx(end + Vector2(300.0, 0.0)), "its end went along unseen")
	boss.fade.stage = FadeAway.Stage.NONE
	_run(1)
	check_equal(_threads.shown_of(one.id), 0.0, "and it does not show again")


func test_it_goes_as_a_body_leaves_play_and_with_the_room() -> void:
	var boss: Actor = _imp(Vector2(100.0, 50.0))
	var one: Actor = _imp(Vector2(0.0, 0.0))
	var two: Actor = _imp(Vector2(50.0, 90.0))
	one.tie(boss.id, &"fire")
	two.tie(boss.id, &"frost")
	_run(60)
	var one_id: int = one.id
	one.leave_play()
	_run(1)
	check(_threads.shown_of(one_id) < 1.0 and _threads.shown_of(one_id) > 0.0, "it snaps as its body goes")
	boss.leave_play()
	_run(1)
	check(_threads.shown_of(two.id) < 1.0 and _threads.shown_of(two.id) > 0.0, "and as the one it is tied to goes")
	_run(60)
	check_equal(_threads.count, 0, "none is left")
	var three: Actor = _imp(Vector2(0.0, 0.0))
	two.tie(three.id, &"")
	_run(5)
	check_equal(_threads.count, 1, "one shows")
	_threads.clear()
	check_equal(_threads.count, 0, "a new room clears them")

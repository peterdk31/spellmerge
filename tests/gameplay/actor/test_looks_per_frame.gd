extends "res://tests/support/suite.gd"
## A body the Tick steps has its looks stepped once a drawn frame, for every tick since
## (`Actor.tick_step` with `looks_later`, `Actor.step_looks_due`; performance, 2026-11-17), and not
## while it is off screen; a body stepped by hand steps them every step, as before.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")

const STEP: float = 1.0 / 60.0

var _world: Fixture


## A look that counts its steps and the seconds they were given.
class CountingLook:
	extends ActorLook
	var steps: int = 0
	var seconds: float = 0.0

	func step(delta: float) -> void:
		steps += 1
		seconds += delta


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _body_with_look(at: Vector2) -> Array:
	var body: Actor = _world.actor(at, [&"health"] as Array[StringName], Fixture.Scripted.new())
	var look := CountingLook.new()
	body.add_look(look)
	return [body, look]


func test_the_ticks_looks_wait_for_the_drawn_frame_and_take_its_ticks_at_once() -> void:
	var made: Array = _body_with_look(Vector2(10.0, 10.0))
	var body: Actor = made[0]
	var look: CountingLook = made[1]
	for i in 3:
		body.tick_step(STEP, true)
	check_equal(look.steps, 0, "the ticks leave the looks")
	body.step_looks_due()
	check_equal(look.steps, 1, "the frame steps them once")
	check(is_equal_approx(look.seconds, 3.0 * STEP), "for the three ticks' seconds (%f)" % look.seconds)
	body.step_looks_due()
	check_equal(look.steps, 1, "a frame with no tick since steps nothing")
	body.step(STEP)
	check_equal(look.steps, 2, "a body stepped by hand steps its looks at once")


func test_a_body_off_screen_keeps_its_looks_waiting_then_catches_up_a_moment() -> void:
	var made: Array = _body_with_look(Vector2(-5000.0, -5000.0))
	var body: Actor = made[0]
	var look: CountingLook = made[1]
	for i in 60:
		body.tick_step(STEP, true)
		body.step_looks_due()
	check_equal(look.steps, 0, "off screen its looks wait")
	body.global_position = Vector2(10.0, 10.0)
	body.step_looks_due()
	check_equal(look.steps, 1, "back on screen they step")
	check(look.seconds <= Actor.LOOK_TIME_MOST + 0.0001, "a moment of them at most (%f)" % look.seconds)


## The Tick hands each body the screen it worked out once for the frame (`step_looks_due(view,
## screen)`): a body on it steps its looks, one off it waits, as when it asks itself; a body in
## another view asks itself.
func test_the_frames_screen_steps_and_holds_the_looks_as_the_body_asking() -> void:
	var on: Array = _body_with_look(Vector2(10.0, 10.0))
	var off: Array = _body_with_look(Vector2(-5000.0, -5000.0))
	var view: Viewport = root.get_viewport()
	var screen: Rect2 = view.get_visible_rect().grow(Actor.ON_SCREEN_MARGIN)
	for made: Array in [on, off]:
		(made[0] as Actor).tick_step(STEP, true)
		(made[0] as Actor).step_looks_due(view, screen)
	check_equal((on[1] as CountingLook).steps, 1, "on screen, its looks step")
	check_equal((off[1] as CountingLook).steps, 0, "off screen, they wait")
	# A screen of another view is not this body's: it asks itself (on screen).
	var other := SubViewport.new()
	root.add_child(other)
	(on[0] as Actor).tick_step(STEP, true)
	(on[0] as Actor).step_looks_due(other, Rect2())
	check_equal((on[1] as CountingLook).steps, 2, "another view's empty screen: it asks itself")
	other.free()


## No step of the Tick's steps a look (perf plan T4-11e: a look is a node, the main thread's, and
## a look's own step may add and move nodes, `StaffLook._make_ghosts`): a body spawning in leaves
## its looks' seconds for the frame as any other; stepped by hand, its looks step at once.
func test_a_body_spawning_in_leaves_its_looks_for_the_frame_too() -> void:
	var made: Array = _body_with_look(Vector2(10.0, 10.0))
	var body: Actor = made[0]
	var look: CountingLook = made[1]
	body.spawn(1.0, &"")
	for i in 3:
		body.tick_step(STEP, true)
	check(body.is_spawning(), "it spawns in")
	check_equal(look.steps, 0, "the ticks of its spawn step no look")
	body.step_looks_due()
	check_equal(look.steps, 1, "the frame steps them once")
	check(is_equal_approx(look.seconds, 3.0 * STEP), "for the three ticks' seconds (%f)" % look.seconds)
	body.step(STEP)
	check_equal(look.steps, 2, "spawning in and stepped by hand, its looks step at once")


## A local stop met in a Tick's step steps no look either: the step marks the body, the tick's end
## hands the mark to the frame (`Actor.show_places`), and the looks pass plays it: the ticks before
## the stop, then once more for no time, once a stop. (Drawn as the step drew it, in the same frame:
## tests/gameplay/actor/test_looks_pass_frames.gd.)
func test_a_stop_met_in_a_ticks_step_is_marked_and_played_by_the_frames_pass() -> void:
	var made: Array = _body_with_look(Vector2(10.0, 10.0))
	var body: Actor = made[0]
	var look: CountingLook = made[1]
	var ids := PackedInt32Array()
	var view: Viewport = root.get_viewport()
	body.tick_step(STEP, true)
	body.tick_step(STEP, true)
	_world.table.hold(body.id, 0.125)
	body.tick_step(STEP, true)
	check_equal(look.steps, 0, "the stop's step steps no look")
	var n: int = _world.table.open_ids(ids)
	Actor.show_places(_world.table, ids, n)
	check_equal(look.steps, 0, "nor does the tick's end")
	Actor.step_all_looks(_world.table.view, ids, n, view)
	check_equal(look.steps, 2, "the frame's pass plays the stop: the ticks before it, then the stop's pose")
	check(is_equal_approx(look.seconds, 2.0 * STEP), "the ticks before the stop, and no time more (%f)" % look.seconds)
	# Held on: nothing more, tick after tick and frame after frame.
	for i in 3:
		body.tick_step(STEP, true)
		Actor.show_places(_world.table, ids, n)
		Actor.step_all_looks(_world.table.view, ids, n, view)
	check_equal(look.steps, 2, "held, its looks stand still")
	# Stepped by hand, a stop's pose is shown in the step, as ever.
	for i in 8:
		body.step(STEP)
	var before: int = look.steps
	_world.table.hold(body.id, 0.125)
	body.step(STEP)
	check_equal(look.steps, before + 1, "stepped by hand, the stop's pose is shown at once")


## A stop marked in a step whose body's id closes before the tick's end (a pooled decoy ended in its
## tick) is no stop of its next life: the mark and its count go with the id, so the body's next stop
## is counted, handed and played as any other (review of T4-11e: the count was zeroed by a hand-over
## that never met the mark, and the stale mark kept the next stop from being counted).
func test_a_stop_marked_then_closed_leaves_no_mark_and_the_next_stop_is_played() -> void:
	var made: Array = _body_with_look(Vector2(10.0, 10.0))
	var body: Actor = made[0]
	var look: CountingLook = made[1]
	var ids := PackedInt32Array()
	var view: Viewport = root.get_viewport()
	var counted: int = Actor._stops_ticked
	body.tick_step(STEP, true)
	_world.table.hold(body.id, 0.125)
	body.tick_step(STEP, true)
	check_equal(Actor._stops_ticked, counted + 1, "the stop is counted")
	var parent: Node = body.get_parent()
	parent.remove_child(body)
	check(not body._stop_ticked, "its id closed, its mark is gone")
	check_equal(Actor._stops_ticked, counted, "and so is its count")
	parent.add_child(body)
	body.tick_step(STEP, true)
	var steps: int = look.steps
	_world.table.hold(body.id, 0.125)
	body.tick_step(STEP, true)
	check_equal(Actor._stops_ticked, counted + 1, "its next stop is counted")
	var n: int = _world.table.open_ids(ids)
	Actor.show_places(_world.table, ids, n)
	check_equal(Actor._stops_ticked, counted, "handed at the tick's end")
	Actor.step_all_looks(_world.table.view, ids, n, view)
	check_equal(look.steps, steps + 2, "and played by the frame's pass: the ticks before it, then the pose")


## A look asked twice joins its body once (`add_look`: the look already the body's child). Without the
## guard the second `add_child` logs the engine's "already has a parent", which fails the file in
## the unit runner (tests/README.md).
func test_a_look_added_twice_joins_once() -> void:
	var made: Array = _body_with_look(Vector2(10.0, 10.0))
	var body: Actor = made[0]
	var look: CountingLook = made[1]
	body.add_look(look)
	check_equal(look.get_parent(), body, "its body's child")
	body.step(STEP)
	check_equal(look.steps, 1, "stepped once a step: in its body's looks once")

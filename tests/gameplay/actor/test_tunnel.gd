extends "res://tests/support/suite.gd"
## A wizard a Burrow card takes under the ground (`Tunnel`, `FadeAway.go_under`; the owner, 2026-12-24): its stick steers
## it where it could walk and nowhere else, its button keeps it down, and its card hears once where it came up.

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const ROOM := Rect2(0.0, 0.0, 640.0, 400.0)
const START := Vector2(100.0, 200.0)
const BARRIER := Rect2(200.0, 0.0, 32.0, 400.0)
const STEP: float = 1.0 / 60.0
const SPEED: float = 150.0
const SECONDS: float = 1.6

var _world: Fixture
## Where its cards were told it came up.
var _ups: PackedVector2Array = PackedVector2Array()


func before_each() -> void:
	_world = Fixture.new(root, true)
	_world.projectiles.set_bounds(ROOM)
	_ups.clear()
	_world.bus.caster_move_finished.connect(func(_c: int, mode: StringName, at: Vector2, _tag: int, _w: bool) -> void:
		if mode == &"burrow":
			_ups.append(at))


func after_each() -> void:
	WallSlide.use_native(true)
	_world.free_all()


func _wizard(at: Vector2 = START) -> Actor:
	var body: Actor = _world.wizard(0, at)
	_tick(body)
	return body


func _ask(body: Actor) -> void:
	_world.bus.caster_move_requested.emit(body.caster_number(), &"burrow", Vector2(SPEED * SECONDS, 0.0), SECONDS, SpellTag.make(body.caster_number(), 0, 0, 0))


func _tick(body: Actor, count: int = 1) -> void:
	for i in count:
		_world.frames.tick(STEP)
		body.tick_step(STEP)
		_world.projectiles.step(STEP)
		_world.combat.step(STEP)


## Steps until `body` is up and whole again; the farthest it went in one step.
func _through(body: Actor) -> float:
	var far: float = 0.0
	for i in 300:
		if not body.fade.is_fading():
			return far
		var from: Vector2 = body.place()
		_tick(body)
		far = maxf(far, from.distance_to(body.place()))
	check(false, "it comes up")
	return far


func test_its_digging_in_is_as_long_as_the_ai_reckons() -> void:
	check_equal(Tunnel.MOVE.out_seconds, SpellLimits.BURROW_DIG, "tunnel.tres and SpellLimits.BURROW_DIG say the same")
	check(Tunnel.MOVE.problems().is_empty(), "a move with nothing wrong: %s" % [Tunnel.MOVE.problems()])


func test_it_is_steered_out_of_reach_and_comes_up_where_it_went() -> void:
	var body: Actor = _wizard()
	_world.hold(0, &"move_right")
	_ask(body)
	_tick(body, 10)
	check(not body.is_gone() and body.place().distance_to(START) < 4.0, "it digs in where it stands")
	_tick(body, 10)
	check(body.is_gone() and body.is_out_of_reach() and body.goes_under(), "then it is out of reach")
	check(not body.is_hidden(), "but its earth shows where it is")
	var far: float = _through(body)
	check(far <= SPEED * STEP + 0.01, "never a jump: %s" % far)
	check(absf(_ups[0].x - START.x - SPEED * (SECONDS - 0.25)) < 8.0, "as far as its time takes it: %s" % _ups[0])
	check_equal(_ups.size(), 1, "and its card hears once")


func test_a_wall_and_a_pit_stop_it_hovering_or_not() -> void:
	for hovers: bool in [false, true]:
		for native: bool in [true, false]:
			WallSlide.use_native(native)
			for pit: bool in [false, true]:
				var there: Array[Rect2] = [BARRIER]
				var none: Array[Rect2] = []
				_world.projectiles.set_walls(none if pit else there)
				_world.projectiles.set_holes(there if pit else none)
				var body: Actor = _wizard(Vector2(140.0, 200.0))
				body.mover.hover_worn = hovers
				_world.hold(0, &"move_right")
				_ask(body)
				_through(body)
				check(body.place().x < 200.0 and body.place().x > 170.0, "stopped at it (pit %s, hovers %s, native %s): %s" % [pit, hovers, native, body.place()])
				check(not body.is_falling(), "and does not fall")
				_world.release(0, &"move_right")
				body.free()


func test_over_a_pit_it_does_not_dig() -> void:
	_world.projectiles.set_holes([Rect2(60.0, 160.0, 80.0, 80.0)] as Array[Rect2])
	var body: Actor = _wizard(Vector2(300.0, 200.0))
	body.mover.hover_worn = true
	_tick(body, 3)
	body.set_place(START)
	_tick(body, 3)
	_ask(body)
	check(not body.fade.is_fading(), "nothing to dig into")
	check_equal(_ups.size(), 1, "its card hears at once")


func test_letting_go_brings_it_up_and_a_tap_does_when_it_was_never_held() -> void:
	var body: Actor = _wizard()
	var tunnel_steps: Array[int] = []
	for held_first: bool in [true, false]:
		_tick(body, int(SpellLimits.BURROW_REST / STEP))
		_ask(body)
		body.fade.tunnel.held = held_first
		var steps: int = 0
		while body.fade.is_tunnelling() and steps < 200:
			_tick(body)
			steps += 1
		tunnel_steps.append(steps)
		_through(body)
	check(tunnel_steps[0] < 32, "let go, it is up as soon as it may: %d" % tunnel_steps[0])
	check(absf(tunnel_steps[1] * STEP - SECONDS) < 0.06, "never held, it stays its time: %d" % tunnel_steps[1])


func test_two_at_once_are_one_way_under() -> void:
	var body: Actor = _wizard()
	_ask(body)
	_ask(body)
	_through(body)
	check_equal(_ups.size(), 2, "both hear")
	check_equal(_ups[0], _ups[1], "of the same place")
	_ask(body)
	check(not body.fade.is_fading() and _ups.size() == 3, "whole again it is not rested yet: it strikes where it stands, whichever staff asks")
	_tick(body, int(SpellLimits.BURROW_REST / STEP))
	_ask(body)
	_tick(body, 30)
	check(body.is_gone(), "rested, it goes under again")


func test_one_that_asks_as_it_comes_up_does_not_take_it_down_again() -> void:
	var body: Actor = _wizard()
	_ask(body)
	while body.fade.is_tunnelling():
		_tick(body)
	_ask(body)
	check(body.fade.stage == FadeAway.Stage.IN and _ups.size() == 2, "it strikes where it stands")


func test_a_body_with_no_part_for_it_goes_under_too() -> void:
	var body: Actor = _wizard()
	if body.fade != null:
		# Off its list first, or the body calls a freed part as it goes.
		body._components.erase(body.fade)
		body.fade.free()
		body.fade = null
	_ask(body)
	_tick(body, 20)
	check(body.is_gone(), "it is made one as it is asked")


func test_going_down_calls_it_off() -> void:
	var body: Actor = _wizard()
	_ask(body)
	_tick(body, 3)
	_world.combat.hit(-1, body, 100000)
	_tick(body, 40)
	check(not body.is_gone() and _ups.is_empty(), "nothing comes up of it")

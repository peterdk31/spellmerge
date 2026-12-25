extends "res://tests/support/suite.gd"
## The look of a jump (`LeapLook`, gameplay/feel/leap_look.gd; a Leap, the owner 2026-11-30): a body
## in the air is drawn up its arc from its state, its node's place untouched, and drawn where it
## stands again once it has landed; its shadow is smaller the higher it is.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)
	_world.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))


func after_each() -> void:
	_world.free_all()


func _jumper(at: Vector2) -> Actor:
	var controller := Fixture.Scripted.new()
	controller.team = ActorsScript.TEAM_WIZARDS
	controller.seat = 0
	return _world.actor(at, [&"health", &"hurtbox", &"mover", &"caster"], controller)


func _run(count: int) -> void:
	for i in count:
		for body in _world.actors:
			if is_instance_valid(body) and body.is_inside_tree():
				body.tick_step(Fixture.STEP)


func test_a_body_in_the_air_is_drawn_up_its_arc_and_its_place_is_untouched() -> void:
	var look := LeapLook.new()
	var body: Actor = _jumper(Vector2(100.0, 100.0))
	look.step(_world.table)
	check_equal(look.drawn(), 0, "nothing is drawn in the air while every body stands")
	_world.bus.caster_move_requested.emit(body.caster_number(), &"leap", Vector2(80.0, 0.0), 0.5, _world.tag_of(body))
	var highest: float = 0.0
	var heights: Array[float] = []
	for n in int(0.5 / Fixture.STEP):
		_run(1)
		look.step(_world.table)
		heights.append(look.height_of(body))
		highest = maxf(highest, look.height_of(body))
		check_equal(body.global_position.y, 100.0, "its node stays on the floor line (tick %d)" % n)
	check_equal(look.drawn(), 1, "one body is drawn in the air")
	check(absf(highest - AirRules.peak(0.5)) <= 2.0, "it rises to its arc's top: %s of %s" % [highest, AirRules.peak(0.5)])
	check(heights.size() >= 3 and heights[0] > 0.0 and heights[0] < highest, "by the frames between, not in one jump: %s" % [heights])
	for h: float in heights:
		check_equal(h, roundf(h), "by whole pixels")
	_run(2)
	look.step(_world.table)
	check_equal(look.drawn(), 0, "landed, it is drawn where it stands again")
	check_equal(look.height_of(body), 0.0, "on the floor")


func test_a_body_freed_in_the_air_is_forgotten() -> void:
	var look := LeapLook.new()
	var body: Actor = _jumper(Vector2(100.0, 100.0))
	_world.bus.caster_move_requested.emit(body.caster_number(), &"leap", Vector2(80.0, 0.0), 2.0, _world.tag_of(body))
	_run(2)
	look.step(_world.table)
	check_equal(look.drawn(), 1, "drawn in the air")
	body.free()
	look.step(_world.table)
	check_equal(look.drawn(), 0, "gone, it is forgotten")


func test_its_shadow_is_smaller_the_higher_it_is() -> void:
	check_equal(AirRules.shadow_share(0.0), 1.0, "its own size on the floor")
	check(AirRules.shadow_share(16.0) < 1.0 and AirRules.shadow_share(32.0) < AirRules.shadow_share(16.0), "smaller as it rises")
	check_equal(AirRules.shadow_share(1000.0), AirRules.SHADOW_LEAST, "never under its least")

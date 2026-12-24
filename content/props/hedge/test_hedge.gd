extends "res://tests/support/suite.gd"
## The hedge (CG1, docs/milestones/castle-gardens.md, "Hedges"): tall it stops feet and shots; hits cut it
## low, where feet still stop and shots fly over; fire does it double harm; its clippings burn; water grows
## it tall again, never on anybody, and nothing else does.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const HEDGE: PropBase = preload("res://content/props/hedge/hedge.tres")
const AT: Vector2 = Vector2(200.0, 200.0)
const DT: float = 1.0 / 60.0

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _hedge() -> Actor:
	return _world.add(PropBody.make(HEDGE), AT)


func _state(hedge: Actor) -> StringName:
	return hedge.state_triggers.state_id()


func _wait(seconds: float) -> void:
	for i in ceili(seconds / DT):
		for body in _world.actors:
			if is_instance_valid(body) and not _world.table.is_still(body.id):
				body.step(DT)
				if body.mover != null:
					body.move(DT)


func test_it_is_sound() -> void:
	check_equal(HEDGE.problems(PropNames.known(_world.registry)), PackedStringArray(), "its data")
	check_equal(HEDGE.look_problems(), PackedStringArray(), "its looks")


func test_tall_it_stops_feet_and_shots_and_low_only_feet() -> void:
	var hedge: Actor = _hedge()
	var ground: Vector2 = AT + Vector2(0.0, -16.0)
	check(_world.projectiles.grid().circle_blocked(ground, 4.0), "nobody walks through")
	check_equal(_world.shoot(hedge, &"").size(), 1, "a shot ends on it")
	_world.combat.hit(ActorsScript.NONE, hedge, 100.0)
	check_equal(_state(hedge), &"cut", "cut down")
	check(_world.projectiles.grid().circle_blocked(ground, 4.0), "feet still stop")
	check_equal(_world.shoot(hedge, &"").size(), 0, "shots fly over")
	check(_world.table.is_still(hedge.id), "and it costs no step")
	_wait(60.0)
	check_equal(_state(hedge), &"cut", "without water it stays low")


func test_fire_does_it_double_harm() -> void:
	var hedge: Actor = _hedge()
	_world.shoot(hedge, &"")
	var plain: float = hedge.health.max_health - hedge.health.health
	var other: Actor = _world.add(PropBody.make(HEDGE), AT + Vector2(80.0, 0.0))
	_world.shoot(other, &"fire")
	check(plain > 0.0, "a plain shot wears it")
	check_equal(other.health.max_health - other.health.health, plain * 2.0, "a fire shot twice as much")
	check_equal(_state(other), &"tall", "and does not light it")


func test_its_clippings_burn() -> void:
	var hedge: Actor = _hedge()
	hedge.state_triggers.enter(&"cut")
	_world.bus.floor_touched.emit(0, &"fire", AT + Vector2(40.0, -10.0), 8.0, 0)
	check_equal(_state(hedge), &"cut", "fire beside it does nothing")
	_world.bus.floor_touched.emit(0, &"fire", AT + Vector2(20.0, -10.0), 8.0, 0)
	check_equal(_state(hedge), &"burning", "fire on the ground lights them")
	_wait(2.5)
	check_equal(_state(hedge), &"low", "burnt up, the low hedge is left")


func test_water_grows_it_tall_never_on_anybody() -> void:
	for from: StringName in [&"cut", &"burning", &"low"]:
		var hedge: Actor = _hedge()
		hedge.state_triggers.enter(from)
		var walker: Actor = _world.actor(AT + Vector2(0.0, -10.0), [&"health", &"hurtbox", &"mover"] as Array[StringName], Fixture.Scripted.new())
		if from == &"low":
			_world.bus.status_requested.emit(0, hedge, &"soak", 2.0, 1.0)
		else:
			_world.bus.floor_touched.emit(0, &"water", AT, 8.0, 0)
		_wait(3.0)
		check_equal(_state(hedge), &"growing", "%s: it waits while a body is there" % from)
		Actor.set_place_of(walker, AT + Vector2(100.0, -10.0))
		_wait(1.0)
		check_equal(_state(hedge), &"tall", "then stands")
		check_equal(hedge.health.health, hedge.health.max_health, "whole")
		_world.free_all()
		_world = Fixture.new(root)

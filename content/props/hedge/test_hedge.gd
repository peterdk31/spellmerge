extends "res://tests/support/suite.gd"
## The gardens' hedge (docs/milestones/castle-gardens.md, "Hedges"): tall it is a wall to feet and shots, and
## no spell, element or status of anybody changes it. Only being asked does (`prop_state_requested`, a
## boss's): cut, feet still stop and shots fly over.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const HEDGE: PropBase = preload("res://content/props/hedge/hedge.tres")
const AT: Vector2 = Vector2(200.0, 200.0)
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"lightning", &"storm", &"water", &"oil", &"void", &"mend"]
const STATUSES: Array[StringName] = [&"burn", &"chill", &"gust", &"hex", &"static", &"soak"]

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _hedge() -> Actor:
	return _world.add(PropBody.make(HEDGE), AT)


func _state(hedge: Actor) -> StringName:
	return hedge.state_triggers.state_id()


func test_it_is_sound() -> void:
	check_equal(HEDGE.problems(PropNames.known(_world.registry)), PackedStringArray(), "its data")
	check_equal(HEDGE.look_problems(), PackedStringArray(), "its looks")


func test_tall_it_stops_feet_and_shots_and_cut_only_feet() -> void:
	var hedge: Actor = _hedge()
	var ground: Vector2 = AT + Vector2(0.0, -16.0)
	check(_world.projectiles.grid().circle_blocked(ground, 4.0), "nobody walks through")
	check_equal(_world.shoot(hedge, &"").size(), 1, "a shot ends on it")
	_world.bus.prop_state_requested.emit(hedge.id, &"cut")
	check_equal(_state(hedge), &"cut", "cut when it is asked to be")
	check(_world.projectiles.grid().circle_blocked(ground, 4.0), "feet still stop")
	check_equal(_world.shoot(hedge, &"").size(), 0, "shots fly over")
	check(_world.table.is_still(hedge.id), "and it costs no step")


## The owner, 2026-12-24: "Only the Shears".
func test_no_hit_element_or_status_changes_it() -> void:
	for state: StringName in [&"tall", &"cut"]:
		var hedge: Actor = _hedge()
		_world.bus.prop_state_requested.emit(hedge.id, state)
		_world.combat.hit(ActorsScript.NONE, hedge, 10000.0)
		for element in ELEMENTS:
			_world.shoot(hedge, element)
			_world.bus.floor_touched.emit(0, element, AT + Vector2(0.0, -10.0), 24.0, 0)
		for status in STATUSES:
			_world.bus.status_requested.emit(0, hedge, status, 5.0, 1.0)
			check(not _world.combat.has_status(hedge, status), "%s: %s does not take" % [state, status])
		_world.bus.well_engulfed.emit(0, AT + Vector2(0.0, -20.0), 200.0, 0, 0)
		check_equal(_state(hedge), state, "%s: as it was" % state)
		check_equal(hedge.health.health, hedge.health.max_health, "%s: whole" % state)
		_world.free_all()
		_world = Fixture.new(root)

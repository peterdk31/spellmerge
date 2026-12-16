extends "res://tests/support/suite.gd"
## The folk's cage (meta progression MP8, content/props/folk_cage): a rune cage a run stands with a hub
## folk in it. It never breaks by itself: it is invincible and has no trigger, so no hit of anyone's
## opens it (a foe's shot or a boss's sweep never frees the folk by chance). Only the run area opens it,
## when a seat's spell lands on it (`Run`, `prop_state_requested` to `FolkBase.CAGE_OPEN`; tested in
## tests/gameplay/run/test_folk_cages.gd); open, it neither blocks nor is hit.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const CAGE: PropBase = preload("res://content/props/folk_cage/folk_cage.tres")

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)
	_world.projectiles.set_cap(512)


func after_each() -> void:
	_world.free_all()


func _state(prop: Actor) -> StringName:
	return prop.state_triggers.state_id()


func test_it_is_sound() -> void:
	check_equal(CAGE.problems(PropNames.known(_world.registry)), PackedStringArray(), "its data")
	check_equal(CAGE.look_problems(), PackedStringArray(), "its looks")
	check_equal(CAGE.id, FolkBase.CAGE_PROP, "the id the folk's cage is found by")
	check(CAGE.invincible, "invincible: no hit takes it down")
	check(not CAGE.swallowable(), "never swallowed by a hole")


func test_no_hit_opens_it() -> void:
	var cage: Actor = _world.add(PropBody.make(CAGE), Vector2(200, 200))
	for element: StringName in [&"", &"fire", &"frost", &"void"]:
		_world.shoot(cage, element)
	_world.run(5)
	check_equal(_state(cage), &"caged", "still caged")
	check(cage.health.health > 0.0, "unhurt")


func test_asked_open_it_opens_and_stops_blocking() -> void:
	var cage: Actor = _world.add(PropBody.make(CAGE), Vector2(200, 200))
	_world.bus.prop_state_requested.emit(cage.id, FolkBase.CAGE_OPEN)
	check_equal(_state(cage), FolkBase.CAGE_OPEN, "open")
	var open: PropState = CAGE.states.list[CAGE.states.state_at(FolkBase.CAGE_OPEN)]
	check(not open.blocks and not open.hittable, "open, it neither blocks nor is hit")

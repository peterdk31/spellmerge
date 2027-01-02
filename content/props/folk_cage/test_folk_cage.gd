extends "res://tests/support/suite.gd"
## The folk's cage (meta progression MP8, content/props/folk_cage): a rune cage a run stands with a hub
## folk in it. It never breaks by itself: it is invincible and has no trigger, so no hit of anyone's
## opens it (a foe's shot or a boss's sweep never frees the folk by chance). Only the run area opens it,
## when a seat's spell lands on it (`Run`, `prop_state_requested` to `FolkBase.CAGE_OPEN`; tested in
## tests/gameplay/run/test_folk_cages.gd); open, it neither blocks nor is hit.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const CAGE: PropBase = preload("res://content/props/folk_cage/folk_cage_scribe.tres")

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)
	_world.projectiles.set_cap(512)


func after_each() -> void:
	_world.free_all()


func _state(prop: Actor) -> StringName:
	return prop.state_triggers.state_id()


func test_it_is_sound() -> void:
	for folk: FolkBase in FolkBase.all_of(_world.registry):
		var cage := _world.registry.get_resource(&"props", FolkBase.cage_of(folk.id)) as PropBase
		check(cage != null, "%s has a cage it is seen in" % folk.id)
		if cage == null:
			continue
		check(FolkBase.is_cage(cage.id), "%s: found by its id" % folk.id)
		check_equal(cage.problems(PropNames.known(_world.registry)), PackedStringArray(), "%s: its data" % folk.id)
		check_equal(cage.look_problems(), PackedStringArray(), "%s: its looks" % folk.id)
		check(cage.invincible, "%s: invincible: no hit takes it down" % folk.id)
		check(not cage.swallowable(), "%s: never swallowed by a hole" % folk.id)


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

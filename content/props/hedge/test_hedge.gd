extends "res://tests/support/suite.gd"
## The gardens' hedge (docs/milestones/castle-gardens.md, "Hedges"): tall it is a wall to feet and shots, and
## no spell, element or status of anybody changes it. Only being asked does (`prop_state_requested`, a
## boss's): cut, feet still stop and shots fly over. A hedge comes in pieces, a corner, one across and one
## down, each a prop of its own on the same states and stats, and one body: a cut takes the whole piece.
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


## Every prop on the hedge's states, whatever its length.
func _pieces() -> Array[PropBase]:
	var found: Array[PropBase] = []
	for prop: PropBase in _world.registry.get_all(&"props"):
		if prop.states == HEDGE.states:
			found.append(prop)
	return found


func _state(hedge: Actor) -> StringName:
	return hedge.state_triggers.state_id()


func test_it_is_sound() -> void:
	check(_pieces().has(HEDGE), "the pieces are found")
	for piece in _pieces():
		check_equal(piece.problems(PropNames.known(_world.registry)), PackedStringArray(), "%s: its data" % piece.id)
		check_equal(piece.look_problems(), PackedStringArray(), "%s: its looks" % piece.id)


## The owner, 2026-12-24: "Only the Shears". For every piece there is.
func test_no_piece_can_be_hurt_or_changed() -> void:
	for piece in _pieces():
		check(piece.invincible, "%s: no hit hurts it" % piece.id)
		check_equal(piece.stats, HEDGE.stats, "%s: no status takes" % piece.id)
	for state in HEDGE.states.list:
		check(state.triggers.is_empty(), "%s: nothing changes it by itself" % state.state_id)


## A piece four cells down, as long as they come: one body, stopped and cut from end to end.
func test_a_long_piece_is_cut_whole() -> void:
	var long := HEDGE.duplicate() as PropBase
	long.size = Vector2(32.0, 136.0)
	long.offset = Vector2(0.0, -68.0)
	long.footprint_size = Vector2(32.0, 128.0)
	long.footprint_offset = Vector2(0.0, -64.0)
	var hedge: Actor = _world.add(PropBody.make(long), AT)
	for up: float in [8.0, 64.0, 120.0]:
		check(_world.projectiles.grid().circle_blocked(AT - Vector2(0.0, up), 4.0), "feet stop %.0f px up it" % up)
	check_equal(_world.shoot(hedge, &"").size(), 1, "a shot ends on it")
	_world.bus.prop_state_requested.emit(hedge.id, &"cut")
	check_equal(_world.shoot(hedge, &"").size(), 0, "one cut, and shots fly over all of it")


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

extends "res://tests/support/suite.gd"
## What of a room answers its party (gameplay/flow/room_answers.gd): the prop nearest to a wizard who comes in
## (`PropStates.on_entry`) and no other, and every one as the fight is won (`on_cleared`), outward from where the last foe fell.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CANDLE: PropBase = preload("res://content/props/hall_candle/hall_candle.tres")
const ROOM: int = 3

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _candle(at: Vector2, room: int = ROOM) -> Actor:
	var body := RoomContents.make_body(CANDLE) as Actor
	root.add_child(own(body))
	body.set_place(at)
	body.room = room
	return body


func _wizard(at: Vector2, room: int = ROOM) -> Actor:
	var wizard: Actor = _world.wizard(0, at)
	wizard.room = room
	return wizard


func _state(candle: Actor) -> StringName:
	return candle.state_triggers.state_id()


func test_the_nearest_to_who_came_in_is_lit_and_no_other() -> void:
	var bodies: Array[Node] = [_candle(Vector2(400, 100)), null, _candle(Vector2(100, 100)), _candle(Vector2(60, 100), ROOM + 1)]
	var wizards: Array[Node2D] = [_wizard(Vector2(50, 100))]
	RoomAnswers.came_in(ROOM, bodies, wizards)
	check_equal(_state(bodies[2] as Actor), &"lit", "the one by the door")
	check_equal(_state(bodies[0] as Actor), &"unlit", "not the far one")
	check_equal(_state(bodies[3] as Actor), &"unlit", "nor one of the next room, though it is nearer")


func test_nobody_in_the_room_lights_none_and_neither_does_a_candle_already_lit() -> void:
	var bodies: Array[Node] = [_candle(Vector2(100, 100)), _candle(Vector2(400, 100))]
	RoomAnswers.came_in(ROOM, bodies, [_wizard(Vector2(50, 100), ROOM + 1)] as Array[Node2D])
	check_equal(_state(bodies[0] as Actor), &"unlit", "nobody came")
	(bodies[0] as Actor).state_triggers.enter(&"snuffed")
	RoomAnswers.came_in(ROOM, bodies, [_wizard(Vector2(50, 100))] as Array[Node2D])
	check_equal(_state(bodies[0] as Actor), &"snuffed", "one put out just now stays out")
	check_equal(_state(bodies[1] as Actor), &"lit", "the nearest that can is")


func test_a_won_room_lights_outward_from_where_the_last_foe_fell() -> void:
	var bodies: Array[Node] = [_candle(Vector2(100, 100)), _candle(Vector2(300, 100)), _candle(Vector2(500, 100)), _candle(Vector2(310, 100), ROOM + 1)]
	(bodies[1] as Actor).state_triggers.enter(&"snuffed")
	var answers := RoomAnswers.new()
	answers.fell(ROOM, Vector2(900, 900))
	answers.fell(ROOM, Vector2(90, 100))
	for i in 120:
		answers.step(1.0 / 60.0, bodies)
	check_equal(_state(bodies[0] as Actor), &"unlit", "a foe fallen wins nothing yet")
	answers.won(ROOM, Vector2.ZERO)
	var lit_at: Array[int] = [-1, -1, -1]
	for i in 90:
		answers.step(1.0 / 60.0, bodies)
		for at in 3:
			if lit_at[at] < 0 and _state(bodies[at] as Actor) == &"lit":
				lit_at[at] = i
	check(lit_at[0] >= 0 and lit_at[0] < lit_at[1] and lit_at[1] < lit_at[2] and lit_at[2] <= 60, "one after the other, within the second: %s" % [lit_at])
	check_equal(_state(bodies[3] as Actor), &"unlit", "none of the next room")
	check(answers.rooms.is_empty() and answers.fell_at.is_empty() and answers.since.is_empty(), "nothing is kept of it")


func test_a_room_won_with_no_foe_seen_to_fall_lights_from_its_middle() -> void:
	var bodies: Array[Node] = [_candle(Vector2(100, 100)), _candle(Vector2(300, 100))]
	var answers := RoomAnswers.new()
	answers.won(ROOM, Vector2(290, 100))
	answers.step(0.2, bodies)
	check_equal([_state(bodies[0] as Actor), _state(bodies[1] as Actor)], [&"unlit", &"lit"], "the nearer first")
	answers.step(1.0, bodies)
	check_equal(_state(bodies[0] as Actor), &"lit", "then the other")


## What the fallen body sets itself (`EnemyBase.death_props`) the wave leaves to it, in its room alone.
func test_the_wave_leaves_alone_what_the_fallen_body_sets() -> void:
	var entry := PhaseProps.new()
	entry.prop = CANDLE.id
	entry.state = &"lit"
	entry.wait = 5.0
	var calls := PropCalls.new()
	calls.add(_wizard(Vector2(50, 100)), entry, PropCalls.DEAD, ROOM)
	var bodies: Array[Node] = [_candle(Vector2(100, 100)), _candle(Vector2(100, 200), ROOM + 1)]
	var answers := RoomAnswers.new()
	answers.won(ROOM, Vector2(90, 100))
	answers.won(ROOM + 1, Vector2(90, 100))
	answers.step(1.1, bodies, calls)
	check_equal(_state(bodies[0] as Actor), &"unlit", "its own call lights it, in its time")
	check_equal(_state(bodies[1] as Actor), &"lit", "the next room's is the wave's")


func test_a_state_that_is_not_there_is_a_problem() -> void:
	var states := CANDLE.states.duplicate() as PropStates
	check_equal(states.problems("it", 0), PackedStringArray(), "the candle's are sound")
	states.on_entry = &"nowhere"
	check(not states.problems("it", 0).is_empty(), "a name of no state is told")
	states.on_entry = &"lit"
	states.on_cleared = &"nowhere"
	check(not states.problems("it", 0).is_empty(), "of the other too")


## A fallen foe's body may be freed while the list still holds it (it broke the wave off with an error).
func test_a_body_freed_already_keeps_no_candle_from_lighting() -> void:
	var gone: Node = Node.new()
	var bodies: Array[Node] = [gone, _candle(Vector2(100, 100))]
	gone.free()
	RoomAnswers.came_in(ROOM, bodies, [_wizard(Vector2(50, 100))] as Array[Node2D])
	check_equal(_state(bodies[1] as Actor), &"lit", "who comes in is answered")
	(bodies[1] as Actor).state_triggers.enter(&"snuffed")
	var answers := RoomAnswers.new()
	answers.won(ROOM, Vector2(90, 100))
	for i in 90:
		answers.step(1.0 / 60.0, bodies)
	check_equal(_state(bodies[1] as Actor), &"lit", "and so is a fight won")

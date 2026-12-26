extends "res://tests/support/suite.gd"
## What of a room answers the party coming in (gameplay/flow/entry_props.gd, `PropStates.on_entry`): the one of its
## kind nearest to a wizard who stands in that room, and no other.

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
	EntryProps.answer(ROOM, bodies, wizards)
	check_equal(_state(bodies[2] as Actor), &"lit", "the one by the door")
	check_equal(_state(bodies[0] as Actor), &"unlit", "not the far one")
	check_equal(_state(bodies[3] as Actor), &"unlit", "nor one of the next room, though it is nearer")


func test_nobody_in_the_room_lights_none_and_neither_does_a_candle_already_lit() -> void:
	var bodies: Array[Node] = [_candle(Vector2(100, 100)), _candle(Vector2(400, 100))]
	EntryProps.answer(ROOM, bodies, [_wizard(Vector2(50, 100), ROOM + 1)] as Array[Node2D])
	check_equal(_state(bodies[0] as Actor), &"unlit", "nobody came")
	(bodies[0] as Actor).state_triggers.enter(&"snuffed")
	EntryProps.answer(ROOM, bodies, [_wizard(Vector2(50, 100))] as Array[Node2D])
	check_equal(_state(bodies[0] as Actor), &"snuffed", "one put out just now stays out")
	check_equal(_state(bodies[1] as Actor), &"lit", "the nearest that can is")


func test_a_state_that_is_not_there_is_a_problem() -> void:
	var states := CANDLE.states.duplicate() as PropStates
	check_equal(states.problems("it", 0), PackedStringArray(), "the candle's are sound")
	states.on_entry = &"nowhere"
	check(not states.problems("it", 0).is_empty(), "a name of no state is told")

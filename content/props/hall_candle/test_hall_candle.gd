extends "res://tests/support/suite.gd"
## The dark hall's candle (CS1, docs/milestones/wizards-castle.md, "The candles"): fire lights it and so
## does a player who walks up to it, frost, water and void put it out, and out it smokes a moment before a
## walk lights it again. A foe that passes lights nothing.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const CANDLE: PropBase = preload("res://content/props/hall_candle/hall_candle.tres")
const AT := Vector2(200.0, 200.0)

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _candle() -> Actor:
	return _world.add(PropBody.make(CANDLE), AT)


## A body with a Mover standing beside the candle, of seat `seat` (NONE: nobody's, a foe).
func _stander(seat: int) -> Actor:
	var body: Actor = _world.actor(AT + Vector2(0.0, 14.0), [&"mover"], Fixture.Scripted.new())
	_world.table.set_driver(body.id, 0 if seat >= 0 else 1, seat)
	return body


func _stand(body: Actor, steps: int) -> void:
	for i in steps:
		body.step(Fixture.STEP)
		body.move(Fixture.STEP)


func _lights(candle: Actor) -> int:
	var count: int = 0
	for node in candle.get_node("PropLook").get_children():
		if node.is_in_group(LightSpot.GROUP) and not node.is_queued_for_deletion():
			count += 1
	return count


func test_it_is_sound() -> void:
	check_equal(CANDLE.problems(PropNames.known(_world.registry)), PackedStringArray(), "its data")
	check_equal(CANDLE.look_problems(), PackedStringArray(), "its looks")


## Put out by what holds it (`stifled`; the Snuffer's breath) it takes no light, by fire or by whoever is there, till that lets go.
func test_stifled_it_takes_no_light_for_a_while() -> void:
	var candle: Actor = _candle()
	candle.state_triggers.enter(&"stifled")
	_world.shoot(candle, &"fire")
	check_equal(candle.state_triggers.state_id(), &"stifled", "fire does not light it")
	var held: float = 0.0
	while candle.state_triggers.state_id() == &"stifled" and held < 9.0:
		candle.tick_step(1.0 / 60.0)
		held += 1.0 / 60.0
	check(held > 4.5 and held < 6.0, "till %.1f s" % held)
	check_equal(candle.state_triggers.state_id(), &"glints", "then its wick glints: it can be lit")
	check(not RoomLights.shines(candle, candle.id, RoomLights.ANY), "which is no light yet")
	_world.shoot(candle, &"fire")
	check_equal(candle.state_triggers.state_id(), &"lit", "and then it does")


func test_fire_lights_it_and_frost_water_and_void_put_it_out() -> void:
	var candle: Actor = _candle()
	check_equal(_lights(candle), 0, "out: no light")
	for element: StringName in [&"frost", &"water", &"void"] as Array[StringName]:
		_world.shoot(candle, element)
		check(candle.state_triggers.state_id() != &"lit", "%s lights nothing" % element)
		_world.shoot(candle, &"fire")
		check_equal(candle.state_triggers.state_id(), &"lit", "fire lights it")
		check_equal(_lights(candle), 1, "its light")
		_world.shoot(candle, element)
		check_equal(candle.state_triggers.state_id(), &"smothered" if element == &"void" else &"snuffed", "%s puts it out" % element)
		check_equal(_lights(candle), 0, "dark again")


func test_a_player_beside_it_lights_it_and_a_foe_does_not() -> void:
	var candle: Actor = _candle()
	var foe: Actor = _stander(-1)
	_stand(foe, 5)
	check_equal(candle.state_triggers.state_id(), &"unlit", "a foe lights nothing")
	var player: Actor = _stander(0)
	player.set_down(true)
	_stand(player, 5)
	check_equal(candle.state_triggers.state_id(), &"unlit", "nor does a player who is down")
	player.set_down(false)
	_stand(player, 1)
	check_equal(candle.state_triggers.state_id(), &"lit", "one on their feet does")


func test_put_out_it_smokes_before_a_walk_lights_it_again() -> void:
	var candle: Actor = _candle()
	var player: Actor = _stander(0)
	_stand(player, 1)
	# Void: frost's chill would slow its clock as it slows a body.
	_world.shoot(candle, &"void")
	var smoked: float = candle.state_triggers.clock
	while candle.state_triggers.state_id() == &"smothered" and smoked < 3.0:
		candle.step(Fixture.STEP)
		_stand(player, 1)
		smoked += Fixture.STEP
	check(absf(smoked - 2.0) <= Fixture.STEP + 0.001, "it smokes two seconds, a player beside it or not (%.2f)" % smoked)
	_stand(player, 1)
	check_equal(candle.state_triggers.state_id(), &"lit", "then lights by the player still there")

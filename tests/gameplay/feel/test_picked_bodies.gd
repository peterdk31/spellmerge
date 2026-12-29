extends "res://tests/support/suite.gd"
## The bodies a fact holds for (gameplay/feel/picked_bodies.gd): picked once for the bodies there are, never asked of a
## body again while they stay the same, and picked anew as one comes or goes.

const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const PickedBodies := preload("res://gameplay/feel/picked_bodies.gd")

var _world: Fixture
var _asked: int = 0


func before_each() -> void:
	_world = Fixture.new(root)
	_asked = 0


func after_each() -> void:
	_world.free_all()


func _moves(body: Actor) -> bool:
	_asked += 1
	return body.seen.has_mover


func test_bodies_are_asked_once_and_anew_as_one_comes_or_goes() -> void:
	var one: Actor = _world.actor(Vector2(100, 100), [&"mover"])
	_world.actor(Vector2(200, 100), [])
	var picked := PickedBodies.new(_moves)
	check_equal(picked.gather(_world.table.view), PackedInt32Array([one.id]), "the one that moves")
	check(one.seen.is_made, "a body made")
	var asked: int = _asked
	for n in 5:
		picked.gather(_world.table.view)
	check_equal(_asked, asked, "the same bodies are not asked again")
	var two: Actor = _world.actor(Vector2(300, 100), [&"mover"])
	check_equal(picked.gather(_world.table.view), PackedInt32Array([one.id, two.id]), "one more, lowest first")
	# A list kept past a body gone gives no node for it, and is picked anew.
	asked = _asked
	_world.table.close(one.id)
	var left: Array[int] = []
	for id: int in picked.gather(_world.table.view):
		if _world.table.view.node_of(id) != null:
			left.append(id)
	check_equal(left, [two.id] as Array[int], "one closed gives no node")
	check(_asked > asked, "picked anew without it")
	check_equal(picked.gather(null).size(), 0, "no table")
	check_equal(picked.gather(_world.table.view).size(), 1, "and back")


func test_a_body_not_made_yet_is_asked_until_it_is() -> void:
	var one: Actor = _world.actor(Vector2(100, 100), [])
	var fits: Array[bool] = [false]
	var picked := PickedBodies.new(func(_body: Actor) -> bool: return fits[0])
	one.seen.is_made = false
	check_equal(picked.gather(_world.table.view).size(), 0, "nothing known of it yet")
	fits[0] = true
	check_equal(picked.gather(_world.table.view), PackedInt32Array([one.id]), "asked again")
	one.seen.is_made = true
	picked.gather(_world.table.view)
	fits[0] = false
	check_equal(picked.gather(_world.table.view), PackedInt32Array([one.id]), "made: not asked again")

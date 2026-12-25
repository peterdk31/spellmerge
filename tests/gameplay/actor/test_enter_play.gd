extends "res://tests/support/suite.gd"
## A body enters and leaves play apart from the tree (perf plan change 4, T4-7; `Actor.enter_play`,
## `leave_play`, core/sim/tree_later.gd): in the Tick's steps it is in the game at once, as one added
## there would be (its id open where it stands under its parent, its parts registered), and its node
## joins the tree after the steps with nothing done twice; leaving, likewise. Outside the steps both
## are the tree's own add and remove.

const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const AT: Vector2 = Vector2(10.25, 20.5)

var _world: Fixture
var _room: Node2D


func before_each() -> void:
	_world = Fixture.new(root)
	_room = Node2D.new()
	_room.position = Vector2(37.5, -12.25)
	root.add_child(_room)


func after_each() -> void:
	TreeLater.run()
	_world.free_all()
	if is_instance_valid(_room):
		_room.free()


## A body of the kit's parts with this world's services, not yet in any tree.
func _made() -> Actor:
	var body := Actor.new()
	body.name = "Made%d" % _world.actors.size()
	var health := Health.new()
	health.max_health = 50
	body.add_child(health)
	body.add_child(Hurtbox.new())
	body.add_child(Mover.new())
	body.events = _world.bus
	body.combat = _world.combat
	body.projectiles = _world.projectiles
	body.spells = _world.spells
	body.actors = _world.table
	body.position = AT
	body.ticking = false
	_world.actors.append(body)
	return body


func test_outside_the_steps_it_is_added_at_once() -> void:
	var body: Actor = _made()
	body.enter_play(_room)
	check(body.is_inside_tree() and body.get_parent() == _room, "in the tree at once")
	check(body.id != ActorsScript.NONE and _world.combat.is_registered(body), "in play")
	body.leave_play()
	check(not body.is_inside_tree() and body.id == ActorsScript.NONE, "out of it at once")


func test_in_the_steps_it_is_in_play_at_once_and_in_the_tree_after() -> void:
	var added: Actor = _made()
	_room.add_child(added)
	var entered: Actor = _made()
	var count: int = _world.combat.actor_count()
	TreeLater.holding = true
	entered.enter_play(_room)
	check(not entered.is_inside_tree(), "its node not in the tree in the steps")
	check(TreeLater.in_play(entered), "but in play")
	check(entered.is_set_up() and entered.id != ActorsScript.NONE, "set up, its id open")
	check_equal(var_to_bytes(_world.table.places[entered.id]), var_to_bytes(_world.table.places[added.id]), "its row where one added there stands, to the bit")
	check_equal(_world.table.parent_xforms[entered.id], _room.get_global_transform(), "carried under its parent")
	check(_world.combat.is_registered(entered), "its hurt shape registered")
	check_equal(_world.combat.actor_count(), count + 1, "once")
	var id: int = entered.id
	TreeLater.run()
	check(entered.is_inside_tree() and entered.get_parent() == _room, "in the tree after the steps")
	check_equal(entered.id, id, "the same id")
	check_equal(_world.combat.actor_count(), count + 1, "nothing registered twice")
	check_equal(entered.global_position, _world.table.places[id], "its node where its row says")


func test_in_the_steps_it_leaves_play_at_once_and_the_tree_after() -> void:
	var body: Actor = _made()
	_room.add_child(body)
	var count: int = _world.combat.actor_count()
	TreeLater.holding = true
	body.leave_play()
	check(body.is_inside_tree(), "its node still in the tree in the steps")
	check(not TreeLater.in_play(body), "but out of play")
	check(body.id == ActorsScript.NONE and not _world.combat.is_registered(body), "its id closed, its hurt shape gone")
	check_equal(_world.combat.actor_count(), count - 1, "once")
	TreeLater.run()
	check(not body.is_inside_tree(), "out of the tree after the steps")
	check_equal(_world.combat.actor_count(), count - 1, "nothing undone twice")
	body.enter_play(_room)
	check(body.id != ActorsScript.NONE and _world.combat.is_registered(body), "in play again outside the steps")


func test_entered_and_left_in_the_same_steps_it_never_joins_the_tree() -> void:
	var body: Actor = _made()
	TreeLater.holding = true
	body.enter_play(_room)
	body.leave_play()
	check(not TreeLater.in_play(body) and body.id == ActorsScript.NONE, "out of play")
	TreeLater.run()
	check(not body.is_inside_tree(), "never in the tree")
	check_equal(body.position, AT, "its node where it stood under the parent it entered")
	_room.add_child(body)
	check_equal(body.global_position, _room.get_global_transform() * AT, "there once added")


func test_a_body_that_left_in_the_steps_is_put_where_its_row_was_after_them() -> void:
	var body: Actor = _made()
	_room.add_child(body)
	TreeLater.holding = true
	body.set_place(Vector2(200.0, 150.0))
	var shown: Vector2 = body.global_position
	body.leave_play()
	check_equal(body.global_position, shown, "its node untouched in the steps")
	TreeLater.run()
	check_equal(body.position, _room.get_global_transform().affine_inverse() * Vector2(200.0, 150.0), "put where its row had it as it left the tree")


func test_a_body_whose_parent_is_gone_leaves_the_play_it_entered() -> void:
	var gone := Node2D.new()
	root.add_child(gone)
	var body: Actor = _made()
	var count: int = _world.combat.actor_count()
	TreeLater.holding = true
	body.enter_play(gone)
	gone.free()
	TreeLater.run()
	check(body.get_parent() == null and body.id == ActorsScript.NONE, "no node in the tree, no id")
	check_equal(_world.combat.actor_count(), count, "nothing left registered")


## A body that dies in the steps (`Actor.die`) stays in play to their end, as before, and leaves at
## the tick's close (TreeLater's run): its id closed and out of Combat, its node gone, before the
## next tick, however many ticks the physics step runs (tests/core/test_dead_body_leaves.gd). Killed
## twice in the tick, it dies once and leaves once.
func test_a_body_that_dies_in_the_steps_leaves_play_at_their_close() -> void:
	var body: Actor = _made()
	_room.add_child(body)
	var died: Array[int] = []
	body.died.connect(func(killer: int) -> void: died.append(killer))
	var count: int = _world.combat.actor_count()
	var open: int = _world.table.open_count()
	var id: int = body.id
	TreeLater.holding = true
	body.die(3)
	body.die(4)
	check_equal(died, [3] as Array[int], "it dies once")
	check(body.is_dying() and body.id == id and TreeLater.in_play(body), "in play to the steps' end, its id open")
	check(_world.combat.is_registered(body) and _world.table.is_open(id), "still in the tables in its tick")
	check_equal(TreeLater.waiting(), 1, "its leaving asked once")
	TreeLater.run()
	check(not is_instance_valid(body), "gone at the close, not left for the engine's deletion")
	check(not _world.table.is_open(id), "its id closed")
	check_equal(_world.table.open_count(), open - 1, "once")
	check_equal(_world.combat.actor_count(), count - 1, "out of Combat")


## Outside the steps (a test, a run's start) a body that dies is freed by the engine as before.
func test_a_body_that_dies_outside_the_steps_is_the_engines_to_free() -> void:
	var body: Actor = _made()
	_room.add_child(body)
	body.die(-1)
	check(body.is_queued_for_deletion() and body.is_inside_tree(), "queued, still in the tree until the frame's end")


## A controller that counts what it hears of its body's play.
class Listener:
	extends ActorController
	var entered: int = 0
	var moved_to: Node = null
	var left: int = 0

	func entering_play() -> void:
		entered += 1

	func leaving_play() -> void:
		left += 1

	func moving_on(parent: Node) -> void:
		moved_to = parent


func test_in_the_steps_it_takes_its_makers_services_and_its_controllers_hear_it() -> void:
	var body := Actor.new()
	body.name = "Handed"
	body.position = AT
	body.add_child(Mover.new())
	var listener := Listener.new()
	body.add_child(listener)
	body.ticking = false
	_world.actors.append(body)
	var registry := RegistryScript.new()
	TreeLater.holding = true
	body.enter_play(_room, ActorServices.of(_world.bus, _world.combat, _world.projectiles, _world.spells, _world.table, registry))
	check(body.events == _world.bus and body.actors == _world.table and body.combat == _world.combat, "its maker's services")
	check(body.registry == registry, "and its registry")
	check(body.inventory != null and body.inventory._registry() == registry, "which its inventory reads")
	check(body.id != ActorsScript.NONE, "in play")
	check_equal(listener.entered, 1, "its controller heard it enter play, once")
	TreeLater.run()
	check_equal(listener.entered, 1, "and not again as its node joined the tree")
	registry.free()



func test_under_a_parent_out_of_the_tree_it_is_added_as_before() -> void:
	var building := Node2D.new()
	var body: Actor = _made()
	TreeLater.holding = true
	body.enter_play(building)
	check(body.get_parent() == building, "added at once (no tree changes)")
	check(body.id == ActorsScript.NONE and not body.is_set_up(), "set up as its parent enters the tree, not now")
	TreeLater.run()
	_room.add_child(building)
	check(body.is_set_up() and body.id != ActorsScript.NONE, "set up then")


func test_entered_and_left_in_the_steps_its_controllers_hear_it_leave() -> void:
	var body: Actor = _made()
	var listener := Listener.new()
	body.add_child(listener)
	TreeLater.holding = true
	body.enter_play(_room)
	body.leave_play()
	check_equal(listener.left, 1, "its controller heard it leave, its node never in the tree")
	TreeLater.run()
	check_equal(listener.left, 1, "once")

extends "res://tests/support/suite.gd"
## The AI knows the actor it is a child of without asking the tree in its think (perf plan change 4,
## T4-6): kept as it is parented and unparented, so it follows a move to another parent (a home body
## dying while it is away possessing: it goes on under the body's parent).


const EntitiesScript := preload("res://gameplay/ai/entities.gd")


func test_its_parent_actor_follows_where_it_is() -> void:
	var home := own(Actor.new()) as Actor
	var world := own(Node2D.new()) as Node2D
	var ai := AIController.new()
	check(ai._parent_actor == null, "none before it is anyone's child")
	home.add_child(ai)
	check(ai._parent_actor == home, "its home's, out of the tree too")
	root.add_child(world)
	world.add_child(home)
	ai.reparent(world)
	check(ai._parent_actor == null, "under a node that is no actor: none")
	ai.reparent(home)
	check(ai._parent_actor == home, "back under its home")
	home.remove_child(ai)
	check(ai._parent_actor == null, "unparented: none")
	ai.free()


func test_it_moves_on_from_a_dying_body_at_once() -> void:
	var home := own(Actor.new()) as Actor
	var world := own(Node2D.new()) as Node2D
	var ai := AIController.new()
	home.add_child(ai)
	ai.moving_on(world)
	check(ai._parent_actor == null, "under the world for the simulation at once")
	home.remove_child(ai)
	world.add_child(ai)
	check(ai._parent_actor == null, "and after its node moves")
	ai.free()


func test_its_body_entering_play_in_the_steps_finds_entities_at_once() -> void:
	var ai := AIController.new()
	var was: Node = EntitiesScript.found
	var entities := EntitiesScript.new()
	EntitiesScript.found = entities
	ai.entering_play()
	check(ai.entities == entities, "the Entities autoload, with no tree to ask")
	EntitiesScript.found = was
	ai.free()
	entities.free()

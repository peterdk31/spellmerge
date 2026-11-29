extends "res://tests/support/suite.gd"
## TreeLater (core/sim/tree_later.gd, perf plan change 4): a node the simulation frees during the
## tick's steps is freed after them, once, in order; outside the steps at once. And a body Combat
## frees as it dies in a step (a plain body, no kit) waits for the steps' end.


const CombatScript := preload("res://gameplay/combat/combat.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")


func after_each() -> void:
	TreeLater.run()


func test_a_node_freed_outside_the_steps_goes_at_once() -> void:
	var node := Node.new()
	root.add_child(node)
	TreeLater.free_node(node)
	check(node.is_queued_for_deletion(), "queued for deletion at once")
	check_equal(TreeLater.waiting(), 0, "nothing waits")


func test_a_node_freed_in_the_steps_waits_for_their_end() -> void:
	var first := Node.new()
	var second := Node.new()
	var gone := Node.new()
	root.add_child(first)
	root.add_child(second)
	root.add_child(gone)
	TreeLater.holding = true
	TreeLater.free_node(first)
	TreeLater.free_node(second)
	TreeLater.free_node(first)
	TreeLater.free_node(gone)
	check(not first.is_queued_for_deletion() and not second.is_queued_for_deletion(), "none freed in the steps")
	check_equal(TreeLater.waiting(), 3, "each asked once")
	gone.free()
	TreeLater.run()
	check(not TreeLater.holding, "the steps' end lets changes go at once again")
	check(first.is_queued_for_deletion() and second.is_queued_for_deletion(), "freed at the steps' end")
	check_equal(TreeLater.waiting(), 0, "nothing left waiting")


func test_combat_frees_a_plain_body_it_kills_in_the_steps_after_them() -> void:
	var bus: EventsScript = own(EventsScript.new()) as EventsScript
	var combat: CombatScript = CombatScript.new()
	combat.events = bus
	combat.actors = own(ActorsScript.new()) as ActorsScript
	combat._ready()
	var body := Node2D.new()
	root.add_child(body)
	combat.register_actor(body, 1.0, 8.0)
	TreeLater.holding = true
	check(combat.crumble(body), "the body died")
	check(not body.is_queued_for_deletion(), "not freed in the steps")
	check_equal(TreeLater.waiting(), 1, "handed to TreeLater")
	TreeLater.run()
	check(body.is_queued_for_deletion(), "freed after the steps")
	combat.free()

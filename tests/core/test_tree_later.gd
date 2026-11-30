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


func test_adds_and_removes_in_the_steps_keep_their_order_and_play() -> void:
	var parent := Node.new()
	root.add_child(parent)
	var node := Node.new()
	TreeLater.holding = true
	TreeLater.add(parent, node)
	check(TreeLater.in_play(node) and not node.is_inside_tree(), "added: in play, not yet in the tree")
	TreeLater.remove(node)
	check(not TreeLater.in_play(node), "added and removed: out of play")
	check_equal(TreeLater.waiting(), 0, "the add taken back")
	TreeLater.run()
	check(not node.is_inside_tree(), "never in the tree")
	parent.add_child(node)
	TreeLater.holding = true
	TreeLater.remove(node)
	check(not TreeLater.in_play(node) and node.is_inside_tree(), "removed: out of play, still in the tree")
	TreeLater.add(parent, node)
	check(TreeLater.in_play(node), "added again: in play")
	TreeLater.remove(node)
	check(not TreeLater.in_play(node), "and removed again: out of play, though still in the tree")
	check_equal(TreeLater.waiting(), 1, "one removal asked")
	TreeLater.run()
	check(not node.is_inside_tree(), "out of the tree after the steps")
	node.free()
	parent.free()


func test_an_add_to_a_parent_gone_is_refused() -> void:
	var parent := Node.new()
	var node := Node.new()
	TreeLater.holding = true
	TreeLater.add(parent, node)
	parent.free()
	TreeLater.run()
	check(node.get_parent() == null, "not added")
	check(not TreeLater.in_play(node), "out of play after the steps")
	node.free()


func test_a_node_freed_at_once_in_the_steps_is_gone_for_the_simulation_at_once() -> void:
	var parent := Node.new()
	root.add_child(parent)
	var node := Node.new()
	parent.add_child(node)
	TreeLater.holding = true
	TreeLater.remove(node)
	TreeLater.free_at_once(node)
	check(TreeLater.is_gone(node), "gone at once")
	check(is_instance_valid(node) and node.is_inside_tree(), "its node still there in the steps")
	var kept := Node.new()
	TreeLater.free_at_once(kept)
	check(not is_instance_valid(kept), "one out of the tree is freed at once")
	TreeLater.run()
	check(not is_instance_valid(node), "freed after the steps")
	check(not TreeLater.is_gone(parent), "a node not freed is not gone")
	parent.free()


func test_work_on_the_main_thread_meets_the_tree_as_outside_the_steps() -> void:
	var parent := Node.new()
	root.add_child(parent)
	var entered := Node.new()
	var left := Node.new()
	parent.add_child(left)
	TreeLater.holding = true
	TreeLater.add(parent, entered)
	TreeLater.remove(left)
	var seen: Array = []
	var result: Variant = TreeLater.on_main(func() -> int:
		seen.append(entered.get_parent() == parent)
		seen.append(left.get_parent() == null)
		seen.append(TreeLater.holding)
		var later := Node.new()
		TreeLater.add(parent, later)
		seen.append(later.get_parent() == parent)
		return 7)
	check_equal(result, 7, "what the work returns")
	check_equal(seen, [true, true, false, true], "the steps' changes made first, its own at once")
	check(TreeLater.holding, "the steps hold again after it")
	TreeLater.run()
	left.free()
	parent.free()

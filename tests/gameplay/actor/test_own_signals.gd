extends "res://tests/support/suite.gd"
## A body's and its components' own signals are no Node's (perf plan T4-11, the signals' second
## half: docs/milestones/perf-t4-11-signals.md; gameplay/actor/README.md, "A body's own signals"):
## each script keeps them on a small object of its own (`_signals`, its inner class `Signals`) and
## hands each as a property of the signal's name, so a step may send and connect them on the tick's
## thread, which the engine refuses of a Node in the tree.
##
## - Every such signal is its object's, never its node's, and the property hands it.
## - Listeners are called in the order they connected, as a Node's are.
## - Sent and connected from another thread while the body is in the tree: heard there, no error.
## - A body freed frees its signals' objects, with the game's own listeners connected (its
##   components', its controller's, its looks' through `ViewLater`): no listener keeps one alive.
##
## What form the properties have is tests/core/test_state_declared.gd's; that they are no state,
## tests/core/test_state_walk.gd's.
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ActorFixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const EXPLODING_BARREL: PropBase = preload("res://content/props/exploding_barrel/exploding_barrel.tres")

var fx: AIFixture
var _world: ActorFixture


func before_each() -> void:
	fx = AIFixture.new(root)
	_world = null


func after_each() -> void:
	fx.free_all()
	if _world != null:
		_world.free_all()


## A boss on the imp's body: phases, a presence, a brain, a creature's look.
func _boss() -> Actor:
	var data: EnemyBase = AIFixture.staffed([[&"bolt"]])
	data.id = &"test_boss"
	data.boss = true
	data.max_health = 200.0
	var first := EnemyPhase.new()
	first.health_below = 0.6
	data.phases = [first] as Array[EnemyPhase]
	return fx.imp(Vector2(80.0, 0.0), data)


## A prop of the game with states (its triggers, its look), in the second world.
func _barrel() -> Actor:
	_world = ActorFixture.new(root)
	return _world.add(PropBody.make(EXPLODING_BARREL), Vector2(200.0, 200.0))


## `node` and every node under it that keeps signals of its own.
func _keepers(node: Node, into: Array[Node]) -> void:
	if node.get(StateWalk.SIGNALS_MEMBER) is RefCounted:
		into.append(node)
	for child in node.get_children():
		_keepers(child, into)


func _connections(holder: Object) -> int:
	var count: int = 0
	for info: Dictionary in holder.get_signal_list():
		count += holder.get_signal_connection_list(info["name"]).size()
	return count


func test_each_signal_is_its_objects_and_the_property_hands_it() -> void:
	var keepers: Array[Node] = []
	_keepers(fx.players[0], keepers)
	_keepers(_boss(), keepers)
	_keepers(_barrel(), keepers)
	var scripts: Dictionary[String, bool] = {}
	var signals: int = 0
	for keeper in keepers:
		var script := keeper.get_script() as Script
		var holder := keeper.get(StateWalk.SIGNALS_MEMBER) as RefCounted
		var names: PackedStringArray = StateWalk.handed_signals(script)
		if not scripts.has(script.resource_path):
			signals += names.size()
		scripts[script.resource_path] = true
		for name in names:
			var handed: Signal = keeper.get(name)
			check(handed.get_object() == holder and handed.get_name() == StringName(name), "%s.%s is its signals' object's" % [script.resource_path.get_file(), name])
			check(not keeper.has_signal(name), "%s: the node has no signal %s" % [script.resource_path.get_file(), name])
	var found: Array = scripts.keys()
	found.sort()
	check_equal(found, [
		"res://gameplay/actor/actor.gd", "res://gameplay/actor/caster.gd", "res://gameplay/actor/health.gd",
		"res://gameplay/actor/inventory.gd", "res://gameplay/actor/phases.gd", "res://gameplay/actor/prop_state_triggers.gd",
	], "the scripts of a wizard, a boss and a prop that keep signals of their own")
	# 19 since T4-11i: the body's `looks_asked` (its looks set up at the close); 20 with the Inventory's
	# `worn_changed` (the relic slots); 21 with the body's `landed` (a boss's entrance); 22 with a health
	# that waits at a mark (`waits_changed`, the wizard's); 23 with the Inventory's `relic_carried` (a relic with no slot).
	check_equal(signals, 23, "their signals")


func test_listeners_hear_in_the_order_they_connected() -> void:
	var body: Actor = fx.imp()
	var heard: Array[String] = []
	var first: Callable = func(_by: int, _amount: float, _element: StringName) -> void: heard.append("first")
	var second: Callable = func(_by: int, _amount: float, _element: StringName) -> void: heard.append("second")
	var third: Callable = func(_by: int, _amount: float, _element: StringName) -> void: heard.append("third")
	var before: int = body.damaged.get_connections().size()
	body.damaged.connect(first)
	body.damaged.connect(second)
	body.damaged.connect(third)
	body.damaged.emit(-1, 1.0, &"")
	check_equal(heard, ["first", "second", "third"] as Array[String], "in connection order")
	heard.clear()
	body.damaged.disconnect(first)
	body.damaged.connect(first)
	check(body.damaged.is_connected(first), "connected again")
	body.damaged.emit(-1, 1.0, &"")
	check_equal(heard, ["second", "third", "first"] as Array[String], "one connected again hears last")
	body.damaged.disconnect(first)
	body.damaged.disconnect(second)
	body.damaged.disconnect(third)
	check_equal(body.damaged.get_connections().size(), before, "let go")


func test_a_body_in_the_tree_is_signalled_from_another_thread() -> void:
	# A build with no threads (the web's) has nothing to check here.
	if not OS.has_feature("threads"):
		return
	var body: Actor = fx.imp()
	check(body.is_inside_tree(), "the body is in the tree")
	var heard: Array[int] = []
	var listener: Callable = func(killer: int) -> void: heard.append(killer)
	var thread := Thread.new()
	# The engine's checks are on in a thread by default: a Node's signal would be refused here, with
	# an error (which fails a test's log).
	thread.start(func() -> bool:
		body.health.depleted.connect(listener)
		var connected: bool = body.health.depleted.is_connected(listener)
		body.health.depleted.emit(7)
		body.health.depleted.disconnect(listener)
		return connected and not body.health.depleted.is_connected(listener))
	check(thread.wait_to_finish(), "connected, asked and let go on the thread")
	check_equal(heard, [7] as Array[int], "and heard there")


func test_a_freed_body_frees_its_signals_objects() -> void:
	var boss: Actor = _boss()
	var barrel: Actor = _barrel()
	var bodies: Array[Actor] = [fx.players[0], boss, barrel]
	# The game's own traffic first: a hit (the body's `damaged`, its health's `changed`, the boss's
	# phase), steps of the brain and the looks.
	fx.combat.hit(fx.players[0].id, boss, 100.0)
	fx.run_all(4)
	check(barrel.state_triggers.enter(&"fusing"), "the barrel is lit (its `entered`)")
	var keepers: Array[Node] = []
	for body in bodies:
		_keepers(body, keepers)
	var holders: Array[WeakRef] = []
	var connections: int = 0
	for keeper in keepers:
		var holder := keeper.get(StateWalk.SIGNALS_MEMBER) as RefCounted
		connections += _connections(holder)
		check(holder.get_reference_count() <= 2, "%s: only its node holds its signals' object (and this test's local): %d" % [keeper.name, holder.get_reference_count()])
		holders.append(weakref(holder))
		holder = null
	check(holders.size() >= 8, "signals' objects of the three bodies and their components: %d" % holders.size())
	check(connections >= 8, "with the game's listeners connected: %d" % connections)
	fx.players.clear()
	fx.enemies.clear()
	_world.actors.clear()
	for body in bodies:
		body.free()
	var left: int = 0
	for holder in holders:
		if holder.get_ref() != null:
			left += 1
	check_equal(left, 0, "every signals' object went with its body")

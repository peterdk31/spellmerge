extends "res://tests/support/suite.gd"
## A body that comes apart into two halves (`EnemyAdds.halves`; content/bosses/README.md, "Halves"), on the real
## autoloads: a test boss made here whose phase calls its other half. The half stands where it stands and the two are
## flung apart, they share one health, the half goes quietly as its caller lets go of it, and the boss's death is one
## death, with its payoff.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const WHOLE_ID: StringName = &"test_halves_whole"
const LAIR: StringName = &"test_halves_lair"

var flow: FlowScript
var input: Node
var events: EventBus
var combat: Node
var registry: Node
var was_run: StringName
## [is the whole, bursting] of each death, in order.
var deaths: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	combat = root.get_node("Combat")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	deaths.clear()
	events.connect("enemy_died", _on_enemy_died)
	if registry.call("get_resource", &"bosses", WHOLE_ID) == null:
		registry.call("add", &"bosses", _make_whole())
	was_run = flow.run_id_to_play
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)
	input.add_virtual_device(0)
	events.emit_signal("play_requested", 0)
	Spawning.land(flow)


func after_each() -> void:
	events.disconnect("enemy_died", _on_enemy_died)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = was_run
	input.leave(0)
	await commands_applied()


func _on_enemy_died(_killer: int, enemy: Node, _position: Vector2, _shot: int) -> void:
	deaths.append([(enemy as Actor).data.id == WHOLE_ID, (enemy as Actor).bursting])


func _make_whole() -> EnemyBase:
	var data: EnemyBase = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
	data.id = WHOLE_ID
	data.boss = true
	data.biomes = [LAIR] as Array[StringName]
	data.max_health = 100.0
	var half := EnemyAdds.new()
	half.enemy = &"ember_imp"
	half.count = 1
	half.halves = 200.0
	var apart := EnemyPhase.new()
	apart.health_below = 0.6
	apart.transition = 0.0
	apart.adds = [half] as Array[EnemyAdds]
	var together := EnemyPhase.new()
	together.health_below = 0.25
	together.transition = 0.0
	together.clears_air = true
	data.phases = [apart, together] as Array[EnemyPhase]
	return data


func _whole() -> Actor:
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data.id == WHOLE_ID:
			return enemy as Actor
	return null


func _half() -> Actor:
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data.id != WHOLE_ID:
			return enemy as Actor
	return null


func _come_apart() -> void:
	combat.call("hit", -1, _whole(), 45.0)
	_whole().phases.step(0.01)


func test_its_data_is_sound_and_wrong_ones_are_named() -> void:
	var data: EnemyBase = _whole().data
	check_equal(data.problems(), PackedStringArray(), "a boss that comes apart")
	var wrong: EnemyAdds = data.phases[0].adds[0].duplicate() as EnemyAdds
	wrong.count = 2
	check(not wrong.problems().is_empty(), "two are no half")


func test_the_half_stands_where_it_stood_and_they_are_flung_apart() -> void:
	var at: Vector2 = _whole().place()
	_come_apart()
	var half: Actor = _half()
	check(half != null and not half.is_spawning(), "it is there at once")
	check(half.place().distance_to(at) < 1.0, "in the same place")
	check(half.half_of == _whole() and _whole().partners == ([half] as Array[Actor]), "and they are two halves")
	check((combat.call("knockback_of", half.id) as Vector2).x > 0.0 and (combat.call("knockback_of", _whole().id) as Vector2).x < 0.0, "flung to two sides")


func test_they_have_one_health() -> void:
	_come_apart()
	var whole: Actor = _whole()
	var half: Actor = _half()
	var own: float = half.health.health
	combat.call("hit", -1, half, 10.0)
	check(is_equal_approx(whole.health.health, 45.0), "what hurts the half hurts the whole: %s" % whole.health.health)
	check_equal(half.health.health, own, "its own is not touched")
	whole.health.protect(1.0)
	check(not combat.call("hit", -1, half, 10.0), "nor is it hurt while the whole is not")


func test_the_half_goes_as_they_come_together() -> void:
	_come_apart()
	combat.call("hit", -1, _half(), 35.0)
	_whole().phases.step(0.01)
	flow.step(0.01)
	check_equal(_half(), null, "it is gone")
	check_equal(deaths, [[false, false]], "as any add that crumbles")
	check(_whole().partners.is_empty() and _whole().partner_fell_at != Vector2.ZERO, "the whole knows from where")


func test_the_last_hit_on_either_ends_both_and_pays_once() -> void:
	_come_apart()
	combat.call("hit", -1, _half(), 1000.0)
	flow.step(0.01)
	check_equal(deaths[0], [true, false], "the boss falls as itself, with its payoff")
	check_equal(flow.enemies_left(), 0, "and its half with it")


## In play the whole is freed at its tick's close and its half crumbles the tick after: the half may not ask
## a body that is gone (the game crashed there, 2026-12-26).
func test_the_half_goes_after_the_whole_is_freed() -> void:
	_come_apart()
	var whole: Actor = _whole()
	var half: Actor = _half()
	combat.call("hit", -1, half, 1000.0)
	check(whole.is_dying() and half.partners.is_empty(), "the half fights beside nobody from its whole's death on")
	for frame in 5:
		if is_instance_valid(whole):
			await process_frame
	check(not is_instance_valid(whole), "the whole is freed")
	flow.step(0.01)
	check_equal(flow.enemies_left(), 0, "and its half goes with it")
	check_equal(deaths, [[true, false], [false, false]], "two deaths, the boss's with its payoff")


func test_a_snapshot_keeps_the_halves() -> void:
	_come_apart()
	var tick: Node = root.get_node("Tick")
	var snapshot: Snapshot = Snapshot.take(tick.call("state_areas"), root)
	check_equal(snapshot.problems, PackedStringArray(), "the snapshot is whole")
	combat.call("hit", -1, _half(), 1000.0)
	flow.step(0.01)
	check_equal(snapshot.restore(tick.call("state_areas"), root), PackedStringArray(), "restored without problems")
	check(_half().half_of == _whole(), "two halves again")


## The owner, 2026-12-29: "Duo bosses should not aggro eachother": not through a snapshot either.
func test_neither_half_goes_for_the_other() -> void:
	_come_apart()
	var tick: Node = root.get_node("Tick")
	combat.call("hit", _half().id, _whole(), 1.0)
	combat.call("hit", _whole().id, _half(), 1.0)
	for body: Actor in [_whole(), _half()]:
		check((body.controller as AIController).brain.grudge == null, "hit by the other: no grudge")
	# A grudge held as the snapshot was taken (one from before this rule) comes back, and is let go at the first thought.
	var held: AIBrain = (_whole().controller as AIController).brain
	held.grudge = _half()
	held._grudge_left = 4.0
	var snapshot: Snapshot = Snapshot.take(tick.call("state_areas"), root)
	held._drop_grudge()
	check_equal(snapshot.restore(tick.call("state_areas"), root), PackedStringArray(), "restored without problems")
	held = (_whole().controller as AIController).brain
	check(held.grudge == _half(), "restored with it")
	held.think(0.01, ActorIntent.new())
	check(held.grudge == null, "and let go")
	check(_whole().fights_beside(_half()) and _half().fights_beside(_whole()), "side by side")

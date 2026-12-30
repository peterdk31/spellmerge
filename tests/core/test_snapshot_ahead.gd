extends "res://tests/support/suite.gd"
## The records made ready before a snapshot (core/sim/snapshot_ahead.gd): a snapshot taken with them is the one taken
## whole in that tick, record by record and byte by byte, whatever happened in the world in between.
# unit-test-heavy

const SnapshotSame := preload("res://tests/support/snapshot_same.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")

## Ticks between two snapshots, and how many are taken.
const APART: int = 25
const TIMES: int = 8




func _written(snapshot: Snapshot, areas: Dictionary) -> PackedByteArray:
	var writer := StateWriter.new(snapshot, StateWriter.services_of(areas))
	writer.step()
	check_equal(writer.problem, "", "written")
	return writer.bytes


## The snapshot with `ahead` against one taken whole.
func _check_same(areas: Dictionary, ahead: SnapshotAhead, what: String) -> void:
	var whole := Snapshot.take(areas, root)
	var quick := Snapshot.take(areas, root, ahead)
	check_equal(SnapshotSame.apart(quick, whole), "", "%s: the same records" % what)
	check(_written(quick, areas) == _written(whole, areas), "%s: the same bytes" % what)


## The bodies at rest among `areas`, by area.
func _resting(areas: Dictionary) -> Array[Actor]:
	var found: Array[Actor] = []
	for name: String in areas:
		var body := areas[name] as Actor
		if body != null and body.health != null and body.rest_leaf() != null:
			found.append(body)
	return found


func test_a_world_walked_through_is_the_same_as_taken_whole() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.call(&"join", 0, 0)
	var walk := WorldWalk.new(root)
	check(walk.start(2), "the world starts")
	var tick: Node = root.get_node("Tick")
	var at: int = 0
	for time in TIMES:
		var ahead := SnapshotAhead.new()
		var ready: int = 0
		for _tick in APART:
			walk.play(at)
			at += 1
			# A little each tick, going round again when all were looked at.
			ahead.prepare(tick.call(&"state_areas"), root, 300)
			ready = maxi(ready, ahead.count())
		check(ready > 0, "snapshot %d: bodies made ready (%d)" % [time, ready])
		_check_same(tick.call(&"state_areas"), ahead, "snapshot %d" % time)
	root.get_node("Flow").call(&"stop_run")
	input.call(&"leave", 0)


## What is hit, moved, gone or come between the making ready and the snapshot is taken as it is then.
func test_what_changed_since_is_taken_as_it_is() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.call(&"join", 0, 0)
	var walk := WorldWalk.new(root)
	check(walk.start(2), "the world starts")
	for at in 10:
		walk.play(at)
	var tick: Node = root.get_node("Tick")
	var areas: Dictionary = tick.call(&"state_areas")
	var ahead := SnapshotAhead.new()
	check(ahead.prepare(areas, root), "every area looked at")
	var bodies: Array[Actor] = _resting(areas)
	check(bodies.size() >= 7 and ahead.count() >= 7, "bodies at rest (%d, %d ready)" % [bodies.size(), ahead.count()])
	bodies[0].health.health -= 0.5
	bodies[1].set_local_place(bodies[1].place() + Vector2(1.0, 0.0))
	bodies[2].aim = Vector2(-0.0, 1.0) if bodies[2].aim == Vector2.DOWN else Vector2.DOWN
	bodies[3].health.invincible = not bodies[3].health.invincible
	bodies[4].room += 1
	_check_same(areas, ahead, "five changed")
	# Handed out once: what is left is what changed.
	check(ahead.count() <= 5, "the records went with the snapshot (%d left)" % ahead.count())
	check(ahead.prepare(areas, root), "made again")
	var fewer: Dictionary = areas.duplicate()
	fewer.erase(areas.find_key(bodies[5]))
	bodies[6].health.health -= 0.5
	_check_same(fewer, ahead, "one gone, one hit")
	check(ahead.prepare(tick.call(&"state_areas"), root), "and again")
	bodies[6].health.health += 0.5
	for at in range(10, 40):
		walk.play(at)
	_check_same(tick.call(&"state_areas"), ahead, "half a second on")
	root.get_node("Flow").call(&"stop_run")
	input.call(&"leave", 0)


## In pieces it makes some each time, and says when it is through.
func test_it_is_made_in_pieces() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.call(&"join", 0, 0)
	var walk := WorldWalk.new(root)
	check(walk.start(2), "the world starts")
	var areas: Dictionary = root.get_node("Tick").call(&"state_areas")
	var whole := SnapshotAhead.new()
	whole.prepare(areas, root)
	var pieces := SnapshotAhead.new()
	var steps: int = 1
	while not pieces.prepare(areas, root, 1):
		steps += 1
		check(pieces.count() <= steps, "one body at most each time")
		if steps > areas.size() + 1:
			break
	check(steps > 1 and steps <= areas.size() + 1, "in %d pieces" % steps)
	check_equal(pieces.count(), whole.count(), "as many as made at once")
	root.get_node("Flow").call(&"stop_run")
	input.call(&"leave", 0)


## The rooms' queues of a world, most of them empty, are kept as one word each, and come back empty.
func test_a_queue_with_nothing_in_it_is_idle() -> void:
	var queue := RoomSpawning.new()
	check(queue.idle(), "a new one")
	queue.begin([&"bat"] as Array[StringName], PackedInt32Array([1]), 0, 0, 0.5)
	check(not queue.idle(), "with one to come")
	queue.next(0.0, 0)
	check(not queue.idle(), "its pace is left over")

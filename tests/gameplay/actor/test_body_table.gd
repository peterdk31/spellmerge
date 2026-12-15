extends "res://tests/support/suite.gd"
## The actor table's body table (perf plan change 2, C1 and C6, docs/milestones/perf-plan.md;
## core/actors/README.md, "The body table"): `places` is the state of where each body stands (C6),
## written by every move (`Actor.set_place`), and each node is put where its row says after the tick
## (`Actor.show_places`); `velocities` is the state of its velocity (C6e, `Actor.velocity` over its
## row); `radii` and `body_flags` follow the nodes. Each body writes its row when its id opens and
## after a restore; a closed id's row is empty. Checked on a real Tick stepping
## the bodies, through moves, a body put somewhere from outside, spawns, downs, falls, deaths, a new
## size, and a snapshot taken and restored from the rows.

const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const TickScript := preload("res://core/sim/tick.gd")
const Snapshot := preload("res://core/sim/snapshot.gd")
const BodyRows := preload("res://tests/support/body_rows.gd")

const START: Vector2 = Vector2(100.0, 100.0)

var _world: Fixture
var _tick: TickScript


func before_each() -> void:
	_world = Fixture.new(root)
	_world.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	_tick = own(TickScript.new()) as TickScript
	_tick.actors = _world.table


func after_each() -> void:
	_world.free_all()


## A body the Tick steps (the fixture's are stepped by hand).
func _body(at: Vector2, kinds: Array[StringName], controller: ActorController = null) -> Actor:
	var body: Actor = _world.actor(at, kinds, controller)
	body.ticking = true
	return body


func _run(ticks: int) -> void:
	for i in ticks:
		_tick.run(TickScript.DT)


## Every open body's row is what its node says, and every other row is empty.
func _check_rows(label: String) -> void:
	check_equal(BodyRows.rows_wrong(_world.table), PackedStringArray(), label)


func test_a_body_writes_its_row_as_its_id_opens() -> void:
	var body: Actor = _body(START, [&"health", &"mover"])
	check(body.id != ActorsScript.NONE, "it has an id")
	check_equal(_world.table.places[body.id], START, "where it stands")
	check_equal(_world.table.radii[body.id], body.wall_radius(), "its radius against the walls")
	check(body.wall_radius() > 0.0, "a radius of its own")
	check_equal(_world.table.body_flags[body.id], ActorsScript.FLAG_BODY, "a body's row, standing")
	_check_rows("every row as the nodes say")


func test_the_rows_follow_a_walk_tick_by_tick() -> void:
	var walker := Fixture.Scripted.new()
	walker.move = Vector2(1.0, 0.5)
	var body: Actor = _body(START, [&"health", &"mover"], walker)
	var other: Actor = _body(START + Vector2(0.0, 60.0), [&"health", &"mover"])
	for i in 20:
		_run(1)
		_check_rows("tick %d" % i)
	check(body.global_position.x > START.x + 10.0, "it walked: %s" % body.global_position)
	check(_world.table.velocities[body.id] != Vector2.ZERO, "with a velocity")
	check_equal(_world.table.places[other.id], other.global_position, "the one standing too")


func test_a_body_put_from_outside_is_in_its_row_at_once() -> void:
	var prop: Actor = _world.prop(START)
	prop.ticking = true
	var body: Actor = _body(START + Vector2(40.0, 0.0), [&"health", &"mover"])
	_run(1)
	# As Flow places a body, or a swap moves another: between two bodies' steps.
	prop.set_place(Vector2(300.0, 200.0))
	body.set_local_place(Vector2(20.0, 30.0))
	check_equal(_world.table.places[prop.id], Vector2(300.0, 200.0), "the prop's row at once")
	check_equal(prop.place(), Vector2(300.0, 200.0), "where it stands is its row")
	check_equal(_world.table.places[body.id], Vector2(20.0, 30.0), "the body's row at once")
	body.velocity = Vector2(5.0, 0.0)
	_run(1)
	check(_world.table.is_still(prop.id), "the prop is still: never stepped")
	_check_rows("the still prop and the body")
	check_equal(_world.table.places[prop.id], Vector2(300.0, 200.0), "the still prop where it was put")
	check_equal(_tick.places_moved_past, 0, "no node was put back: every move went through the table")


## The row is the state (perf plan C6): a node moved past the table (its position set, not its row)
## is put back where its row says after the tick, and counted (`Tick.places_moved_past`).
func test_a_node_moved_past_its_row_is_put_back_after_the_tick() -> void:
	var prop: Actor = _world.prop(START)
	prop.ticking = true
	_run(1)
	prop.position = Vector2(300.0, 200.0)
	check_equal(prop.place(), START, "the prop's row stays")
	_run(1)
	check_equal(prop.global_position, START, "the prop's node back where its row says")
	check_equal(_tick.places_moved_past, 1, "one node put back")
	_check_rows("every row and node the same again")


func test_spawns_downs_and_falls_are_in_the_flags() -> void:
	var rising: Actor = Actor.new()
	rising.add_child(Mover.new())
	rising.spawn(TickScript.DT * 3.0, &"")
	rising = _world.add(rising, START)
	rising.ticking = true
	check_equal(_world.table.body_flags[rising.id], ActorsScript.FLAG_BODY | ActorsScript.FLAG_DOWN | ActorsScript.FLAG_SPAWNING, "spawning in: down")
	_run(1)
	_check_rows("still spawning")
	_run(3)
	check(not rising.is_spawning(), "landed")
	check_equal(_world.table.body_flags[rising.id], ActorsScript.FLAG_BODY, "standing")
	rising.set_down(true)
	check_equal(_world.table.body_flags[rising.id], ActorsScript.FLAG_BODY | ActorsScript.FLAG_DOWN, "downed")
	rising.set_down(false)
	check_equal(_world.table.body_flags[rising.id], ActorsScript.FLAG_BODY, "up again at once")
	_check_rows("every flag")


## A fall on a real hole (tests/gameplay/actor/test_fall.gd's crack): the row is the node's on
## every tick, as it falls (`_fall`), lands and, a body no seat owns, dies of it (`_land`).
func test_a_fall_and_its_end_are_in_the_row_every_tick() -> void:
	_world.projectiles.set_holes([Rect2(200.0, 0.0, 32.0, 360.0)] as Array[Rect2])
	_world.combat.registry = _world.registry
	var body: Actor = _body(Vector2(150.0, 100.0), [&"health", &"hurtbox", &"mover", &"caster"])
	_run(2)
	_world.bus.caster_move_requested.emit(body.caster_number(), &"teleport", Vector2(66.0, 0.0), 0.0, _world.tag_of(body))
	var id: int = body.id
	var fell: bool = false
	for i in 40:
		_run(1)
		if not is_instance_valid(body) or not body.is_inside_tree():
			break
		fell = fell or body.is_falling()
		if body.is_falling():
			check_equal(_world.table.body_flags[id] & ActorsScript.FLAG_FALLING, ActorsScript.FLAG_FALLING, "falling, tick %d" % i)
		_check_rows("tick %d" % i)
	check(fell, "it fell")
	check(not is_instance_valid(body) or body.is_dying(), "and died of it")


## A swap moves another body in the middle of the bodies' step (`Mover`): its row hears it at once.
func test_a_swap_is_in_the_moved_bodys_row_at_once() -> void:
	var body: Actor = _body(START, [&"health", &"mover"])
	_run(1)
	_world.bus.target_move_requested.emit(0, body, Vector2(220.0, 140.0))
	check_equal(body.global_position, Vector2(220.0, 140.0), "swapped there")
	_check_rows("its row at once")


func test_a_new_size_is_in_the_radius() -> void:
	var body: Actor = _body(START, [&"health", &"mover"])
	var radius: float = body.wall_radius()
	body.set_size(2.0)
	check_equal(_world.table.radii[body.id], radius * 2.0, "twice the radius at once")
	_check_rows("after the new size")


func test_a_death_marks_the_row_and_its_end_empties_it() -> void:
	var body: Actor = _body(START, [&"health", &"mover"])
	var other: Actor = _body(START + Vector2(30.0, 0.0), [&"health", &"mover"])
	var id: int = body.id
	body.die(ActorsScript.NONE)
	check_equal(_world.table.body_flags[id], ActorsScript.FLAG_BODY | ActorsScript.FLAG_DYING, "dying at once, still in its row")
	_check_rows("dying")
	_world.actors.erase(body)
	body.free()
	check_equal(_world.table.body_flags[id], 0, "its id closed: no flags")
	check_equal(_world.table.places[id], Vector2.ZERO, "and no place")
	check_equal(_world.table.radii[id], 0.0, "nor radius")
	_run(1)
	_check_rows("the rest as the nodes say")
	var next: Actor = _body(START + Vector2(0.0, 50.0), [&"health"])
	check_equal(next.id, id, "the id handed out again")
	check_equal(_world.table.places[id], next.global_position, "the new body's row")
	check(other.is_inside_tree(), "the other stood by")


func test_a_restore_writes_the_rows_again() -> void:
	# Bodies with no controller of a test's own, so the snapshot takes them whole; moved by hand.
	var body: Actor = _body(START, [&"health", &"hurtbox", &"mover"])
	var standing: Actor = _body(START + Vector2(0.0, 80.0), [&"health", &"hurtbox", &"mover"])
	_run(5)
	var at: Vector2 = body.global_position
	var snapshot := Snapshot.take(_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	body.set_place(body.place() + Vector2(40.0, 0.0))
	_run(10)
	standing.set_size(1.5)
	standing.set_down(true)
	# A body opened after the snapshot: the restore frees it, and its id's row empties.
	var late: Actor = _body(START + Vector2(200.0, 0.0), [&"health", &"hurtbox", &"mover"])
	var late_id: int = late.id
	_run(1)
	check(_world.table.places[body.id] != at, "it moved on: %s" % _world.table.places[body.id])
	check_equal(snapshot.restore(_areas(), root, _world.prepare), PackedStringArray(), "restored")
	check_equal(body.global_position, at, "back where it was")
	check_equal(_world.table.places[body.id], at, "its row back with it")
	check(not is_instance_valid(late) or not late.is_inside_tree(), "the late body is gone")
	check_equal(_world.table.body_flags[late_id], 0, "its row empty")
	_check_rows("every row as the restored nodes say")
	_run(3)
	_check_rows("and on from there")


## A snapshot keeps a body's place from its row, not its node (perf plan C6), and gives the row back,
## the node with it.
func test_a_snapshot_saves_and_restores_the_row_not_the_node() -> void:
	var body: Actor = _body(START, [&"health", &"hurtbox", &"mover"])
	_run(2)
	var at: Vector2 = Vector2(150.0, 90.0)
	body.set_place(at)
	# The node moved past the row, as no simulation code may: the snapshot takes the row.
	body.position = Vector2(10.0, 10.0)
	var snapshot := Snapshot.take(_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	body.set_place(Vector2(400.0, 300.0))
	_run(2)
	check_equal(snapshot.restore(_areas(), root, _world.prepare), PackedStringArray(), "restored")
	check_equal(_world.table.places[body.id], at, "its row back where the row was")
	check_equal(body.global_position, at, "its node from the row")
	_check_rows("every row as the nodes say")


func _areas() -> Dictionary:
	var areas: Dictionary = {"Actors": _world.table, "Projectiles": _world.projectiles, "Spells": _world.spells, "Combat": _world.combat}
	for body in _world.actors:
		if is_instance_valid(body) and body.is_inside_tree() and body.id != ActorsScript.NONE:
			areas["actor %d" % body.id] = body
	return areas


## A body's velocity is its row (perf plan C6e): set, it is in the row at once; with no id (out of the
## tree) the body keeps it, and its row takes it back as the id opens again.
func test_a_velocity_is_its_row_and_kept_out_of_the_tree() -> void:
	var body: Actor = _body(START, [&"health", &"mover"])
	var table: ActorsScript = _world.table
	body.velocity = Vector2(12.5, -3.25)
	check_equal(table.velocities[body.id], Vector2(12.5, -3.25), "in its row at once")
	table.velocities[body.id] = Vector2(4.0, 2.0)
	check_equal(body.velocity, Vector2(4.0, 2.0), "read from its row")
	var parent: Node = body.get_parent()
	var id: int = body.id
	parent.remove_child(body)
	check_equal(body.id, ActorsScript.NONE, "out of the tree: no id")
	check_equal(table.velocities[id], Vector2.ZERO, "its row emptied")
	check_equal(body.velocity, Vector2(4.0, 2.0), "the body keeps its velocity")
	body.velocity = Vector2(-1.0, 7.0)
	parent.add_child(body)
	check(body.id != ActorsScript.NONE, "in again: an id")
	check_equal(table.velocities[body.id], Vector2(-1.0, 7.0), "its row takes the velocity it kept")
	_check_rows("every row as the bodies say")


## During the Tick's steps a move writes the row alone (perf plan C6f, `Actor.views_later`): the node
## stays where it was shown until the steps are done, then shows the row, the same bits a move
## outside the steps leaves, and is not counted as moved past the table.
func test_a_move_in_the_steps_writes_the_row_alone_and_is_shown_after() -> void:
	var body: Actor = _body(START, [&"health", &"mover"])
	_run(1)
	var shown: Vector2 = body.global_position
	Actor.views_later = true
	body.set_place(Vector2(150.25, 90.5))
	var row: Vector2 = _world.table.places[body.id]
	var node_then: Vector2 = body.global_position
	Actor.views_later = false
	check_equal(node_then, shown, "the node untouched in the steps")
	check_equal(row, Vector2(150.25, 90.5), "the row has it")
	var other: Actor = _body(START + Vector2(0.0, 40.0), [&"health", &"mover"])
	other.set_place(Vector2(150.25, 90.5))
	check_equal(var_to_bytes(row), var_to_bytes(_world.table.places[other.id]), "the same bits as a move outside the steps")
	var ids := PackedInt32Array()
	var n: int = _world.table.open_ids(ids)
	check_equal(Actor.show_places(_world.table, ids, n), 0, "shown after: not moved past the table")
	check_equal(body.global_position, Vector2(150.25, 90.5), "the node shows the row")
	_check_rows("every row and node the same")


## A view that reads more of a body than its place mid-tick (an enemy's break as it dies) shows the
## body's row on its node first (`Actor.show_place`, perf plan C6f): its children are then where it is.
func test_a_view_can_show_a_bodys_row_mid_tick() -> void:
	var body: Actor = _body(START, [&"health", &"mover"])
	var child := Node2D.new()
	body.add_child(child)
	child.position = Vector2(3.0, -4.0)
	_run(1)
	Actor.views_later = true
	body.set_place(Vector2(210.0, 75.0))
	check_equal(child.global_position, START + Vector2(3.0, -4.0), "mid-tick its child is where the steps began")
	Actor.show_place(body)
	var child_then: Vector2 = child.global_position
	Actor.views_later = false
	check_equal(child_then, Vector2(213.0, 71.0), "shown: its child is where the body is")
	var ids := PackedInt32Array()
	var n: int = _world.table.open_ids(ids)
	check_equal(Actor.show_places(_world.table, ids, n), 0, "not counted as moved past the table")
	_check_rows("every row and node the same")


## In the steps a body's moves are carried under its parent's transform as its row keeps it
## (`Actors.parent_xforms`, perf plan change 4, T4-4): the steps read no node's transform, and the
## moves leave the same bits as outside them. The kept transform follows the parent: kept as the id
## opens, and again after each tick's steps (`show_places`).
func test_moves_in_the_steps_take_the_parents_transform_from_the_row() -> void:
	var body: Actor = _body(START, [&"health", &"mover"])
	var other: Actor = _body(START + Vector2(0.0, 40.0), [&"health", &"mover"])
	var room := Node2D.new()
	room.position = Vector2(37.5, -12.25)
	body.get_parent().add_child(room)
	for moved: Actor in [body, other]:
		moved.reparent(room)
	var table: ActorsScript = _world.table
	check_equal(table.parent_xforms[body.id], room.get_global_transform(), "kept as its id opens under the room")
	Actor.views_later = true
	body.set_local_place(Vector2(10.25, 20.5))
	var local_row: Vector2 = table.places[body.id]
	var local_read: Vector2 = body.local_place()
	body.set_place(Vector2(150.25, 90.5))
	var row: Vector2 = table.places[body.id]
	Actor.views_later = false
	check_equal(local_row, room.get_global_transform() * Vector2(10.25, 20.5), "a local move under the kept transform")
	check_equal(local_read, Vector2(10.25, 20.5), "read back under it")
	other.set_place(Vector2(150.25, 90.5))
	check_equal(var_to_bytes(row), var_to_bytes(table.places[other.id]), "the same bits as a move outside the steps")
	room.position = Vector2(-8.0, 64.0)
	var ids := PackedInt32Array()
	var n: int = table.open_ids(ids)
	Actor.show_places(table, ids, n)
	check_equal(table.parent_xforms[body.id], room.get_global_transform(), "kept again after the steps")
	check_equal(table.parent_xforms[other.id], room.get_global_transform(), "each body's")


## An asleep body (its place sleeps) whose row stays where its node was put is passed over by
## `show_places` (the still bodies pass, 2026-12-14), yet one whose node is moved past its row is
## still put back and counted: its node's transform notification marks it (`Actors.node_moved`), told
## by the engine in the frame, so it is put back at the first tick after a frame.
func test_an_asleep_body_is_passed_over_but_still_put_back_when_moved_past() -> void:
	var prop: Actor = _world.prop(START)
	prop.ticking = true
	_run(1)
	var table: ActorsScript = _world.table
	table.set_asleep(prop.id, true)
	_run(1)
	check_equal(table.node_moved[prop.id], 0, "shown and not moved since: no mark")
	_run(2)
	check_equal(_tick.places_moved_past, 0, "nothing moved past")
	prop.position = Vector2(300.0, 200.0)
	# The engine tells a 2D node's transform change at its flush, in the frame (deferred): in the game a
	# drawn frame is between two ticks, so the node is put back at the next tick's close.
	await process_frame
	check_equal(table.node_moved[prop.id], 1, "its node moved past the row is marked")
	_run(1)
	check_equal(prop.global_position, START, "the asleep prop's node back where its row says")
	check_equal(_tick.places_moved_past, 1, "one node put back")
	check_equal(table.node_moved[prop.id], 0, "and its mark taken")
	_check_rows("every row and node the same again")

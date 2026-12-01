extends "res://tests/support/suite.gd"
## What the views read of the actor table (perf plan T4-10c, core/actors/actors_view.gd): the
## table's view answers the table's questions. Attached (today) it is the table's own arrays, so
## it says what the table says at once, an id opened outside a tick too. Detached (for the tick's
## thread) it is a copy: it says what the last `hand_view` held whatever the table wrote since,
## every column of it, and takes the table again with the next.

const ActorsScript := preload("res://core/actors/actors.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

## A body as the table knows one: a node with its actor id.
class Body:
	extends Node2D
	var id: int = -1


var _table: ActorsScript
var _nodes: Array[Node2D] = []
var _ids: PackedInt32Array = PackedInt32Array()


func before_each() -> void:
	_table = own(ActorsScript.new()) as ActorsScript
	_nodes.clear()


## A body's node kept by `id`, its row written at `at`.
func _body(id: int, at: Vector2, radius: float = 6.0) -> Node2D:
	var node := Body.new()
	own(node)
	node.id = id
	_table.set_node(id, node)
	_table.write_row(id, at, Vector2.ZERO, radius, 0)
	_nodes.append(node)
	return node


## The first state: two enemies (ids 0 and 1), then wizards seated 0 and 1 at ids 2 and 3.
func _first_state() -> void:
	ActorSeats.seat_wizards(_table, 2, 2)
	for id in 4:
		_body(id, Vector2(10.0 * float(id), 5.0))


## The second state, every column of the first changed: enemy 1 and wizard 3 closed, id 1 opened
## again as a wizard of ramp 2 that seat 1 drives, seat 0 driving enemy 0 (a possession), a new
## enemy at id 3 and one at id 4, every row moved and every node another.
func _second_state() -> void:
	_table.close(1)
	_table.close(3)
	var again: int = _table.open(ActorsScript.TEAM_WIZARDS, 2, 1)
	_table.set_home(again, 1)
	_table.set_driver(0, ActorsScript.TEAM_WIZARDS, 0)
	ActorSeats.enemy(_table)
	ActorSeats.enemy(_table)
	for id in 5:
		_body(id, Vector2(-100.0 - float(id), 77.0), 9.0)
	_table.body_flags[2] |= ActorsScript.FLAG_DOWN


## Everything the view answers, as one comparable value.
func _said(by: Variant) -> Array:
	var said: Array = []
	var n: int = by.open_ids(_ids)
	said.append(_ids.slice(0, n))
	said.append(by.open_count() if by.has_method(&"open_count") else n)
	for id in 6:
		var node: Node = by.node_of(id)
		said.append([by.is_open(id), by.team_of(id), by.ramp_of(id), by.seat_of(id), by.budget_of(id), by.key_of(id),
				node.get_instance_id() if node != null else 0, by.places[id], by.radii[id], by.body_flags[id], by.teams()[id], by.nodes()[id]])
	for seat in ActorsScript.SEATS:
		said.append([by.actor_of_seat(seat), by.home_of_seat(seat), by.shown_of_seat(seat)])
	return said


func test_attached_it_says_what_the_table_says_at_once() -> void:
	var view: ActorsView = _table.view
	check(not view.detached, "a table's view starts attached")
	_first_state()
	check_equal(_said(view), _said(_table), "the first state, with no hand-over")
	_second_state()
	check_equal(_said(view), _said(_table), "the second, an id opened and closed outside a tick")
	_table.clear()
	check_equal(_said(view), _said(_table), "cleared")
	check_equal(view.open_ids(_ids), 0, "none open")


func test_detached_it_holds_the_last_copy_whatever_the_table_writes() -> void:
	_first_state()
	var first: Array = _said(_table)
	_table.detach_view()
	var view: ActorsView = _table.view
	check(view.detached, "detached")
	check_equal(_said(view), first, "detaching copies the table as it is")
	_second_state()
	var second: Array = _said(_table)
	check(first != second, "the two states differ")
	for column in first.size():
		if column >= 2 and column < 7:
			# Ids 0 to 4: every answer of the row but those that cannot differ is another.
			check(first[column] != second[column], "id %d's row changed between the states" % (column - 2))
	check_equal(_said(view), first, "the table changed with no hand-over: the view still says the first state")
	_table.hand_view()
	check_equal(_said(view), second, "handed over: the second")


func test_a_detached_views_arrays_are_its_own_and_sized_once() -> void:
	_first_state()
	_table.detach_view()
	var view: ActorsView = _table.view
	for name in ActorsView.SIM:
		var own_array: Variant = view.get(name)
		var size: int = own_array.size()
		check_equal(size, (_table.get(name) as Variant).size(), "%s is the table's size" % name)
		_table.hand_view()
		check_equal((view.get(name) as Variant).size(), size, "%s keeps its size through a copy" % name)
	# A write to the table reaches no array of the view (a shared buffer would show it).
	_table.places[2] = Vector2(4242.0, 4242.0)
	_table._team[2] = 77
	_table._node[2] = 99
	_table.body_flags[2] = 255
	check(view.places[2] != Vector2(4242.0, 4242.0) and view.team_of(2) != 77 and view.nodes()[2] != 99 and view.body_flags[2] != 255, "the table's writes are not the view's")


func test_a_body_stands_where_its_row_of_the_view_says() -> void:
	_first_state()
	var body: Node2D = _nodes[2]
	root.add_child(body)
	body.global_position = Vector2(900.0, 900.0)
	var view: ActorsView = _table.view
	check_equal(view.place_of(body), Vector2(20.0, 5.0), "a body: its row, not its node")
	var plain := Node2D.new()
	own(plain)
	root.add_child(plain)
	plain.global_position = Vector2(3.0, 4.0)
	var read_before: int = ActorsScript.node_places_read
	check_equal(view.place_of(plain), Vector2(3.0, 4.0), "a node no actor is: its own place")
	check_equal(ActorsScript.node_places_read, read_before, "and the view counts no node read of the simulation's")
	_table.detach_view()
	_table.places[2] = Vector2(-5.0, -5.0)
	check_equal(view.place_of(body), Vector2(20.0, 5.0), "detached, the row moved with no hand-over: where the copy says")
	_table.hand_view()
	check_equal(view.place_of(body), Vector2(-5.0, -5.0), "handed over: where it moved")
	# Its id closed and opened again by another body: the first is no body of the view's.
	_table.close(2)
	var other: Node2D = _body(_table.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY), Vector2(1.0, 1.0))
	_table.hand_view()
	check_equal(view.place_of(body), Vector2(900.0, 900.0), "a body whose id another holds now: its node's place")
	check_equal(view.place_of(other), Vector2(1.0, 1.0), "the new holder: its row")


func test_the_table_copies_a_detached_view_where_its_ids_change_outside_a_tick() -> void:
	_first_state()
	_table.detach_view()
	var view: ActorsView = _table.view
	_table.clear()
	check_equal(view.open_ids(_ids), 0, "cleared: the view shows none open at once")
	_first_state()
	check_equal(view.open_ids(_ids), 0, "opened since, not handed over")
	_table.rebuild_derived()
	check_equal(_said(view), _said(_table), "a snapshot restored: copied again")


func test_a_restore_that_sets_new_arrays_is_seen_by_an_attached_view() -> void:
	_first_state()
	var view: ActorsView = _table.view
	# As `Snapshot.restore` does: the members set to arrays of its own.
	var teams := PackedInt32Array()
	teams.resize(ActorsScript.ACTORS)
	teams.fill(ActorsScript.TEAM_WORLD)
	_table.set(&"_team", teams)
	var ramps := PackedInt32Array()
	ramps.resize(ActorsScript.ACTORS)
	ramps.fill(3)
	_table.set(&"_ramp", ramps)
	_table.rebuild_derived()
	check_equal(view.team_of(2), ActorsScript.TEAM_WORLD, "the view reads the restored teams")
	check_equal(view.ramp_of(2), 3, "and ramps")
	check_equal(_said(view), _said(_table), "as the table says")

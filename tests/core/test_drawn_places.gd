extends "res://tests/support/suite.gd"
## Bodies drawn between ticks (core/actors/drawn_places.gd; the owner, 2026-12-14, on frame pacing):
## a body's drawn place stays on the line from its previous tick's row to its last one, as far along
## as the fraction says; it snaps for a teleport, a new body at its id and a row moved between ticks;
## the views read it through `ActorsView.place_of`; and the node, its place and the row stay the
## tick's (nothing the simulation reads moves). Then the game's own Tick: a walking body is drawn
## between its last two ticks every frame, its node at its row.

const ActorsScript := preload("res://core/actors/actors.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

## A seat walking right at full speed.
class Walker:
	extends FrameSource

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.move = Vector2i(InputFrame.MOVE_MAX, 0)


## A body as the table knows one: a node with its actor id.
class Body:
	extends Node2D
	var id: int = -1


var _table: ActorsScript
var _ids: PackedInt32Array = PackedInt32Array()


func before_each() -> void:
	_table = own(ActorsScript.new()) as ActorsScript
	DrawnPlaces.between = true


func after_each() -> void:
	DrawnPlaces.between = true


## A wizard's body at `at`, in the tree, its node where its row is.
func _body(at: Vector2) -> Body:
	var id: int = ActorSeats.seat_wizards(_table, 1)[0]
	var node := Body.new()
	own(node)
	node.id = id
	root.add_child(node)
	_table.set_node(id, node)
	_move(node, at)
	return node


## The body's row and node moved to `at`, as a tick's steps and close do.
func _move(body: Body, at: Vector2) -> void:
	_table.write_row(body.id, at, Vector2.ZERO, 6.0, 0)
	body.global_position = at


func _turn() -> void:
	var view: ActorsView = _table.view
	view.drawn.turn(view, _ids, view.open_ids(_ids))


func _follow(fraction: float) -> void:
	var view: ActorsView = _table.view
	view.drawn.follow(view, _ids, view.open_ids(_ids), fraction)
	view.drawn.put(view)


func test_a_walking_body_is_drawn_between_its_last_two_ticks() -> void:
	var body := _body(Vector2(100.0, 50.0))
	_turn()
	_move(body, Vector2(102.0, 50.0))
	_turn()
	var view: ActorsView = _table.view
	check_equal(view.place_of(body), Vector2(102.0, 50.0), "as the tick closes: its row (what a kept call reads)")
	for f: float in [0.0, 0.25, 0.5, 1.0]:
		_follow(f)
		var at: Vector2 = view.place_of(body)
		check_equal(at, Vector2(100.0, 50.0).lerp(Vector2(102.0, 50.0), f), "at fraction %.2f: on the line" % f)
		check(at.x >= 100.0 and at.x <= 102.0, "between the previous tick and the last at %.2f" % f)
		check_equal(body.global_position, Vector2(102.0, 50.0), "its node stays at its row at %.2f" % f)
		check_equal(_table.places[body.id], Vector2(102.0, 50.0), "and the row is the tick's at %.2f" % f)
	_follow(2.0)
	check_equal(view.place_of(body), Vector2(102.0, 50.0), "a fraction past 1 is clamped: never ahead of the last tick")


func test_a_body_standing_is_drawn_still() -> void:
	var body := _body(Vector2(10.0, 10.0))
	_turn()
	_turn()
	_follow(0.5)
	check_equal(_table.view.place_of(body), Vector2(10.0, 10.0), "two ticks in one place: drawn there")
	check_equal(_table.view.drawn.moved, 1, "its canvas item put once after the tick")
	_follow(0.7)
	check_equal(_table.view.drawn.moved, 0, "and not again while it stands")


func test_held_draws_every_body_at_its_last_tick_till_the_next_turn() -> void:
	var body := _body(Vector2(0.0, 0.0))
	_turn()
	_move(body, Vector2(2.0, 0.0))
	_turn()
	_table.view.drawn.hold()
	_follow(0.25)
	check_equal(_table.view.place_of(body), Vector2(2.0, 0.0), "held (a physics step with no tick): at its last tick, not dragged back")
	_move(body, Vector2(4.0, 0.0))
	_turn()
	_follow(0.5)
	check_equal(_table.view.place_of(body), Vector2(3.0, 0.0), "the next turn lets go: between ticks again")


func test_a_moving_body_is_put_every_frame() -> void:
	var body := _body(Vector2(0.0, 0.0))
	_turn()
	_move(body, Vector2(2.0, 0.0))
	_turn()
	_follow(0.5)
	check_equal(_table.view.drawn.moved, 1, "put")
	_follow(0.5)
	check_equal(_table.view.drawn.moved, 1, "put again at the same place: a scale set on its node meanwhile would have put it at its row")


func test_a_teleport_snaps() -> void:
	var body := _body(Vector2(0.0, 0.0))
	_turn()
	_move(body, Vector2(DrawnPlaces.SNAP + 1.0, 0.0))
	_turn()
	_follow(0.25)
	check_equal(_table.view.place_of(body), Vector2(DrawnPlaces.SNAP + 1.0, 0.0), "a jump longer than SNAP in a tick: drawn where it landed, never sliding")
	_move(body, Vector2(DrawnPlaces.SNAP, 0.0))
	_turn()
	_follow(0.5)
	check_equal(_table.view.place_of(body), Vector2(DrawnPlaces.SNAP + 0.5, 0.0), "the walk after it is drawn between ticks again")


func test_a_new_body_at_its_id_snaps() -> void:
	var body := _body(Vector2(0.0, 0.0))
	_turn()
	var id: int = body.id
	var other := Body.new()
	own(other)
	other.id = id
	root.add_child(other)
	_table.set_node(id, other)
	_move(other, Vector2(20.0, 0.0))
	check_equal(_table.view.place_of(other), Vector2(20.0, 0.0), "not turned for its node yet: its row")
	_turn()
	_follow(0.0)
	check_equal(_table.view.place_of(other), Vector2(20.0, 0.0), "turned: drawn at its row, not on a line from the last body's place")


func test_a_row_moved_between_ticks_snaps() -> void:
	var body := _body(Vector2(0.0, 0.0))
	_turn()
	_move(body, Vector2(4.0, 0.0))
	_turn()
	# A place set outside a tick (a run's start, a snapshot restored, a test's set-up).
	_move(body, Vector2(30.0, 30.0))
	check_equal(_table.view.place_of(body), Vector2(30.0, 30.0), "read before the frame: its row")
	_follow(0.5)
	check_equal(_table.view.place_of(body), Vector2(30.0, 30.0), "the frame: drawn at its row, no line")


func test_off_draws_every_body_at_its_last_tick() -> void:
	var body := _body(Vector2(0.0, 0.0))
	_turn()
	_move(body, Vector2(2.0, 0.0))
	_turn()
	DrawnPlaces.between = false
	_follow(0.25)
	check_equal(_table.view.place_of(body), Vector2(2.0, 0.0), "off: at its last tick, as before")


func test_a_detached_view_draws_from_its_copies() -> void:
	var body := _body(Vector2(0.0, 0.0))
	_table.detach_view()
	_turn()
	_move(body, Vector2(2.0, 0.0))
	_table.hand_view()
	_turn()
	# The steps of the next tick write the table; the frame reads the copy.
	_table.write_row(body.id, Vector2(50.0, 0.0), Vector2.ZERO, 6.0, 0)
	_follow(0.5)
	check_equal(_table.view.place_of(body), Vector2(1.0, 0.0), "between the copies' last two ticks, whatever the table holds now")


## The game's Tick: a wizard walking right, ticked by the engine's physics step as the game runs,
## is drawn each frame between its last two ticks' rows (never ahead of the last, never behind the
## one before), its node at its row; a teleport is drawn where it landed.
func test_the_games_tick_draws_a_walking_wizard_between_ticks() -> void:
	var flow: Node = root.get_node_or_null("Flow")
	var input: Node = root.get_node_or_null("PlayerInput")
	var frames: Node = root.get_node_or_null("Frames")
	var actors := root.get_node_or_null("Actors") as ActorsScript
	if flow == null or input == null or frames == null or actors == null:
		check(false, "needs the game's autoloads")
		return
	input.call("add_virtual_device", 0)
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	flow.call("start_run", 0)
	var wizard: Actor = null
	for i in 600:
		await process_frame
		wizard = flow.call("get_wizard", 0) as Actor
		if wizard != null:
			break
	if wizard == null:
		check(false, "the run started with a wizard")
		return
	for i in 30:
		await process_frame
	frames.call("set_source", 0, Walker.new())
	var view: ActorsView = actors.view
	var checked: int = 0
	var walked: int = 0
	var between: int = 0
	for i in 60:
		# After a frame's passes (the Tick's follow among them) and before the next frame's ticks.
		await physics_frame
		var id: int = wizard.id
		var drawn: DrawnPlaces = view.drawn
		var at: Vector2 = view.place_of(wizard)
		var low: Vector2 = drawn.was[id].min(drawn.now[id])
		var high: Vector2 = drawn.was[id].max(drawn.now[id])
		check(at.x >= low.x - 0.001 and at.x <= high.x + 0.001 and at.y >= low.y - 0.001 and at.y <= high.y + 0.001, "frame %d: drawn %s between %s and %s" % [i, at, drawn.was[id], drawn.now[id]])
		check_equal(wizard.global_position, actors.places[id], "frame %d: its node at its row" % i)
		checked += 1
		walked += 1 if drawn.was[id].x < drawn.now[id].x else 0
		between += 1 if drawn.was[id].x < drawn.now[id].x and at.x < drawn.now[id].x - 0.001 else 0
	frames.call("set_source", 0, null)
	check_equal(checked, 60, "60 frames checked")
	check(walked > 40, "it walked right between its last two ticks on most frames (%d of 60)" % walked)
	check(between > 0, "and was drawn behind its last tick on some (%d of 60): not at its row" % between)
	var far: Vector2 = wizard.global_position + Vector2(DrawnPlaces.SNAP * 2.0, 0.0)
	wizard.set_place(far)
	await process_frame
	check_equal(view.place_of(wizard), actors.places[wizard.id], "a place set between ticks: drawn at its row")
	flow.call("stop_run")


## A body floating over a prop is sorted lower than it stands (`sort_lower`, graveyard GY13): its canvas
## item is put that much lower at every frame while it is, moving or still, and once more as it ends.
func test_a_body_sorted_lower_is_put_lower_until_it_is_not() -> void:
	var drawn := DrawnPlaces.new()
	drawn.sort_lower(3, 39.0)
	check_equal(drawn.lower[3], 39.0, "lower")
	drawn.written[3] = Vector2(5.0, 5.0)
	drawn.sort_lower(3, 39.0)
	check_equal(drawn.written[3], Vector2(5.0, 5.0), "asked the same again, nothing is put anew")
	drawn.sort_lower(3, 0.0)
	check(drawn.lower[3] == 0.0 and not drawn.written[3].is_finite(), "told no more, it is put where it stands")


func test_a_new_body_at_its_id_is_sorted_where_it_stands() -> void:
	for turned: bool in [true, false]:
		var body := _body(Vector2(100.0, 50.0))
		_turn()
		_table.view.drawn.sort_lower(body.id, 39.0)
		_follow(0.5)
		var next := Body.new()
		own(next)
		next.id = body.id
		root.add_child(next)
		_table.set_node(next.id, next)
		_move(next, Vector2(100.0, 50.0))
		if turned:
			_turn()
		_follow(0.5)
		check_equal(_table.view.drawn.lower[next.id], 0.0, "the last body's is not its own (turned first: %s)" % turned)

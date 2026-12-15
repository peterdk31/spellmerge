extends "res://tests/gameplay/actor/test_body_view_changed.gd"
## The body's two view rows (perf plan T4-11l, the Tick's threaded mode: `Actor.write_back_views` on
## the tick's thread at the steps' end, `Actor.swap_views` at the close): every test of
## test_body_view_changed.gd again, each hand-over made as the threaded mode makes it (one tick's).
## Each change is checked in the row in front after the hand-over that follows it (the row that met
## the body's mark), and again after one more (the other row, which met it only through the carry,
## `BodyView.pending_due`): a mark either row could miss fails here.


## One tick's hand-over of the threaded mode: the back rows written, swapped in, the table handed.
func _hand_over(table: ActorsScript) -> void:
	var written: Array = []
	var n: int = Actor.write_back_views(table, _ids, table.open_ids(_ids), written)
	Actor.swap_views(written, n)
	table.hand_view()


## As test_body_view_changed.gd's, then one more hand-over with nothing changed: the other row, now in
## front, shows the change too.
func _shows(body: Actor, table: ActorsScript, what: String) -> void:
	super._shows(body, table, what)
	_hand_over(table)
	var stale: PackedStringArray = _stale(body, table)
	check(stale.is_empty(), "after %s the other row shows it too, a hand-over later (%s)" % [what, ", ".join(stale)])


## A swap trades the two rows and points the body's looks at the one in front.
func test_a_swap_trades_the_rows_and_tells_the_looks() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var table: ActorsScript = _world.table
	table.detach_view()
	_settled(body, table)
	var front: BodyView = body.seen
	var back: BodyView = body.seen_back
	check(front != back, "two rows")
	var written: Array = []
	Actor.swap_views(written, Actor.write_back_views(table, _ids, table.open_ids(_ids), written))
	check(body.seen == back and body.seen_back == front, "the rows traded places")
	for look in body._looks:
		check(look.seen == body.seen, "a look reads the row in front")


## A mark taken by the back row is carried to the front one, which takes the cold part at its next take.
func test_a_mark_is_carried_to_the_other_row() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var table: ActorsScript = _world.table
	table.detach_view()
	_settled(body, table)
	body.view_due = true
	var written: Array = []
	Actor.write_back_views(table, _ids, table.open_ids(_ids), written)
	check(not body.view_due, "the back row took the mark")
	check(body.seen.pending_due, "and the row in front owes it")
	check(not body.seen_back.pending_due, "the back row owes nothing")
	# The next tick: the row that owes it is the back one, and takes the cold part with no new mark.
	Actor.swap_views(written, 1)
	written.clear()
	body.size = 1.25
	Actor.write_back_views(table, _ids, table.open_ids(_ids), written)
	check_equal(body.seen_back.size, 1.25, "the owing row took the cold part (a size written with no mark)")
	check(not body.seen_back.pending_due, "and owes nothing now")


## A body freed between the steps' end and the close's swap is passed over.
func test_a_body_freed_before_the_swap_is_passed_over() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var other: Actor = _creature(Vector2(200.0, 100.0))
	var table: ActorsScript = _world.table
	table.detach_view()
	_settled(body, table)
	var written: Array = []
	var n: int = Actor.write_back_views(table, _ids, table.open_ids(_ids), written)
	var back: BodyView = other.seen_back
	body.free()
	Actor.swap_views(written, n)
	check(other.seen == back, "the body left is swapped")


## An asleep body's rows (the still bodies pass, 2026-12-14): passed over once both took it asleep and
## unmarked, and taken again when its place or its health is not what they took, when it is marked
## and when it wakes; whichever row is in front shows the body as it is.
func test_an_asleep_bodys_rows_are_passed_over_until_it_changes() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var table: ActorsScript = _world.table
	table.detach_view()
	_settled(body, table)
	table.set_asleep(body.id, true)
	_hand_over(table)
	_hand_over(table)
	var written: Array = []
	check_equal(Actor.write_back_views(table, _ids, table.open_ids(_ids), written), 0, "asleep and unchanged: no row taken")
	check(_stale(body, table).is_empty(), "and the row in front is the body as it is")
	# Its place set while it sleeps (a laying, a teleport): taken again.
	body.set_place(Vector2(140.0, 120.0))
	check_equal(Actor.write_back_views(table, _ids, table.open_ids(_ids), written), 1, "a sleeping body set somewhere is taken")
	Actor.swap_views(written, 1)
	_hand_over(table)
	check(_stale(body, table).is_empty(), "its rows follow the place (%s)" % ", ".join(_stale(body, table)))
	# Hit while it sleeps: taken again.
	_hand_over(table)
	_hand_over(table)
	body.health.health -= 5.0
	check_equal(Actor.write_back_views(table, _ids, table.open_ids(_ids), written), 1, "a sleeping body hit is taken")
	Actor.swap_views(written, 1)
	_hand_over(table)
	check(_stale(body, table).is_empty(), "its rows follow the health (%s)" % ", ".join(_stale(body, table)))
	# Marked while it sleeps: taken again.
	_hand_over(table)
	_hand_over(table)
	body.view_due = true
	check_equal(Actor.write_back_views(table, _ids, table.open_ids(_ids), written), 1, "a marked sleeping body is taken")
	Actor.swap_views(written, 1)
	# Awake: taken every time.
	table.set_asleep(body.id, false)
	for tick in 3:
		check_equal(Actor.write_back_views(table, _ids, table.open_ids(_ids), written), 1, "awake, taken (tick %d)" % tick)
		Actor.swap_views(written, 1)

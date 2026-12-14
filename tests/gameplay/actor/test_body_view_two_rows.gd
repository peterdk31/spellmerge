extends "res://tests/gameplay/actor/test_body_view_changed.gd"
## The body's two view rows (perf plan T4-11l, the Tick's threaded mode: `Actor.write_back_views` on
## the tick's thread at the steps' end, `Actor.swap_views` at the close): every test of
## test_body_view_changed.gd again, its hand-over made as the threaded mode makes it, twice. So the
## row the frame reads after it is the one that met a body's mark only through the other row's carry
## (`BodyView.pending_due`): a mark either row could miss fails here.


## Two ticks' hand-overs of the threaded mode: the back rows written, swapped in, the table handed.
func _hand_over(table: ActorsScript) -> void:
	for tick in 2:
		var written: Array = []
		var n: int = Actor.write_back_views(table, _ids, table.open_ids(_ids), written)
		Actor.swap_views(written, n)
		table.hand_view()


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

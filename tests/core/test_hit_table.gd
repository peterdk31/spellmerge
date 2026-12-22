extends "res://tests/support/suite.gd"
## The projectile manager's hit table (`HitTable`, perf plan H1): every `projectile_hit` it sends is
## a row of the table, written in the order the hits are sent, and handed to the table's applier
## after the event's listeners heard it (`sending` names the row meanwhile). A hit a listener sends
## is a row of its own, applied inside. The table is emptied when a step begins (a reader
## keeps the rows in the view's table, which they are handed to: perf plan H2, T4-10b) and grows
## past its first size keeping its rows. Impacts on no body are
## rows too, never applied. The manager is stepped by hand; the applier is the test's.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")

const DT: float = 1.0 / 60.0

var bus: EventsScript
var mgr: ManagerScript
## What happened, in order: "hit <row being sent>" for each `projectile_hit`, "apply <row>" for each
## row applied.
var order: Array[String] = []
## Each `projectile_hit` as [caster, target, at, tag, shot, impact_count].
var heard: Array = []


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.events = bus
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	order.clear()
	heard.clear()
	mgr.hit_table.applier = _apply
	bus.projectile_hit.connect(func(caster: int, target: Node, at: Vector2, tag: int, shot: int) -> void:
		order.append("hit %d" % mgr.hit_table.sending)
		heard.append([caster, target, at, tag, shot, mgr.impact_count]))


func _apply(table: HitTable, row: int) -> void:
	check(table == mgr.hit_table, "the applier is handed the manager's table")
	check(table.sending != row, "a row is applied once its send is over")
	order.append("apply %d" % row)


func _target(at: Vector2) -> Node2D:
	var body := own(Node2D.new()) as Node2D
	root.add_child(body)
	body.global_position = at
	mgr.add_target(body, 8.0, ManagerScript.LAYER_ENEMY)
	return body


func test_each_hit_is_a_row_applied_after_its_listeners() -> void:
	var a: Node2D = _target(Vector2(100.0, 100.0))
	var b: Node2D = _target(Vector2(300.0, 100.0))
	check(mgr.strike(1, a, Vector2(100.0, 100.0), Vector2.RIGHT, 7, &"swing"), "the first strike was sent")
	check(mgr.strike(2, b, Vector2(300.0, 100.0), Vector2.LEFT, 9, &"swing"), "the second strike was sent")
	check_equal(order, ["hit 0", "apply 0", "hit 1", "apply 1"] as Array[String], "each row's hit heard, then the row applied")
	var table: HitTable = mgr.hit_table
	check_equal(table.rows, 2, "two rows")
	for row in table.rows:
		var event: Array = heard[row]
		check_equal([table.caster[row], table.target[row], table.at[row], table.tag[row], table.shot[row], table.count[row]], event, "row %d says what its event said" % row)
	check_equal(table.card[0], &"swing", "a row keeps its carrier card")
	check(table.heading[1].is_equal_approx(Vector2.LEFT), "and its heading")


func test_merged_hits_are_one_row_counting_them() -> void:
	var body: Node2D = _target(Vector2(200.0, 100.0))
	for i in 3:
		mgr.spawn(4, Vector2(150.0, 100.0 + float(i)), Vector2(600.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 5)
	var rows: int = 0
	for _i in 10:
		mgr.step(DT)
		rows = maxi(rows, mgr.hit_table.rows)
	check_equal(heard.size(), 1, "three shots of one spell on one body in one pass: one hit sent")
	if heard.is_empty():
		return
	check_equal(heard[0][5], 3, "standing for three hits")
	check_equal(rows, 1, "one row")
	check_equal(order, ["hit 0", "apply 0"] as Array[String], "applied after it was heard")
	check(heard[0][1] == body, "on the body")


func test_a_hit_a_listener_sends_is_a_row_applied_inside() -> void:
	var a: Node2D = _target(Vector2(100.0, 100.0))
	var b: Node2D = _target(Vector2(300.0, 100.0))
	var once: Array[bool] = [false]
	bus.projectile_hit.connect(func(_c: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void:
		if target == a and not once[0]:
			once[0] = true
			mgr.strike(3, b, Vector2(300.0, 100.0), Vector2.RIGHT, 8, &"swing"))
	mgr.strike(1, a, Vector2(100.0, 100.0), Vector2.RIGHT, 7, &"swing")
	check_equal(order, ["hit 0", "hit 1", "apply 1", "apply 0"] as Array[String], "the inner row is heard and applied inside the outer row's send")


func test_a_step_empties_the_table() -> void:
	var a: Node2D = _target(Vector2(100.0, 100.0))
	mgr.strike(1, a, Vector2(100.0, 100.0), Vector2.RIGHT, 7, &"swing")
	check_equal(mgr.hit_table.rows, 1, "a row")
	mgr.step(DT)
	check_equal(mgr.hit_table.rows, 0, "the step began with an empty table")


## Perf plan H2, T4-10b: a reader (Feel) keeps the rows over ticks until it has read them, in the
## view's table (`hit_view`), which the tick's rows are handed to.
func test_a_reader_keeps_every_tick_s_rows_until_it_reads_them() -> void:
	var a: Node2D = _target(Vector2(100.0, 100.0))
	var table: HitTable = mgr.hit_view
	table.hold(true)
	mgr.strike(1, a, Vector2(100.0, 100.0), Vector2.RIGHT, 7, &"swing")
	mgr.step(DT)
	mgr.strike(2, a, Vector2(100.0, 100.0), Vector2.LEFT, 9, &"swing")
	mgr.hand_hits()
	check_equal(table.rows, 2, "both ticks' rows kept")
	check_equal(mgr.hit_table.rows, 0, "none left in the tick's table")
	check(table.tick[1] == table.tick[0] + 1, "each stamped with its tick")
	check(table.caster[0] == 1 and table.caster[1] == 2 and table.tag[0] == 7 and table.tag[1] == 9, "in the order sent")
	table.read_done()
	check_equal(table.rows, 0, "forgotten once read")
	table.hold(false)
	mgr.strike(1, a, Vector2(100.0, 100.0), Vector2.RIGHT, 7, &"swing")
	mgr.hand_hits()
	check_equal(table.rows, 0, "with no reader, nothing is handed over")
	check_equal(mgr.hit_table.rows, 1, "the row stays the tick's")
	mgr.step(DT)
	check_equal(mgr.hit_table.rows, 0, "and a tick forgets it")


## Perf plan T4-10b: a row keeps its number through the hand-over (`number_of`), after rows read
## and rows forgotten; rows forgotten unhanded between a view's rows and the next take the view's
## unread rows with them, so no row of the view's is ever numbered wrong.
func test_a_row_keeps_its_number_through_the_hand_over() -> void:
	var table: HitTable = mgr.hit_table
	var view: HitTable = mgr.hit_view
	view.hold(true)
	var numbers: Array[int] = []
	for i in 3:
		numbers.append(table.number_of(table.write_arc(i, Vector2(i, 0.0), Vector2(i, 1.0))))
	mgr.hand_hits()
	check_equal([view.number_of(0), view.number_of(1), view.number_of(2)], numbers, "the first hand-over (columns swapped)")
	for i in 2:
		numbers.append(table.number_of(table.write_arc(3 + i, Vector2(3 + i, 0.0), Vector2(3 + i, 1.0))))
	mgr.hand_hits()
	check_equal(view.rows, 5, "the next rows after them (copied)")
	var right: bool = true
	for i in 5:
		right = right and view.number_of(i) == numbers[i] and view.caster[i] == i and view.at[i] == Vector2(i, 0.0) and view.heading[i] == Vector2(i, 1.0) and view.kind[i] == HitTable.ROW_ARC
	check(right, "each row with its number and its columns")
	# Every column of each table one size after the swap and the copy (a column left out of
	# `_swap_columns`, `_append_to` or `_fit` would be another's).
	for of: HitTable in [table, view]:
		var size: int = of.caster.size()
		var alike: bool = true
		for column: StringName in [&"kind", &"tick", &"target", &"target_id", &"actor", &"at", &"heading", &"tag", &"look_tag", &"shot", &"count", &"amount", &"hit_kind", &"reaction", &"card", &"body", &"core", &"look", &"colour", &"elements"]:
			alike = alike and int(of.get(column).size()) == size
		check(alike, "every column one size")
	view.read_done()
	var after_read: int = table.number_of(table.write_arc(9, Vector2.ZERO, Vector2.ONE))
	check_equal(after_read, numbers[4] + 1, "numbers go on after a read")
	mgr.hand_hits()
	check_equal(view.number_of(0), after_read, "and the view's row has its own")
	# Rows forgotten unhanded (a test's `empty`), then one more handed over.
	table.write_arc(10, Vector2.ZERO, Vector2.ONE)
	table.empty()
	var late: int = table.number_of(table.write_arc(11, Vector2.ZERO, Vector2.ONE))
	check_equal(late, after_read + 2, "a forgotten row keeps its number to itself")
	mgr.hand_hits()
	check_equal(view.rows, 1, "the view's unread row went with the forgotten one")
	check(view.number_of(0) == late and view.caster[0] == 11, "so the row handed over has its own number")


## A damage row's elements reach the table the drawing reads, handed over by a swap (the first) or a copy.
func test_a_damage_rows_elements_are_handed_over() -> void:
	mgr.hit_view.hold(true)
	var node := Node2D.new()
	root.add_child(node)
	var fire: Array[StringName] = [&"fire"]
	var both: Array[StringName] = [&"frost", &"storm"]
	for of: Array[StringName] in [fire, both, HitTable.NO_ELEMENTS]:
		mgr.hit_table.write_damage(1, node, 2, Vector2.ZERO, 1.0, &"shot", -1, &"bolt", Color.WHITE, of)
		mgr.hand_hits()
	var view: HitTable = mgr.hit_view
	check_equal(view.rows, 3, "a row each")
	check_equal([view.elements[0], view.elements[1], view.elements[2]], [fire, both, []], "each its own")
	node.free()


## Perf plan H2: an impact on no body is a row of its own (ROW_WALL), told while it is sent and
## never applied; its look is the shot's, as the manager tells it.
func test_a_wall_impact_is_a_row_told_and_never_applied() -> void:
	var slot: int = mgr.spawn(3, Vector2(100.0, 100.0), Vector2(60.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 11)
	var told: Array[int] = []
	var tags: Array[int] = []
	bus.projectile_impact.connect(func(_c: int, _t: Node, _at: Vector2, _way: Vector2) -> void:
		told.append(mgr.hit_table.told)
		tags.append(mgr.impact_tag))
	mgr._emit_wall_impact(slot, Vector2(60.0, 0.0))
	var table: HitTable = mgr.hit_table
	check_equal(table.rows, 1, "a row")
	check_equal(table.kind[0], HitTable.ROW_WALL, "of no body")
	check_equal(table.target_id[0], 0, "naming none")
	check_equal(told, [0] as Array[int], "told while its impact is sent")
	check_equal(table.told, -1, "and not after")
	check_equal(table.look_tag[0], tags[0], "drawn with the tag the manager told")
	check_equal(table.caster[0], 3, "its caster's")
	check(table.heading[0].is_equal_approx(Vector2.RIGHT), "the way it flew")
	check_equal(order, [] as Array[String], "never applied")


## A ray's impact is drawn with no tag (the manager tells 0), whatever its spell's tag.
func test_a_ray_s_impact_row_is_drawn_with_no_tag() -> void:
	var a: Node2D = _target(Vector2(100.0, 100.0))
	mgr.strike(1, a, Vector2(100.0, 100.0), Vector2.RIGHT, 7, &"swing")
	check_equal(mgr.hit_table.tag[0], 7, "its spell's tag")
	check_equal(mgr.hit_table.look_tag[0], 0, "drawn with none, as its impact was told")
	check_equal(mgr.hit_table.target_id[0], a.get_instance_id(), "its body named by instance id")


func test_the_table_grows_keeping_its_rows() -> void:
	var table := HitTable.new()
	var node := own(Node2D.new()) as Node2D
	var n: int = HitTable.FIRST_ROWS * 2 + 3
	for i in n:
		check_equal(table.write(i, node, Vector2(i, 0.0), Vector2.RIGHT, i * 10, i, 1, &"bolt", 0, Color.WHITE, i), i, "rows numbered in order")
	check_equal(table.rows, n, "every row kept")
	var right: bool = true
	for i in n:
		right = right and table.caster[i] == i and table.tag[i] == i * 10 and table.look[i] == i and table.at[i] == Vector2(i, 0.0)
	check(right, "every row's columns kept through the growth")
	table.empty()
	check_equal(table.rows, 0, "emptied")


func test_with_no_applier_the_hits_are_still_sent() -> void:
	mgr.hit_table.applier = Callable()
	var a: Node2D = _target(Vector2(100.0, 100.0))
	check(mgr.strike(1, a, Vector2(100.0, 100.0), Vector2.RIGHT, 7, &"swing"), "sent")
	check_equal(order, ["hit 0"] as Array[String], "heard, nothing applied")


func test_a_ray_hit_is_a_row_of_one_hit() -> void:
	var a: Node2D = _target(Vector2(200.0, 100.0))
	mgr.ray(2, Vector2(50.0, 100.0), Vector2.RIGHT, 300.0, 0, ManagerScript.LAYER_ENEMY, 6)
	check_equal(order, ["hit 0", "apply 0"] as Array[String], "the ray's hit heard, then its row applied")
	var table: HitTable = mgr.hit_table
	check_equal(table.rows, 1, "one row")
	if table.rows == 1:
		check(table.target[0] == a and table.count[0] == 1 and table.shot[0] == -1 and table.card[0] == &"beam", "one hit of a beam on the body, no shot")


## A reaction's and an arc's rows (perf plan H3d) say what their looks need, on no body, and grow
## with the table.
func test_reaction_and_arc_rows_keep_their_looks_through_the_growth() -> void:
	var table := HitTable.new()
	var n: int = HitTable.FIRST_ROWS + 3
	for i in n:
		if i % 2 == 0:
			check_equal(table.write_reaction(i, &"thaw", Vector2(i, 1.0), i, i * 7, i * 3), i, "a reaction row")
		else:
			check_equal(table.write_arc(i, Vector2(i, 2.0), Vector2(i, 9.0)), i, "an arc row")
	var right: bool = true
	for i in n:
		right = right and table.caster[i] == i and table.target[i] == null and table.target_id[i] == 0
		if i % 2 == 0:
			right = right and table.kind[i] == HitTable.ROW_REACTION and table.reaction[i] == &"thaw" and table.shot[i] == i and table.tag[i] == i * 7 and table.look[i] == i * 3 and table.at[i] == Vector2(i, 1.0)
		else:
			right = right and table.kind[i] == HitTable.ROW_ARC and table.at[i] == Vector2(i, 2.0) and table.heading[i] == Vector2(i, 9.0)
	check(right, "every row's columns kept")

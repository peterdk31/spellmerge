extends "res://tests/support/suite.gd"
## The room grid's view (perf plan T4-10f, core/projectiles/room_grid_view.gd): the live answers
## the drawn frame asks (a place sealed, a place awake, a mouth shut).
##
## Attached (today) every answer is the grid's own, at once. Detached (as it will be with the tick
## on a thread of its own) every answer is the last hand-over's: the grid is changed with none and
## the view, the mouths' doors and a room's music still show the first state, then the second once
## it is handed over. The shut mouths are answered from the few cells the grid keeps beside its wall
## grid (`_shut_cells`), which must say what the wall grid says for every cell, however the cells
## were laid. So must the void's own grid (`_void_cells`, perf plan T4-11i: a room's wall that is no
## mouth), which the view answers from the grid itself, attached or detached, since only a laying
## writes it: a door shut or opened, or solid shots counted, leave it as it was.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const MouthLooksScript := preload("res://gameplay/feel/mouth_looks.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const AREA: Rect2 = Rect2(-256.0, -256.0, 1024.0, 512.0)
const ROOM: Rect2 = Rect2(-192.0, -192.0, 384.0, 384.0)
const BRIDGE: Rect2 = Rect2(192.0, -32.0, 256.0, 64.0)
## The mouth between them: a strip a cell deep on the room's right wall, the bridge's width.
const MOUTH: Rect2 = Rect2(184.0, -32.0, 8.0, 64.0)

var _grid: RoomGrid


func before_each() -> void:
	_grid = RoomGrid.new()
	_grid.size_to(AREA)
	_grid.add_place(ROOM)
	_grid.add_place(BRIDGE)
	_grid.add_mouth(MOUTH)


## Every cell of the grid: its middle, asked of the view and of the grid; and the kept cells and the
## void's grid against the wall grid's bytes.
func _check_shut(what: String) -> int:
	var wrong: int = 0
	var shut: int = 0
	var walled: int = 0
	var void_wrong: int = 0
	var both: int = RoomGrid.MOUTH_CELL | RoomGrid.ROOM_CELL
	check_equal(_grid._void_cells.size(), _grid._wall_cells.size(), "%s: the void's grid is the wall grid's size" % what)
	for cell in _grid._wall_cells.size():
		var is_shut: bool = (_grid._wall_cells[cell] & both) == both
		shut += 1 if is_shut else 0
		if is_shut != _grid._shut_cells.has(cell):
			wrong += 1
		var middle: Vector2 = AREA.position + (Vector2(cell % _grid._wall_w, cell / _grid._wall_w) + Vector2(0.5, 0.5)) * RoomGrid.WALL_CELL
		if _grid.view.is_shut_mouth(middle) != _grid.is_shut_mouth(middle):
			wrong += 1
		var is_wall: bool = (_grid._wall_cells[cell] & both) == RoomGrid.ROOM_CELL
		walled += 1 if is_wall else 0
		if is_wall != (_grid._void_cells[cell] == 1) or _grid.view.is_void_wall(middle) != is_wall:
			void_wrong += 1
	check_equal(wrong, 0, "%s: the kept cells and the view say what the wall grid says, every cell (%d shut)" % [what, shut])
	check_equal(void_wrong, 0, "%s: the void's grid and the view's answer say what the wall grid's marks say, every cell (%d a room's wall alone)" % [what, walled])
	return shut


func test_attached_it_answers_as_the_grid_at_once() -> void:
	var view: RoomGridView = _grid.view
	check(not view.detached, "attached to begin with")
	check(not view.is_sealed(0) and view.is_awake(0) and not view.is_shut_mouth(MOUTH.get_center()), "nothing sealed, asleep or shut")
	_grid.set_sealed(0, true)
	_grid.set_awake(1, false)
	_grid.shut_mouth(MOUTH, true)
	check(view.is_sealed(0) and not view.is_sealed(1), "a seal shows at once")
	check(view.is_awake(0) and not view.is_awake(1), "and a sleep")
	check(view.is_shut_mouth(MOUTH.get_center()), "and a shut mouth")
	for place: int in [-1, 0, 1, 2, 99]:
		check_equal([view.is_sealed(place), view.is_awake(place)], [_grid.is_sealed(place), _grid.is_awake(place)], "as the grid for place %d" % place)
	# Places laid anew: the view's arrays are still the grid's own.
	_grid.clear_places()
	check(not view.is_sealed(0), "no place, no seal")
	_grid.add_place(ROOM)
	_grid.set_sealed(0, true)
	check(view.is_sealed(0), "a place laid again and sealed shows at once")
	_grid.size_to(AREA)
	check(not view.is_sealed(0) and not view.is_shut_mouth(MOUTH.get_center()), "a grid sized anew has none")


func test_detached_it_holds_the_last_hand_over() -> void:
	var view: RoomGridView = _grid.view
	_grid.set_sealed(0, true)
	_grid.detach_view()
	check(view.detached and view.is_sealed(0) and view.is_awake(1) and not view.is_shut_mouth(MOUTH.get_center()), "detached, it holds the grid as it is")
	_grid.set_sealed(0, false)
	_grid.set_sealed(1, true)
	_grid.set_awake(1, false)
	_grid.shut_mouth(MOUTH, true)
	check(not _grid.is_sealed(0) and _grid.is_shut_mouth(MOUTH.get_center()), "the grid itself is in its second state")
	check(view.is_sealed(0) and not view.is_sealed(1) and view.is_awake(1) and not view.is_shut_mouth(MOUTH.get_center()), "with no hand-over the view still answers the first")
	_grid.hand_view()
	check(not view.is_sealed(0) and view.is_sealed(1) and not view.is_awake(1) and view.is_shut_mouth(MOUTH.get_center()), "handed over, the second")
	check(not view.is_shut_mouth(AREA.position - Vector2(50.0, 50.0)) and not view.is_shut_mouth(ROOM.get_center()), "a point outside the grid or on the floor is no shut mouth")
	# Places and walls laid anew are handed over at once: no seal of the old places on the new.
	_grid.clear_places()
	check(not view.is_sealed(1) and view.is_awake(1), "places cleared: handed over at once")
	_grid.clear_walls()
	check(not view.is_shut_mouth(MOUTH.get_center()), "walls cleared: handed over at once")
	view.attach(_grid)
	_grid.add_place(ROOM)
	_grid.set_sealed(0, true)
	check(view.is_sealed(0), "attached again, it is the grid's own")


func test_the_kept_cells_say_what_the_wall_grid_says() -> void:
	check_equal(_check_shut("a mouth laid"), 0, "an open mouth is not shut")
	_grid.shut_mouth(MOUTH, true)
	check_equal(_check_shut("shut"), 8, "the mouth's eight cells are shut")
	_grid.detach_view()
	_check_shut("shut, detached")
	_grid.shut_mouth(Rect2(MOUTH.position, Vector2(8.0, 32.0)), false)
	_grid.hand_view()
	check_equal(_check_shut("half opened"), 4, "half of it opened")
	# A wall laid over a mouth's cells makes them shut mouths too (both bits), and a cut opens them.
	_grid.shut_mouth(MOUTH, false)
	_grid.add_wall(Rect2(MOUTH.position, Vector2(8.0, 16.0)))
	_grid.hand_view()
	check_equal(_check_shut("a wall over a mouth"), 2, "the two cells under the wall")
	_grid.cut(Rect2(MOUTH.position, Vector2(8.0, 8.0)))
	_grid.hand_view()
	check_equal(_check_shut("cut"), 1, "one cut open")
	_grid.wall_outside([ROOM, BRIDGE])
	_grid.hand_view()
	_check_shut("the dark walled outside the pieces")
	_grid.add_mouth(Rect2(-256.0, 0.0, 16.0, 16.0))
	_grid.hand_view()
	_check_shut("a mouth laid on a wall stays a wall")
	# A snapshot restored keeps the room's and the mouths' marks: the kept cells stand.
	_grid.shut_mouth(MOUTH, true)
	_grid.rebuild_derived()
	_grid.hand_view()
	check(_check_shut("after a restore") >= 7, "the shut mouth is still shut")
	_grid.clear_walls()
	check_equal(_check_shut("walls cleared"), 0, "none left")


## A wall's bulk is laid eight cells a step, the mouths among the eight first (`_change_marks`'
## fast path): every width and start of a run, over open cells, mouths (open and shut) and cells
## with solid shots counted on them, leaves the bytes a cell at a time would, and the kept cells
## with them.
func test_a_walls_bulk_is_laid_as_a_cell_at_a_time_would() -> void:
	var w: int = _grid._wall_w
	# Mouths down three columns (one shut), and solid shots counted on a diagonal of cells.
	for x: float in [-200.0, -96.0, 40.0]:
		_grid.add_mouth(Rect2(x, -256.0, 8.0, 512.0))
	_grid.shut_mouth(Rect2(-96.0, -256.0, 8.0, 512.0), true)
	var counted := PackedInt32Array()
	for at in mini(w, _grid._wall_h):
		counted.append(at * w + at)
	_grid.mark_cells(counted, 5)
	var want: PackedByteArray = _grid._wall_cells.duplicate()
	var rects: Array[Rect2] = []
	for row in 24:
		# Row `row`: a wall `row + 1` cells wide starting `row` cells in, and a long one after it.
		rects.append(Rect2(AREA.position + Vector2(row, row) * RoomGrid.WALL_CELL, Vector2(row + 1, 1) * RoomGrid.WALL_CELL))
		rects.append(Rect2(AREA.position + Vector2(40 + row, row) * RoomGrid.WALL_CELL, Vector2(61, 1) * RoomGrid.WALL_CELL))
	rects.append(Rect2(AREA.position + Vector2(3.0, 30.0) * RoomGrid.WALL_CELL, Vector2(w - 5, 9) * RoomGrid.WALL_CELL))
	for rect in rects:
		_grid.add_wall(rect)
		var from := Vector2i((rect.position - AREA.position) / RoomGrid.WALL_CELL)
		var size := Vector2i(rect.size / RoomGrid.WALL_CELL)
		for y in range(from.y, from.y + size.y):
			for x in range(from.x, from.x + size.x):
				want[y * w + x] |= RoomGrid.ROOM_CELL | RoomGrid.BUILT_CELL
	check(_grid._wall_cells == want, "walls of every width and start: the bytes a cell at a time lays (counts and mouths kept)")
	check(_check_shut("walls over mouths") > 64, "and the mouths under them are shut")
	check_equal(_grid._wall_cells[counted[2]] & RoomGrid.SOLID_MOST, 5, "a counted cell keeps its count")
	_grid.wall_outside([ROOM, BRIDGE])
	for cell in want.size():
		var middle: Vector2 = AREA.position + (Vector2(cell % w, cell / w) + Vector2(0.5, 0.5)) * RoomGrid.WALL_CELL
		if not ROOM.has_point(middle) and not BRIDGE.has_point(middle):
			want[cell] |= RoomGrid.ROOM_CELL
	# The grid's outer ring built round the void (Void Step), where it is a wall.
	for cell in want.size():
		var x: int = cell % w
		var y: int = cell / w
		if (x == 0 or y == 0 or x == w - 1 or y == _grid._wall_h - 1) and (want[cell] & RoomGrid.ROOM_CELL) != 0:
			want[cell] |= RoomGrid.BUILT_CELL
	check(_grid._wall_cells == want, "the dark walled outside the pieces: the same bytes")
	_check_shut("the dark walled over mouths")


## The void's grid (perf plan T4-11i) is written by layings alone: a door shut or opened, solid shots
## counted on its cells and a restore's recount leave it byte for byte as it was, and the view
## answers from it whether attached or detached, with no hand-over, across a grid sized anew.
func test_the_voids_grid_is_written_by_layings_alone() -> void:
	_grid.wall_outside([ROOM, BRIDGE])
	_grid.add_wall(Rect2(ROOM.position, Vector2(ROOM.size.x, 16.0)))
	var laid: PackedByteArray = _grid._void_cells.duplicate()
	check(laid.count(1) > 0, "the dark and the room's top wall are the void's walls")
	check(not _grid.view.is_void_wall(MOUTH.get_center()), "a mouth is none")
	_grid.shut_mouth(MOUTH, true)
	check(_grid._void_cells == laid, "a door shut writes nothing of it")
	var through: Vector2 = MOUTH.get_center()
	check_equal(_grid.view.clip_to_void_walls(through, through + Vector2(4.0, 4.0)), through + Vector2(4.0, 4.0), "nor does a way through it end there")
	check_equal(_grid.view.clip_to_room(through, through + Vector2(4.0, 4.0)).distance_to(through) < 0.5, true, "the shut door does")
	var before: Vector2 = ROOM.get_center()
	var stops: Vector2 = _grid.view.clip_to_room(before, through)
	check(stops.distance_to(_grid.clip_to_walls(before, through)) < 1.0 and stops.distance_to(through) > 1.0, "a way to it ends at its edge, as a shot's: %s" % stops)
	var outside: Vector2 = ROOM.position + Vector2(60.0, -60.0)
	var inside: Vector2 = ROOM.position + Vector2(60.0, 60.0)
	check_equal(_grid.view.clip_to_void_walls(inside, outside), _grid.clip_to_walls(inside, outside), "a room's wall ends one as it ends a shot")
	check(_grid.view.clip_to_void_walls(inside, outside) != outside, "it does end")
	_grid.shut_mouth(MOUTH, false)
	var counted := PackedInt32Array([0, 1, 2, _grid._wall_w + 3])
	_grid.mark_cells(counted, 3)
	_grid.rebuild_derived()
	check(_grid._void_cells == laid, "nor a door opened, solid shots counted or a restore's recount")
	_grid.detach_view()
	_grid.cut(Rect2(ROOM.position, Vector2(16.0, 16.0)))
	check(not _grid.view.is_void_wall(ROOM.position + Vector2(4.0, 4.0)), "detached, a cut shows with no hand-over (only a laying writes it)")
	_check_shut("detached, after a cut")
	_grid.size_to(Rect2(AREA.position, AREA.size * 0.5))
	check(_grid._void_cells.count(1) == 0 and not _grid.view.is_void_wall(ROOM.position + Vector2(4.0, 20.0)), "a grid sized anew has none")
	_grid.wall_outside([Rect2(-192.0, -192.0, 64.0, 64.0)])
	check(_grid.view.is_void_wall(AREA.position + Vector2(4.0, 4.0)), "and its next laying shows at once")


## A cell's room and mouth marks have one writer (`RoomGrid._change_marks`, and `_drop_marks` for all
## at once), which keeps the shut mouths' cells: no other line of the grid's script writes a mark or
## the kept cells, so a new layer's writer cannot miss the rule. The solid shots' counts are added
## and taken (`+=`), the grid is sized in `_drop_marks`, and a restore keeps every mark of every cell (`&= ROOM_CELL | MOUTH_CELL | BUILT_CELL`).
func test_a_cells_marks_have_one_writer() -> void:
	var write := RegEx.create_from_string("\\b_(?:wall|void)_cells(\\[[^=]*\\]\\s*[-+*/|&^]?=(?!=)|\\s*=(?!=)|\\.(fill|set|clear|resize|append|append_array|push_back|insert|remove_at|reverse|sort|encode_[a-z0-9]+)\\b)|\\b_shut_cells(\\[[^=]*\\]\\s*=(?!=)|\\s*=(?!=)|\\.(erase|clear|merge|assign|set|get_or_add)\\b)")
	var counts := RegEx.create_from_string("^\\s*_wall_cells\\[[a-z_ *+]+\\] (\\+= (1|by)|&= ROOM_CELL \\| MOUTH_CELL \\| BUILT_CELL)$")
	var inside: String = ""
	var writers: Dictionary[String, int] = {}
	var others: PackedStringArray = PackedStringArray()
	for line: String in FileAccess.get_file_as_string("res://core/projectiles/room_grid.gd").split("\n"):
		if line.begins_with("func ") or line.begins_with("static func "):
			inside = line.get_slice("(", 0).get_slice(" ", line.get_slice("(", 0).get_slice_count(" ") - 1)
		var code: String = line.get_slice("#", 0)
		if code.begins_with("var ") or write.search(code) == null or counts.search(code.rstrip(" \t")) != null:
			continue
		if inside == "_change_marks" or inside == "_drop_marks":
			writers[inside] = int(writers.get(inside, 0)) + 1
		else:
			others.append("%s: %s" % [inside, code.strip_edges()])
	check_equal(others, PackedStringArray(), "no line outside `_change_marks` and `_drop_marks` writes a cell's marks or the kept cells")
	check(writers.get("_change_marks", 0) == 6 and writers.get("_drop_marks", 0) == 6, "and the scan finds the writes in the two (%s)" % writers)
	check(write.search("\t\t\t\t\t_void_cells[cell] = walled") != null and write.search("\t\t\t_void_cells.encode_s64(cell, VOID_EIGHT & ~(mouths >> 6))") != null, "the scan knows a write of the void's grid")
	check(write.search("\t\t\t_wall_cells[cell] |= ROOM_CELL") != null and write.search("\t_wall_cells.fill(0)") != null and write.search("\t\t_shut_cells.erase(cell)") != null and write.search("\t\t\t_wall_cells.encode_s64(cell, eight | add_eight)") != null, "the scan knows a write")
	check(write.search("\t\tif (_wall_cells[cell] & MOUTH_CELL) != 0:") == null and write.search("\treturn _wall_cells[y * _wall_w + x] == 0") == null and write.search("\t\t\tvar eight: int = _wall_cells.decode_s64(cell)") == null, "and passes a read")


## The places' squares are worked out at the hand-over, so the frame that asks first writes nothing.
func test_the_hand_over_works_out_the_places_squares() -> void:
	check(_grid._whole_due, "due after the places were laid")
	_grid.hand_view()
	check(not _grid._whole_due, "worked out at the hand-over")
	var handed: PackedByteArray = _grid._place_whole.duplicate()
	var fresh := RoomGrid.new()
	fresh.size_to(AREA)
	fresh.add_place(ROOM)
	fresh.add_place(BRIDGE)
	check_equal(handed, fresh.whole_places(), "the same squares as asked for lazily")
	check(handed.size() > 0, "and there are squares")


## The manager hands its grid's view over with its own (`hand_views`, the Tick's call at a tick's
## end: tests/core/test_tick.gd checks it joins with it).
func test_the_manager_hands_its_grids_view_over() -> void:
	var manager := own(ManagerScript.new()) as ManagerScript
	manager.set_bounds(AREA)
	var grid: RoomGrid = manager.grid()
	grid.add_place(ROOM)
	grid.detach_view()
	grid.set_sealed(0, true)
	check(not grid.view.is_sealed(0), "not seen before the tick's end")
	manager.hand_views()
	check(grid.view.is_sealed(0), "the manager's hand-over hands the grid's")


## An attached view shares the grid's seals: a run's start and a snapshot restored leave them the
## grid's own arrays (they are DERIVED: neither sets them anew; a run's start clears the places,
## which whoever lays the room lays again), so a seal still shows at once.
func test_attached_it_stays_the_grids_own_through_a_runs_start_and_a_restore() -> void:
	var manager := own(ManagerScript.new()) as ManagerScript
	manager.set_bounds(AREA)
	var grid: RoomGrid = manager.grid()
	grid.add_place(ROOM)
	var snapshot := Snapshot.take({"projectiles": manager})
	manager.begin_run()
	check(manager.grid() == grid and grid.view != null and not grid.view.detached, "a run's start keeps the grid and its view")
	grid.add_place(ROOM)
	grid.add_place(BRIDGE)
	grid.set_sealed(0, true)
	check(grid.is_sealed(0) and grid.view.is_sealed(0), "after a run's start a seal shows at once")
	check_equal(snapshot.restore({"projectiles": manager}), PackedStringArray(), "restored without problems")
	grid = manager.grid()
	check_equal(grid.places(), 2, "the places are whoever lays the room's, not the snapshot's")
	grid.set_sealed(1, true)
	grid.set_awake(0, false)
	check(grid.is_sealed(1) and grid.view.is_sealed(1) and not grid.view.is_awake(0), "after a restore a seal and a sleep show at once")
	check_equal([grid.view.is_sealed(0), grid.view.is_awake(1)], [grid.is_sealed(0), grid.is_awake(1)], "as the grid says")


## The readers: a mouth's door and a room's music read the view, not the grid.
func test_the_mouths_and_the_music_read_the_view() -> void:
	var looks := own(MouthLooksScript.new()) as MouthLooksScript
	root.add_child(looks)
	looks.step(0.0, _grid)
	check_equal(looks.mouths(), 1, "the mouth is found")
	var hearing: RoomHearingScript = RoomHearingScript.new()
	hearing.set(&"_grid", _grid)
	_grid.detach_view()
	_grid.set_sealed(looks.room_of(0), true)
	looks.read(_grid)
	check_equal([looks.get(&"_open")[0], looks.get(&"_sealed")[0]], [1, 0], "with no hand-over the door still wants to be open")
	check_equal(hearing.intensity_of(looks.room_of(0)), RoomHearingScript.INTENSE_QUIET, "and the music is quiet")
	_grid.hand_view()
	looks.read(_grid)
	check_equal([looks.get(&"_open")[0], looks.get(&"_sealed")[0]], [0, 1], "handed over, the door seals")
	check_equal(hearing.intensity_of(looks.room_of(0)), RoomHearingScript.INTENSE_FIGHT, "and the music is a fight's")
	_grid.shut_mouth(MOUTH, true)
	looks.read(_grid)
	check_equal([looks.get(&"_open")[0], looks.get(&"_sealed")[0]], [0, 1], "a door shut since is not seen yet")
	_grid.hand_view()
	looks.read(_grid)
	check_equal([looks.get(&"_open")[0], looks.get(&"_sealed")[0]], [0, 0], "handed over, the door is shut: no seal on it")

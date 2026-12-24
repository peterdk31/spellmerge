extends "res://tests/support/suite.gd"
## Whether fences leave a way through (`WayThrough`): one across an open room does, one from wall to wall does
## not, nor a ring of them, nor one that leaves a gap a player could only squeeze through; and over thousands of
## random fences its answer is that of a plain walk over every cell, done at once.

const ROOM := Rect2(0.0, 0.0, 512.0, 352.0)
const LAYOUTS: int = 2000

var grid: RoomGrid
var way: WayThrough


func before_each() -> void:
	grid = RoomGrid.new()
	grid.size_to(ROOM)
	way = WayThrough.new()


func _read() -> void:
	way.read(ROOM, ROOM.get_center())
	for i in 1000:
		if way.is_ready():
			return
		way.step(grid)
	check(false, "it never knew the room")


func _answer(ends: PackedVector2Array) -> WayThrough.Answer:
	way.ask(ends)
	for i in 1000:
		var said: WayThrough.Answer = way.step(grid)
		if said != WayThrough.Answer.ASKING:
			return said
	return WayThrough.Answer.ASKING


func test_a_fence_in_the_open_leaves_a_way() -> void:
	_read()
	check_equal(_answer([Vector2(160.0, 176.0), Vector2(350.0, 176.0)]), WayThrough.Answer.OPEN, "round either end")
	check_equal(_answer([]), WayThrough.Answer.OPEN, "none at all")


func test_a_fence_from_wall_to_wall_leaves_none() -> void:
	_read()
	check_equal(_answer([Vector2(256.0, 0.0), Vector2(256.0, 352.0)]), WayThrough.Answer.SHUT, "the room in two")
	check_equal(_answer([Vector2(256.0, 0.0), Vector2(256.0, 324.0)]), WayThrough.Answer.SHUT, "a gap of 28 px is no way")
	check_equal(_answer([Vector2(256.0, 0.0), Vector2(256.0, 240.0)]), WayThrough.Answer.OPEN, "one of 112 is")


func test_a_ring_shuts_somebody_in() -> void:
	_read()
	var a := Vector2(130.0, 90.0)
	var b := Vector2(380.0, 90.0)
	var c := Vector2(380.0, 260.0)
	var d := Vector2(130.0, 260.0)
	check_equal(_answer([a, b, b, c, c, d, d, a]), WayThrough.Answer.SHUT, "four round the middle")
	check_equal(_answer([a, b, b, c, c, d]), WayThrough.Answer.OPEN, "three of them leave a side")


func test_it_asks_again_and_again_the_same() -> void:
	_read()
	var shut := PackedVector2Array([Vector2(256.0, 0.0), Vector2(256.0, 352.0)])
	for i in 3:
		check_equal(_answer(shut), WayThrough.Answer.SHUT, "shut")
		check_equal(_answer([]), WayThrough.Answer.OPEN, "and open again")


func test_random_fences_against_a_plain_walk() -> void:
	grid.add_wall(Rect2(96.0, 80.0, 40.0, 24.0))
	grid.add_wall(Rect2(376.0, 240.0, 40.0, 24.0))
	_read()
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var said: Array[int] = [0, 0, 0]
	var wrong: int = 0
	for i in LAYOUTS:
		var ends := PackedVector2Array()
		for n in dice.randi_range(1, 4):
			var from := Vector2(dice.randf_range(16.0, 496.0), dice.randf_range(16.0, 336.0))
			ends.append(from)
			ends.append((from + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(60.0, 240.0)).clamp(ROOM.position, ROOM.end))
		var answer: WayThrough.Answer = _answer(ends)
		said[answer] += 1
		if answer == WayThrough.Answer.OPEN and not _open(ends):
			wrong += 1
	check_equal(wrong, 0, "it never lets a fence shut anybody in")
	check(said[WayThrough.Answer.OPEN] > 200 and said[WayThrough.Answer.SHUT] > 200, "both answers come (%s)" % [said])


## The rule itself, written another way: from the first roomy spot left, in one walk, every other is reached by
## roomy ones alone, and every spot a player fits on by those.
func _open(ends: PackedVector2Array) -> bool:
	return _whole(ends, WayThrough.ROOMY) and _whole(ends, WayThrough.SLIM)


func _whole(ends: PackedVector2Array, round: float) -> bool:
	var free: Dictionary[Vector2i, bool] = {}
	var before: Dictionary[Vector2i, bool] = {}
	for y in 22:
		for x in 32:
			var here := Vector2(x + 0.5, y + 0.5) * WayThrough.CELL
			if not grid.circle_blocked(here, round, true):
				before[Vector2i(x, y)] = true
	var floor_: Dictionary[Vector2i, bool] = _reached(before, Vector2i(16, 11))
	for cell: Vector2i in floor_:
		var here := (Vector2(cell) + Vector2(0.5, 0.5)) * WayThrough.CELL
		var near: bool = false
		for n in range(0, ends.size(), 2):
			near = near or Geometry2D.get_closest_point_to_segment(here, ends[n], ends[n + 1]).distance_to(here) < round + WayThrough.THICK
		if not near:
			free[cell] = true
	return free.is_empty() or _reached(free, free.keys()[0]).size() == free.size()


func _reached(free: Dictionary[Vector2i, bool], from: Vector2i) -> Dictionary[Vector2i, bool]:
	var found: Dictionary[Vector2i, bool] = {from: true}
	var next: Array[Vector2i] = [from]
	while not next.is_empty():
		var cell: Vector2i = next.pop_back()
		for way_: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
			if free.has(cell + way_) and not found.has(cell + way_):
				found[cell + way_] = true
				next.append(cell + way_)
	return found

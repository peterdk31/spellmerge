extends "res://tests/support/suite.gd"
## The strike from the sky (`StormStrike`): the same bolt from the same key, over when it is over, and with the
## "Flashes" setting off nothing of it flashes.

const FOOT := Vector2(200.0, 150.0)
const TIP := Vector2(0.0, -120.0)
const STEP: float = 1.0 / 60.0


func _struck(key: int, flashes: bool = true) -> StormStrike:
	var made := StormStrike.new()
	made.flashes = flashes
	root.add_child(own(made))
	made.strike(FOOT, TIP, key)
	return made


func _points(of: StormStrike) -> PackedVector2Array:
	var all := PackedVector2Array()
	for node: Node in of.get_children():
		all.append_array((node as MeshInstance2D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector2Array)
	return all


func test_a_key_is_a_bolt() -> void:
	check(_points(_struck(4)) == _points(_struck(4)), "the same key draws the same bolt")
	check(_points(_struck(4)) != _points(_struck(5)), "another key another")


func test_it_ends_and_draws_nothing_more() -> void:
	var it: StormStrike = _struck(1)
	var steps: int = 0
	while it.step(STEP) and steps < 600:
		steps += 1
	check(absf(steps * STEP - StormStrike.SECONDS) < 0.05, "it lasts its seconds (%d steps)" % steps)
	check_equal(it.light(), 0.0, "no light is left")
	for node: Node in it.get_children():
		check(not (node as CanvasItem).visible, "%s is not drawn" % node)


func test_without_flashes_its_light_comes_slowly() -> void:
	var most: Array[float] = [0.0, 0.0]
	for i in 2:
		var it: StormStrike = _struck(1, i == 0)
		var last: float = it.light()
		while it.step(STEP):
			most[i] = maxf(most[i], absf(it.light() - last))
			last = it.light()
	check(most[0] > 0.2, "it flashes (%.2f a frame)" % most[0])
	check(most[1] < 0.06, "it does not (%.2f a frame)" % most[1])


## A branch hangs from the bolt: where it starts, the bolt is there already and not gone yet.
func test_no_branch_starts_loose() -> void:
	for node: Node in _struck(3).get_children():
		var arrays: Array = (node as MeshInstance2D).mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_COLOR] == null:
			continue
		var points: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
		var kinds: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var times: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var drawn: Dictionary[Vector2, Color] = {}
		var roots: int = 0
		var loose: int = 0
		for i in range(0, points.size(), 2):
			var middle: Vector2 = ((points[i] + points[i + 1]) * 0.5).snapped(Vector2(0.01, 0.01))
			var starts: bool = i == 0 or times[i].g < times[i - 1].g - 0.002 or times[i].r > times[i - 1].r + 0.02
			if starts and kinds[i].x == float(StormStrike.Line.BRANCH):
				roots += 1
				for other: Vector2 in drawn:
					if other.distance_to(middle) < 0.05 and (drawn[other].g > times[i].g + 0.01 or drawn[other].b < times[i].b - 0.01):
						loose += 1
			drawn[middle] = times[i]
		check_equal(loose, 0, "%d of %d branches start loose" % [loose, roots])


func test_a_prepared_strike_is_the_same_bolt() -> void:
	var it: StormStrike = own(StormStrike.new())
	root.add_child(it)
	it.prepare(7)
	for node: Node in it.get_children():
		check(not (node as CanvasItem).visible, "nothing is drawn before it strikes")
	it.strike(FOOT, TIP, 7)
	check(_points(it) == _points(_struck(7)), "the bolt made ahead is the one its key makes")


func test_preparing_the_next_leaves_the_one_on_screen() -> void:
	var it: StormStrike = _struck(3)
	it.step(0.2)
	var before: PackedVector2Array = _points(it)
	it.prepare(9)
	check(_points(it) == before, "the bolt on screen keeps its shape")
	it.strike(FOOT, TIP, 9)
	check(_points(it) == _points(_struck(9)), "the next strike is the new one")


func test_it_comes_from_past_the_top_of_the_view() -> void:
	var top: float = 0.0
	for point: Vector2 in _points(_struck(2)):
		top = minf(top, point.y)
	# A 1280 x 720 picture at the farthest zoom, 0.5.
	check(top < -1440.0, "its top is out of sight (%.0f)" % top)


## The owner's bar (the fight's biggest moment): what it struck stands dark while the bolt is held, then comes back.
func test_what_it_struck_stands_dark_for_the_held_moment() -> void:
	var it: StormStrike = _struck(1)
	it.step(StormStrike.HELD * 0.5)
	check_equal(it.darkens(), 1.0, "dark while it is held")
	it.step(StormStrike.HELD * 0.5 + StormStrike.HELD_GOES)
	check_equal(it.darkens(), 0.0, "and as it was after")
	var slow: StormStrike = _struck(1, false)
	var most: float = 0.0
	while slow.step(STEP):
		most = maxf(most, slow.darkens())
	check_equal(most, 0.0, "never with the flashes off")


func test_slates_jump_only_off_a_floor_that_has_them() -> void:
	for slate: Vector2 in [Vector2.ZERO, Vector2(20.0, 14.4)] as Array[Vector2]:
		var it := StormStrike.new()
		root.add_child(own(it))
		it.lies_on(Rect2(0.0, 0.0, 500.0, 400.0), slate)
		it.strike(FOOT, TIP, 1)
		var drawn: int = 0
		for node: Node in it.get_children():
			drawn += 1 if (node as CanvasItem).visible and (node as MeshInstance2D).material.get(&"shader") == StormStrike.SLATES else 0
		check_equal(drawn, 1 if slate.x > 0.0 else 0, "slates of %s" % slate)

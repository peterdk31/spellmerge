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

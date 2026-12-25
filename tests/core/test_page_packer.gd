extends "res://tests/support/suite.gd"
## Where pictures go on a page (core/base/page_packer.gd): none over another or nearer than the gap, all
## inside their page; short pictures fill the room beside a tall one; what does not fit starts another
## page; the same pictures give the same places.

const SIDE: int = 256
const GAP: int = 2


func _placed(sizes: Array[Vector2i], packer: PagePacker) -> Array[Vector3i]:
	var spots: Array[Vector3i] = []
	for size: Vector2i in sizes:
		spots.append(packer.place(size))
	return spots


func test_nothing_overlaps_or_leaves_its_page() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for round in 20:
		var sizes: Array[Vector2i] = []
		for i in 60:
			sizes.append(Vector2i(rng.randi_range(1, 120), rng.randi_range(1, 90)))
		var packer := PagePacker.new(SIDE, GAP)
		var spots: Array[Vector3i] = _placed(sizes, packer)
		var wrong: int = 0
		for i in sizes.size():
			var box := Rect2i(Vector2i(spots[i].y, spots[i].z), sizes[i])
			if not Rect2i(0, 0, SIDE, packer.height_of(spots[i].x)).encloses(box):
				wrong += 1
			for j in i:
				if spots[j].x == spots[i].x and box.grow(GAP).intersects(Rect2i(Vector2i(spots[j].y, spots[j].z), sizes[j])):
					wrong += 1
		check_equal(wrong, 0, "round %d: each inside its page, a gap from the others" % round)
		check(spots == _placed(sizes, PagePacker.new(SIDE, GAP)), "round %d: the same places again" % round)


func test_short_pictures_fill_the_room_beside_a_tall_one() -> void:
	var packer := PagePacker.new(SIDE, GAP)
	_placed([Vector2i(56, 200), Vector2i(198, 65), Vector2i(198, 65), Vector2i(198, 66)] as Array[Vector2i], packer)
	check_equal(packer.pages(), 1, "one page")
	check_equal(packer.height_of(0), 200, "no taller than the tall one")


func test_what_does_not_fit_starts_another_page_and_too_big_goes_nowhere() -> void:
	var packer := PagePacker.new(SIDE, GAP)
	check_equal(packer.place(Vector2i(SIDE, SIDE)), Vector3i(0, 0, 0), "a whole page")
	check_equal(packer.place(Vector2i(10, 10)), Vector3i(1, 0, 0), "the next page")
	check_equal(packer.place(Vector2i(SIDE + 1, 1)), PagePacker.NOWHERE, "wider than a page")

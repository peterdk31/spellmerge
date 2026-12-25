extends "res://tests/support/suite.gd"
## Where an attack may dig (`Diggings`, `PropDig`): whatever the room, a prop stood where the rule allows leaves
## every place that could be walked to within reach, but for the ground it stands on itself. And the numbers of a dig
## and of a way under the ground (`BurrowMove`).

const GRAVE: PropBase = preload("res://content/props/dug_grave/dug_grave.tres")
const CELL: float = RoomGrid.WALL_CELL
const W: int = 60
const H: int = 44
## A wizard's ground, and how far apart the places are that are walked to.
const WALKER: float = 7.0
const APART: float = 8.0


func _dig() -> PropDig:
	var dig := PropDig.new()
	dig.prop = &"dug_grave"
	dig.counts = [&"digging", &"open"] as Array[StringName]
	dig.fills = &"filling"
	dig.most = 2
	dig.per_player = 1
	dig.most_of_all = 4
	return dig


## The places a walker reaches from place to place, each with a number of the region it is in.
func _regions(grid: RoomGrid) -> Dictionary[Vector2i, int]:
	var found: Dictionary[Vector2i, int] = {}
	var region: int = 0
	for y in int(H * CELL / APART):
		for x in int(W * CELL / APART):
			var first := Vector2i(x, y)
			if found.has(first) or grid.circle_blocked(_at(first), WALKER, true):
				continue
			region += 1
			found[first] = region
			var open: Array[Vector2i] = [first]
			while not open.is_empty():
				var here: Vector2i = open.pop_back()
				for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var next: Vector2i = here + way
					if not found.has(next) and not grid.circle_blocked(_at(next), WALKER, true):
						found[next] = region
						open.append(next)
	return found


func _at(place: Vector2i) -> Vector2:
	return (Vector2(place) + Vector2(0.5, 0.5)) * APART


func test_what_is_dug_never_closes_a_way() -> void:
	var rng := RandomNumberGenerator.new()
	var dig: PropDig = _dig()
	var ground: Rect2 = GRAVE.ground_rect()
	var dug: int = 0
	for room in 12:
		rng.seed = 100 + room
		var grid := RoomGrid.new()
		grid.size_to(Rect2(Vector2.ZERO, Vector2(W, H) * CELL))
		for block in rng.randi_range(3, 9):
			grid.add_wall(Rect2(Vector2(rng.randi_range(0, W - 1), rng.randi_range(0, H - 1)) * CELL, Vector2(rng.randi_range(1, 14), rng.randi_range(1, 4)) * CELL))
		var before: Dictionary[Vector2i, int] = _regions(grid)
		# One after another, all of them there at once, whoever dug them.
		var claim: Rect2 = Diggings.claim(GRAVE, dig)
		var others: Array[Rect2] = []
		var taken: Array[Rect2] = []
		var mouths := PackedVector2Array()
		for attempt in 60:
			var at := Vector2(rng.randf_range(0.0, W * CELL), rng.randf_range(0.0, H * CELL)).floor()
			if taken.size() >= 6 or not Diggings.fits(at, GRAVE, dig, grid) or not Diggings.keeps_off(Rect2(at + claim.position, claim.size), others):
				continue
			dug += 1
			others.append(Rect2(at + claim.position, claim.size).grow(dig.ring))
			taken.append(Rect2(at + ground.position, ground.size).grow(WALKER + CELL))
			mouths.append(at)
			grid.set_footprint(taken.size(), at + ground.get_center(), ground.size, 0.0)
			var after: Dictionary[Vector2i, int] = _regions(grid)
			var now: Dictionary[int, int] = {}
			var split: int = 0
			for place: Vector2i in before:
				if after.has(place):
					var region: int = before[place]
					split += int(now.has(region) and now[region] != after[place])
					now[region] = after[place]
				else:
					check(taken.any(func(near: Rect2) -> bool: return near.has_point(_at(place))), "room %d: only the ground they stand on is taken, not %s" % [room, _at(place)])
			check_equal(split, 0, "room %d: what was one place to walk in still is, dug at %s" % [room, at])
			for mouth in mouths:
				check(not grid.circle_blocked(mouth + Vector2(0.0, 5.0), 12.0, true), "room %d: the way into the one at %s is open" % [room, mouth])
	check(dug >= 24, "it dug often enough to say so (%d)" % dug)


func test_how_many_there_may_be() -> void:
	var dig: PropDig = _dig()
	check_equal([dig.most_with(0), dig.most_with(1), dig.most_with(2), dig.most_with(4)], [2, 2, 3, 4], "with nobody, one, two and four players")
	check_equal(dig.problems(), PackedStringArray(), "sound")
	check_equal(dig.prop_problems(GRAVE), PackedStringArray(), "and the grave has what it names")
	dig.fills = &"open"
	check_equal(dig.problems().size(), 1, "one that fills in to a state that counts is told")
	check_equal(dig.prop_problems(GRAVE).size(), 1, "and one that still blocks then")
	dig.fills = &"nowhere"
	check_equal(dig.prop_problems(GRAVE).size(), 1, "and a state the prop has not")
	check_equal(dig.prop_problems(null).size(), 1, "and no prop")


func test_a_way_under_the_ground() -> void:
	var under := BurrowMove.new()
	under.door = &"open"
	under.glow_seconds = 1.5
	check_equal(under.problems(), PackedStringArray(), "sound")
	under.earth = &"no_such_earth"
	check_equal(under.problems().size(), 1, "an earth the palette has not is told")
	under.earth = &"wood"
	under.warns = 2.0
	check_equal(under.problems().size(), 1, "and a warning longer than it is under")
	under.warns = 0.9
	under.door = &""
	check_equal(under.problems().size(), 1, "and no door")

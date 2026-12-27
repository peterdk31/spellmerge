extends "res://tests/support/suite.gd"
## The light's standing walls at a run's start (#972, gameplay/feel/light_blockers.gd): a biome hands
## its world's walls over again with each piece it lays (Spectacle's `room_built`), all in one frame,
## and they are worked out once, when first read, as they stand after the last piece: the same walls
## as worked out from that last list at once, and quick (the walls of BIOME_PIECES pieces handed over
## piece by piece within `USUAL` times `SLACK` interpreted-GDScript references,
## tests/support/wall_clock.gd; working them out at each hand-over, as before, was ten times that
## here and more with a real biome's walls: about 290 ms at the web's start of a run).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
# unit-test-alone
const LightBlockersScript := preload("res://gameplay/feel/light_blockers.gd")
const WallClock := preload("res://tests/support/wall_clock.gd")

## A crypt biome's pieces (rooms and walkways) and walls a piece: about what one lays (29 to 32
## pieces, up to 430 walls in all, 2026-11-27).
const BIOME_PIECES: int = 30
## The hand-overs of BIOME_PIECES pieces and the one read after, in GDScript references (measured on
## a quiet 4-core container, 2026-11-27: 0.24; worked out at each hand-over, as before #972, 2.6), and
## the slack.
const USUAL: float = 0.25
const SLACK: float = 1.5
const RUNS: int = 3


## Piece `at`'s walls: its edge (four walls round a 320x224 box) and four standing inside it, the
## pieces in a row of six a row.
func _piece_walls(at: int) -> Array[Rect2]:
	var corner := Vector2(float(at % 6) * 400.0, float(at / 6) * 300.0)
	var found: Array[Rect2] = []
	for rect: Rect2 in [Rect2(0, 0, 320, 16), Rect2(0, 208, 320, 16), Rect2(0, 0, 16, 224), Rect2(304, 0, 16, 224),
			Rect2(64, 64, 32, 16), Rect2(224, 64, 32, 16), Rect2(64, 144, 32, 16), Rect2(224, 144, 32, 16)]:
		found.append(Rect2(rect.position + corner, rect.size))
	return found


## The walls handed over as Spectacle hands a biome's: the world's so far, after each piece.
func _hand_over(blockers: LightBlockersScript) -> Array[Rect2]:
	var world: Array[Rect2] = []
	for at in BIOME_PIECES:
		world.append_array(_piece_walls(at))
		blockers.use_walls(world)
	return world


func test_the_walls_are_the_last_hand_overs() -> void:
	var blockers := LightBlockersScript.new()
	var world: Array[Rect2] = _hand_over(blockers)
	var want: Array[Rect2] = LightBlockersScript.standing(world)
	check_equal(blockers.walls, want, "the standing walls of the world as last handed over")
	check(want.size() >= BIOME_PIECES * 4, "four stand in each piece, at least")
	# The list handed over is the caller's: a wall added to it after is not the blockers'.
	var handed: Array[Rect2] = _piece_walls(0)
	blockers.use_walls(handed)
	handed.append(Rect2(150, 100, 8, 8))
	check_equal(blockers.walls, LightBlockersScript.standing(_piece_walls(0)), "a later hand-over replaces them, as handed")
	blockers.use_walls([] as Array[Rect2])
	check(blockers.walls.is_empty(), "no walls, none stand")


func test_a_biome_hands_its_walls_over_quickly() -> void:
	var timed: WallClock.Timed = WallClock.against(func() -> void:
		var blockers := LightBlockersScript.new()
		_hand_over(blockers)
		check(not blockers.walls.is_empty(), "the walls are worked out"), WallClock.gdscript_reference, RUNS)
	print("LIGHT WALLS %d pieces handed over: %.2f GDScript references (%.1f ms, a reference %.1f ms)" % [BIOME_PIECES, timed.multiple, timed.work_usec / 1000.0, timed.reference_usec / 1000.0])
	check(timed.multiple <= USUAL * SLACK, "a biome's walls handed over in %.2f GDScript references, within %.2f" % [timed.multiple, USUAL * SLACK])


## The standing walls as they were found before (2026-12-26): every wall asked of every other.
static func _asked_of_all(rects: Array[Rect2]) -> Array[Rect2]:
	var found: Array[Rect2] = []
	if rects.is_empty():
		return found
	var room: Rect2 = rects[0]
	for rect in rects:
		room = room.merge(rect)
	var join: float = LightBlockersScript.JOIN
	var edge := PackedByteArray()
	edge.resize(rects.size())
	var reach: Array[int] = []
	for i in rects.size():
		if not room.grow(-join).encloses(rects[i]) or rects[i].position.x <= room.position.x + join or rects[i].position.y <= room.position.y + join or rects[i].end.x >= room.end.x - join or rects[i].end.y >= room.end.y - join:
			edge[i] = 1
			reach.append(i)
	while not reach.is_empty():
		var near: Rect2 = rects[reach.pop_back()].grow(join)
		for j in rects.size():
			if edge[j] == 0 and near.intersects(rects[j]):
				edge[j] = 1
				reach.append(j)
	for i in rects.size():
		if edge[i] == 0:
			found.append(rects[i])
	return found


## Walls thrown on a grid and off it, so many touch, some within JOIN and some just past it, over several
## of the squares they are asked by.
func test_the_standing_walls_are_those_of_asking_every_wall() -> void:
	var dice := RandomNumberGenerator.new()
	var stood: int = 0
	var joined: int = 0
	for round_at in 40:
		dice.seed = round_at
		var walls: Array[Rect2] = []
		var side: float = dice.randf_range(300.0, 5000.0)
		for k in dice.randi_range(1, 260):
			var at := Vector2(dice.randf_range(-side, side), dice.randf_range(-side, side))
			if k % 3 != 0:
				at = at.snapped(Vector2(32.0, 32.0)) + Vector2(dice.randi_range(0, 2) * 0.4, 0.0)
			walls.append(Rect2(at, Vector2(32.0 * dice.randi_range(1, 30), 32.0) if k % 2 == 0 else Vector2(32.0, 32.0 * dice.randi_range(1, 30))))
		var want: Array[Rect2] = _asked_of_all(walls)
		check_equal(LightBlockersScript.standing(walls), want, "round %d: %d walls" % [round_at, walls.size()])
		stood += want.size()
		joined += walls.size() - want.size()
	check(stood > 100 and joined > 100, "both kinds met: %d stand, %d joined to the edge" % [stood, joined])

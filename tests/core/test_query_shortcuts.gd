extends "res://tests/support/suite.gd"
## The shortcuts that make the wisp swarm cheap (the owner, 2026-12-17: "nova, Penta, wisp swarm"
## slowed the game) give what the full work gives, case by case against it:
## - `homing_point` with a kept target that still qualifies hands it back without the search
##   (`ProjectileMoves._kept`): the same pick as the search (`_home_pick`) for every seed, kept or not;
## - `RoomGrid.circle_blocked` answers "clear" at once when the square round the circle is clear: the
##   same answer as its nine points everywhere round walls and the room's four edges, holes or not;
## - `sweep` skips a target out of reach along an axis, and works nothing out with no target in its
##   cells: the same bodies found as before on both sides of its reach.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

const ROOM: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
const CENTRE: Vector2 = Vector2(300.0, 180.0)
const REACH: float = 150.0

var mgr: ManagerScript
var table: ActorSeats.ActorsScript


func before_each() -> void:
	mgr = own(ManagerScript.new()) as ManagerScript
	table = own(ActorSeats.table()) as ActorSeats.ActorsScript
	mgr.actors = table
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(ROOM)


func _target(position: Vector2, radius: float = 8.0, half: Vector2 = Vector2.ZERO) -> Node2D:
	var node := own(Node2D.new()) as Node2D
	root.add_child(node)
	node.global_position = position
	mgr.add_target(node, radius, ManagerScript.LAYER_ENEMY, EventsScript.NO_PLAYER, Vector2.ZERO, 0, half)
	return node


## The search's own pick (no shortcut): its target's key, 0 for none.
func _searched(origin: Vector2, keep: int, pick_seed: int) -> int:
	var moves: ProjectileMoves = mgr._job_moves
	mgr._job_targets._query_ready()
	var t: int = moves._home_pick(0, mgr._team_of(0), origin, Vector2.RIGHT, PI, mgr.hits_of(0, ManagerScript.LAYER_ENEMY), REACH, keep, pick_seed, -1)
	return mgr._target_key[t] if t >= 0 else 0


func test_a_kept_target_is_the_searchs_pick_for_every_seed() -> void:
	var keys: Array[int] = [0]
	for n in 12:
		keys.append(mgr.key_of(_target(CENTRE + Vector2.from_angle(float(n) * 0.9) * (20.0 + 15.0 * float(n)))))
	# One far off, out of every reach, and one key no target has.
	keys.append(mgr.key_of(_target(Vector2(620.0, 20.0))))
	keys.append(123456)
	var compared: int = 0
	for from: Vector2 in [CENTRE, CENTRE + Vector2(130.0, 0.0), Vector2(40.0, 40.0)]:
		for keep: int in keys:
			for pick_seed in 6:
				var want: int = _searched(from, keep, pick_seed)
				var goal: Vector2 = mgr.homing_point(0, from, Vector2.RIGHT, PI, ManagerScript.LAYER_ENEMY, REACH, keep, pick_seed)
				check_equal(mgr.homing_target, want, "from %s keeping %d (seed %d): the search's pick" % [from, keep, pick_seed])
				check_equal(goal.is_finite(), want != 0, "a goal only with a pick")
				compared += 1
	check(compared > 100, "many cases compared (%d)" % compared)


func test_a_kept_target_gone_out_of_reach_is_given_up() -> void:
	var node: Node2D = _target(CENTRE + Vector2(40.0, 0.0))
	var key: int = mgr.key_of(node)
	mgr.homing_point(0, CENTRE, Vector2.RIGHT, PI, ManagerScript.LAYER_ENEMY, REACH, key, 1)
	check_equal(mgr.homing_target, key, "kept while in reach")
	# Out of reach now: the search finds none, and so does the shortcut.
	node.global_position = Vector2(620.0, 340.0)
	mgr.step(1.0 / 60.0)
	mgr.homing_point(0, CENTRE, Vector2.RIGHT, PI, ManagerScript.LAYER_ENEMY, REACH, key, 1)
	check_equal(mgr.homing_target, 0, "gone out of reach: no pick")


## The nine points' answer, as `circle_blocked` gave it before its shortcut.
func _by_points(grid: RoomGrid, center: Vector2, radius: float, holes: bool) -> bool:
	for n in 9:
		var point: Vector2 = center
		if n > 0:
			point += DMath.from_angle(float(n - 1) * TAU / 8.0) * radius
		if not grid._bounds.has_point(point):
			return true
		var with_holes: bool = holes and grid._has_holes
		if not grid._has_walls and grid._footprints_laid == 0 and not with_holes:
			continue
		var ground: PackedByteArray = grid._walk_cells if with_holes else grid._ground_cells
		var cx: int = floori((point.x - grid._bounds.position.x) / RoomGrid.WALL_CELL)
		var cy: int = floori((point.y - grid._bounds.position.y) / RoomGrid.WALL_CELL)
		if cx >= 0 and cx < grid._wall_w and cy >= 0 and cy < grid._wall_h and (grid._wall_cells[cy * grid._wall_w + cx] != 0 or ground[cy * grid._wall_w + cx] != 0):
			return true
	return false


func test_circle_blocked_answers_as_its_nine_points_everywhere() -> void:
	var grid: RoomGrid = mgr._room_grid
	var differ: int = 0
	var blocked: int = 0
	var tried: int = 0
	for walls: bool in [false, true]:
		if walls:
			mgr.set_walls([Rect2(200.0, 100.0, 37.0, 50.0), Rect2(400.0, 0.0, 16.0, 360.0)] as Array[Rect2])
		for y in range(-8, 368, 4):
			for x in range(-8, 648, 4):
				for radius: float in [0.0, 1.0, 3.0, 5.5, 12.0]:
					var at := Vector2(float(x) + 0.37, float(y) + 0.61)
					var got: bool = grid.circle_blocked(at, radius)
					if got != _by_points(grid, at, radius, false) or grid.circle_blocked(at, radius, true) != _by_points(grid, at, radius, true):
						differ += 1
					if got:
						blocked += 1
					tried += 1
	check_equal(differ, 0, "the same answer as the nine points (%d tried, %d blocked)" % [tried, blocked])
	check(blocked > 1000 and blocked < tried - 1000, "both answers met often")


func test_a_sweep_finds_the_same_bodies_on_both_sides_of_its_reach() -> void:
	var round_one: Node2D = _target(CENTRE + Vector2(10.0, 0.0), 6.0)
	var boxed: Node2D = _target(CENTRE + Vector2(0.0, 30.0), 4.0, Vector2(12.0, 6.0))
	var sweep_reach: float = 3.0
	# Round the circle's edge: inside when the gap to its shape is within reach (6 + 3 from its
	# centre), outside a hair past it; the box's edge 6 + 4 below its centre.
	var cases: Array = [
		[CENTRE + Vector2(10.0 - 8.99, 0.0), round_one, true],
		[CENTRE + Vector2(10.0 - 9.01, 0.0), round_one, false],
		[CENTRE + Vector2(10.0 + 6.0, 6.0), round_one, true],
		[CENTRE + Vector2(10.0 + 7.0, 7.0), round_one, false],
		[CENTRE + Vector2(0.0, 30.0 - 12.99), boxed, true],
		[CENTRE + Vector2(0.0, 30.0 - 13.01), boxed, false],
		[CENTRE + Vector2(-18.9, 30.0), boxed, true],
		[CENTRE + Vector2(-19.1, 30.0), boxed, false],
	]
	for case: Array in cases:
		var found: int = mgr.sweep(0, case[0], Vector2.RIGHT, 1, -PI, PI, sweep_reach, ManagerScript.LAYER_ENEMY, null, false)
		var has: bool = false
		for n in found:
			has = has or mgr.sweep_nodes[n] == case[1]
		check_equal(has, case[2], "a sweep at %s %s it" % [case[0], "finds" if case[2] else "misses"])
	# Far from every target: none found, the cells round it empty.
	check_equal(mgr.sweep(0, Vector2(600.0, 340.0), Vector2.RIGHT, 1, -PI, PI, sweep_reach, ManagerScript.LAYER_ENEMY, null, false), 0, "none far off")

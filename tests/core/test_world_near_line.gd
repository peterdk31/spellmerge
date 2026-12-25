extends "res://tests/support/suite.gd"
## An AI's line of fire asks the props near it (`ProjectileTargets.world_near_line`, behind
## `props_clear`): by the grid's cells its box can reach where the props are many, one by one
## (`_gd_world_near_line`, the reference) where they are few. Both say the same for every line: short,
## long, along an axis, of no length, thin and wide, at the room's edge and past it, over circles and
## boxes, with bodies of the teams among them, props freed or out of the tree since they were laid.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := ActorSeats.ActorsScript

## As large as a few rooms side by side.
const ROOM: Rect2 = Rect2(-320.0, 128.0, 4000.0, 2200.0)
const BODIES: int = 700
const ASKS: int = 900

var holder: Node2D


func before_each() -> void:
	holder = Node2D.new()
	own(holder)
	root.add_child(holder)


## A manager over ROOM with `bodies` targets, three of four the world's.
func _scene(bodies: int, seed_of: int) -> ManagerScript:
	var actors: ActorsScript = own(ActorsScript.new()) as ActorsScript
	var world: int = actors.open(ActorsScript.TEAM_WORLD, ActorsScript.RAMP_ENEMY)
	var foe: int = actors.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY)
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.actors = actors
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(ROOM)
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_of
	var gone: Array[Node2D] = []
	for i in bodies:
		var node := Node2D.new()
		holder.add_child(node)
		# (Some past the room's edge: they are in its last cells.)
		node.position = Vector2(dice.randf_range(ROOM.position.x - 60.0, ROOM.end.x + 60.0), dice.randf_range(ROOM.position.y - 60.0, ROOM.end.y + 60.0))
		var half: Vector2 = Vector2.ZERO if i % 3 == 0 else Vector2(dice.randf_range(2.0, 40.0), dice.randf_range(2.0, 20.0))
		mgr.add_target(node, dice.randf_range(1.0, 24.0), ManagerScript.LAYER_ENEMY, foe if i % 4 == 0 else world, Vector2(0.0, -8.0), 0, half)
		if i % 29 == 3:
			holder.remove_child(node)
			own(node)
		elif i % 31 == 5:
			gone.append(node)
	mgr._refresh_targets()
	for node in gone:
		node.free()
	return mgr


func test_the_cells_say_what_every_prop_says() -> void:
	var mgr: ManagerScript = _scene(BODIES, 17)
	var targets: ProjectileTargets = mgr._job_targets
	var dice := RandomNumberGenerator.new()
	dice.seed = 23
	var met: int = 0
	var clear: int = 0
	var by_cells: int = 0
	for n in ASKS:
		var from := Vector2(dice.randf_range(ROOM.position.x - 100.0, ROOM.end.x + 100.0), dice.randf_range(ROOM.position.y - 100.0, ROOM.end.y + 100.0))
		var way: Vector2 = Vector2.from_angle(dice.randf_range(-PI, PI)) * dice.randf_range(8.0, 420.0)
		match n % 6:
			1:
				way.x = 0.0
			2:
				way.y = 0.0
			3:
				way = Vector2.ZERO if n % 4 == 3 else way * 6.0
		var width: float = [0.0, 3.0, 12.0, 40.0, -5.0][n % 5]
		var said: bool = mgr.props_clear(from, from + way, width)
		var expected: bool = not targets._gd_world_near_line(from, from + way, width)
		if said != expected:
			check(false, "ask %d, %s by %s, %s px wide: clear %s by the cells, %s by every prop" % [n, from, way, width, said, expected])
			return
		met += 0 if said else 1
		clear += 1 if said else 0
		var cells: Vector4i = targets._box_cells(from.min(from + way), from.max(from + way), width)
		by_cells += 1 if (cells.z - cells.x + 1) * (cells.w - cells.y + 1) < mgr._world_rows.size() else 0
	check(met > 150 and clear > 150, "lines that met a prop (%d) and that met none (%d)" % [met, clear])
	check(by_cells > ASKS * 3 / 4, "most lines went by their cells (%d of %d), %d props laid" % [by_cells, ASKS, mgr._world_rows.size()])


func test_few_props_and_none() -> void:
	var few: ManagerScript = _scene(4, 5)
	for t in few._world_rows:
		if few._target_pos[t].is_finite():
			check(not few.props_clear(few._target_pos[t] - Vector2(50.0, 0.0), few._target_pos[t] + Vector2(50.0, 0.0)), "a line through a prop is not clear")
	var none: ManagerScript = _scene(0, 5)
	check(none.props_clear(ROOM.position, ROOM.end, 20.0), "with no prop every line is clear")
	var many: ManagerScript = _scene(BODIES, 17)
	check(not many.props_clear(ROOM.get_center(), ROOM.get_center() + Vector2(50.0, 0.0), INF), "a line of no end of width meets them all")
	check(none.props_clear(Vector2.INF, ROOM.end), "nor does a line from nowhere meet any")


func test_a_prop_laid_since_the_grid_was_filled_is_met() -> void:
	var mgr: ManagerScript = _scene(BODIES, 17)
	var from := Vector2(ROOM.end.x + 400.0, 1000.0)
	check(mgr.props_clear(from, from + Vector2(200.0, 0.0)), "nothing there yet")
	var node := Node2D.new()
	holder.add_child(node)
	node.position = from + Vector2(100.0, 0.0)
	var world: int = mgr.actors.open(ActorsScript.TEAM_WORLD, ActorsScript.RAMP_ENEMY)
	mgr.add_target(node, 10.0, ManagerScript.LAYER_ENEMY, world)
	check(not mgr.props_clear(from, from + Vector2(200.0, 0.0)), "the prop just laid")

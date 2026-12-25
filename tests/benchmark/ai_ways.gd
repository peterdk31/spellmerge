extends SceneTree
## Times the enemies' way-finding (`AIWays`, gameplay/ai/README.md, "Ways"): a crowd of crypt mites
## round the test room's moat (tests/gameplay/ai/test_ai_ways.gd: an island joined by one crossing,
## a moat 96 px wide) chasing four wizards who walk small circles on the island, in the AI fixture;
## prints `BENCH:` lines with the median and the p95 of one pass of `Actor.step` over the crowd per
## physics step, and the cost of one ask from the moat's far side (the longest way in the room).
## Nothing is random but the AI's own seeded numbers.
##
## godot --headless --path . --script res://tests/benchmark/ai_ways.gd [-- --enemies=N --steps=N --no-ways: steering alone,
## --gd-ways: the search in GDScript, not the native module's kernel]

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const Room := preload("res://tests/gameplay/ai/test_ai_ways.gd")
const MiteData: EnemyBase = preload("res://content/enemies/crypt_mite/crypt_mite.tres")

const DT: float = 0.0625
const WARMUP: int = 30
const STEPS: int = 400
const ENEMIES: int = 60
const ASKS: int = 200


func _initialize() -> void:
	await process_frame
	var steps: int = STEPS
	var count: int = ENEMIES
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--steps="):
			steps = arg.trim_prefix("--steps=").to_int()
		elif arg.begins_with("--enemies="):
			count = arg.trim_prefix("--enemies=").to_int()
	AIWays.ways_on = not ("--no-ways" in OS.get_cmdline_user_args())
	AIWays.use_native(not ("--gd-ways" in OS.get_cmdline_user_args()))
	var world := Fixture.new(root, 4)
	var mgr: Fixture.ProjectileManagerScript = world.projectiles
	mgr.set_bounds(Rect2(Vector2(-64.0, -64.0), Room.ROOM + Vector2(128.0, 128.0)))
	mgr.set_walls([] as Array[Rect2])
	mgr.set_holes(Room.moat())
	mgr.set_holes_outside(Rect2(Vector2.ZERO, Room.ROOM))
	for index in 4:
		var wizard: Actor = world.players[index]
		wizard.health.protect(1.0e9)
	# The crowd on the ground round the moat: a ring of spots 40 px in from the room's edge.
	var edge: Rect2 = Rect2(Vector2.ZERO, Room.ROOM).grow(-40.0)
	var perimeter: float = 2.0 * (edge.size.x + edge.size.y)
	for index in count:
		var along: float = perimeter * float(index) / float(count)
		var body: Actor = MiteData.scene.instantiate() as Actor
		body.data = MiteData
		Fixture.ai(body).profile = MiteData.profile
		body.position = _on_edge(edge, along)
		world.wire(body)
		root.add_child(body)
		body.ticking = false
		body.health.protect(1.0e9)
		world.enemies.append(body)
	var samples: PackedInt64Array = PackedInt64Array()
	var asked: int = 0
	for step in WARMUP + steps:
		if step == WARMUP:
			asked = AIWays.asks
		_move_wizards(world, step)
		var start: int = Time.get_ticks_usec()
		for body in world.enemies:
			if is_instance_valid(body) and body.is_inside_tree():
				body.step(DT)
		var spent: int = Time.get_ticks_usec() - start
		for body in world.enemies:
			if is_instance_valid(body):
				body.set_local_place(body.position + body.velocity * DT)
		world.combat.step(DT)
		world.projectiles.step(DT)
		world.board.step(DT)
		if step >= WARMUP:
			samples.append(spent)
	samples.sort()
	var median: float = float(samples[samples.size() / 2]) / 1000.0
	var p95: float = float(samples[mini(samples.size() - 1, int(samples.size() * 0.95))]) / 1000.0
	var near: int = 0
	for body in world.enemies:
		if is_instance_valid(body) and Room.ISLAND.grow(16.0).has_point(body.global_position):
			near += 1
	var side: String = " (native search)" if AIWays.native_on() else " (GDScript search)"
	print("BENCH: ai ways%s%s, %d crypt mites round a moat, 4 wizards on its island, %d steps: median %.3f ms, p95 %.3f ms per pass (%.1f us a mite); %d on the island at the end; %d ways asked (%.2f a step)" % [" off" if not AIWays.ways_on else "", side if AIWays.ways_on else "", count, steps, median, p95, median * 1000.0 / float(count), near, AIWays.asks - asked, float(AIWays.asks - asked) / float(steps)])
	if AIWays.ways_on:
		var asks: PackedInt64Array = PackedInt64Array()
		for i in ASKS:
			var at: int = Time.get_ticks_usec()
			AIWays.toward(mgr, Vector2(896.0, 320.0), Vector2(540.0, 320.0), 7.0)
			asks.append(Time.get_ticks_usec() - at)
		asks.sort()
		print("BENCH: ai ways%s, one ask from the moat's far side: median %.1f us, p95 %.1f us, %d cells looked at" % [side, float(asks[asks.size() / 2]), float(asks[int(asks.size() * 0.95)]), AIWays.looked])
	world.free_all()
	quit(0)


## The point `along` pixels round `edge`'s rim, clockwise from its corner.
func _on_edge(edge: Rect2, along: float) -> Vector2:
	var left: float = along
	if left < edge.size.x:
		return edge.position + Vector2(left, 0.0)
	left -= edge.size.x
	if left < edge.size.y:
		return edge.position + Vector2(edge.size.x, left)
	left -= edge.size.y
	if left < edge.size.x:
		return edge.end - Vector2(left, 0.0)
	left -= edge.size.x
	return edge.position + Vector2(0.0, edge.size.y - left)


## The wizards walk small circles on the island.
func _move_wizards(world: Fixture, step: int) -> void:
	var middle: Vector2 = Room.ISLAND.get_center()
	for index in world.players.size():
		var wizard: Actor = world.players[index]
		var angle: float = float(step) * 0.05 + TAU * float(index) / 4.0
		var next: Vector2 = middle + Vector2.from_angle(angle) * 60.0
		wizard.velocity = (next - Actor.local_place_of(wizard)) / DT
		Actor.set_local_place_of(wizard, next)

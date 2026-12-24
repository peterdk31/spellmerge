extends SceneTree
## Times the bodies' looks a drawn frame (perf plan F4, docs/milestones/perf-plan.md): staffed strays
## (the imp, the Splinter, the Rime Crook, the Bone Scepter and the Storm Fork in turn) round four
## wizards in the AI fixture (tests/gameplay/ai/ai_fixture.gd), each tick stepped with its looks left
## for the frame (`Actor.tick_step` with `looks_later`), then the frame's looks pass the Tick runs
## (`Tick._process`, the looks over the actor table) timed. Prints `BENCH:` lines with the median, mean
## and p95 of one pass. Nothing is random but the AI's own seeded numbers.
##
## `--detached` plays it with the views' copies (perf plan T4-10d: the table's view detached, each
## body's view row written at the tick's end) and also times that hand-over (`Actor.write_views`
## and `Actors.hand_view`), a second `BENCH:` line.
##
## `--still` has the wizards stand (they walk in circles otherwise).
##
## godot --headless --path . --script res://tests/benchmark/looks_cost.gd [-- --enemies=N --steps=N --detached --still
## --of=bone_husk,crypt_mite (these kinds alone)]

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const TickScript := preload("res://core/sim/tick.gd")

const DT: float = 1.0 / 60.0
const WARMUP: int = 60
const STEPS: int = 600
const ENEMIES: int = 48
const STRAYS: Array[String] = [
	"res://content/enemies/ember_imp/ember_imp.tres",
	"res://content/enemies/splinter/splinter.tres",
	"res://content/enemies/rime_crook/rime_crook.tres",
	"res://content/enemies/bone_scepter/bone_scepter.tres",
	"res://content/enemies/storm_fork/storm_fork.tres",
]


func _initialize() -> void:
	await process_frame
	var steps: int = STEPS
	var count: int = ENEMIES
	var detached: bool = false
	var paths: Array[String] = STRAYS.duplicate()
	var still: bool = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--steps="):
			steps = arg.trim_prefix("--steps=").to_int()
		elif arg.begins_with("--enemies="):
			count = arg.trim_prefix("--enemies=").to_int()
		elif arg.begins_with("--of="):
			paths.clear()
			for id in arg.trim_prefix("--of=").split(",", false):
				paths.append("res://content/enemies/%s/%s.tres" % [id, id])
		elif arg == "--detached":
			detached = true
		elif arg == "--still":
			still = true
	var world := Fixture.new(root, 4)
	var kinds: Array[EnemyBase] = []
	for path in paths:
		kinds.append(load(path) as EnemyBase)
	for index in 4:
		var wizard: Actor = world.players[index]
		Actor.set_local_place_of(wizard, Vector2(-60.0 + 40.0 * index, 0.0))
		# (A guarded wizard shows its ring: with nobody to hurt it, it is not.)
		if count > 0:
			wizard.health.protect(1.0e9)
		wizard.ticking = false
	for index in count:
		var angle: float = TAU * float(index) / float(count)
		var ring: float = 140.0 + 60.0 * float(index % 4)
		var data: EnemyBase = kinds[index % kinds.size()]
		var body: Actor = data.scene.instantiate() as Actor
		body.data = data
		body.position = Vector2.from_angle(angle) * ring
		world.wire(body)
		var mind: Node = Fixture.ai(body)
		if mind != null:
			mind.set("profile", null)
		root.add_child(body)
		body.ticking = false
		body.health.protect(1.0e9)
		world.enemies.append(body)
	# The camera on the crowd's middle, so most bodies are on screen and a few off it.
	var camera := Camera2D.new()
	root.add_child(camera)
	camera.make_current()
	# A Tick of its own over the fixture's table, in the tree (its screen is the root's) but
	# processing nothing by itself: only its frame's looks pass runs (`_process`), called here.
	var tick: TickScript = TickScript.new()
	tick.actors = world.actors
	root.add_child(tick)
	tick.set_process(false)
	tick.set_physics_process(false)
	if detached:
		world.actors.detach_view()
	var ids := PackedInt32Array()
	var handed := PackedInt64Array()
	var samples := PackedInt64Array()
	for step in WARMUP + steps:
		for index in world.players.size():
			var wizard: Actor = world.players[index]
			var next: Vector2 = Vector2.from_angle(float(0 if still else step) * 0.05 + TAU * float(index) / 4.0) * 50.0
			wizard.velocity = (next - Actor.local_place_of(wizard)) / DT
			Actor.set_local_place_of(wizard, next)
			wizard.tick_step(DT, true)
		for body in world.enemies:
			if is_instance_valid(body) and body.is_inside_tree():
				body.tick_step(DT, true)
		world.combat.step(DT)
		world.projectiles.step(DT)
		world.spells.call("step", DT)
		world.board.step(DT)
		if detached:
			# The tick's end: every body's view row, then the table's view.
			var before: int = Time.get_ticks_usec()
			Actor.write_views(world.actors, ids, world.actors.open_ids(ids))
			world.actors.hand_view()
			if step >= WARMUP:
				handed.append(Time.get_ticks_usec() - before)
		var start: int = Time.get_ticks_usec()
		tick._process(DT)
		var spent: int = Time.get_ticks_usec() - start
		if step >= WARMUP:
			samples.append(spent)
	samples.sort()
	var median: float = float(samples[samples.size() / 2]) / 1000.0
	var p95: float = float(samples[mini(samples.size() - 1, int(samples.size() * 0.95))]) / 1000.0
	var mean: float = 0.0
	for value in samples:
		mean += float(value)
	mean /= float(samples.size()) * 1000.0
	print("BENCH: looks a frame%s, %d strays and 4 wizards, %d frames: median %.3f ms, mean %.3f ms, p95 %.3f ms a pass" % [" (detached rows)" if detached else "", count, steps, median, mean, p95])
	if detached:
		handed.sort()
		var total: float = 0.0
		for value in handed:
			total += float(value)
		print("BENCH: view rows a tick, %d bodies: median %d us, mean %.0f us a hand-over (%.2f us a body)" % [count + 4, handed[handed.size() / 2], total / float(handed.size()), total / float(handed.size()) / float(count + 4)])
	tick.free()
	world.free_all()
	quit(0)

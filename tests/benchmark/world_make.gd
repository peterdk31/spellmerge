extends SceneTree
## The world's making alone (`WorldGenerator.generate`, pockets and all), timed by the wall clock for
## each seed, on the crypt's run of `--biomes=N` biomes (WorldRules.biomes_held), and each world's
## hash (tests/support/world_hashes.gd, every row of it): what tests/gameplay/run/test_world_pinned.gd
## pins. `--hashes` prints the hashes as a GDScript list to pin; `--repeat=N` makes each world N times
## and keeps its fastest (steadier on a busy machine). `--run=ID` makes that run's worlds as the game has
## it (every place, today's rooms and foes) in place of the pinned crypt's, `--players=N` for N. Run it under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --path . \
##         --script res://tests/benchmark/world_make.gd -- --biomes=2 --seeds=0-9

const WorldHashes := preload("res://tests/support/world_hashes.gd")


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var span: PackedStringArray = _arg("seeds", "0-9").split("-")
	var registry: Node = root.get_node("Registry")
	var as_played: StringName = StringName(_arg("run", ""))
	var players: int = int(_arg("players", "1"))
	var crypt: RunDefinition = (registry.get_resource(&"runs", as_played) as RunDefinition).copied() if as_played != &"" else WorldHashes.pinned_run(registry.get_resource(&"runs", &"crypt") as RunDefinition)
	crypt.world.biomes_held = int(_arg("biomes", str(crypt.biomes.size()) if as_played != &"" else "2"))
	var content: RunContent = registry.run_content() if as_played != &"" else WorldHashes.pinned_content(registry.run_content())
	var shapes: Dictionary = registry.run_shapes(crypt)
	if as_played == &"":
		shapes = WorldHashes.pinned_shapes(shapes)
	# One world first, so the first seed's time holds no loading.
	WorldGenerator.generate(crypt, content, shapes, Sim.seeded(1000), players)
	var times: Array[float] = []
	var hashes := PackedStringArray()
	var repeat: int = maxi(int(_arg("repeat", "1")), 1)
	# How many worlds were not made, and how many were made on a later try (a biome remade).
	var failed: int = 0
	var retried: int = 0
	var tries: int = 0
	for seed_value in range(int(span[0]), int(span[span.size() - 1]) + 1):
		var world: WorldMap = null
		var fastest: float = INF
		for k in repeat:
			var at: int = Time.get_ticks_usec()
			world = WorldGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value), players)
			fastest = minf(fastest, float(Time.get_ticks_usec() - at) / 1000.0)
		times.append(fastest)
		hashes.append(WorldHashes.world_hash(world))
		if not world.is_made():
			failed += 1
		elif world.tries > 1:
			retried += 1
		tries += world.tries
		print("seed %d: %.0f ms, %d biomes, %d pockets, %d tries, %s" % [seed_value, times[-1], world.biomes(), world.pockets(), world.tries, hashes[-1]])
	var sorted: Array[float] = times.duplicate()
	sorted.sort()
	var total: float = 0.0
	for value: float in times:
		total += value
	print("WORLD MAKE %d biomes: mean %.1f ms, median %.1f ms, max %.1f ms" % [crypt.world_biomes(), total / times.size(), sorted[sorted.size() / 2], sorted[-1]])
	print("WORLD TRIES %d biomes: %d of %d not made, %d made on a later try, %.2f tries a world" % [crypt.world_biomes(), failed, times.size(), retried, float(tries) / maxf(float(times.size() - failed), 1.0)])
	if OS.get_cmdline_user_args().has("--hashes"):
		print("\t\"" + "\",\n\t\"".join(hashes) + "\",")
	quit()


func _arg(named: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % named):
			return arg.get_slice("=", 1)
	return fallback

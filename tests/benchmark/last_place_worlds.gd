extends SceneTree
## Makes the crypt run's world for many seeds and tells of its last place (the wizard's castle CS8c,
## docs/milestones/wizards-castle.md): whether each world is made and keeps its rules, whether the place
## has all its rooms with no template more than twice, how often each side room stands, how long and wide the
## place lies, and what making took. Run it in several processes at once, each with seeds of its own:
##
## godot --headless --path . --script res://tests/benchmark/last_place_worlds.gd -- --from=0 --seeds=50 [--run=crypt] [--players=1] [--places=5] [--no-rules]
##
## `--places`: the run held to its first so many places (without the castle: 4). Each world is made of the run as
## its seed plays it (`RunDefinition.for_sim`), as the game makes it with everything unlocked. `tries_most`: the most attempts a world took.
##
## Prints a line a seed and a last one with the counts (`BENCH:`).

const RegistryScript := preload("res://core/registry/registry.gd")


func _init() -> void:
	_measure.call_deferred()


func _measure() -> void:
	var from: int = int(_told("from", "0"))
	var seeds: int = int(_told("seeds", "10"))
	var registry: RegistryScript = RegistryScript.new()
	registry.scan()
	var run := registry.get_resource(&"runs", StringName(_told("run", "crypt"))) as RunDefinition
	if _told("places", "") != "":
		run = run.copied()
		run.world.biomes_held = int(_told("places", ""))
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(run)
	# A run of one place alone (a trial's): that one.
	var place: int = maxi(run.last_place(), 0)
	var made: int = 0
	var broken: int = 0
	var most: int = 0
	var tries_most: int = 0
	var times: PackedInt32Array = PackedInt32Array()
	for seed_value in range(from, from + seeds):
		var started: int = Time.get_ticks_msec()
		var sim: Sim = Sim.seeded(seed_value)
		var played: RunDefinition = run.for_sim(content, sim)
		var world: WorldMap = WorldGenerator.generate(played, content, shapes, sim, int(_told("players", "1")))
		var took: int = Time.get_ticks_msec() - started
		times.append(took)
		if not world.is_made():
			print("seed %d: %d ms, NOT MADE: %s" % [seed_value, took, "; ".join(world.not_made)])
			continue
		made += 1
		tries_most = maxi(tries_most, world.tries)
		var problems := PackedStringArray()
		if not OS.get_cmdline_user_args().has("--no-rules"):
			problems = WorldGenerator.rule_problems(world, played, content, shapes)
		broken += 1 if not problems.is_empty() else 0
		var map: BiomeMap = world.combined()
		var laid: Dictionary[StringName, int] = {}
		var box := Rect2()
		var first: int = map.first_room(place)
		var end: int = map.first_room(place + 1)
		for room in range(first, end):
			var named: StringName = map.room_templates[room]
			laid[named] = int(laid.get(named, 0)) + 1
			most = maxi(most, laid[named])
			var rect := Rect2(map.room_places[room], (shapes[named] as PieceShape).size)
			box = rect if room == first else box.merge(rect)
		print("seed %d: %d ms, %d tries, %d rooms, %d by %d px, %s%s" % [seed_value, took, world.tries, end - first, int(box.size.x), int(box.size.y), laid, "" if problems.is_empty() else ", BROKEN: " + "; ".join(problems)])
	times.sort()
	print("BENCH: last_place_worlds from=%d seeds=%d made=%d broken=%d most_of_one=%d tries_most=%d ms_middle=%d ms_most=%d" % [from, seeds, made, broken, most, tries_most, times[times.size() / 2], times[-1]])
	registry.free()
	quit(0)


func _told(what: String, otherwise: String) -> String:
	for given: String in OS.get_cmdline_user_args():
		if given.begins_with("--%s=" % what):
			return given.get_slice("=", 1)
	return otherwise

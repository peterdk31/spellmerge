extends SceneTree
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var fights: int = int(a[0])
	var way: int = int(a[1])
	var registry: Node = root.get_node("Registry")
	var run: RunDefinition = (registry.get_resource(&"runs", &"crypt") as RunDefinition).duplicate(false)
	run.world = run.world.duplicate(false)
	var places: Array[MapRules] = run.biomes.duplicate()
	if fights > 0:
		var small: MapRules = places[3].copied()
		small.level = &"castle_small"
		var lines: Array[KindRule] = []
		for id: StringName in [&"fight", &"boss"]:
			lines.append(small.line_of(id))
		lines[0].least = fights
		small.kinds = lines
		small.rooms_min = fights + 2
		small.rooms_max = fights + 2
		small.fights_on_way = way
		small.gates = [] as Array[GateRule]
		small.pocket_chance = 0.0
		places.append(small)
	run.biomes = places
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(run)
	print("PROBLEMS ", places[-1].biome_problems(content, shapes))
	var made: int = 0
	var tries: int = 0
	var styles: Dictionary = {}
	for s in range(int(a[2]), int(a[3])):
		var world: WorldMap = WorldGenerator.generate(run, content, shapes, Sim.seeded(s), 1)
		if world.is_made():
			made += 1
			tries += world.tries
			styles[world.style] = int(styles.get(world.style, 0)) + 1
	print("RESULT fights=%d way=%d seeds=%s-%s made=%d tries=%d styles=%s" % [fights, way, a[2], a[3], made, tries, styles])
	quit()

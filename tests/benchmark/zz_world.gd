extends SceneTree
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var registry: Node = root.get_node("Registry")
	var run := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var n: int = 4
	var span: PackedStringArray = PackedStringArray(["0", "7"])
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--n="): n = int(arg.get_slice("=", 1))
		if arg.begins_with("--seeds="): span = arg.get_slice("=", 1).split("-")
	run.world.biomes_held = n
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(run)
	for room: StringName in [&"boss_broom", &"boss_mourner", &"boss_castaway", &"boss_shears", &"gardens_rest"]:
		var shape: PieceShape = BiomeMaps.shape(registry, room)
		print("ZZ ", room, " doorways facing ", shape.socket_facing if shape != null else "none")
	print("ZZ problems ", run.biome_problems(content, shapes))
	for shape_id: StringName in registry.call(&"get_ids", &"rooms") if registry.has_method(&"get_ids") else []:
		if String(shape_id).begins_with("gardens"):
			var piece: PieceShape = BiomeMaps.shape(registry, shape_id)
			print("ZZ room ", shape_id, " ", piece.size, " doorways ", piece.socket_facing)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--bridge="): run.biomes[3].longest_bridge = float(arg.get_slice("=", 1))
	shapes = registry.run_shapes(run)
	var all: Array[MapRules] = run.biomes.duplicate()
	for at_biome in range(1, 4):
		var good: int = 0
		var ms: int = Time.get_ticks_msec()
		var why := PackedStringArray()
		for at in 20:
			var one_run: RunDefinition = run.duplicate()
			var only: Array[MapRules] = [all[at_biome]]
			one_run.biomes = only
			var map: BiomeMap = BiomeGenerator.generate(one_run, content, shapes, Sim.seeded(at), 1)
			if map.is_made():
				good += 1
			else:
				why = map.not_made
		print("ZZ alone %s: %d of 20, %d ms each" % [all[at_biome].level_id(), good, (Time.get_ticks_msec() - ms) / 20], " ", why)
	for pick: Array in [[0, 3], [2, 3], [0, 1, 2, 3]] if not OS.get_cmdline_user_args().has("--alone") else []:
		var some: Array[MapRules] = []
		for one: int in pick:
			some.append(all[one])
		run.biomes = some
		run.world.biomes_held = 0
		for style in 4:
			var weights := PackedFloat32Array([0, 0, 0, 0])
			weights[style] = 1.0
			run.world.style_weights = weights
			var good: int = 0
			var tries: int = 0
			var ms: int = Time.get_ticks_msec()
			var why: String = ""
			for at in 6:
				var world: WorldMap = WorldGenerator.generate(run, content, shapes, Sim.seeded(at), 1)
				tries += world.tries
				if world.is_made():
					good += 1
				else:
					why = " ".join(world.not_made).get_slice("last try:", 1).left(150)
			print("ZZ %s %s: %d of 6, %d tries, %d ms each %s" % [pick, WorldRules.STYLES[style], good, tries, (Time.get_ticks_msec() - ms) / 6, why])
	quit()

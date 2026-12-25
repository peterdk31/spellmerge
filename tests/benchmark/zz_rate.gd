extends SceneTree
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var registry: Node = root.get_node("Registry")
	var run := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var span: PackedStringArray = PackedStringArray(["0", "7"])
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="): span = arg.get_slice("=", 1).split("-")
	run.world.biomes_held = 0
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(run)
	for at in range(int(span[0]), int(span[1]) + 1):
		var began: int = Time.get_ticks_msec()
		var world: WorldMap = WorldGenerator.generate(run, content, shapes, Sim.seeded(at), 1)
		print("ZR %d made %s %s tries %d ms %d %s" % [at, world.is_made(), world.style, world.tries, Time.get_ticks_msec() - began, " ".join(world.not_made).left(300)])
	print("ZR end")
	quit()

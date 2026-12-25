extends SceneTree
## How often each layout is made of four places, with a fourth doorway in the Old Broom's hall (in memory).
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var registry: Node = root.get_node("Registry")
	var run := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var span: PackedStringArray = OS.get_cmdline_user_args()[0].get_slice("=", 1).split("-")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--rooms="):
			var each: PackedStringArray = arg.get_slice("=", 1).split(",")
			for i in each.size():
				run.biomes[i].rooms_min = each[i].get_slice("-", 0).to_int()
				run.biomes[i].rooms_max = each[i].get_slice("-", 1).to_int()
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(run)
	var hall: PieceShape = shapes[&"boss_broom"]
	print("ZD hall ", hall.size, hall.socket_at, hall.socket_facing)
	if not OS.get_cmdline_user_args().has("--old"):
		for i in hall.sockets():
			if hall.socket_facing[i] == 0:
				hall.socket_at.append(Vector2(hall.socket_at[i].x, hall.size.y - hall.socket_at[i].y))
				hall.socket_facing.append(2)
				break
	print("ZD hall ", hall.socket_at, hall.socket_facing)
	for at in range(int(span[0]), int(span[1]) + 1):
		var began: int = Time.get_ticks_msec()
		var world: WorldMap = WorldGenerator.generate(run, content, shapes, Sim.seeded(at), 1)
		print("ZR %d made %s %s tries %d ms %d %s" % [at, world.is_made(), world.style, world.tries, Time.get_ticks_msec() - began, " ".join(world.not_made).left(300)])
	print("ZR end")
	quit()

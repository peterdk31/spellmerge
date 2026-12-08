extends SceneTree
## The crypt's maps over many seeds, by style (the short bridges, the owner 2026-12-08): how many are
## made, how many break a rule, the walk from doorway to doorway over a bridge, the extra joins (the
## loops and the extra entrances: bridges past a tree's) a map, and how clustered it is (the share of
## its box its rooms cover, and the box's long side over its short side). A tool, not a test.
##   godot --headless --path . --script res://tests/screenshots/biome_layout_stats.gd -- --seeds=200
## `--compact=<pull>` sets every style's `compact_pull`, `--near=<pull>` its `near_pull`, `--loop-pull=<pull>` every style's
## `loop_pull` (and 8 loops), `--rooms=<min>,<max>` the room count, to try other numbers without
## editing the run definition.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var seeds: int = 200
	var compact: float = -1.0
	var rooms := Vector2i(-1, -1)
	var loop_pull: float = -1.0
	var near: float = -1.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			seeds = int(arg.trim_prefix("--seeds="))
		elif arg.begins_with("--compact="):
			compact = float(arg.trim_prefix("--compact="))
		elif arg.begins_with("--near="):
			near = float(arg.trim_prefix("--near="))
		elif arg.begins_with("--loop-pull="):
			loop_pull = float(arg.trim_prefix("--loop-pull="))
		elif arg.begins_with("--rooms="):
			var parts: PackedStringArray = arg.trim_prefix("--rooms=").split(",")
			rooms = Vector2i(int(parts[0]), int(parts[1]))
	var registry: Node = root.get_node("Registry")
	var crypt := (registry.call("get_resource", &"runs", &"crypt") as RunDefinition).copied()
	var rules: MapRules = crypt.biomes[0]
	if compact >= 0.0:
		for style: MapStyle in rules.styles:
			style.compact_pull = compact
	if near >= 0.0:
		for style: MapStyle in rules.styles:
			style.near_pull = near
	if loop_pull >= 0.0:
		for style: MapStyle in rules.styles:
			style.loop_pull = loop_pull
			style.loops = 8
	if rooms.x >= 0:
		rules.rooms_min = rooms.x
		rules.rooms_max = rooms.y
	var content: RunContent = registry.call("run_content")
	var shapes: Dictionary = registry.call("piece_shapes", &"crypt")
	var rows: Dictionary = {}
	var started: int = Time.get_ticks_msec()
	var failed: int = 0
	for seed_value in seeds:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value))
		if not map.is_made():
			failed += 1
			continue
		var row: Dictionary = rows.get_or_add(map.style, {"maps": 0, "bad": 0, "extra": 0, "walk": 0.0, "bridges": 0, "fill": 0.0, "aspect": 0.0, "rooms": 0})
		row.maps += 1
		if not BiomeGenerator.rule_problems(map, rules, content, shapes).is_empty() or not map.problems(shapes).is_empty():
			row.bad += 1
		row.extra += map.bridges() - (map.rooms() - 1 - map.runes())
		row.rooms += map.rooms()
		var box := Rect2()
		var area: float = 0.0
		for room in map.rooms():
			var rect: Rect2 = map.room_shape(room, shapes).rect_at(map.room_places[room])
			box = rect if room == 0 else box.merge(rect)
			area += rect.get_area()
		row.fill += area / box.get_area()
		row.aspect += maxf(box.size.x, box.size.y) / minf(box.size.x, box.size.y)
		for bridge in map.bridges():
			row.walk += walk(map, shapes, bridge)
			row.bridges += 1
	print("compact_pull %s, rooms %d to %d: %d/%d made, %.0f ms a seed" % ["as defined" if compact < 0.0 else str(compact), rules.rooms_min, rules.rooms_max, seeds - failed, seeds, float(Time.get_ticks_msec() - started) / seeds])
	var all: Dictionary = {"maps": 0, "bad": 0, "extra": 0, "walk": 0.0, "bridges": 0, "fill": 0.0, "aspect": 0.0, "rooms": 0}
	for style: StringName in rows:
		_print_row(String(style), rows[style])
		for key: String in all:
			all[key] += rows[style][key]
	_print_row("all", all)
	quit(0)


func _print_row(named: String, row: Dictionary) -> void:
	var maps: float = maxf(1.0, row.maps)
	print("  %-10s %3d maps, rule-broken %d, rooms %.1f, extra joins a map %.2f, doorway walk %.0f px, rooms cover %.0f%% of the box, box %.2f long to short" % [named, row.maps, row.bad, row.rooms / maps, row.extra / maps, row.walk / maxf(1.0, row.bridges), 100.0 * row.fill / maps, row.aspect / maps])


## The walk from one room's doorway (socket) to the other's over bridge `bridge`, along the grid.
static func walk(map: BiomeMap, shapes: Dictionary, bridge: int) -> float:
	var a: Vector2 = socket_at(map, shapes, map.end_room(bridge, 0), map.end_socket(bridge, 0))
	var b: Vector2 = socket_at(map, shapes, map.end_room(bridge, 1), map.end_socket(bridge, 1))
	return absf(a.x - b.x) + absf(a.y - b.y)


static func socket_at(map: BiomeMap, shapes: Dictionary, room: int, socket: int) -> Vector2:
	var shape: PieceShape = (shapes[map.room_templates[room]] as PieceShape).mirrored(map.room_mirrors[room])
	return map.room_places[room] + shape.socket_at[socket]

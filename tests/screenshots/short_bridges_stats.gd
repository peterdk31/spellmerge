extends SceneTree
## PROTOTYPE (short-bridges mockup, 2026-12-08; not for merging): the crypt generator's success rate
## and the walk between doorways over many seeds, for main's walkways and the short-bridge variants.
##   godot --headless --path . --script res://tests/screenshots/short_bridges_stats.gd -- --seeds=200

const MAIN_GAP: float = 32.0
## [name, gap, walkways (empty: main's own, the 64s left out)]
const VARIANTS: Array = [
	["main", 32.0, []],
	["near64 (gap 0, 64 only)", 0.0, [&"crypt_bridge_64", &"crypt_bridge_v64"]],
	["near64+96 (gap 0, 64 and 96)", 0.0, [&"crypt_bridge_64", &"crypt_bridge_v64", &"crypt_bridge_96", &"crypt_bridge_v96"]],
	["short96 (gap 32, 96 only)", 32.0, [&"crypt_bridge_96", &"crypt_bridge_v96"]],
	["short96+128 (gap 32, 96 and 128)", 32.0, [&"crypt_bridge_96", &"crypt_bridge_v96", &"crypt_bridge", &"crypt_bridge_v128"]],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var seeds: int = 200
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			seeds = int(arg.trim_prefix("--seeds="))
	var registry: Node = root.get_node("Registry")
	var crypt := registry.call("get_resource", &"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.call("run_content")
	var shapes: Dictionary = registry.call("piece_shapes", &"crypt")
	var all_main: Array[StringName] = []
	for room: RoomBase in (crypt.biomes[0] as MapRules).biome_walkways(content, shapes):
		if room.id != &"crypt_bridge_64" and room.id != &"crypt_bridge_v64":
			all_main.append(room.id)
	for variant: Array in VARIANTS:
		BiomeGenerator.gap = variant[1]
		var ids: Array[StringName] = []
		ids.assign(variant[2] if not (variant[2] as Array).is_empty() else all_main)
		BiomeGenerator.walkway_ids = ids
		var made: int = 0
		var bad: int = 0
		var walks: float = 0.0
		var bridges: int = 0
		var longest: float = 0.0
		var loops: int = 0
		var started: int = Time.get_ticks_msec()
		var whys: Dictionary = {}
		for seed_value in seeds:
			var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value))
			if not map.is_made():
				var why: String = "; ".join(map.not_made)
				why = why.substr(why.find("the last try:"))
				whys[why] = int(whys.get(why, 0)) + 1
				continue
			made += 1
			var rules: MapRules = crypt.biomes[0]
			if not BiomeGenerator.rule_problems(map, rules, content, shapes).is_empty() or not map.problems(shapes).is_empty():
				bad += 1
			loops += map.bridges() - (map.rooms() - 1 - map.runes())
			for bridge in map.bridges():
				var d: float = walk(map, shapes, bridge)
				walks += d
				longest = maxf(longest, d)
				bridges += 1
		print("%-36s made %3d/%d (%.0f%%)  rule-broken %d  doorway walk avg %.0f px (%.2f s at 90/s), longest %.0f  extra joins/map %.2f  %.0f ms/seed" % [variant[0], made, seeds, 100.0 * made / seeds, bad, walks / maxf(1, bridges), walks / maxf(1, bridges) / 90.0, longest, float(loops) / maxf(1, made), float(Time.get_ticks_msec() - started) / seeds])
		for why: String in whys:
			print("    fail x%d: %s" % [whys[why], why.left(220)])
	quit(0)


## The walk from one room's doorway (socket) to the other's over bridge `bridge`: along the bridge's
## two legs (a corner's) or straight.
static func walk(map: BiomeMap, shapes: Dictionary, bridge: int) -> float:
	var a: Vector2 = socket_at(map, shapes, map.end_room(bridge, 0), map.end_socket(bridge, 0))
	var b: Vector2 = socket_at(map, shapes, map.end_room(bridge, 1), map.end_socket(bridge, 1))
	return absf(a.x - b.x) + absf(a.y - b.y)


static func socket_at(map: BiomeMap, shapes: Dictionary, room: int, socket: int) -> Vector2:
	var shape: PieceShape = (shapes[map.room_templates[room]] as PieceShape).mirrored(map.room_mirrors[room])
	return map.room_places[room] + shape.socket_at[socket]

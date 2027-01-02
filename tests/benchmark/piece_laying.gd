extends SceneTree
## What laying pieces around the players costs (open-world OW10a, docs/milestones/open-world.md, "Laid
## around the players"): for each crypt seed, how many of the biome's pieces the one distance rule
## lays (`PieceLaying.LAY_DISTANCE`) for a wizard standing in each room, the nodes and memory of the
## whole biome laid against the pieces laid near the start room, the time to lay the biome's grid
## again (the laying's one way, the restore's: `BiomeWorld.lay_pieces`) and to build and free one
## piece's layout; then, on the real game with its views (`--game`: a crypt run started from the stone,
## tests/support/replay_run.gd), the nodes, memory, bodies and asleep bodies with the rule's pieces laid
## and with every piece laid, and the time the game's own laying takes (`Flow._lay_pieces`). Run it
## under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --path . \
##         --script res://tests/benchmark/piece_laying.gd -- --seeds=0-9 [--game]

const ReplayRun := preload("res://tests/support/replay_run.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
## The tick of the game's run the measure is taken at.
const GAME_AT: int = 20

## The distances tried beside the rule's own (world units, each way): half of it, about what a view
## centred on its wizard shows at its farthest zoom.
const TRIED: Array[Vector2] = [Vector2(672.0, 392.0)]
## How many times the grid is laid again a seed, for the time.
const RELAYS: int = 5


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var span: PackedStringArray = _arg("seeds", "0-9").split("-")
	var registry: Node = root.get_node("Registry")
	var projectiles: Node = root.get_node("Projectiles")
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var distances: Array[Vector2] = TRIED.duplicate()
	distances.append(PieceLaying.LAY_DISTANCE)
	var pieces_all: Array[float] = []
	var laid_by: Array = []
	var laid_most: Array = []
	for d in distances.size():
		laid_by.append([] as Array[float])
		laid_most.append([] as Array[float])
	var nodes_all: Array[float] = []
	var nodes_start: Array[float] = []
	var memory_all: Array[float] = []
	var memory_start: Array[float] = []
	var grid_ms: Array[float] = []
	var piece_ms: Array[float] = []
	var free_ms: Array[float] = []
	var cells: Array[float] = []
	for seed_value in range(int(span[0]), int(span[span.size() - 1]) + 1):
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value), 1)
		var biome := BiomeWorld.new()
		biome.registry = registry
		biome.projectiles = projectiles
		var pieces: int = map.rooms() + map.bridges()
		pieces_all.append(pieces)
		# The whole biome laid, as before OW10a.
		var before: int = OS.get_static_memory_usage()
		var into := Node2D.new()
		root.add_child(into)
		biome.lay(into, map)
		memory_all.append(float(OS.get_static_memory_usage() - before) / 1048576.0)
		nodes_all.append(_nodes(into))
		var bounds: Rect2 = projectiles.bounds()
		cells.append(float(ceili(bounds.size.x / RoomGrid.WALL_CELL) * ceili(bounds.size.y / RoomGrid.WALL_CELL)))
		var laying := PieceLaying.new()
		laying.begin(biome.piece_rects(), biome.bridge_ends(), map.rooms())
		for d in distances.size():
			var total: float = 0.0
			var most: float = 0.0
			for room in map.rooms():
				var near: int = laying.reach_count(PackedVector2Array([biome.room_rect(room).get_center()]), distances[d])
				total += near
				most = maxf(most, near)
			laid_by[d].append(total / map.rooms())
			laid_most[d].append(most)
		var start_middle: Vector2 = biome.room_rect(0).get_center()
		biome.clear()
		into.free()
		# Only what the rule lays round the start room's middle (laid whole, then the rest freed, as
		# Flow lays a biome).
		before = OS.get_static_memory_usage()
		into = Node2D.new()
		root.add_child(into)
		laying.want_near(PackedVector2Array([start_middle]))
		biome.lay(into, map)
		biome.lay_pieces(laying.laid_set())
		memory_start.append(float(OS.get_static_memory_usage() - before) / 1048576.0)
		nodes_start.append(_nodes(into))
		# The grid laid again (the laying's own way), and one piece's layout built and freed.
		var laid: PackedByteArray = biome.laid_set()
		var at: int = Time.get_ticks_usec()
		for n in RELAYS:
			biome.relay_grid()
		grid_ms.append(float(Time.get_ticks_usec() - at) / 1000.0 / RELAYS)
		var far: int = laid.find(0)
		if far >= 0:
			var more: PackedByteArray = laid.duplicate()
			more[far] = 1
			at = Time.get_ticks_usec()
			biome.lay_pieces(more)
			piece_ms.append(float(Time.get_ticks_usec() - at) / 1000.0)
			at = Time.get_ticks_usec()
			biome.lay_pieces(laid)
			free_ms.append(float(Time.get_ticks_usec() - at) / 1000.0)
		biome.clear()
		into.free()
		print("seed %d: %d pieces; laid near a room (mean) %s; nodes all %d, near the start %d; memory all %.1f MB, near the start %.1f MB; grid %d cells laid again in %.1f ms" % [seed_value, pieces, ", ".join(range(distances.size()).map(func(d: int) -> String: return "%.0f u: %.1f (most %d)" % [distances[d].x, laid_by[d][-1], laid_most[d][-1]])), nodes_all[-1], nodes_start[-1], memory_all[-1], memory_start[-1], cells[-1], grid_ms[-1]])
	var lines := PackedStringArray()
	for d in distances.size():
		lines.append("%.0f u: %s (most %s)" % [distances[d].x, _stats(laid_by[d]), _stats(laid_most[d])])
	if OS.get_cmdline_user_args().has("--game"):
		await _game(int(span[0]), int(span[span.size() - 1]))
	print("PIECE LAYING: pieces %s; laid near a room %s; nodes whole biome %s, near the start %s; memory whole biome %s MB, near the start %s MB; grid cells %s, laid again %s ms; a piece laid (its layout and the grid) %s ms, freed %s ms" % [_stats(pieces_all), "; ".join(lines), _stats(nodes_all), _stats(nodes_start), _stats(memory_all), _stats(memory_start), _stats(cells), _stats(grid_ms), _stats(piece_ms), _stats(free_ms)])
	quit()


static func _nodes(node: Node) -> int:
	var count: int = 1
	for child in node.get_children():
		count += _nodes(child)
	return count


## The real game's crypt runs of seeds `from` to `to`: at GAME_AT, the scene tree's nodes, the static
## memory, the bodies open and asleep, with the rule's pieces laid and with every piece laid.
func _game(from: int, to: int) -> void:
	var rows: Array[Array] = []
	for seed_value in range(from, to + 1):
		var run := ReplayRun.new(self)
		run.ticks = GAME_AT + 2
		run.run_seed = seed_value
		run.run_id = RunKinds.WORLD
		var row: Array = []
		run.at_tick = func(at: int, _events: EventBus) -> void:
			if at != GAME_AT:
				return
			var flow: Node = root.get_node("Flow")
			var laying: PieceLaying = flow.get(&"laying")
			var biome: BiomeWorld = flow.get(&"biome")
			var actors: Node = root.get_node("Actors")
			var counts: PackedInt32Array = laying.out_ticks.duplicate()
			row.append_array([biome.places(), biome.laid_set().count(1), _nodes(root), OS.get_static_memory_usage(), int(actors.call(&"open_count")), _asleep(actors)])
			laying.out_ticks.fill(0)
			var began: int = Time.get_ticks_usec()
			flow.call(&"_lay_pieces")
			var all_ms: float = float(Time.get_ticks_usec() - began) / 1000.0
			row.append_array([_nodes(root), OS.get_static_memory_usage(), all_ms])
			laying.out_ticks = counts.duplicate()
			began = Time.get_ticks_usec()
			flow.call(&"_lay_pieces")
			row.append(float(Time.get_ticks_usec() - began) / 1000.0)
			# One room not laid, laid alone (a crossing's laying) and freed again.
			var one: int = biome.laid_set().find(0)
			if one >= 0 and one < biome.map.rooms():
				laying.out_ticks[one] = 0
				began = Time.get_ticks_usec()
				flow.call(&"_lay_pieces")
				row.append(float(Time.get_ticks_usec() - began) / 1000.0)
				laying.out_ticks = counts.duplicate()
				began = Time.get_ticks_usec()
				flow.call(&"_lay_pieces")
				row.append(float(Time.get_ticks_usec() - began) / 1000.0)
			else:
				row.append_array([0.0, 0.0])
		await run.fresh()
		await run.record(&"play_requested", 0, 1, Desync.new())
		if row.size() == 12:
			rows.append(row)
			print("game seed %d: %d pieces, %d laid; nodes %d (every piece laid: %d); memory %.1f MB (every piece laid: %.1f MB); bodies %d, asleep %d; the rest laid in %.1f ms, freed again in %.1f ms; one room laid in %.1f ms, freed in %.1f ms" % [seed_value, row[0], row[1], row[2], row[6], float(row[3]) / 1048576.0, float(row[7]) / 1048576.0, row[4], row[5], row[8], row[9], row[10], row[11]])
	var laid: Array[float] = []
	var nodes: Array[float] = []
	var nodes_all: Array[float] = []
	var memory: Array[float] = []
	var memory_all: Array[float] = []
	var bodies: Array[float] = []
	var asleep: Array[float] = []
	var lay_ms: Array[float] = []
	var free_ms: Array[float] = []
	var one_ms: Array[float] = []
	var one_free_ms: Array[float] = []
	for row: Array in rows:
		laid.append(float(row[1]) / float(row[0]))
		nodes.append(row[2])
		nodes_all.append(row[6])
		memory.append(float(row[3]) / 1048576.0)
		memory_all.append(float(row[7]) / 1048576.0)
		bodies.append(row[4])
		asleep.append(row[5])
		lay_ms.append(row[8])
		free_ms.append(row[9])
		one_ms.append(row[10])
		one_free_ms.append(row[11])
	print("PIECE LAYING GAME: share laid %s; nodes %s, every piece laid %s; memory %s MB, every piece laid %s MB; bodies %s, asleep %s (of %d ids); the rest laid %s ms, freed %s ms; one room laid %s ms, freed %s ms" % [_stats(laid), _stats(nodes), _stats(nodes_all), _stats(memory), _stats(memory_all), _stats(bodies), _stats(asleep), ActorsScript.ACTORS, _stats(lay_ms), _stats(free_ms), _stats(one_ms), _stats(one_free_ms)])


## How many open bodies are asleep (`Actors.asleep`).
static func _asleep(actors: Node) -> int:
	var ids := PackedInt32Array()
	var count: int = int(actors.call(&"open_ids", ids))
	var asleep: int = 0
	var flags: PackedByteArray = actors.get(&"asleep") if actors.get(&"asleep") is PackedByteArray else PackedByteArray()
	for n in count:
		if ids[n] < flags.size() and flags[ids[n]] != 0:
			asleep += 1
	return asleep


## "mean (min to max)" of `values`.
static func _stats(values: Array[float]) -> String:
	if values.is_empty():
		return "-"
	var total: float = 0.0
	for value: float in values:
		total += value
	return "%.1f (%.1f to %.1f)" % [total / values.size(), values.min(), values.max()]


func _arg(named: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % named):
			return arg.get_slice("=", 1)
	return fallback

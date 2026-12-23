extends SceneTree
## A chamber run's start beside a world run's (docs/milestones/chamber-runs.md, CH1a's measure: does a
## world with its rooms spaced far apart cost too much?): for each seed and each run, on the real game
## (tests/support/replay_run.gd, one scripted player), the map's making, the longest of the run's first
## ticks (the map made, every room told, the world laid), the ticks after it (the median and the worst:
## a standing game's cost), the memory held past the hub's, the state's bytes (what a snapshot holds),
## the world's size and the room grid's cells. `--biomes=N`: a world run of N biomes. Run it under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --path . \
##         --script res://tests/benchmark/chamber_start.gd -- --seeds=0-4 [--runs=chambers,crypt] [--biomes=3]

const ReplayRun := preload("res://tests/support/replay_run.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")

## Ticks played, the first of them the start is looked for in, and when the state is measured.
const TICKS: int = 90
const START_TICKS: int = 12
const STATE_AT: int = 40

var _tick_usec: PackedInt64Array = PackedInt64Array()
var _last: int = 0


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var span: PackedStringArray = _arg("seeds", "0-4").split("-")
	for run_id: String in _arg("runs", "chambers,crypt").split(","):
		await _measure(StringName(run_id), int(span[0]), int(span[span.size() - 1]))
	quit()


func _measure(run_id: StringName, from: int, to: int) -> void:
	var registry: Node = root.get_node("Registry")
	var definition := registry.get_resource(&"runs", run_id) as RunDefinition
	var biomes: int = int(_arg("biomes", "0"))
	if biomes > 0 and not definition.is_chambers():
		# The registry's own definition, for this process alone: the run started makes its world of as many.
		definition.world.biomes_held = biomes
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(definition)
	var rows: Dictionary = {"rooms": [], "made ms": [], "start ms": [], "tick ms": [], "worst tick ms": [], "memory MB": [], "state KB": [], "area Mpx2": [], "grid cells k": []}
	for seed_value in range(from, to + 1):
		var made_at: int = Time.get_ticks_usec()
		var map: BiomeMap = ChamberGenerator.generate(definition, content, shapes, Sim.seeded(seed_value), 1) if definition.is_chambers() else WorldGenerator.generate(definition, content, shapes, Sim.seeded(seed_value), 1).combined()
		(rows["made ms"] as Array).append(float(Time.get_ticks_usec() - made_at) / 1000.0)
		(rows["rooms"] as Array).append(float(map.rooms()))
		var run := ReplayRun.new(self)
		run.ticks = TICKS
		run.snapshot_at = STATE_AT
		run.run_seed = seed_value
		run.at_tick = _on_tick
		await run.fresh()
		var before: int = OS.get_static_memory_usage()
		_tick_usec.clear()
		var state: Array[int] = [0]
		run.at_fresh = func() -> void:
			root.get_node("Flow").set(&"run_id_to_play", run_id)
			_last = Time.get_ticks_usec()
		run.at_snapshot = func() -> void: state[0] = BiomeMaps.state_bytes(run.areas())
		await run.record(&"play_requested", 0, 1, Desync.new())
		var first: Array = Array(_tick_usec.slice(0, START_TICKS))
		var later: Array = Array(_tick_usec.slice(STATE_AT + 5))
		later.sort()
		(rows["start ms"] as Array).append(float(first.max()) / 1000.0)
		(rows["tick ms"] as Array).append(float(later[later.size() / 2]) / 1000.0)
		(rows["worst tick ms"] as Array).append(float(later[-1]) / 1000.0)
		(rows["memory MB"] as Array).append(float(OS.get_static_memory_usage() - before) / 1048576.0)
		(rows["state KB"] as Array).append(float(state[0]) / 1024.0)
		var bounds: Rect2 = root.get_node("Projectiles").call(&"bounds")
		(rows["area Mpx2"] as Array).append(bounds.get_area() / 1000000.0)
		(rows["grid cells k"] as Array).append(bounds.get_area() / RoomGrid.WALL_CELL / RoomGrid.WALL_CELL / 1000.0)
	var parts := PackedStringArray()
	for named: String in rows:
		parts.append("%s %s" % [named, _stats(rows[named])])
	print("CHAMBER START %s, seeds %d to %d: %s" % [run_id, from, to, "; ".join(parts)])


func _on_tick(_at: int, _events: EventBus) -> void:
	var now: int = Time.get_ticks_usec()
	_tick_usec.append(now - _last)
	_last = now


## "mean (least to most)" of `values`.
static func _stats(values: Array) -> String:
	var total: float = 0.0
	for value: float in values:
		total += value
	return "%.1f (%.1f to %.1f)" % [total / values.size(), values.min(), values.max()]


func _arg(named: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % named):
			return arg.get_slice("=", 1)
	return fallback

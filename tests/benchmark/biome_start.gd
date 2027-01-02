extends SceneTree
## A run's start on the real game with a big biome (open-world OW2, docs/milestones/open-world.md,
## "Bigger biomes"): for each seed, a run of the crypt started by `play_requested` on a fresh game
## (tests/support/replay_run.gd, one scripted player), its ticks timed by the wall clock: the
## longest of the first ticks is the run's start (the world made, `WorldGenerator.generate` with its
## ATTEMPTS, every room filled and told, the world laid). Also the map's making alone, the memory the
## run holds past the hub's, and the game's state a few ticks in (what a snapshot holds: each state
## member's bytes, tests/support/biome_maps.gd `state_bytes`).
## `--rooms=old` plays the crypt as it was before OW2 (14 to 18 rooms, 4 fights on the way, nothing
## off the way, the old styles' way shares), for comparison. `--biomes=N` makes the run's world of N
## biomes (open-world OW11: `WorldRules.biomes_held`; the map made is the world's, every biome's map
## and their joins, `WorldGenerator.generate`; the run plays the whole world, OW11b). Run it under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --path . \
##         --script res://tests/benchmark/biome_start.gd -- --rooms=new --seeds=0-9

const ReplayRun := preload("res://tests/support/replay_run.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")

## Ticks played, the snapshot taken after, and the first ticks the start is looked for in.
const TICKS: int = 24
const SNAPSHOT_AT: int = 20
const START_TICKS: int = 12
## The crypt's styles' way shares and branch chains before OW2 (by style id).
const OLD_STYLES: Dictionary = {&"long": [0.75, 0.2], &"branching": [0.4, 0.6], &"loop": [0.45, 0.5], &"hub": [0.35, 0.05]}

var _tick_usec: PackedInt64Array = PackedInt64Array()
var _last: int = 0


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var old: bool = _arg("rooms", "new") == "old"
	var span: PackedStringArray = _arg("seeds", "0-9").split("-")
	var registry: Node = root.get_node("Registry")
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	if old:
		_make_old(crypt.biomes[0])
	var biomes: int = int(_arg("biomes", "0"))
	if biomes > 0 and crypt.world != null:
		# The registry's own definition: the run started below makes its world of as many.
		crypt.world.biomes_held = biomes
	var rules: MapRules = crypt.biomes[0]
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var starts: Array[float] = []
	var makes: Array[float] = []
	var lays: Array[float] = []
	var memory: Array[float] = []
	var snapshots: Array[float] = []
	var rooms: Array[float] = []
	for seed_value in range(int(span[0]), int(span[span.size() - 1]) + 1):
		var made_at: int = Time.get_ticks_usec()
		var world: WorldMap = WorldGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value), 1)
		var map: BiomeMap = world.start_biome()
		makes.append(float(Time.get_ticks_usec() - made_at) / 1000.0)
		rooms.append(map.rooms() - 1)
		var run := ReplayRun.new(self)
		run.ticks = TICKS
		run.snapshot_at = SNAPSHOT_AT
		run.run_seed = seed_value
		run.run_id = RunKinds.WORLD
		run.at_tick = _on_tick
		await run.fresh()
		# The world laid alone from the map, on the real projectile manager (Flow lays it so).
		var into := Node2D.new()
		root.add_child(into)
		var biome := BiomeWorld.new()
		biome.registry = root.get_node("Registry")
		biome.projectiles = root.get_node("Projectiles")
		var laid_at: int = Time.get_ticks_usec()
		var laid_problems: PackedStringArray = biome.lay(into, map)
		lays.append(float(Time.get_ticks_usec() - laid_at) / 1000.0)
		if not laid_problems.is_empty():
			print("  not laid: %s" % [laid_problems])
		biome.clear()
		into.free()
		var before: int = OS.get_static_memory_usage()
		_tick_usec.clear()
		var state: Array[int] = [0]
		run.at_fresh = func() -> void: _last = Time.get_ticks_usec()
		run.at_snapshot = func() -> void: state[0] = BiomeMaps.state_bytes(run.areas())
		await run.record(&"play_requested", 0, 1, Desync.new())
		if OS.get_cmdline_user_args().has("--ticks"):
			print("  ticks (ms): %s" % [Array(_tick_usec).map(func(u: int) -> int: return u / 1000)])
		var longest: int = 0
		for at in mini(START_TICKS, _tick_usec.size()):
			longest = maxi(longest, _tick_usec[at])
		starts.append(float(longest) / 1000.0)
		memory.append(float(OS.get_static_memory_usage() - before) / 1048576.0)
		snapshots.append(float(state[0]) / 1024.0)
		print("seed %d: %d rooms, made in %.0f ms, laid in %.0f ms, the run's start %.0f ms, %.1f MB held, state %.0f KB" % [seed_value, rooms[-1], makes[-1], lays[-1], starts[-1], memory[-1], snapshots[-1]])
	print("BIOME START %s, %d biomes (%d to %d rooms): rooms %s; map made %s ms; world laid %s ms; run's start (longest tick) %s ms; memory held %s MB; state (snapshot) %s KB" % ["old" if old else "new", crypt.world_biomes(), rules.rooms_min, rules.rooms_max, _stats(rooms), _stats(makes), _stats(lays), _stats(starts), _stats(memory), _stats(snapshots)])
	quit()


func _on_tick(_at: int, _events: EventBus) -> void:
	var now: int = Time.get_ticks_usec()
	_tick_usec.append(now - _last)
	_last = now


## The crypt's rules as they were before OW2.
static func _make_old(rules: MapRules) -> void:
	rules.rooms_min = 14
	rules.rooms_max = 18
	rules.fights_on_way = 4
	rules.off_way_loot = 1.0
	for rule: KindRule in rules.kinds:
		rule.off_way = false
		if rule.kind == &"fight":
			rule.least = 4
	for style: MapStyle in rules.styles:
		var was: Array = OLD_STYLES.get(style.id, [style.way_share, style.branch_chain])
		style.way_share = was[0]
		style.branch_chain = was[1]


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

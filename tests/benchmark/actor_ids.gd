extends SceneTree
## The actor ids a world run holds, and what its snapshot costs (docs/milestones/prop-ids.md: far props
## without an id): for each number of biomes held and each seed, a world of the crypt's biomes begun
## (tests/support/world_walk.gd: no fights) and walked by seat 0's wizard from its start room to the
## first biome's boss and across the main join. Says the ids open and in play at the start, the most
## open over the walk, a snapshot's size and time at the start, the mean tick, the longest tick close's
## layings (the frame a room is laid) and how many took over LAYING_MS.
## Run it under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --path . \
##         --script res://tests/benchmark/actor_ids.gd -- --seeds=0-3 --biomes=2-3
##
## `--players=N` starts the world for that many; `--walk=0` leaves the walk out (the start's numbers alone).

const WorldWalk := preload("res://tests/support/world_walk.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
## Ticks after the start before the first numbers are read (the start's pieces laid).
const SETTLE: int = 60
const LAYING_MS: float = 2.0


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var seeds: PackedStringArray = _arg("seeds", "0-3").split("-")
	var held: PackedStringArray = _arg("biomes", "2-3").split("-")
	for seat in int(_arg("players", "1")):
		root.get_node("PlayerInput").call(&"add_virtual_device", seat)
	var walks: bool = _arg("walk", "1") != "0"
	var actors := root.get_node("Actors") as ActorsScript
	var tick: Node = root.get_node("Tick")
	for biomes in range(int(held[0]), int(held[held.size() - 1]) + 1):
		for seed_value in range(int(seeds[0]), int(seeds[seeds.size() - 1]) + 1):
			var walk := WorldWalk.new(root)
			var began: int = Time.get_ticks_usec()
			if not walk.start(seed_value, biomes):
				print("%d biomes, seed %d: no world" % [biomes, seed_value])
				continue
			var start_ms: float = float(Time.get_ticks_usec() - began) / 1000.0
			var ids := PackedInt32Array()
			var open: int = actors.open_count()
			var in_play: int = actors.open_ids(ids)
			for at in SETTLE:
				tick.call(&"run", WorldWalk.DT)
			var areas: Dictionary = tick.call(&"state_areas")
			var memory: int = OS.get_static_memory_usage()
			began = Time.get_ticks_usec()
			var snapshot := Snapshot.take(areas, root)
			var snapshot_ms: float = float(Time.get_ticks_usec() - began) / 1000.0
			var snapshot_mb: float = float(OS.get_static_memory_usage() - memory) / 1048576.0
			var problems: int = snapshot.problems.size()
			snapshot = null
			var most: int = open
			var most_play: int = in_play
			tick.call(&"profile_steps", Time.get_ticks_usec)
			var lay_at: int = (tick.call(&"step_names") as PackedStringArray).find("close.layings")
			var profile: Variant = tick.get(&"step_profile")
			var layings := PackedFloat32Array()
			began = Time.get_ticks_usec()
			for at in walk.places.size() if walks else 0:
				var before: int = profile[lay_at]
				walk.play(at)
				layings.append(float(profile[lay_at] - before) / 1000.0)
				most = maxi(most, actors.open_count())
				most_play = maxi(most_play, actors.open_ids(ids))
			var walk_ms: float = float(Time.get_ticks_usec() - began) / 1000.0
			var over: int = 0
			var longest: float = 0.0
			var sum: float = 0.0
			for ms: float in layings:
				longest = maxf(longest, ms)
				sum += ms
				over += 1 if ms > LAYING_MS else 0
			print("%d biomes, seed %d: ids open %d (%d in play) at the start, %d (%d) at the most of %d; start %.0f ms; snapshot %.1f MB in %.0f ms (%d problems); a tick %.2f ms over %d; layings %.0f ms in all, longest %.1f ms, %d over %.0f ms; hash %d" % [
				biomes, seed_value, open, in_play, most, most_play, ActorsScript.ACTORS, start_ms, snapshot_mb, snapshot_ms, problems, walk_ms / maxf(walk.places.size(), 1.0), walk.places.size(), sum, longest, over, LAYING_MS, walk.state_hash()])
			await process_frame
	quit()


## The value of the argument `--name=`, else `otherwise`.
static func _arg(name: String, otherwise: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % name):
			return arg.trim_prefix("--%s=" % name)
	return otherwise

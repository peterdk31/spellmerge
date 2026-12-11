extends SceneTree
## A crossing into a new biome on the real game (open-world OW11b, docs/milestones/open-world.md, "No
## hitch"): for each seed, a world of two crypt biomes played whole (tests/support/world_walk.gd: no
## fights, seat 0's wizard walked from the start room to the start biome's boss and across the main
## join into the second biome's rest room), each frame timed by the wall clock (the tick, the laying
## at its boundary and the views' frame). Says the frames over the budget (1/60 s) and the longest,
## over the whole walk and over the crossing (from the start biome's last room to a few frames past
## the rest room), and how many frames each piece's laying took. Run it under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --path . \
##         --script res://tests/benchmark/world_crossing.gd -- --seeds=0-4

const WorldWalk := preload("res://tests/support/world_walk.gd")
const BUDGET_MS: float = 1000.0 / 60.0
## Frames past the rest room the crossing is counted to.
const AFTER: int = 30


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var span: PackedStringArray = _arg("seeds", "0-4").split("-")
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var flow: Node = root.get_node("Flow")
	var all_over: int = 0
	var crossing_over: int = 0
	var longest: float = 0.0
	var crossing_longest: float = 0.0
	for seed_value in range(int(span[0]), int(span[span.size() - 1]) + 1):
		var walk := WorldWalk.new(root)
		if not walk.start(seed_value):
			print("seed %d: no world" % seed_value)
			continue
		var rest: int = walk.map.first_room(1)
		var join: int = walk.main_join()
		var join_rect: Rect2 = (flow.get(&"biome") as BiomeWorld).bridge_rect(join).grow(PieceLaying.LAY_DISTANCE)
		var frames := PackedFloat32Array()
		var crossing := PackedFloat32Array()
		var counting: int = -1
		for at in walk.places.size() + AFTER:
			var started: int = Time.get_ticks_usec()
			walk.play(at)
			await process_frame
			var ms: float = float(Time.get_ticks_usec() - started) / 1000.0
			frames.append(ms)
			var place: Vector2 = walk.places[mini(at, walk.places.size() - 1)]
			if counting < 0 and join_rect.has_point(place):
				counting = 0
			if counting >= 0 and counting < 100000:
				crossing.append(ms)
				var wizard := flow.call(&"get_wizard", 0) as Actor
				if wizard != null and wizard.room == rest:
					counting += 1
				if counting > AFTER:
					counting = 100000
		var over: int = 0
		for ms in frames:
			if ms > BUDGET_MS:
				over += 1
			longest = maxf(longest, ms)
		var cross_over: int = 0
		var cross_most: float = 0.0
		for ms in crossing:
			if ms > BUDGET_MS:
				cross_over += 1
			cross_most = maxf(cross_most, ms)
		crossing_longest = maxf(crossing_longest, cross_most)
		all_over += over
		crossing_over += cross_over
		var sorted: PackedFloat32Array = frames.duplicate()
		sorted.sort()
		print("seed %d: %d frames, median %.2f ms, %d over budget (longest %.1f ms); the crossing %d frames, %d over budget (longest %.1f ms)" % [seed_value, frames.size(), sorted[sorted.size() / 2], over, sorted[sorted.size() - 1], crossing.size(), cross_over, cross_most])
		flow.call(&"stop_run")
	print("ALL: %d frames over budget, longest %.1f ms; the crossings: %d over budget, longest %.1f ms" % [all_over, longest, crossing_over, crossing_longest])
	quit()


func _arg(named: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % named):
			return arg.get_slice("=", 1)
	return fallback

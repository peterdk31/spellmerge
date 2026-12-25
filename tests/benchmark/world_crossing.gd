extends SceneTree
## A crossing into a new biome on the real game (open-world OW11b, docs/milestones/open-world.md, "No
## hitch"): for each seed, a world of two crypt biomes played whole (tests/support/world_walk.gd: no
## fights, seat 0's wizard walked from the start room to the start biome's boss and across the main
## join into the second biome's rest room), each frame timed by the wall clock (the tick, the laying
## at its boundary and the views' frame). Says the frames over the budget (1/60 s) and the longest,
## over the whole walk and over the crossing (from the start biome's last room to a few frames past
## the rest room), and how many frames each piece's laying took. For the crossing's longest frame it says
## where the time went (open-world OW10c): the ticks' closes (the Tick's `close.rest`) and their
## layings (`TreeLater.lay`, the Tick's `close.layings`), and Feel's parts (`Feel.PROFILE_PARTS`), and the longest close of the
## crossing; and the memory at each walk's end and at its most (the engine's static count: the kept
## ground drawings among it, gameplay/feel/ground/ground_drawings.gd). The longest frame's parts also
## name every other step of the ticks over 1 ms (`ticks <step>`), the ticks' opens, and what is left of
## the frame (`rest`: the views' other work, the engine's frame, the walk itself).
## A world whose start room lies within the crossing's reach (seeds 3 and 4) counts its first SETTLE
## frames, the run's start being laid, apart (`the run's first frames`), never as the crossing's.
## Run it under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --path . \
##         --script res://tests/benchmark/world_crossing.gd -- --seeds=0-4
##
## `--pace=1.5` walks that many pixels a tick (a wizard's own walk; 16, ten times it, unless given).
##
## `--each-over` also names every frame over the budget past the run's first SETTLE frames, crossing or
## not, with its parts as the crossing's longest is named (`over:` lines), so the walk's dips are told
## apart; and the over-budget count past those first frames (`past the first frames`). Past those
## frames it also says a frame's longest layings (the ticks' `close.layings`: a biome's pieces laid and
## freed) and how many frames' layings took more than LAYING_MS.

const WorldWalk := preload("res://tests/support/world_walk.gd")
const BUDGET_MS: float = 1000.0 / 60.0
## Frames past the rest room the crossing is counted to.
const AFTER: int = 30
## The run's first frames, never counted as the crossing (the start's laying, spread over its first
## second: open-world OW10c).
const SETTLE: int = 60
## A frame's layings over this many ms are counted (the laying's budget on the desktop: open-world
## OW10c, a piece laid over several ticks).
const LAYING_MS: float = 2.0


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
	var tick: Node = root.get_node("Tick")
	var feel: Node = root.get_node("Feel")
	var feel_parts: PackedStringArray = feel.get(&"PROFILE_PARTS")
	var all_layings_most: float = 0.0
	var all_layings_over: int = 0
	var all_whole: int = 0
	var each_over: bool = (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--each-over")
	for seed_value in range(int(span[0]), int(span[span.size() - 1]) + 1):
		var walk := WorldWalk.new(root)
		if not walk.start(seed_value, 2, float(_arg("pace", str(WorldWalk.STEP)))):
			print("seed %d: no world" % seed_value)
			continue
		# The ground art's waits on the game's thread (the near-only ground art: none mid-walk).
		var registry: Node = root.get_node("Registry")
		var waits_were: int = int(registry.get(&"art_waited"))
		var waits_settled: int = -1
		var rest: int = walk.map.first_room(1)
		var join: int = walk.main_join()
		var join_rect: Rect2 = (flow.get(&"biome") as BiomeWorld).bridge_rect(join).grow_individual(PieceLaying.LAY_DISTANCE.x, PieceLaying.LAY_DISTANCE.y, PieceLaying.LAY_DISTANCE.x, PieceLaying.LAY_DISTANCE.y)
		var frames := PackedFloat32Array()
		var crossing := PackedFloat32Array()
		var counting: int = -1
		# Each frame's ticks' closes (the laying among them) and Feel's parts, by the profiles' clocks.
		tick.call(&"profile_steps", Time.get_ticks_usec)
		feel.call(&"profile_parts", Time.get_ticks_usec)
		var step_names: PackedStringArray = tick.call(&"step_names")
		var close_at: int = step_names.find("close.rest")
		var lay_at: int = step_names.find("close.layings")
		var open_was: int = int(tick.get(&"open_usec"))
		var first_most: float = 0.0
		var tick_was: PackedInt64Array = (tick.get(&"step_profile") as PackedInt64Array).duplicate()
		var feel_was: PackedInt64Array = (feel.get(&"step_profile") as PackedInt64Array).duplicate()
		var worst: String = ""
		var worst_ms: float = 0.0
		var close_most: float = 0.0
		var past_first: int = 0
		# The ticks' layings past the first frames (`close.layings`): a frame's longest, and how many
		# frames' layings took more than LAYING_MS.
		var layings_most: float = 0.0
		var layings_over: int = 0
		# The pieces laid whole at once past the first frames (`PieceLaying.laid_whole`: a fast move
		# reached them before their stages were done).
		var laying: PieceLaying = flow.get(&"laying")
		var whole_was: int = laying.laid_whole
		for at in walk.places.size() + AFTER:
			var started: int = Time.get_ticks_usec()
			walk.play(at)
			await process_frame
			var ms: float = float(Time.get_ticks_usec() - started) / 1000.0
			frames.append(ms)
			var tick_now: PackedInt64Array = tick.get(&"step_profile")
			var feel_now: PackedInt64Array = feel.get(&"step_profile")
			var close_ms: float = float(tick_now[close_at] - tick_was[close_at]) / 1000.0 if close_at >= 0 and tick_was.size() == tick_now.size() else 0.0
			var lay_ms: float = float(tick_now[lay_at] - tick_was[lay_at]) / 1000.0 if lay_at >= 0 and tick_was.size() == tick_now.size() else 0.0
			var parts := PackedStringArray(["closes %.1f" % close_ms, "layings %.1f" % lay_ms])
			var accounted: float = close_ms + lay_ms
			for step in mini(tick_now.size(), tick_was.size()):
				var step_ms: float = float(tick_now[step] - tick_was[step]) / 1000.0
				if step != close_at and step != lay_at:
					accounted += step_ms
					if step_ms >= 1.0:
						parts.append("ticks %s %.1f" % [step_names[step] if step < step_names.size() else str(step), step_ms])
			var open_now: int = int(tick.get(&"open_usec"))
			var open_ms: float = float(open_now - open_was) / 1000.0
			open_was = open_now
			accounted += open_ms
			if open_ms >= 1.0:
				parts.append("opens %.1f" % open_ms)
			for part in mini(feel_now.size(), feel_was.size()):
				var part_ms: float = float(feel_now[part] - feel_was[part]) / 1000.0
				accounted += part_ms
				if part_ms >= 1.0:
					parts.append("%s %.1f" % [feel_parts[part], part_ms])
			parts.append("rest %.1f" % maxf(ms - accounted, 0.0))
			tick_was = tick_now.duplicate()
			feel_was = feel_now.duplicate()
			var place: Vector2 = walk.places[mini(at, walk.places.size() - 1)]
			if counting < 0 and join_rect.has_point(place):
				counting = 0
			if at == SETTLE - 1:
				waits_settled = int(registry.get(&"art_waited"))
				whole_was = laying.laid_whole
			if at >= SETTLE:
				layings_most = maxf(layings_most, lay_ms)
				if lay_ms > LAYING_MS:
					layings_over += 1
			if at >= SETTLE and ms > BUDGET_MS:
				past_first += 1
				if each_over:
					print("seed %d: over: frame %d %.1f ms%s: %s" % [seed_value, at, ms, " (crossing)" if counting >= 0 and counting < 100000 else "", ", ".join(parts)])
			if at < SETTLE:
				first_most = maxf(first_most, ms)
			elif counting >= 0 and counting < 100000:
				crossing.append(ms)
				close_most = maxf(close_most, close_ms)
				if ms > worst_ms:
					worst_ms = ms
					worst = "frame %d: %s" % [at, ", ".join(parts)]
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
		print("seed %d: the crossing's longest frame %.1f ms: %s; its longest close %.1f ms" % [seed_value, worst_ms, worst, close_most])
		print("seed %d: the run's first %d frames, longest %.1f ms (not the crossing's); past the first frames %d over budget" % [seed_value, SETTLE, first_most, past_first])
		print("seed %d: past the first frames the layings: a frame's longest %.2f ms, %d frames over %.0f ms; %d pieces laid whole at once" % [seed_value, layings_most, layings_over, LAYING_MS, laying.laid_whole - whole_was])
		all_whole += laying.laid_whole - whole_was
		all_layings_most = maxf(all_layings_most, layings_most)
		all_layings_over += layings_over
		print("seed %d: memory at the walk's end %.0f MB (static, the engine's own count)" % [seed_value, float(OS.get_static_memory_usage()) / 1048576.0])
		var waits_now: int = int(registry.get(&"art_waited"))
		var waits_first: int = (waits_settled if waits_settled >= 0 else waits_now) - waits_were
		print("seed %d: ground art waited for on the game's thread %d times in the run's first %d frames (its start laid in view), %d past them (the near-only ground art: 0 mid-walk)" % [seed_value, waits_first, SETTLE, waits_now - waits_were - waits_first])
		flow.call(&"stop_run")
	print("ALL: %d frames over budget, longest %.1f ms; the crossings: %d over budget, longest %.1f ms" % [all_over, longest, crossing_over, crossing_longest])
	print("ALL: the layings past the first frames: a frame's longest %.2f ms, %d frames over %.0f ms; %d pieces laid whole at once" % [all_layings_most, all_layings_over, LAYING_MS, all_whole])
	print("ALL: memory at its most %.0f MB (static)" % (float(OS.get_static_memory_peak_usage()) / 1048576.0))
	quit()


func _arg(named: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % named):
			return arg.get_slice("=", 1)
	return fallback

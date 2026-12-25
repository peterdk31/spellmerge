extends SceneTree
## Times the hand-over to the tick's own thread (perf plan T4-11c, docs/milestones/perf-t4-11.md;
## core/sim/tick_thread.gd): a Tick of the benchmark's own with three areas whose steps do nothing,
## run plain and in its waited mode (`Tick.waited`: the steps handed to the thread, the main thread
## waiting), in turns. The difference a tick is what the hand-over itself costs: two semaphore
## posts, two waits, the thread woken and parked. Prints `BENCH:` lines with the median and mean of
## a tick each way, in microseconds.
##
## godot --headless --path . --script res://tests/benchmark/tick_thread_cost.gd [-- --ticks=N]

const TickScript := preload("res://core/sim/tick.gd")

const WARMUP: int = 200
const TICKS: int = 20000
## Ticks a turn: the two ways alternate, so the machine's drift falls on both.
const TURN: int = 500


func _initialize() -> void:
	await process_frame
	var ticks: int = TICKS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ticks="):
			ticks = arg.trim_prefix("--ticks=").to_int()
	if not TickThread.available():
		print("BENCH: tick thread cost: this build has no threads")
		quit(0)
		return
	var tick := TickScript.new()
	var areas := Node.new()
	root.add_child(areas)
	for key: StringName in [&"Projectiles", &"Spells", &"Combat"]:
		var node := Node.new()
		node.name = String(key)
		areas.add_child(node)
		tick.add_area(key, node).steps(key, func(_delta: float) -> void: pass).fresh_because("a stand-in")
	var plain: PackedInt64Array = PackedInt64Array()
	var waited: PackedInt64Array = PackedInt64Array()
	for way in 2:
		tick.waited = way == 1
		for i in WARMUP:
			tick.run(TickScript.DT)
	var done: int = 0
	while done < ticks:
		for way in 2:
			tick.waited = way == 1
			var into: PackedInt64Array = waited if way == 1 else plain
			for i in TURN:
				var since: int = Time.get_ticks_usec()
				tick.run(TickScript.DT)
				into.append(Time.get_ticks_usec() - since)
			if way == 1:
				waited = into
			else:
				plain = into
		done += TURN
	_say("a plain tick (three empty steps)", plain)
	_say("a waited tick (the same, handed to the thread)", waited)
	print("BENCH: tick thread cost: the hand-over, median %.2f us a tick (mean %.2f) over %d ticks each way, %d handed" % [_median(waited) - _median(plain), _mean(waited) - _mean(plain), plain.size(), tick.thread.handed])
	tick.end_thread()
	tick.free()
	areas.free()
	quit(0)


func _say(what: String, times: PackedInt64Array) -> void:
	print("BENCH: tick thread cost: %s: median %.2f us, mean %.2f us" % [what, _median(times), _mean(times)])


static func _median(times: PackedInt64Array) -> float:
	var sorted: PackedInt64Array = times.duplicate()
	sorted.sort()
	return float(sorted[sorted.size() / 2])


static func _mean(times: PackedInt64Array) -> float:
	var sum: int = 0
	for value in times:
		sum += value
	return float(sum) / float(maxi(times.size(), 1))

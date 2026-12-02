extends SceneTree
## Times the hot paths that ask the steps' flags (perf plan T4-11d, docs/milestones/perf-t4-11.md;
## core/sim/README.md, "The steps' flags"): `ViewLater.relay` and `Actor.set_place`, each both ways
## (heard at once and kept; the node set and the row alone), on one thread, as the game runs them.
## What the flags' question "is the caller the tick's thread, in its steps" costs a call is the
## difference between two commits' runs. Prints `BENCH:` lines, microseconds a call, lowest of the
## rounds (the least disturbed).
##
## godot --headless --path . --script res://tests/benchmark/tick_flags_cost.gd [-- --calls=N]

const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")

const CALLS: int = 200000
const ROUNDS: int = 7
## Kept calls made and dropped every so many, so the kept lists stay as short as a tick's.
const KEPT_MOST: int = 2000

var _heard: int = 0


func _initialize() -> void:
	await process_frame
	var calls: int = CALLS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--calls="):
			calls = maxi(arg.trim_prefix("--calls=").to_int(), 1)
	var world := Fixture.new(root)
	world.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	var kinds: Array[StringName] = [&"health", &"mover"]
	var body: Actor = world.actor(Vector2(100.0, 100.0), kinds)
	var relay := ViewLater.new()
	relay.listener = _on_heard
	var best: PackedFloat64Array = PackedFloat64Array([INF, INF, INF, INF, INF])
	for turn in ROUNDS:
		best[0] = minf(best[0], _empty(calls))
		best[1] = minf(best[1], _relay(relay, calls, false))
		best[2] = minf(best[2], _relay(relay, calls, true))
		best[3] = minf(best[3], _place(body, calls, false))
		best[4] = minf(best[4], _place(body, calls, true))
	print("BENCH: tick flags cost (us a call, lowest of %d rounds of %d; the loop alone %.4f): relay at once %.4f, relay kept %.4f, set_place the node %.4f, set_place the row %.4f" % [ROUNDS, calls, best[0], best[1] - best[0], best[2] - best[0], best[3] - best[0], best[4] - best[0]])
	world.free_all()
	quit(0)


func _on_heard(_a: int, _b: int) -> void:
	_heard += 1


## The loop alone, taken off each of the others.
func _empty(calls: int) -> float:
	var since: int = Time.get_ticks_usec()
	for i in calls:
		pass
	return float(Time.get_ticks_usec() - since) / float(calls)


func _relay(relay: ViewLater, calls: int, kept: bool) -> float:
	var spent: int = 0
	var done: int = 0
	while done < calls:
		var turn: int = mini(KEPT_MOST, calls - done)
		ViewLater.holding = kept
		var since: int = Time.get_ticks_usec()
		for i in turn:
			relay.relay(i, 2, relay)
		spent += Time.get_ticks_usec() - since
		# The kept calls are made outside the time: what is asked is the relay.
		ViewLater.run()
		done += turn
	return float(spent) / float(calls)


func _place(body: Actor, calls: int, row_alone: bool) -> float:
	var at := Vector2(120.0, 90.0)
	Actor.views_later = row_alone
	var since: int = Time.get_ticks_usec()
	for i in calls:
		body.set_place(at)
	var spent: int = Time.get_ticks_usec() - since
	Actor.views_later = false
	return float(spent) / float(calls)

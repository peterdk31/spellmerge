extends SceneTree
## The stress run plays the same twice on the fixed clock (2026-12-02: three runs of the desktop
## scenario with `fixed_frames` gave three different frame hashes and damage lines, though the
## runner's header said such a run plays the same. The simulation was not at fault: the runner started
## its run by the event alone, so each run took a random seed, `Sim.run_seed`, and no two runs'
## chances fell alike). The stress runner (bench/stress_runner.gd, on fixed_steps.gd's clock, one tick
## a drawn frame) plays one small scenario twice in one process, and the game's state hash every
## HASH_EVERY measured frames must be the same in both, and the run's seed too. Headless
## and small (a few dozen foes, a few hundred shots, three seconds of game time a run); the full
## run is `stress.gd`. The unit test runner finds it by its name, as every test_*.gd.

const RunnerScript := preload("res://bench/stress_runner.gd")
const TickScript := preload("res://core/sim/tick.gd")
const HASH_EVERY: int = 10
## The scenario: the four bots among a small crowd, the shots held at a few hundred.
const ROWS: Array[Dictionary] = [{"label": "small", "enemies": 40, "shots": 400}]


class Runner extends "res://bench/stress_runner.gd":
	## The run's seed (`Sim.run_seed`) as each scenario's measuring began.
	var seeds: PackedInt64Array = PackedInt64Array()

	func _measuring_started() -> void:
		var tick: TickScript = get_tree().root.get_node_or_null("Tick") as TickScript
		seeds.append(tick.sim.run_seed if tick != null else 0)

	## The game's state alone: the view's shake is seeded once a process, so the camera's place
	## repeats from process to process, not within one (`_frame_hash` of the runner).
	func _frame_hash() -> int:
		var tick: TickScript = get_tree().root.get_node_or_null("Tick") as TickScript
		return SimHash.whole(SimHash.areas(tick.state_areas())) if tick != null else 0

	func _finish(failed: Array[String]) -> void:
		var found: Array[String] = failed.duplicate()
		# The seed a run takes is dealt from the runner's RUN_SEED (the replay's dealer), never 0.
		if seeds.size() != 2 or seeds[0] != seeds[1] or seeds[0] == 0:
			found.append("the runs' seeds are %s, not one seed twice" % [seeds])
		if frame_hashes.size() != 2:
			found.append("the scenario ran %d times, not 2" % frame_hashes.size())
		else:
			var first: PackedInt64Array = frame_hashes[0]
			var second: PackedInt64Array = frame_hashes[1]
			if first.size() < 5 or first[0] == 0:
				found.append("only %d hashes taken in the first run" % first.size())
			elif first != second:
				var at: int = 0
				while at < mini(first.size(), second.size()) and first[at] == second[at]:
					at += 1
				found.append("the second run differs from the first from measured frame %d on (%d and %d hashes)" % [(at + 1) * HASH_EVERY, first.size(), second.size()])
			else:
				print("FIXED STRESS: %d hashes the same in both runs" % first.size())
		super(found)


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	var runner := Runner.new()
	runner.rows = ROWS
	runner.scenarios = [0, 0] as Array[int]
	runner.fixed_frames = true
	runner.warm_up = 1.0
	runner.measure = 2.0
	runner.hash_every = HASH_EVERY
	root.add_child(runner)

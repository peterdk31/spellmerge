extends "res://tests/support/suite.gd"
## The Benchmark the main menu starts shows its play (the owner, 2026-12-15: "the benchmark does not
## show the gameplay anymore. It just shows a loading screen ... the loading screen is just not
## removed"). Started from the menu's button, it is no automation (no user argument), so its runs wait
## for their screens (`SessionRules.screen_waits`, Flow's `ScreenWait`), and every seat it plays is a
## bot's (a virtual device): the HUD's loading screen must still tell the world drawn for this machine
## (`Frames.screen_seats`), and the benchmark starts its scenario only once the world goes, so its
## measured frames are the game's, not the loading screen's. Shortened to one scenario of a second.
# A long file (a run's world made and settled): it runs in the heavy tier, in a process of its own.
# unit-test-heavy

const MENU_SCENE_PATH: String = "res://hud/menus/main_menu/main_menu.tscn"
const EventsScript := preload("res://core/events/events.gd")
const MenuScript := preload("res://hud/menus/main_menu/main_menu.gd")
const BenchmarkScript := preload("res://bench/benchmark.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
## Frames the scenario may take to start (the view settles, the world goes), at most.
const START_MOST: int = 1800

var _menu: Control = null
var _bench: Node = null


func before_each() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	_menu = (load(MENU_SCENE_PATH) as PackedScene).instantiate() as Control
	_menu.set("events", bus)
	_menu.set("runner_factory", _make_benchmark)
	root.add_child(own(_menu))
	await process_frame


func after_each() -> void:
	MenuScript.forget_benchmark_argument()
	SessionRules.machine().screen_waits = 0
	if _bench != null and is_instance_valid(_bench):
		_bench.free()
	_bench = null
	var flow := root.get_node("Flow") as FlowScript
	flow.stop_run()
	var results: Node = root.find_child("BenchmarkResults", true, false)
	if results != null:
		results.free()


## The real benchmark, as the menu makes it, with one scenario shortened.
func _make_benchmark() -> Node:
	var bench := BenchmarkScript.new()
	bench.scenarios = BenchmarkScript.scenarios_named(bench.scenarios, PackedStringArray(["1p near"]), bench.rows)
	bench.warm_up = 0.5
	bench.measure = 0.5
	_bench = bench
	return bench


## Its last part, the load from the hub into a run, comes to an end with its line, and leaves the game as it found it: no
## seat held, the machine's rule back, no run standing; also after a scenario that failed with its bot seated.
func test_the_load_into_a_run_gives_its_line_and_puts_the_game_back() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var input: Node = root.get_node("PlayerInput")
	var bench := BenchmarkScript.new()
	_bench = bench
	bench.scenarios = BenchmarkScript.scenarios_named(bench.scenarios, PackedStringArray(["1p near"]), bench.rows)
	flow.loading_enabled = true
	root.add_child(bench)
	await process_frame
	# Its first scenario begun, given up with the bot in its seat (as `_finish` finds it).
	bench._active = false
	bench._awaiting = {}
	if bench._fixed != null:
		bench._fixed.free()
		bench._fixed = null
	var waits: int = 0
	SessionRules.machine().screen_waits = waits
	var line: String = await bench._hub_to_run()
	check(line.begins_with("Hub to run: longest frame "), "its line: %s" % line)
	check_equal(int(input.call(&"device_of", 0)), BenchmarkScript.InputScript.NO_DEVICE, "the seat is free")
	check_equal(SessionRules.machine().screen_waits, waits, "the machine's rule as it was")
	check(input.is_processing_input(), "devices heard")
	check(flow.get_wizard(0) == null, "no run stands")


func test_the_benchmark_from_the_menu_starts_its_scenario_with_the_loading_screen_gone() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var tick := root.get_node("Tick") as TickScript
	var veil: Node = root.get_node("Hud").find_child("Loading", true, false)
	check(veil != null, "the HUD's loading screen")
	# As a player's machine: its runs wait for their screens (automation turns it off).
	SessionRules.machine().screen_waits = 1
	check(bool(_menu.call(&"_on_benchmark_pressed")), "the Benchmark button starts the benchmark")
	await process_frame
	check(_bench != null and _bench.is_inside_tree(), "the benchmark runs")
	var started_at: int = -1
	for i in START_MOST:
		await process_frame
		if not is_instance_valid(_bench):
			break
		if bool(_bench.get(&"_active")):
			started_at = i
			break
	check(started_at >= 0, "the scenario started within %d frames" % START_MOST)
	if started_at < 0:
		return
	check(flow.world != null, "its run's world stands")
	check(not tick.sim.stopped_for(Sim.WORLD_SHOWN), "the world no longer waits for its screen as the scenario starts")
	check(not bool(veil.call(&"is_up")), "the loading screen is not held as the scenario starts")
	# The screen goes up in COVER_FRAMES steps: give it those and a few more.
	for i in 20:
		await process_frame
	check(not (veil as CanvasItem).visible, "the loading screen has gone while the scenario plays")
	check(not tick.sim.stopped_for(Sim.WORLD_SHOWN), "the game steps while the scenario plays")

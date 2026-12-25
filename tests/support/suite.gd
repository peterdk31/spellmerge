extends Node
## Base class for small, isolated unit tests.
##
## A test script extends this file and holds one method per behaviour, named `test_*`. Each
## method is a test of its own: it builds what it needs (`before_each` is for the shared
## part), checks it, and the suite frees everything it was handed with `own()` afterwards. A
## failing test never stops or changes the next one, and the report names it:
## `TEST FAILED: test_name: what was wrong`.
##
## Keep a test short and about one thing. Assert on behaviour (what happens), not on
## incidental detail (a pixel size, a tuning number, the order of children), unless that
## detail is the contract. Share setup through a fixture file in `tests/support/` or next to
## the test, never through leftover state of an earlier test.
##
## Example (see tests/core/test_svg_art.gd):
##   extends "res://tests/support/suite.gd"
##   func test_something_holds() -> void:
##       check(1 + 1 == 2, "arithmetic works")
##
## A suite is not a program of its own: the host (tests/support/run.gd) runs one or several, one
## after another in one process, each on a fresh game (a Godot start compiles the whole game,
## seconds, so the runner hands it several files; ci/build/unit_tests.sh):
##
##   godot --headless --path . --script res://tests/support/run.gd -- res://tests/<area>/test_<name>.gd
##
## The suite reads the tree as a SceneTree script would: `root`, `process_frame`, `physics_frame`,
## `paused`, `current_scene` and `call_group` are the host's tree's (`tree`: hand it to a helper that
## takes the SceneTree).
##
## A long test file can be run in several processes side by side: a line `# unit-test-shards: N`
## in it makes the runner start it N times, with the user argument `--shard=K/N` (K from 0), and each
## process runs every Nth test method (by name), from the Kth. A long matrix is split into several
## methods for it (tests/core/test_card_rules.gd). A file that needs a process of its own (one that
## takes many seconds, or times the machine) says `# unit-test-alone`.
##
##   godot --headless --path . --script res://tests/support/run.gd -- res://tests/core/test_card_rules.gd --shard=0/6

const _SUITE_FRAMES := preload("res://core/sim/frames.gd")
const _SUITE_TICK := preload("res://core/sim/tick.gd")

## The host's tree (a helper that takes the SceneTree takes this), its root window and its frame
## signals (set by `run_in`).
var tree: SceneTree
var root: Window
var process_frame: Signal
var physics_frame: Signal
## The host's tree's pause and current scene.
var paused: bool:
	get:
		return tree.paused
	set(value):
		tree.paused = value
var current_scene: Node:
	get:
		return tree.current_scene
	set(value):
		tree.current_scene = value

var _failures: Array[String] = []
var _current: String = ""
var _owned: Array[Object] = []


## Runs every `test_*` method (of the shard the user arguments ask for) on `tree`; returns the
## failures, each "test_name: what was wrong" (empty when all passed).
func run_in(host: SceneTree) -> Array[String]:
	tree = host
	root = host.root
	process_frame = host.process_frame
	physics_frame = host.physics_frame
	var names: Array[String] = []
	for method: Dictionary in get_method_list():
		var method_name: String = method["name"]
		# A test that overrides one of the script it extends is listed for both: run it once.
		if method_name.begins_with("test_") and not names.has(method_name):
			names.append(method_name)
	names.sort()
	var label: String = String(get_script().resource_path).get_file().get_basename()
	if names.is_empty():
		_failures.append("%s: the script has no test_* method" % label)
	var shard: Vector2i = shard_of(OS.get_cmdline_user_args())
	if shard.y > 1:
		names = of_shard(names, shard)
		label += " (shard %d of %d)" % [shard.x + 1, shard.y]
	for method_name in names:
		_current = method_name
		var started: int = Time.get_ticks_msec()
		_still_chance()
		await before_each()
		await call(method_name)
		await after_each()
		_free_owned()
		# The slow ones show in the log (a test of seconds is a candidate for shards).
		print("TEST TIME: %s %d ms" % [method_name, Time.get_ticks_msec() - started])
	if _failures.is_empty():
		print("TEST OK: %s (%d tests)" % [label, names.size()])
	else:
		for failure in _failures:
			printerr("TEST FAILED: " + failure)
	return _failures


## The host's tree's `call_group`.
func call_group(group: StringName, method: StringName, ...args: Array) -> void:
	tree.call_group.callv([group, method] + args)


## The shard a run's user arguments ask for, as (K, N) from `--shard=K/N`; (0, 1) (the whole file)
## without one, or with one that makes no sense.
static func shard_of(args: PackedStringArray) -> Vector2i:
	for arg in args:
		if not arg.begins_with("--shard="):
			continue
		var parts: PackedStringArray = arg.trim_prefix("--shard=").split("/")
		if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			var k: int = parts[0].to_int()
			var n: int = parts[1].to_int()
			if n >= 1 and k >= 0 and k < n:
				return Vector2i(k, n)
	return Vector2i(0, 1)


## The test methods of `names` (sorted) that `shard` (K, N) runs: every Nth, from the Kth.
static func of_shard(names: Array[String], shard: Vector2i) -> Array[String]:
	var mine: Array[String] = []
	for i in names.size():
		if i % shard.y == shard.x:
			mine.append(names[i])
	return mine


## The environment's word for the tick rate of every test's runs (`SessionRules.sim_rate`, the owner's
## trial of 2026-12-14): `SPELLMERGE_SIM_RATE=30`, or the argument `--sim-rate=30`; 60 otherwise.
const SIM_RATE_ENVIRONMENT: String = "SPELLMERGE_SIM_RATE"


## Each test starts at the suite's tick rate (see SIM_RATE_ENVIRONMENT): this machine's rule for the
## runs it starts, and the Tick's rate for whatever it steps before any run. The engine's physics steps
## stay as the runner set them (`Tick.paces_engine` off): a test counts game time in frames.
func _take_suite_rate() -> void:
	_SUITE_TICK.paces_engine = false
	var asked: int = OS.get_environment(SIM_RATE_ENVIRONMENT).to_int()
	var rate: int = SimRateSetting.chosen(OS.get_cmdline_user_args(), asked if SessionRules.SIM_RATES.has(asked) else SessionRules.SIM_RATES[0])
	SessionRules.machine().sim_rate = rate
	_SUITE_TICK.take_rate(rate)

## The game's chance starts each test at seed 0 (core/sim/sim.gd), as a fresh process has it: a run
## an earlier test started dealt the game's sim a random seed, and whatever this test makes rolls
## from that sim unless it hands its own. The machine's session rules start as its defaults too
## (core/sim/session_rules.gd, online-ready N11), whatever an earlier test set, and no replay deals.
## And the game goes (online-ready N4): no stop or hold an earlier test left on the game's sim, or on
## the sim shared by nodes out of the tree (`Sim.found`), stands this one still. No boss's intro stops a run a test starts (docs/milestones/boss-intro.md, rule 4:
## off for automation); a test of the intro turns `boss_intros` on in this machine's rules. Nor does a
## run wait for its screens (`screen_waits`, off for automation as the intros).
func _still_chance() -> void:
	SessionRules.reset_machine()
	_take_suite_rate()
	Sim.forget_out_of_tree()
	SessionRules.machine().boss_intros = 0
	SessionRules.machine().screen_waits = 0
	var frames: _SUITE_FRAMES = root.get_node_or_null(^"Frames") as _SUITE_FRAMES
	if frames != null:
		frames.stop_recording()
		frames.stop_playing()
	var clock: _SUITE_TICK = root.get_node_or_null(^"Tick") as _SUITE_TICK
	var game: Sim = clock.sim if clock != null else null
	if game != null:
		game.run_seed = 0
		game.rules = SessionRules.defaults()
		game.rules.boss_intros = 0
		game.rules.screen_waits = 0
		game.rules.sim_rate = _SUITE_TICK.rate
		game.hold_left = 0
		game.stops.clear()
		game.held_through.fill(0)


## Runs before every test. Override it for setup the tests share.
func before_each() -> void:
	pass


## Runs after every test, before the objects handed to `own()` are freed.
func after_each() -> void:
	pass


## Records a failure, named after the running test, when `condition` is false.
func check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("%s: %s" % [_current, message])


## `check` for two values that must be equal; the message shows both.
func check_equal(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		_failures.append("%s: %s (got %s, expected %s)" % [_current, message, str(actual), str(expected)])


## Waits until a command sent now through the game's bus (core/events: the builder's, the pause
## menu's) has applied: commands apply at the next tick's start (online-ready
## N2, the Frames autoload). A resume at `physics_frame` comes before that tick's nodes step, so
## it is the second one.
func commands_applied() -> void:
	await physics_frame
	await physics_frame


## Hands an object to the suite: it is freed after the test. Returns it for chaining.
func own(object: Object) -> Object:
	_owned.append(object)
	return object


func _free_owned() -> void:
	for object in _owned:
		if is_instance_valid(object) and not object is RefCounted:
			if object is Node and (object as Node).is_inside_tree():
				(object as Node).get_parent().remove_child(object as Node)
			object.free()
	_owned.clear()

extends "res://tests/support/suite.gd"
## The views' handlers of what the simulation tells, out of the tick's steps (perf plan change 4, T4-9:
## docs/milestones/perf-plan.md). A tick on a thread of its own would run a handler connected to an
## event sent in its steps off the main thread, so the views (Feel, the HUD, audio, the bodies' looks)
## hear through `ViewLater` (core/sim/view_later.gd), which makes their calls after the steps.
##
## A real game is played (a recorded run with two fighter bots, and the hub with its stone), and every
## connection from the simulation (the event bus, and every node of a simulation area) to a view is
## counted where it is made directly, not through ViewLater, by the view's area. Each area is held to
## a budget (BUDGETS: what is left today), as tests/core/test_tick_nodes.gd holds the steps' node work:
## over it fails, under it fails naming the new budget, so a PR that moves a listener lowers it.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const ReplayRun := preload("res://tests/support/replay_run.gd")

const EVENTS_HOST: String = "res://core/events/events_host.gd"

## The simulation's folders (tests/core/test_tick_nodes.gd's AREAS) and the bus: where an event
## heard in the steps comes from.
const SIMULATION: Array[String] = [
	"res://core/actors", "res://core/items", "res://core/projectiles", "res://core/spells",
	"res://core/events", "res://gameplay/actor", "res://gameplay/ai", "res://gameplay/combat",
	"res://gameplay/coop", "res://gameplay/cover", "res://gameplay/tide", "res://gameplay/difficulty", "res://gameplay/flow",
	"res://gameplay/items", "res://gameplay/player", "res://gameplay/progression",
	"res://gameplay/rewards", "res://gameplay/run",
]
## The view's folders; a script of a simulation folder that says `VIEW_ONLY` (a look) is the view's
## too, counted as "looks".
const VIEWS: Array[String] = ["res://gameplay/feel", "res://hud", "res://core/audio"]
const LOOKS: String = "looks"
## The direct connections left, by view area: none (T4-9b, 2026-12-01). Feel's hits, a body's
## damage numbers and the dummy's reaction label, which read what is true only as they are sent
## (the hit table's row told, the manager's `impact_*`, the body as it dies), hear through
## `ViewLater.hear_at` with a moment, which leaves an event the hit table's rows show.
## Simulation signals the views hear that are sent outside the steps only are not counted
## (OUTSIDE_STEPS).
const BUDGETS: Dictionary[String, int] = {
	"res://gameplay/feel": 0,
	LOOKS: 0,
}
## Simulation signals sent only outside the tick's steps, by the source's script: a view may hear
## them directly. The projectile manager's still shots are drawn in the drawn frame (its batches
## grown are asked of its view each frame, never heard: core/projectiles).
const OUTSIDE_STEPS: Dictionary[String, Array] = {
	"res://core/projectiles/projectile_manager.gd": ["still_shots_drawn"],
}

var _run: ReplayRun


func before_each() -> void:
	_run = ReplayRun.new(tree)
	_run.ticks = 120
	_run.run_seed = 11


func after_each() -> void:
	await _run.fresh()


func test_the_views_hear_the_steps_through_view_later() -> void:
	var counts: Dictionary[String, int] = {}
	var seen: Dictionary[String, String] = {}
	_run.run_id = RunKinds.WORLD
	var replay: Replay = await _run.record(&"play_requested", 2, 0, Desync.new())
	check(replay != null, "a run recorded")
	_count(counts, seen)
	_run.ticks = 60
	replay = await _run.record(&"hub_requested", 0, 1, Desync.new())
	check(replay != null, "the hub recorded")
	_count(counts, seen)
	var named: Array = seen.keys()
	named.sort()
	print("VIEW LISTENERS: heard directly from the simulation: %s" % ", ".join(named))
	for area: String in counts:
		check(BUDGETS.has(area), "%s hears %d simulation signals directly (not through ViewLater), with no budget: %s" % [area, counts[area], _of(seen, area)])
		if BUDGETS.has(area):
			check(counts[area] <= BUDGETS[area], "%s hears %d simulation signals directly, over its budget of %d: hear them through ViewLater (%s)" % [area, counts[area], BUDGETS[area], _of(seen, area)])
			check(counts[area] >= BUDGETS[area], "%s hears %d simulation signals directly, under its budget of %d: lower BUDGETS[\"%s\"]" % [area, counts[area], BUDGETS[area], area])
	for area: String in BUDGETS:
		if not counts.has(area):
			check(BUDGETS[area] == 0, "%s hears no simulation signal directly: lower BUDGETS[\"%s\"] to 0" % [area, area])


## Every direct connection from the simulation to a view in the game as it stands, once each
## (by the signal and the listener's script and method), into `counts` by view area.
func _count(counts: Dictionary[String, int], seen: Dictionary[String, String]) -> void:
	var sources: Array[Object] = []
	_gather(tree.root, sources)
	for source: Object in sources:
		var script := source.get_script() as Script
		var skip: Array = OUTSIDE_STEPS.get(script.resource_path, [])
		for sig: Dictionary in source.get_signal_list():
			var sig_name: StringName = sig[&"name"]
			if skip.has(String(sig_name)):
				continue
			for connection: Dictionary in source.get_signal_connection_list(sig_name):
				var callable: Callable = connection[&"callable"]
				if ViewLater.is_relayed(callable):
					continue
				var area: String = _view_area(callable.get_object())
				if area.is_empty():
					continue
				var target_script := callable.get_object().get_script() as Script
				var key: String = "%s -> %s.%s" % [sig_name, target_script.resource_path.get_file(), callable.get_method()]
				if seen.has(key):
					continue
				seen[key] = area
				counts[area] = int(counts.get(area, 0)) + 1


## The objects of the simulation's scripts (not their looks), the bus among them: the bus is no node,
## so the autoload that holds it (`events_host.gd`) hands it over; nor are a body's and its
## components' own signals their node's (nor the projectile manager's two), so each such node's `_signals` object
## (`StateWalk.SIGNALS_MEMBER`) is gathered beside it.
static func _gather(node: Node, into: Array[Object]) -> void:
	var script := node.get_script() as Script
	if script != null and script.resource_path == EVENTS_HOST:
		into.append(EventBus.of(node))
	elif script != null and _in(script.resource_path, SIMULATION) and not _view_only(script):
		into.append(node)
		var own := node.get(StateWalk.SIGNALS_MEMBER) as RefCounted
		if own != null:
			into.append(own)
	for child: Node in node.get_children():
		_gather(child, into)


## The view area `target` (a listener's object) belongs to, "" for none.
static func _view_area(target: Object) -> String:
	if target == null:
		return ""
	var script := target.get_script() as Script
	if script == null:
		return ""
	var path: String = script.resource_path
	for root: String in VIEWS:
		if path.begins_with(root + "/"):
			return root
	if _in(path, SIMULATION) and _view_only(script):
		return LOOKS
	return ""


static func _in(path: String, roots: Array[String]) -> bool:
	for root: String in roots:
		if path.begins_with(root + "/"):
			return true
	return false


## Whether `script` (or one it extends) says `VIEW_ONLY`.
static func _view_only(script: Script) -> bool:
	var at: Script = script
	while at != null:
		if bool(at.get_script_constant_map().get("VIEW_ONLY", false)):
			return true
		at = at.get_base_script()
	return false


## The connections counted under `area`, named.
static func _of(seen: Dictionary[String, String], area: String) -> String:
	var mine: PackedStringArray = PackedStringArray()
	for key: String in seen:
		if seen[key] == area:
			mine.append(key)
	mine.sort()
	return ", ".join(mine)

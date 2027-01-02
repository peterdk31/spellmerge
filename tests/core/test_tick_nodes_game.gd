extends "res://tests/support/suite.gd"
## The scene tree's changes a real game's tick makes (perf plan change 4: a tick on a thread of its
## own may change no node; tests/core/test_tick_nodes.gd counts the scripts). A recorded run with two
## fighter bots (the enemies spawning in, fighting and dying) is played, and every node added to or
## removed from the tree during the Tick's steps (`Actor.views_later`) is counted, by the area of its
## script (its parent's for a node of none). The run is a replay, so the counts are the same every
## time: each area's are held to BUDGETS, as test_tick_nodes.gd holds its scripts, and an area's
## change-4 PR lowers them.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const ReplayRun := preload("res://tests/support/replay_run.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const TICKS: int = 300
## The run's seed, fixed: its counts are the same every time.
const SEED: int = 11
## What the recorded run's steps add and remove, by area: none since T4-8 (2026-11-30; at change 4's
## start the actor kit's 41 and the AI's 6, the bodies Flow spawned and their parts). A node
## is counted under its own script's area, not under the code that made it (an enemy Flow spawns is
## the actor kit's, `Actor`): the area of a PR that removes the change may be another.
const BUDGETS: Dictionary[String, int] = {}

var _run: ReplayRun
var _counts: Dictionary[String, int] = {}


func before_each() -> void:
	_run = ReplayRun.new(tree)
	_run.ticks = TICKS
	_run.run_seed = SEED


func after_each() -> void:
	if tree.node_added.is_connected(_on_changed):
		tree.node_added.disconnect(_on_changed)
	if tree.node_removed.is_connected(_on_changed):
		tree.node_removed.disconnect(_on_changed)
	await _run.fresh()


func _on_changed(node: Node) -> void:
	if not Actor.views_later or TreeLater.on_main_running:
		return
	var area: String = _area_of(node)
	_counts[area] = int(_counts.get(area, 0)) + 1


## The area a node belongs to: its script's folder under `res://core/` or `res://gameplay/` (one
## level below), its parent's for a node of no script, "other" for anything else.
static func _area_of(node: Node) -> String:
	var at: Node = node
	while at != null:
		var script := at.get_script() as Script
		if script != null and not script.resource_path.is_empty():
			var path: String = script.resource_path
			for root: String in ["res://core/", "res://gameplay/", "res://content/"]:
				if path.begins_with(root):
					return root + path.trim_prefix(root).get_slice("/", 0)
			return "other"
		at = at.get_parent()
	return "other"


func test_a_games_steps_change_the_tree_no_more_than_their_budgets() -> void:
	tree.node_added.connect(_on_changed)
	tree.node_removed.connect(_on_changed)
	var read_before: int = ActorsScript.node_places_read
	_run.run_id = RunKinds.WORLD
	var replay: Replay = await _run.record(&"play_requested", 2, 0, Desync.new())
	check(replay != null, "recorded")
	# The tick reads no node's place (perf plan change 4, T4-4): every place read in a game is a row.
	check_equal(ActorsScript.node_places_read - read_before, 0, "places read from a node no body is")
	var areas: Array = _counts.keys()
	areas.sort()
	var seen: PackedStringArray = PackedStringArray()
	for area: String in areas:
		seen.append("%s %d" % [area, _counts[area]])
	print("TICK NODES: the steps' tree changes over %d ticks: %s" % [TICKS, ", ".join(seen)])
	for area: String in areas:
		check(BUDGETS.has(area), "%s changed the tree %d times in the steps, with no budget: the tick may change no node (perf plan change 4)" % [area, _counts[area]])
		if BUDGETS.has(area):
			check(_counts[area] <= BUDGETS[area], "%s changed the tree %d times in the steps, over its budget of %d" % [area, _counts[area], BUDGETS[area]])
			check(_counts[area] >= BUDGETS[area], "%s changed the tree %d times in the steps, under its budget of %d: lower BUDGETS[\"%s\"]" % [area, _counts[area], BUDGETS[area], area])
	for area: String in BUDGETS:
		if not _counts.has(area):
			check(BUDGETS[area] == 0, "%s changed the tree no more in the steps: lower BUDGETS[\"%s\"] to 0" % [area, area])

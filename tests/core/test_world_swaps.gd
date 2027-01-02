extends "res://tests/support/suite.gd"
## A whole world swapped in the tick's steps goes through the main thread (perf plan change 4, T4-8b2;
## `TreeLater.on_main`, Flow's `_swap_world`): a run started from the hub's stone (its departure due in
## Flow's step) and the party's return to the hub. Nothing else in the steps changes the tree, and
## the run from the stone replays tick for tick (tests/core/test_replay_game.gd plays it against its
## recording; here it is played again through its bytes as well).

const ReplayRun := preload("res://tests/support/replay_run.gd")

const TICKS: int = 300
const STONE_PRESS: int = 120

var _run: ReplayRun
var _outside: int = 0
var _inside: int = 0


func before_each() -> void:
	_run = ReplayRun.new(tree)
	_run.ticks = TICKS
	_run.run_seed = 11
	_run.run_id = RunKinds.WORLD
	_run.stone_press_at = STONE_PRESS
	_outside = 0
	_inside = 0


func after_each() -> void:
	if tree.node_added.is_connected(_on_changed):
		tree.node_added.disconnect(_on_changed)
	if tree.node_removed.is_connected(_on_changed):
		tree.node_removed.disconnect(_on_changed)
	await _run.fresh()


func _on_changed(node: Node) -> void:
	if not TreeLater.holding and not TreeLater.on_main_running:
		return
	if _in_a_look(node):
		# A look's own drawing (the stone's, as its state changes): the views' handlers leave the tick
		# with T4-9.
		return
	if TreeLater.on_main_running:
		_inside += 1
	else:
		_outside += 1


## True for a node of a look (`ActorLook`), the view: it or a parent.
static func _in_a_look(node: Node) -> bool:
	var at: Node = node
	while at != null:
		if at is ActorLook:
			return true
		at = at.get_parent()
	return false


func test_a_run_from_the_stone_and_the_return_to_the_hub_swap_the_world_on_the_main_thread() -> void:
	tree.node_added.connect(_on_changed)
	tree.node_removed.connect(_on_changed)
	var calls: int = TreeLater.on_main_calls
	var recorded := Desync.new()
	var replay: Replay = await _run.record(&"hub_requested", 0, 1, recorded)
	check(replay != null, "recorded")
	var flow: Node = root.get_node("Flow")
	check_equal(flow.get(&"mode"), &"run", "the run started from the stone")
	check(TreeLater.on_main_calls > calls, "its world was swapped on the main thread")
	check(_inside > 0, "the world's nodes went in there")
	check_equal(_outside, 0, "nothing else in the steps changed the tree")
	for problem in _run.problems:
		check(false, problem)
	# The party goes back to the hub: its departure, due in Flow's step, takes the run's world down.
	calls = TreeLater.on_main_calls
	flow.call(&"_depart_for_hub", false)
	for i in 240:
		await tree.physics_frame
		if flow.get(&"mode") == &"hub" and int(flow.get(&"state")) != 0:
			break
	check_equal(flow.get(&"mode"), &"hub", "the party is back in the hub")
	check(TreeLater.on_main_calls > calls, "the return swapped the world on the main thread")
	check_equal(_outside, 0, "and nothing else in the steps changed the tree")
	if replay == null:
		return
	var played := Desync.new()
	await _run.play(Replay.from_bytes(replay.to_bytes()), 0, played)
	check_equal(Desync.first_parting(recorded, played), -1, "the run from the stone replays tick for tick")

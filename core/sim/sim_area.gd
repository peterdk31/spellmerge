class_name SimArea
extends RefCounted
## An area of the simulation as the Tick knows it (core/sim/tick.gd): the node, the steps it takes
## and where, how it starts a run, and whether the tick steps it now. An area joins the game's
## Tick in its `_ready` (`join`) and says all of this itself, so the Tick calls typed Callables
## in its written order and knows nothing of what an area is or does:
##
##     SimArea.join(self, &"Projectiles") \
##         .steps(&"Projectiles", step) \
##         .renewed_by(begin_run) \
##         .takes_rules(take_rules)
##
## - **Steps** (`steps`): each under a key of `TickScript.STEPS`, the tick's written order. A step
##   runs while the game goes; while it is stopped, only a step whose `own_stops` hold every reason
##   it is stopped for (a step that must run through a stop of its own, never through the pause menu).
## - **A run's start** (`renewed_by`): its `begin_run`, which ends what it holds and takes a fresh
##   game's state (core/sim/sim_fresh.gd), called in `TickScript.RUN_ORDER`. An area that starts
##   each run fresh some other way says why instead (`fresh_because`); tests/core/test_tick.gd fails
##   on an area that does neither.
## - **The run's rules** (`takes_rules`): handed the run's `SessionRules` before it is renewed, and
##   again when a command changes them.
## - **The views' copy** (`hands_views`): called at each tick's end, after the steps and before the
##   views hear what the tick told (`ViewLater.run`): it hands the views what they read of the
##   area, so a drawn frame reads none of what a tick writes (perf plan T4-10).
## - **After a laying** (`hands_laid`): only what a laying may change of the area is handed over again.
## - **The views detached** (`detaches_views`): the area's views read copies of their own from now
##   on, filled by its `hands_views` alone (`Tick.detach_views`, perf plan T4-11h: a test's mode of
##   the game today, the tick's own thread's later).
## - **`ticking`**: whether the tick steps it now (`Tick.set_ticking`). Off, a test steps it by hand.
##
## Every area is part of the game's state, by its name (`Tick.state_areas`: the hash, the desync
## report and later snapshots).

const TickScript := preload("res://core/sim/tick.gd")

## A step: its key in `TickScript.STEPS`, what it calls with the tick's delta, and the reasons to
## stop the game it runs through.
class Step:
	extends RefCounted
	var key: StringName
	var call: Callable
	var own_stops: Array[StringName] = []

	## True when it runs on a tick the game is stopped for `stops`: each of them is its own.
	func runs_through(stops: Array[StringName]) -> bool:
		if own_stops.is_empty():
			return false
		for reason in stops:
			if not own_stops.has(reason):
				return false
		return true


var name: StringName = &""
var node: Node = null
## Whether the tick steps it now.
var ticking: bool = true
var step_list: Array[Step] = []
## A run's start: renewed by this (no arguments), or `fresh_otherwise` says why it need not be.
var begin_run: Callable = Callable()
var fresh_otherwise: String = ""
## Takes the run's rules (a `SessionRules`), or invalid for an area no rule changes.
var take_rules: Callable = Callable()
## Hands the views what they read of the area at a tick's end (no arguments), or invalid for none.
var hand_views: Callable = Callable()
## Hands the views again only what a laying may change of the area (`hands_laid`), or invalid for nothing.
var hand_laid: Callable = Callable()
## The back buffers' writer and their trade (`hands_back`), or none.
var hand_back: Callable = Callable()
var trade_views: Callable = Callable()
## Detaches the area's views (no arguments: `Tick.detach_views`), or invalid for an area with none.
var detach_views: Callable = Callable()


func _init(area_name: StringName, area_node: Node) -> void:
	name = area_name
	node = area_node


## `node` joins the game's Tick as the area `name` when it is that area's autoload
## (`/root/<name>`), and the Tick steps it as the returned entry says. Any other node (a test's own
## area, out of the tree or under a node of its own) gets an entry no Tick holds, so the same
## `_ready` runs everywhere and only the game's areas are stepped by the game's clock.
static func join(node: Node, name: StringName) -> SimArea:
	assert(not SimDoors.watched or SimDoors.called(&"SimArea.join"))
	var tick: TickScript = TickScript.of(node) as TickScript
	if tick != null and node.get_path() == NodePath("/root/" + String(name)):
		return tick.add_area(name, node)
	return SimArea.new(name, node)


## Take a step under `key` (one of `TickScript.STEPS`), calling `call` with the tick's delta, and
## running through the game's stops for `own_stops` only.
func steps(key: StringName, call: Callable, own_stops: Array[StringName] = []) -> SimArea:
	var step := Step.new()
	step.key = key
	step.call = call
	step.own_stops = own_stops.duplicate()
	step_list.append(step)
	return self


## A run's start calls `call` (its `begin_run`).
func renewed_by(call: Callable) -> SimArea:
	begin_run = call
	return self


## It starts each run fresh with no `begin_run`, for `reason`.
func fresh_because(reason: String) -> SimArea:
	fresh_otherwise = reason
	return self


## The run's rules go to `call`.
func takes_rules(call: Callable) -> SimArea:
	take_rules = call
	return self


## A tick's end calls `call`: the area hands the views what they read of it.
func hands_views(call: Callable) -> SimArea:
	hand_views = call
	return self


## After a laying at the tick's boundary (`TreeLater.lay`) the Tick calls `call`: the area hands the
## views again only what a laying may change of it (the room grid's answers). An area without it is
## handed over again only when the laying opened or closed an id.
func hands_laid(call: Callable) -> SimArea:
	hand_laid = call
	return self


## The area's views have back buffers (perf plan T4-11l, the Tick's threaded mode): `write` fills them
## at the steps' end, on the tick's thread (`Tick._write_back_rows`), and `trade` puts them in front
## at the close in place of `hand_views` (the main thread, the tick's thread parked).
func hands_back(write: Callable, trade: Callable) -> SimArea:
	hand_back = write
	trade_views = trade
	return self


## `Tick.detach_views` calls `call`: the area's views read copies of their own from now on, which
## its `hands_views` fills.
func detaches_views(call: Callable) -> SimArea:
	detach_views = call
	return self


## True when the tick steps it now: `ticking`, and its node may step (`may_step`).
func is_stepped(through_stop: bool = false) -> bool:
	return ticking and may_step(through_stop)


## The node's half of `is_stepped`, the main thread's to ask (it reads the scene tree: the Tick asks
## at a tick's open and after an `on_main`'s work, never in its steps; perf plan T4-11b): its node is
## there and may process (a node disabled by its process mode is not stepped; the tree is never paused
## while the game goes). A step that runs through a stop (`through_stop`) runs while the Tick pauses
## the tree for that stop (`Tick._show_stop`): only the tree's pause is passed over, never a node
## disabled by its process mode.
func may_step(through_stop: bool = false) -> bool:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return false
	if node.can_process():
		return true
	return through_stop and node.get_tree().paused and node.process_mode != Node.PROCESS_MODE_DISABLED and _enabled_but_for_the_pause(node)


## True when nothing above `node` disables it (a pause aside): a node under a disabled parent is never
## stepped.
static func _enabled_but_for_the_pause(of: Node) -> bool:
	var at: Node = of
	while at != null:
		if at.process_mode == Node.PROCESS_MODE_DISABLED:
			return false
		if at.process_mode != Node.PROCESS_MODE_INHERIT:
			return true
		at = at.get_parent()
	return true

extends RefCounted
## The listeners the simulation's signals run on the tick's thread that are neither the
## simulation's own nor a view's held by tests/core/test_view_listeners.gd (perf plan T4-11c: the
## guard, tests/core/test_tick_thread_guard.gd). With the tick on its own thread such a listener
## (the netcode's, a bot's, the save's, a menu's) runs off the main thread; T4-11e moves each to
## `ViewLater.hear`.
##
## `scan(root)` reads every connection of every simulation node's signals (the bus among them), as
## test_view_listeners.gd does, and puts a probe of its own on each signal an outside listener
## hears; the probe counts the signal's sends made on the tick's thread in its steps
## (`TickThread.in_steps`). Connections come and go with the game, so a run scans every few ticks
## (`watch`): a send before the scan that found its listener is not counted, so `runs` is "at
## least", and the names are the list.
##
##     var listeners := ThreadListeners.new()
##     listeners.watch(tree)          # scans every SCAN_EVERY physics frames until `stop`
##     ...the game, waited...
##     listeners.stop()
##     listeners.runs()               # {"room_entered -> four_bot_runner.gd._on_room_entered": 3, ...}

const ViewListeners := preload("res://tests/core/test_view_listeners.gd")

## Physics frames between two scans of a watched game.
const SCAN_EVERY: int = 20
## Scripts that are the simulation's own beside test_view_listeners.gd's folders: the Tick's
## machinery (the Tick hears a command; the frames service), which the tick's thread runs by design.
const OWN: Array[String] = ["res://core/sim"]

## A signal's probe: counts its sends on the tick's thread.
class Probe:
	extends RefCounted
	var sends: int = 0

	func heard(...args: Array) -> void:
		if TickThread.in_steps():
			sends += 1
		args.clear()


## The probes by "source instance id/signal", and each outside listener's probes by its name
## ("signal -> script.gd.method").
var _probes: Dictionary[String, Probe] = {}
## Each probe's signal, to let go of it at `stop`.
var _probed: Dictionary[String, Signal] = {}
var _heard_by: Dictionary[String, Array] = {}
var _tree: SceneTree = null
var _frames: int = 0


## Scans now and every SCAN_EVERY physics frames, until `stop`.
func watch(tree: SceneTree) -> void:
	stop()
	_tree = tree
	_frames = 0
	scan(tree.root)
	tree.physics_frame.connect(_on_physics_frame)


## Ends the watch with a last scan, and lets go of every probed signal (the counts stay).
func stop() -> void:
	if _tree == null:
		return
	_tree.physics_frame.disconnect(_on_physics_frame)
	scan(_tree.root)
	_tree = null
	for at: String in _probed:
		var sig: Signal = _probed[at]
		if is_instance_valid(sig.get_object()) and sig.is_connected(_probes[at].heard):
			sig.disconnect(_probes[at].heard)
	_probed.clear()


func _on_physics_frame() -> void:
	_frames += 1
	if _frames % SCAN_EVERY == 0:
		scan(_tree.root)


## Every outside listener of a simulation signal under `root`, a probe put on each such signal.
func scan(root: Node) -> void:
	var sources: Array[Object] = []
	ViewListeners._gather(root, sources)
	for source: Object in sources:
		for sig: Dictionary in source.get_signal_list():
			var sig_name: StringName = sig[&"name"]
			for connection: Dictionary in source.get_signal_connection_list(sig_name):
				var callable: Callable = connection[&"callable"]
				var listener: String = _outside(callable)
				if listener.is_empty():
					continue
				var at: String = "%d/%s" % [source.get_instance_id(), sig_name]
				if not _probes.has(at):
					var probe := Probe.new()
					_probes[at] = probe
					_probed[at] = Signal(source, sig_name)
					source.connect(sig_name, probe.heard)
				var name: String = "%s -> %s" % [sig_name, listener]
				if not _heard_by.has(name):
					_heard_by[name] = []
				if not (_heard_by[name] as Array).has(at):
					(_heard_by[name] as Array).append(at)


## Each outside listener's runs on the tick's thread (at least), by name; those that never ran
## there are left out.
func runs() -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for name: String in _heard_by:
		var n: int = 0
		for at: String in _heard_by[name]:
			n += _probes[at].sends
		if n > 0:
			out[name] = n
	return out


## "script.gd.method" for a listener that is neither the simulation's, a view's that
## test_view_listeners.gd holds (relayed or not), nor one of this file's probes; "" for those.
static func _outside(callable: Callable) -> String:
	if ViewLater.is_relayed(callable):
		return ""
	var target: Object = callable.get_object()
	if target == null:
		return "(no object).%s" % callable.get_method()
	if target is Probe:
		return ""
	var script := target.get_script() as Script
	if script == null:
		return "%s.%s" % [target.get_class(), callable.get_method()]
	var path: String = script.resource_path
	if ViewListeners._in(path, ViewListeners.SIMULATION) or ViewListeners._in(path, ViewListeners.VIEWS) or ViewListeners._in(path, OWN):
		return ""
	return "%s.%s" % [path.get_file(), callable.get_method()]

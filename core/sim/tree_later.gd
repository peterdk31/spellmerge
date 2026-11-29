class_name TreeLater
extends RefCounted
## The scene tree's changes the simulation asks for, made after the tick's steps (perf plan change 4,
## the tick on its own thread: docs/milestones/perf-plan.md). Godot's scene tree is not thread-safe,
## so a step changes no node: it hands the change here, and the Tick makes it once the steps are done
## (`run`, core/sim/tick.gd), on the main thread. Outside the steps (a test's call, a run's start) a
## change is made at once.
##
##     TreeLater.free_node(node)   # not node.queue_free() in a step
##
## A freed node leaves the tree at the frame's end either way (`queue_free`), so asking here changes
## nothing in play: what was freed during a tick is gone before the next, as before.

## True while the Tick runs its steps (set by the Tick alone).
static var holding: bool = false
## The nodes to free after the steps, in the order asked.
static var _to_free: Array[Node] = []


## Free `node` (`queue_free`): after the steps if they are running, else at once.
static func free_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if holding:
		if not _to_free.has(node):
			_to_free.append(node)
		return
	node.queue_free()


## How many changes wait for the steps' end.
static func waiting() -> int:
	return _to_free.size()


## Makes every change asked for during the steps, in order (the Tick's, after them).
static func run() -> void:
	holding = false
	if _to_free.is_empty():
		return
	for node in _to_free:
		if is_instance_valid(node):
			node.queue_free()
	_to_free.clear()

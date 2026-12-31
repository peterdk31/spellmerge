class_name TreeLater
extends RefCounted
## The scene tree's changes the simulation asks for, made after the tick's steps (perf plan change 4,
## the tick on its own thread: docs/milestones/perf-plan.md). Godot's scene tree is not thread-safe,
## so a step changes no node: it hands the change here, and the Tick makes it once the steps are done
## (`run`, core/sim/tick.gd), on the main thread, in the order asked. Outside the steps (a test's
## call, a run's start) a change is made at once.
##
##     TreeLater.free_node(node)      # not node.queue_free() in a step
##     TreeLater.free_at_once(node)   # not node.free() of a node in the tree in a step
##     TreeLater.add(parent, node)    # not parent.add_child(node)
##     TreeLater.remove(node)         # not node.get_parent().remove_child(node)
##
## A node added or removed in the steps is in play, or out of it, at once for the simulation: what
## asks whether a body is there asks `in_play`, not `is_inside_tree` (a body entering play in a step,
## `Actor.enter_play`, is set up and in the game before its node joins the tree). A node freed in the
## steps stays in play to their end and **is gone at the tick's close** (`run`): it leaves the tree
## there in its place in the order (its exit runs: a dead body's id and registrations close, its
## controller's own exit), on the main thread, and is deleted once the close's changes are made, as
## the engine would delete it. Not left to the engine (`queue_free`), which deletes at the physics
## step's end: a physics step may run several ticks (a live replay or an online client catching up,
## `Tick.step_physics`), and the next tick must not meet it, in its tables or as a node kept
## (tests/core/test_dead_body_leaves.gd). A free asked as the close makes its changes (a body's exit
## ending its possessions) is made in the same close; an `on_main`'s work leaves the frees for it.

const FREE: int = 0
const ADD: int = 1
const REMOVE: int = 2
## `holding_for` on one thread: the Tick's word holds for whoever asks.
const ANYONE: int = -1

## True while the Tick runs its steps (set by the Tick alone): the Tick's word, which holds for
## the tick's thread in its steps and for anyone on one thread (`held`).
static var holding: bool = false
## The thread `holding` holds for (`OS.get_thread_caller_id`), or ANYONE: set by the Tick for the
## length of steps run on the tick's own thread (`Tick.run`), so a change asked by another thread
## meanwhile (the main thread's) is made at once (perf plan T4-11d).
static var holding_for: int = ANYONE
## True while work handed to the main thread runs (`on_main`), and how many times it was asked.
static var on_main_running: bool = false
static var on_main_calls: int = 0
## Called on the main thread after each `on_main`'s work, or invalid: the Tick's, for the length of
## its steps (set by the Tick alone). The work may have changed which nodes may process (a world
## swapped), which the steps never ask the tree themselves (perf plan T4-11b).
static var after_main: Callable = Callable()
## Asked after a slice of `on_main_in_slices`' work: true when the frame's share is used up (set by the Tick
## alone, for a wait it may leave), or invalid: all of it at once.
static var slice_over: Callable = Callable()
## What the picture over the work done in slices does (the HUD's, a run's start: hud/panels/journey/). It STANDS: a frame is
## the work's. It MOVES: a frame gives the work little (`Tick.MOVING_SLICE_USEC`), and what is `heavy` waits. All of it
## moves (SWEEPS): the frame is the picture's alone. It says when work is done, never what: nothing of the game reads it.
enum Picture { STANDS, MOVES, SWEEPS }
static var picture: Picture = Picture.STANDS
## The work whose slice is being done now (`add_slice`), or null.
static var _in_slice: Sliced = null
## Tells the steps' flags which thread they hold for, or invalid: the Tick's (`Tick._flags_for`),
## for the length of steps run on the tick's own thread. An `on_main`'s work is the steps' own,
## done by the main thread in the parked asker's place, so the flags are the main thread's for
## exactly that long (perf plan T4-11d): a body it moves writes its row alone, as on one thread.
static var flags_to: Callable = Callable()
## The changes asked for during the steps, in order: their kind (FREE, ADD, REMOVE), node and, for
## an add, the parent.
static var _kinds: PackedByteArray = PackedByteArray()
static var _nodes: Array[Node] = []
static var _parents: Array[Node] = []
## The nodes added (in play, not yet in the tree) and removed (out of play, still in the tree) during
## the steps.
static var _entering: Dictionary[Node, bool] = {}
static var _leaving: Dictionary[Node, bool] = {}
## The nodes freed at once for the simulation during the steps (`free_at_once`), freed after them.
static var _gone: Dictionary[Node, bool] = {}
## The threaded mode's frees (perf plan T4-11j; set by the Tick alone, `Tick._decide_thread`): a node
## freed outside the steps (`free_node` on the main thread: a command at the open, a set-up between
## ticks, a frame's work) is not left to the engine, which deletes at the physics step's end, beside
## the steps the step just handed; it is owed (`_owed`) and freed right after the next tick's close
## (`free_owed`, the Tick's `settle`), which is where the engine's deletion falls on one thread.
static var frees_owed: bool = false
## The nodes owed a free (`frees_owed`), in the order asked: the main thread's alone.
static var _owed: Dictionary[Node, bool] = {}
## True while `run` makes the changes: a node freed meanwhile (asked by an exit it runs) joins them.
static var _running: bool = false
## True while a tick is under way, from its open to its close (set by the Tick alone): a laying asked
## meanwhile (`lay`) waits for the close.
static var ticking: bool = false
## The layings asked while a tick is under way, in order (`lay`), made at its close (`run_layings`).
static var _layings: Array[Callable] = []


## Runs `work` on the main thread, the tick's steps waiting for it, and returns what it returns: the
## one way a step changes the scene tree in place, for what cannot wait for the steps' end and is no
## body's (a whole world built and shown, or taken down: a run's start from the hub's stone and the
## party's return to the hub, Flow's `_swap_world`, its only caller). Inside it the steps' holding is
## lifted (what they had asked for done first, and the views' kept calls made, `ViewLater`), so every
## change is made, and every view's call, at once, as outside them; after it the Tick works out again
## which areas step (`after_main`). The steps' other words stand for the work as they do on one
## thread (`Actor.views_later`: a body it moves writes its row alone), the main thread taking the
## tick's thread's place for its length (`flags_to`). On one thread it runs at once; asked by
## the tick's own thread in its steps (`TickThread.in_steps`, perf plan T4-11c) it is handed, whole,
## to the main thread, which does it inside its one wait (`TickThread.wait`) while the asker is
## parked: a stall of up to a frame once the main thread draws meanwhile (T4-11j), at those moments only.
static func on_main(work: Callable) -> Variant:
	if TickThread.in_steps():
		# The tick's thread asks and parks; the main thread does all of it inside its one wait.
		return TickThread.ask_main(_on_main_now.bind(work))
	return _on_main_now(work)


## `on_main` for work of many parts, done in order (`slices`: each a call that answers true while it has more
## to do, to be called again; one may add others): asked by the tick's thread, the main thread may draw a
## frame between two of them (`TickThread`, "Work in slices"; the Tick says when, `slice_over`). For the
## simulation it is one piece of work, as `on_main`'s.
static func on_main_in_slices(slices: Array[Callable]) -> void:
	var work := Sliced.new()
	work.slices = slices
	if TickThread.in_steps():
		TickThread.ask_main(work.go_on)
		return
	while is_same(work.go_on(), TickThread.MORE):
		pass


## `slices` done at once on the main thread, no bracket about them (Flow's starts between ticks), in the
## order `on_main_in_slices` does them.
static func do_slices(slices: Array[Callable]) -> void:
	var work := Sliced.new()
	work.slices = slices
	work.do_some(false)


## A part of what a slice under way does, long enough to be one of its own (what hears its events: a run's
## rooms filled, the map's floors read): done after that slice and before the next (or before that slice is asked again), those
## added by one slice in the order they were. `part` as a slice is. Done here and now when no slice is under way.
static func add_slice(part: Callable) -> void:
	if _in_slice != null:
		_in_slice.add(part)
		return
	while is_same(part.call(), true):
		pass


## `part` as a slice too long for a moving picture's frame, however small its share: it, and what follows it, waits until
## the `picture` STANDS. Only between two frames: work done at once waits for nothing.
static func heavy(part: Callable) -> Callable:
	var slice := HeavySlice.new()
	slice.part = part
	# Bound to itself, so the call keeps it.
	return slice.do.bind(slice)


class HeavySlice:
	extends RefCounted
	const DERIVED: Array[StringName] = [&"part"]

	var part: Callable = Callable()

	func do(_kept: HeavySlice) -> Variant:
		return part.call()


## The work of one `on_main_in_slices`, inside `on_main`'s bracket from its first slice to its last.
class Sliced:
	extends RefCounted
	const DERIVED: Array[StringName] = [&"slices", &"_at", &"_added", &"_was"]

	var slices: Array[Callable] = []
	var _at: int = 0
	## The slices the one under way added (`add`), next after it.
	var _added: int = 0
	## What `_begin_on_main` kept (empty: not begun).
	var _was: Array = []

	## The slices from where it stands, until the Tick says the frame's share is over: MORE, or null once done.
	func go_on() -> Variant:
		if _was.is_empty():
			_was = TreeLater._begin_on_main()
		TreeLater.on_main_running = true
		if not do_some(true):
			# The frame drawn meanwhile is no work of the steps' (SimDoors tells who touches the world in it).
			TreeLater.on_main_running = _was[4]
			return TickThread.MORE
		TreeLater._end_on_main(_was)
		return null

	## True once every slice is done; false where the frame's share ran out first (`may_leave`).
	func do_some(may_leave: bool) -> bool:
		var outer: Sliced = TreeLater._in_slice
		while _at < slices.size():
			var slice: Callable = slices[_at]
			if may_leave and _gives_way(slice):
				return false
			_added = 0
			TreeLater._in_slice = self
			var again: bool = is_same(slice.call(), true)
			TreeLater._in_slice = outer
			if again:
				# Asked again, but what it added comes first.
				slices.insert(_at + 1 + _added, slice)
			_at += 1
			if may_leave and _at < slices.size() and TreeLater.slice_over.is_valid() and TreeLater.slice_over.call():
				return false
		# A slice may be bound to this very list.
		slices.clear()
		return true

	## Next after the slice under way, in the order added.
	func add(part: Callable) -> void:
		slices.insert(_at + 1 + _added, part)
		_added += 1

	## Whether `slice` waits for the picture over it (a wait the Tick may leave: `slice_over`).
	func _gives_way(slice: Callable) -> bool:
		if TreeLater.picture == Picture.STANDS or not TreeLater.slice_over.is_valid():
			return false
		return TreeLater.picture == Picture.SWEEPS or slice.get_object() is HeavySlice


## `on_main`'s work as the main thread does it (and any caller on one thread).
static func _on_main_now(work: Callable) -> Variant:
	var was: Array = _begin_on_main()
	var result: Variant = work.call()
	_end_on_main(was)
	return result


## Before work the main thread does in the steps' place; what `_end_on_main` sets back.
static func _begin_on_main() -> Array:
	var held: bool = holding
	var views_held: bool = ViewLater.holding
	# What the steps told the views so far is heard first, and what they asked of the tree is done,
	# so the work meets the tree as it would outside the steps (a body entered in play there is in
	# it, one that left is out of it), and the views hear the work's events at once, in order. Only
	# the frees wait for the tick's close: a body that died in the steps is in play to their end.
	# Asked by the tick's own thread, all of this is done here in its place: the steps' flags are
	# this thread's until it is done (the asker is parked and reads none meanwhile), so the kept
	# calls, the tree's changes and the work compute what they do on one thread. The same for an
	# `on_main` the main thread asks itself beside a parked step (a test's `TickThread.park`).
	var steps_thread: int = holding_for
	var in_its_place: bool = steps_thread != ANYONE and steps_thread != OS.get_thread_caller_id() and flags_to.is_valid()
	if in_its_place:
		flags_to.call(OS.get_thread_caller_id())
	ViewLater.run()
	_make(true)
	# Kept as it was for the work's end: an `on_main` asked inside another's work leaves the outer
	# one running (R2's check reads it, core/sim/sim_doors.gd).
	var was_running: bool = on_main_running
	on_main_running = true
	on_main_calls += 1
	return [held, views_held, steps_thread, in_its_place, was_running]


static func _end_on_main(was: Array) -> void:
	if after_main.is_valid():
		after_main.call()
	if was[3]:
		flags_to.call(was[2])
	on_main_running = was[4]
	holding = was[0]
	ViewLater.holding = was[1]


## The one way the simulation lays or frees part of a world in play (open-world OW10a, a biome's pieces
## laid round the players; core/sim/README.md, "Laying"): `work` lays the grid's layers and the
## layouts, so it runs on the main thread with the tick parked, never in a step. Asked while a tick
## is under way (`ticking`: its open's commands, its steps, on any thread) it waits for that tick's
## close (`run_layings`, the Tick's, after the steps' views and tree changes), the same on every
## machine; asked between ticks (a test, a restore's caller) it runs at once. The same work asked
## twice in a tick runs once.
static func lay(work: Callable) -> void:
	if not ticking:
		_lay_now(work)
		return
	if not _layings.has(work):
		_layings.append(work)


## True while a laying waits for the close (`lay`).
static func layings_waiting() -> bool:
	return not _layings.is_empty()


## The layings asked in the tick made, in order (the Tick's, at its close, the steps done; a laying
## asked by one of them joins them).
static func run_layings() -> void:
	var at: int = 0
	while at < _layings.size():
		var work: Callable = _layings[at]
		at += 1
		_lay_now(work)
	_layings.clear()


## Every laying waiting dropped (the Tick leaving: no close comes).
static func drop_layings() -> void:
	_layings.clear()


static func _lay_now(work: Callable) -> void:
	if work.is_valid():
		work.call()


## True when a change the caller asks for now is kept until the steps' end: the Tick's steps run
## (`holding`), and, while they run on the tick's own thread, the caller is that thread
## (`holding_for`; perf plan T4-11d: a node the main thread frees, adds or removes meanwhile is
## changed at once, never appended to the tick's lists). What the simulation asks in place of
## `holding`.
static func held() -> bool:
	return holding and (holding_for == ANYONE or OS.get_thread_caller_id() == holding_for)


## Free `node`: outside the steps at once (`queue_free`: the engine deletes it at the physics step's
## end); in them it stays in play to their end and is gone at the tick's close (`run`: out of the
## tree in its place in the order, then deleted). Asked while the close makes its changes (by an
## exit it runs), it is gone in that close too.
static func free_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if not held() and not _running:
		if frees_owed:
			_owed[node] = true
			return
		node.queue_free()
		return
	for at in _nodes.size():
		if _nodes[at] == node and _kinds[at] == FREE:
			return
	_ask(FREE, node, null)


## The nodes owed a free in the threaded mode (`frees_owed`) freed now, in the order asked: each out
## of its parent (its exit runs), then deleted, as the engine's deletion does them. The Tick's, on the
## main thread with the steps parked, after a tick's close and as the mode ends.
static func free_owed() -> void:
	if _owed.is_empty():
		return
	var nodes: Array[Node] = _owed.keys()
	_owed.clear()
	for node in nodes:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.free()


## Whether a node is owed a free (`frees_owed`): the main thread's to ask.
static func owes() -> bool:
	return not _owed.is_empty()


## True for a node on its way out outside the steps: queued for deletion by the engine, or owed a
## free in the threaded mode (`frees_owed`). What the simulation's tools ask in place of
## `is_queued_for_deletion()`.
static func is_freeing(node: Node) -> bool:
	return node.is_queued_for_deletion() or _owed.has(node)


## Free `node` as `free()` does, at once for the simulation: outside the steps (or for a node out of
## the tree) it is freed now; in them, a node still in the tree (one removed in these steps) is gone
## for the simulation at once (`is_gone`, as a freed node is to `is_instance_valid`) and freed after
## them, once it has left the tree.
static func free_at_once(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if not held() or not node.is_inside_tree():
		node.free()
		return
	if not _gone.has(node):
		_gone[node] = true
		_ask(FREE, node, null)


## True for a freed node, and for one freed at once in these steps (`free_at_once`): what the
## simulation asks of a node it keeps, in place of `not is_instance_valid(value)`.
static func is_gone(value: Variant) -> bool:
	if not is_instance_valid(value):
		return true
	return not _gone.is_empty() and value is Node and _gone.has(value)


## Add `node` under `parent`: after the steps if they are running (it is in play at once: `in_play`),
## else at once.
static func add(parent: Node, node: Node) -> void:
	if not held():
		parent.add_child(node)
		return
	_leaving.erase(node)
	_entering[node] = true
	_ask(ADD, node, parent)


## Take `node` out of its parent: after the steps if they are running (it is out of play at once),
## else at once.
static func remove(node: Node) -> void:
	if not held():
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		return
	if _entering.erase(node):
		# Added and removed within the same steps: the add is taken back.
		for at in range(_nodes.size() - 1, -1, -1):
			if _nodes[at] == node and _kinds[at] == ADD:
				_kinds.remove_at(at)
				_nodes.remove_at(at)
				_parents.remove_at(at)
				break
		if not node.is_inside_tree():
			# It never joins the tree.
			return
	_leaving[node] = true
	for at in _nodes.size():
		if _nodes[at] == node and _kinds[at] == REMOVE:
			# Its removal is asked already (it was removed, added again, and is removed again).
			return
	_ask(REMOVE, node, null)


## True while `node` is in the game: in the tree and not taken out during these steps, or added during
## them. What the simulation asks of a body it may meet in the steps, in place of `is_inside_tree()`.
static func in_play(node: Node) -> bool:
	# The common case first: a node in the tree, with nothing removed in these steps.
	if node.is_inside_tree():
		return _leaving.is_empty() or not _leaving.has(node)
	return not _entering.is_empty() and _entering.has(node)


## True when no node was added or taken out during these steps: `in_play` is then `is_inside_tree()`
## (what the native target refresh asks, `ShotKernel.refresh_targets`).
static func settled() -> bool:
	return _entering.is_empty() and _leaving.is_empty()


## How many nodes were added during these steps (in play, not yet in the tree).
static func entering() -> int:
	return _entering.size()


## How many changes wait for the steps' end.
static func waiting() -> int:
	return _kinds.size()


## Makes every change asked for during the steps, in order (the Tick's, at the tick's close). A node
## freed leaves the tree in its place in the order, its exit run then (a dead body's id closes), and
## is deleted once every change is made, as the engine would delete it, but before the next tick
## (the engine deletes at the physics step's end, after the step's other ticks when it runs several:
## a live replay catching up). A free its exit asks is made in this run too.
static func run() -> void:
	_make(false)


## The changes made: all of them at the tick's close (`run`); for an `on_main`'s work, in the steps,
## all but the frees (`frees_wait`), which wait for the close, as a body that dies stays in play to
## the end of its tick: asked again, in their order, after what was asked before the work.
static func _make(frees_wait: bool) -> void:
	holding = false
	if _running:
		# Asked by an exit this run makes: the lists are being worked through.
		push_error("TreeLater: the tree's changes asked to run again while they run (core/sim/tree_later.gd)")
		return
	if _kinds.is_empty():
		return
	_running = true
	var freed: Array[Node] = []
	var kept: Array[Node] = []
	var at: int = 0
	while at < _kinds.size():
		var node: Node = _nodes[at]
		at += 1
		if not is_instance_valid(node):
			continue
		match _kinds[at - 1]:
			FREE:
				if _gone.has(node):
					# Freed at once for the simulation: out of the tree by now (its removal came first).
					if node.get_parent() != null:
						node.get_parent().remove_child(node)
					node.free()
				elif frees_wait:
					kept.append(node)
				else:
					# Out of play now, its exit run here; deleted after the other changes (a node
					# added under it meanwhile goes with it, as it went with a queued parent).
					if node.get_parent() != null:
						node.get_parent().remove_child(node)
					freed.append(node)
			ADD:
				var parent: Node = _parents[at - 1]
				var goes: bool = not freed.is_empty() and is_instance_valid(parent) and _goes_with(parent, freed)
				if is_instance_valid(parent) and node.get_parent() == null and not goes:
					parent.add_child(node)
				elif node.has_method(&"tree_refused"):
					# Its parent is gone (or it was put somewhere since): it leaves the play it entered.
					node.call(&"tree_refused")
				if goes and is_instance_valid(node) and node.get_parent() == null:
					# Under a node freed in this run: it goes with it, never in the tree.
					parent.add_child(node)
			REMOVE:
				if node.get_parent() != null:
					node.get_parent().remove_child(node)
	_running = false
	_kinds.clear()
	_nodes.clear()
	_parents.clear()
	_entering.clear()
	_leaving.clear()
	_gone.clear()
	for node in freed:
		# A child of one freed before it went with it.
		if is_instance_valid(node):
			node.free()
	for node in kept:
		_ask(FREE, node, null)


## True when `node` or one of its parents is among `freed` (out of the tree, to be deleted).
static func _goes_with(node: Node, freed: Array[Node]) -> bool:
	var at: Node = node
	while at != null:
		if freed.has(at):
			return true
		at = at.get_parent()
	return false


static func _ask(kind: int, node: Node, parent: Node) -> void:
	_kinds.append(kind)
	_nodes.append(node)
	_parents.append(parent)

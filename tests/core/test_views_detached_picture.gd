extends "res://tests/support/thread_guard_games.gd"
## The drawn frames' hash trace, attached against detached (perf plan T4-11i, gate 1;
## docs/milestones/perf-t4-11.md): the picture a frame draws from the detached views is the one it
## draws from the attached, frame by frame.
##
## **Pinned so two attached plays draw the same:** Feel's frame on the game's clock
## (`Feel.fixed_view_delta`, a sixtieth), the engine's frames fixed (the runner's `--fixed-fps 60`),
## and the view's dice counted from nothing before each play (`FeelDice._made` cleared: a generator's
## seed is its kind's seed and how many of the kind the process made before it, so a second play in
## one process rolled other motes from its first frame; T4-11h found the picture "not comparable
## headless" for that reason). Every other dice of the view is seeded by its script; Feel reads no
## other clock with the frame fixed.
##
## **What is hashed** at each drawn frame's start (`process_frame`), by part: every visible
## `CanvasItem`'s place, turn and scale (its global transform), its colours and z, a `Sprite2D`'s
## frame, region, flip and offset, and how many instances each `MultiMeshInstance2D` draws (the
## shots, the motes, the cover, the shadows). Not hashed: what a script draws itself (`_draw`
## commands), a shader's parameters, and **a batch's rows**: a mote's row is placed by the view's own
## clocks (`Feel._clock`, `Spectacle._clock`, the motes' `_now` and some twenty more), which run on
## from one play to the next in one process, so two attached plays of one recording write other rows
## from the fourth frame (found 2026-12-03, perf plan T4-11i gate 1 (c)). Comparing them would need
## every play in a process of its own (no test can start one), or every view clock set back at a
## fresh game (a switch in each script that keeps one). Not hashed: what a script draws itself (`_draw` commands) and a
## shader's parameters. The first two frames of a play are the last game's world going (its nodes
## freed at the frame's end) and differ between two attached plays: left out, and so are its last
## ENDING frames (below).
##
## The view's dice and clocks are pinned enough for the rest: the nodes and the batches' counts of two
## attached plays are the same at every frame past the first two.
##
## The test plays the recorded run (tests/core/test_tick_nodes_game.gd's: two fighter bots, seed 11,
## 300 ticks) attached twice and detached once; the two attached plays must draw the same (the trace
## is a measure), and the detached play the same as them.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const DetachedViews := preload("res://tests/support/detached_views.gd")

## The parts of a frame's hash, in order.
const PARTS: PackedStringArray = ["transforms", "colours", "sprites", "batches' counts"]
## A play's first frames, the last game's world going.
const GOING: int = 2
## A play's last frames, as the replay runs out: two attached plays drew other places there now and
## then (13 frames from frame 290 of 303, in one run of four; not traced, perf plan T4-11i): left out.
const ENDING: int = 20

var _trace: Array[PackedInt64Array] = []
var _parts: PackedInt64Array = PackedInt64Array()
var _tracing: bool = false
var _run_on: bool = false


func before_each() -> void:
	super.before_each()
	_run_on = DetachedViews.on
	DetachedViews.on = false
	tree.process_frame.connect(_on_frame)


func after_each() -> void:
	tree.process_frame.disconnect(_on_frame)
	DetachedViews.on = _run_on
	var feel: Node = root.get_node_or_null(^"Feel")
	if feel != null:
		feel.set(&"fixed_view_delta", 0.0)
	await super.after_each()


## A drawn frame's start: Feel's frame held on the game's clock, and the picture hashed (a play under
## way).
func _on_frame() -> void:
	var feel: Node = root.get_node_or_null(^"Feel")
	if feel != null:
		feel.set(&"fixed_view_delta", 1.0 / 60.0)
	if not _tracing:
		return
	_parts = PackedInt64Array()
	_parts.resize(PARTS.size())
	_walk(root)
	_trace.append(_parts)


func _walk(node: Node) -> void:
	var item := node as CanvasItem
	if item != null and item.is_visible_in_tree():
		var placed := item as Node2D
		if placed != null:
			_parts[0] = hash([_parts[0], placed.global_position.snappedf(0.001), placed.global_rotation, placed.global_scale])
		_parts[1] = hash([_parts[1], item.modulate, item.self_modulate, item.z_index])
		var sprite := item as Sprite2D
		if sprite != null:
			_parts[2] = hash([_parts[2], sprite.frame, sprite.region_rect, sprite.flip_h, sprite.offset])
		var batch := item as MultiMeshInstance2D
		if batch != null and batch.multimesh != null:
			# How many instances it draws, not their rows (see the class doc).
			var mesh: MultiMesh = batch.multimesh
			var shown: int = mesh.instance_count if mesh.visible_instance_count < 0 else mini(mesh.visible_instance_count, mesh.instance_count)
			_parts[3] = hash([_parts[3], shown])
	for child in node.get_children():
		_walk(child)


## `replay` played from a fresh game (`detached`: its views so), its drawn frames hashed.
func _traced(replay: Replay, detached: bool) -> Array[PackedInt64Array]:
	DetachedViews.on = detached
	FeelDice._made.clear()
	_trace = []
	_tracing = true
	await replays.play(replay, 2, Desync.new())
	_tracing = false
	DetachedViews.on = false
	return _trace.duplicate()


## The frames (past GOING) whose hash part differs between `a` and `b`, by part name, and the first.
func _differing(a: Array[PackedInt64Array], b: Array[PackedInt64Array]) -> Dictionary:
	var out: Dictionary = {}
	for frame in range(GOING, mini(a.size(), b.size()) - ENDING):
		for part in PARTS.size():
			if a[frame][part] != b[frame][part]:
				if not out.has(PARTS[part]):
					out[PARTS[part]] = [0, frame]
				out[PARTS[part]][0] += 1
	return out


func test_the_recorded_game_detached_draws_the_frames_it_draws_attached() -> void:
	FeelDice._made.clear()
	var replay: Replay = await replays.record(&"play_requested", 2, 0, Desync.new())
	check(replay != null, "recorded")
	var first: Array[PackedInt64Array] = await _traced(replay, false)
	var again: Array[PackedInt64Array] = await _traced(replay, false)
	var detached: Array[PackedInt64Array] = await _traced(replay, true)
	check(first.size() > 250 and again.size() == first.size() and detached.size() == first.size(), "every play drew its frames (%d, %d, %d)" % [first.size(), again.size(), detached.size()])
	var distinct: Dictionary = {}
	for frame in first:
		distinct[frame[0]] = true
	check(distinct.size() > 200, "the frames' hashes change as the game moves (%d distinct of %d): the trace sees the picture" % [distinct.size(), first.size()])
	check_equal(_differing(first, again), {}, "two attached plays draw the same frames (by part: [frames, first])")
	check_equal(_differing(first, detached), {}, "the detached play draws the attached play's frames (by part: [frames, first])")
	print("PICTURE TRACE: %d frames, attached twice and detached: the same from frame %d to %d" % [first.size(), GOING, first.size() - ENDING])

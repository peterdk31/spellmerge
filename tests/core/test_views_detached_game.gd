extends "res://tests/support/thread_guard_games.gd"
## The game with every view detached (perf plan T4-11h, docs/milestones/perf-t4-11.md;
## `Tick.detach_views`, tests/support/detached_views.gd), the tick on the main thread. Two real games,
## as the tick's thread guard plays them (tests/support/thread_guard_games.gd): the recorded run of
## tests/core/test_tick_nodes_game.gd (two fighter bots, seed 11, 300 ticks) and the four-bot smoke
## run's recording. Each is played attached first (the game today), then its recording detached:
##
## - **The game computes the same:** the detached run's state hash equals the attached one's at
##   every tick. Detaching changes only what the frame reads; a tick that parted would be a frame
##   writing the simulation.
## - **The views answer as the simulation does** (tests/support/views_now.gd): at each drawn frame's
##   start every detached view is compared with the simulation as it is then. On one thread nothing
##   of the simulation changes between the close and the frame, so a line is a view handed over too
##   early or a member its copy misses: each is held in KNOWN by name (none today), and a new one
##   fails the test with its first frame and values. The one difference allowed is a body freed
##   after the close (FREED_AFTER_CLOSE, listed for the step that makes a dying body leave play at
##   the close), in a frame where an open id of the detached table has its node freed.
## - **The picture is not compared here:** headless, two attached runs of one recording already draw
##   their flashes, motes and looks differently (Feel and the looks read real time and dice of the
##   frame's own), even with Feel's frame fixed at a sixtieth and the dice seeded; the views'
##   answers above are what the picture is made from.
## - **R3 held:** the recorded game played detached in the Tick's waited mode (the steps on the
##   tick's own thread): no hand-over is told by `SimDoors.handed` and no door by `SimDoors.called`,
##   and the hash is the same.
##
## Every view stays detached for the whole of a detached game (a run's start, the hub's world
## swapped for the run's, the bodies made and freed): checked at every frame.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const DetachedViews := preload("res://tests/support/detached_views.gd")
const ViewsNow := preload("res://tests/support/views_now.gd")

## The differences of a detached view from the simulation at a frame's start allowed, "view: member"
## to why (none: every view answers as the simulation but in the frames below).
const KNOWN: Dictionary[String, String] = {}
## **A body freed after the close** (perf plan T4-11h, listed): `TreeLater.run` frees a body the
## steps freed with `queue_free`, and the engine frees it at its flush after the physics step, after
## the close's hand-overs: its `_exit_tree` closes its id and lets go of its rows in the spell
## runtime and the shots (its anchor) then. Attached, the next frame sees it gone; detached, the
## views hold it one drawn frame more (its node answers null), until the next close. A later step
## makes a dying body leave play at the close (as `leave_play` does), which ends it. In a frame where
## the detached actor table holds an open id whose node is queued for deletion or freed
## (`ViewsNow.freed_after_close`) these members (the ones the four-bot recording shows) may differ
## and are counted under FREED; anything else fails.
const FREED: String = "freed after the close: "
const FREED_AFTER_CLOSE: Array[String] = ["ActorsView: _open", "ActorsView: _team", "ActorsView: _ramp", "ActorsView: _node", "ActorsView: _birth",
		"ActorsView: places", "ActorsView: radii", "ActorsView: body_flags", "ActorsView: _high", "ActorsView: _count", "ShotView: _anchors",
		"SpellsView: _cooldown", "SpellsView: _wind_due", "SpellsView: _installed", "SpellsView: _aim_origin", "SpellsView: _aim_dir",
		"SpellsView: _aim_seen", "SpellsView: _profiles", "SpellsView.poses: _pose_start", "SpellsView.poses: aims"]

## What the frames of a game under way saw: by "view: member", [frames it differed in, first frame,
## first line].
var _now: Dictionary[String, Array] = {}
## The views found attached in a detached game, by the frame first seen.
var _attached: Dictionary[String, int] = {}
var _frame: int = 0
var _watching: bool = false
var _detached_game: bool = false
var _told: Array[String] = []
## The frames each freed body was held in by a detached view (FREED_AFTER_CLOSE), by its node's id.
var _freed_frames: Dictionary[int, int] = {}
## The switch as the run had it (`--detached` runs the whole suite detached): put back after each
## test, so the files after this one stay detached; the attached runs here are attached either way.
var _run_on: bool = false


func before_each() -> void:
	super.before_each()
	_run_on = DetachedViews.on
	DetachedViews.on = false


func after_each() -> void:
	_stop_watching()
	# Before the fresh game: it is made as the run asks.
	DetachedViews.on = _run_on
	SimDoors.told = Callable()
	await super.after_each()


## Each drawn frame of the game to come is looked at (`_on_frame`); `detached`: its views must be.
func _watch(detached: bool) -> void:
	_now = {}
	_attached = {}
	_freed_frames = {}
	_frame = 0
	_detached_game = detached
	DetachedViews.on = detached
	if not _watching:
		tree.process_frame.connect(_on_frame)
		_watching = true


func _stop_watching() -> void:
	if _watching:
		tree.process_frame.disconnect(_on_frame)
		_watching = false


## A drawn frame's start: (detached) the views against the simulation.
func _on_frame() -> void:
	_frame += 1
	# Only once the detached game is made (its first frames are the last game's going).
	if not _detached_game or not game_tick().views_detached:
		return
	for view in DetachedViews.attached_left(root):
		if not _attached.has(view):
			_attached[view] = _frame
	var lines: PackedStringArray = ViewsNow.differences(root)
	var freed_nodes: PackedInt64Array = ViewsNow.freed_after_close(root) if not lines.is_empty() else PackedInt64Array()
	var freed: bool = not freed_nodes.is_empty()
	for node_id in freed_nodes:
		_freed_frames[node_id] = _freed_frames.get(node_id, 0) + 1
	for line in lines:
		var key: String = line.get_slice(": ", 0) + ": " + line.get_slice(": ", 1)
		if freed and FREED_AFTER_CLOSE.has(key):
			key = FREED + key
		if not _now.has(key):
			_now[key] = [0, _frame, line]
		_now[key][0] = int(_now[key][0]) + 1


## The views' differences of the game just played: printed, and each not in KNOWN fails.
func _hold_views(game: String) -> void:
	check(_frame > 100, "%s: its frames were looked at (%d)" % [game, _frame])
	check(_attached.is_empty(), "%s: every view stayed detached (found attached, by frame: %s)" % [game, _attached])
	# A body freed after the close is gone from the views at the next close: one drawn frame, two
	# where a frame ran no tick.
	for node_id: int in _freed_frames:
		check(_freed_frames[node_id] <= 2, "%s: a freed body is held by the detached views for %d frames (at most 2)" % [game, _freed_frames[node_id]])
	if not _freed_frames.is_empty():
		print("VIEWS NOW: %s: %d bodies freed after the close, held by the views for %s frames" % [game, _freed_frames.size(), _freed_frames.values()])
	var keys: Array = _now.keys()
	keys.sort()
	for key: String in keys:
		print("VIEWS NOW: %s: %s in %d of %d frames, first at frame %d: %s" % [game, key, _now[key][0], _frame, _now[key][1], _now[key][2]])
		check(KNOWN.has(key) or key.begins_with(FREED), "%s: a detached view differs from the simulation at a frame's start: %s (in %d of %d frames, first at frame %d: %s)" % [game, key, _now[key][0], _frame, _now[key][1], _now[key][2]])
	for key: String in KNOWN:
		if not _now.has(key):
			print("VIEWS NOW: %s: %s no longer differs (KNOWN may lose it if no game shows it)" % [game, key])


func test_the_recorded_game_detached_computes_the_same_and_its_views_answer_as_the_simulation() -> void:
	var recorded := Desync.new()
	var replay: Replay = await replays.record(&"play_requested", 2, 0, recorded)
	check(replay != null, "recorded")
	_watch(true)
	var detached := Desync.new()
	await replays.play(replay, 2, detached)
	_stop_watching()
	check(replays.problems.is_empty(), "the replays played out: %s" % ", ".join(replays.problems))
	check_equal(Desync.first_parting(recorded, detached), -1, "the detached run's state hash equals the attached one's at every tick (the first tick that parts)")
	_hold_views(GAME)


func test_the_four_bot_recording_detached_computes_the_same_and_its_views_answer_as_the_simulation() -> void:
	var recording: Replay = await smoke_live()
	check(smoke_live_failures().is_empty(), "the four bots win attached: %s" % "; ".join(smoke_live_failures()))
	_watch(true)
	var detached := Desync.new()
	await play_smoke(false, false, -1, detached, recording)
	_stop_watching()
	check(smoke_failures.is_empty(), "the four bots win the recording played detached: %s" % "; ".join(smoke_failures))
	check(smoke_whole(detached), "both runs were hashed tick by tick to the end (%d and %d ticks)" % [smoke_live_hashes().hashes.size(), detached.hashes.size()])
	check_equal(smoke_parting(detached), -1, "the detached run's state hash equals the attached one's at every tick both played (the first tick that parts)")
	_hold_views(SMOKE)


func test_the_recorded_game_detached_and_waited_hands_over_on_the_main_thread_alone() -> void:
	if not has_threads():
		return
	var recorded := Desync.new()
	# On one thread first: the looks' texture pages are made there (test_tick_thread_guard.gd's header).
	var replay: Replay = await replays.record(&"play_requested", 2, 0, recorded)
	_told = []
	SimDoors.told = func(line: String) -> void: _told.append(line.get_slice("\n", 0))
	DetachedViews.on = true
	replays.waited = true
	var waited := Desync.new()
	watch_waits()
	await replays.play(replay, 2, waited)
	waits_done()
	var thread: TickThread = game_tick().thread
	check(thread != null and thread.handed >= TICKS and not thread.is_lost(), "the waited run's steps ran on the tick's thread")
	check(DetachedViews.attached_left(root).is_empty(), "its views were detached: %s" % DetachedViews.attached_left(root))
	check_equal(Desync.first_parting(recorded, waited), -1, "the detached waited run's state hash equals the attached one's at every tick (the first tick that parts)")
	check_equal(_told, [] as Array[String], "no hand-over and no door was called by the wrong thread (R3, R2)")


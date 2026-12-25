extends "res://tests/support/suite.gd"
## The run's kind in a replay (chamber runs CH1c, docs/milestones/chamber-runs.md, "The run's kind in
## replays and online"): a recording of each kind of run plays back as its kind, hash for hash, on a
## machine whose own next run is the default's, and live, as an online guest plays the host's.
## Each run takes seconds:
# unit-test-shards: 2

const ReplayRun := preload("res://tests/support/replay_run.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")

const TICKS: int = 90

var _run: ReplayRun
## What each fresh game's own next run is, as `_at_fresh` sets it.
var _own: StringName = FlowScript.DEFAULT_RUN_ID


func before_each() -> void:
	_own = FlowScript.DEFAULT_RUN_ID
	_run = ReplayRun.new(tree)
	_run.ticks = TICKS
	_run.run_seed = 0x5eed
	_run.at_fresh = _at_fresh


func after_each() -> void:
	_run.at_fresh = Callable()
	await _run.fresh()


## Both kinds are in every game's registry; which one it would play by itself is `_own`.
func _at_fresh() -> void:
	PinnedRun.pin(root.get_node("Registry"), ARENA)
	root.get_node("Flow").set(&"run_id_to_play", _own)


func _kind() -> StringName:
	return root.get_node("Flow").get(&"run_id_to_play") as StringName


func test_a_recording_of_each_kind_replays_as_its_kind() -> void:
	for kind: StringName in [PinnedRun.room_id(ARENA), FlowScript.DEFAULT_RUN_ID] as Array[StringName]:
		_own = kind
		var recorded := Desync.new()
		var replay: Replay = await _run.record(&"play_requested", 1, 0, recorded)
		var start: StringName = root.get_node("Flow").get(&"room_id")
		check_equal(RunKinds.id_at(replay.rules.run, root.get_node("Registry")), kind, "%s: the header names it" % kind)
		# The machine that plays it would play the other.
		_own = PinnedRun.room_id(ARENA) if kind == FlowScript.DEFAULT_RUN_ID else FlowScript.DEFAULT_RUN_ID
		var played := Desync.new()
		await _run.play(Replay.from_bytes(replay.to_bytes()), 1, played)
		check_equal(_kind(), kind, "played as its kind")
		check_equal(root.get_node("Flow").get(&"room_id"), start, "%s: in the same start room" % kind)
		check_equal(Desync.first_parting(recorded, played), -1, "%s: the same at every tick" % kind)
	for problem in _run.problems:
		check(false, problem)


func test_a_guest_makes_the_hosts_kind() -> void:
	_own = PinnedRun.room_id(ARENA)
	var recorded := Desync.new()
	var replay: Replay = await _run.record(&"play_requested", 1, 0, recorded)
	_own = FlowScript.DEFAULT_RUN_ID
	var arrive := PackedInt32Array()
	for i in replay.tick_count():
		arrive.append(i + 3)
	await _run.play_live(replay, arrive, Desync.new(), PackedInt32Array(), [] as Array[Vector2i])
	check_equal(_kind(), PinnedRun.room_id(ARENA), "the guest made the host's run")
	check_equal(root.get_node("Flow").get(&"room_id"), PinnedRun.room_id(ARENA), "in its room")
	for problem in _run.problems:
		check(false, problem)


## A header that names a run this game has not starts nothing, and says so.
func test_a_kind_the_registry_has_not_starts_nothing() -> void:
	await _run.fresh()
	var replay := Replay.new()
	replay.build = Replay.build_of()
	replay.content = Replay.content_of(root.get_node("Registry"))
	replay.start = &"play_requested"
	replay.seats = 1
	replay.rules.run = SessionRules.MAX_RUN
	root.get_node("Frames").call("play", replay)
	check(root.get_node("Flow").get(&"world") == null, "no run starts")
	check_equal(_kind(), FlowScript.DEFAULT_RUN_ID, "and the game's own next run is kept")

extends "res://tests/support/suite.gd"
## A body that dies leaves play at the tick's close (core/sim/tree_later.gd, `run`; gameplay/actor/
## README.md, "A body that dies"): by the time the next tick opens its id is closed and it is out of
## every table, however many ticks the physics step runs. The engine deletes a node it was asked to
## free at the end of a physics step, and a live replay or an online client catching up runs up to
## three ticks in one (`Tick.step_physics`, `LiveFeed.CATCH_UP`): a body that died in the first of
## them lived on through the others while its node waited for the engine, so the game hung on how
## many ticks a physics step ran (found 2026-12-02, docs/milestones/perf-t4-11.md, T4-11k).
##
## A fight of two fighter bots in a pinned arena (seed 11, six deaths in 600 ticks) is recorded, then
## its recording is played live from a fresh game twice, every tick there from the start: once one
## tick a physics step, once three (the feed's catch-up), each tick's state hashed at the tick's close
## (`Tick.ticked`). The two are the same game at every tick (before the change they parted at the
## first death that was not a step's last tick, and a later death never came). And a snapshot taken
## at the close of a tick a body died in holds no dead body, a restore brings none back, and the game
## plays on as the whole one.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const ReplayRun := preload("res://tests/support/replay_run.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## The fight: two fighter bots in the crypt's first arena, its enemies there from the start.
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const TICKS: int = 600
const SEED: int = 11
## The ticks a physics step runs in the catch-up play (`LiveFeed.CATCH_UP`).
const CATCH_UP: int = 3

var _run: ReplayRun
## The fight's recording, made once for the file.
var _recorded: Replay = null

## The play under way: its hashes (one capture a tick played), the ticks played, the ticks the
## physics step under way ran so far, and the deaths (the tick's index and its place in its step).
var _into: Desync = null
var _frames: Node = null
var _tick: TickScript = null
var _played: int = 0
var _in_step: int = 0
var _deaths: Array[Vector2i] = []
## The names of the bodies that died in the tick under way.
var _dead: Array[StringName] = []
## With `_snapshot_wanted`: the snapshot taken at the close of the first tick a body died in, and
## that tick's index.
var _snapshot_wanted: bool = false
var _snapshot: Snapshot = null
var _snapshot_tick: int = -1
var _snapshot_dead: Array[StringName] = []


## The feed of a live play with every tick of `host` there from its first step, run `per_step` a
## physics step (the last step what is left).
class AllThere:
	extends LiveFeed
	var host: Replay
	var per_step: int = 1
	var at_pump: Callable

	func pump() -> void:
		for at in range(replay.tick_count(), host.tick_count()):
			replay.add_tick_bytes(host.tick_bytes(at))
		closed = true
		at_pump.call()

	func ticks_to_run(_ahead: int) -> int:
		return per_step


func before_each() -> void:
	_run = ReplayRun.new(tree)
	_run.ticks = TICKS
	_run.run_seed = SEED
	_run.room = ARENA


func after_each() -> void:
	await _run.fresh()


## The fight's recording, made once for the file.
func _recording() -> Replay:
	if _recorded == null:
		_recorded = await _run.record(&"play_requested", 2, 0, Desync.new())
		check(_recorded != null and _recorded.tick_count() == TICKS, "the fight was recorded")
	return _recorded


func test_a_fight_computes_the_same_one_or_three_ticks_a_physics_step() -> void:
	var replay: Replay = await _recording()
	if replay == null:
		return
	var one := Desync.new()
	await _play_live(replay, 1, one)
	var one_deaths: Array[Vector2i] = _deaths.duplicate()
	var three := Desync.new()
	await _play_live(replay, CATCH_UP, three)
	for problem in _run.problems:
		check(false, problem)
	check_equal(one.hashes.size(), TICKS, "one tick a step: every tick hashed")
	check_equal(three.hashes.size(), TICKS, "three ticks a step: every tick hashed")
	check(not one_deaths.is_empty(), "bodies died in the fight (%d)" % one_deaths.size())
	check_equal(_deaths.size(), one_deaths.size(), "as many died three ticks a step")
	var early: int = 0
	for death in _deaths:
		if death.y < CATCH_UP - 1:
			early += 1
	check(early > 0, "a body died before a step's last tick (%d of %d), so the step's other ticks ran after its death" % [early, _deaths.size()])
	var parting: int = Desync.first_parting(one, three)
	if parting < 0:
		return
	# Again, keeping the parting tick's leaves, so the report names the members.
	var one_again := Desync.new(parting)
	await _play_live(replay, 1, one_again)
	var three_again := Desync.new(parting)
	await _play_live(replay, CATCH_UP, three_again)
	check(false, "three ticks a physics step part from one at tick %d (deaths at %s): %s" % [parting, one_deaths, Desync.compare(one_again, three_again)])


func test_a_snapshot_at_the_close_of_a_death_holds_no_dead_body() -> void:
	var replay: Replay = await _recording()
	if replay == null:
		return
	_snapshot_wanted = true
	await _play_live(replay, 1, Desync.new())
	_snapshot_wanted = false
	check(_snapshot != null, "a snapshot was taken at the close of a tick a body died in")
	if _snapshot == null:
		return
	for body in _snapshot.bodies:
		check(not _snapshot_dead.has(body.name), "the snapshot after tick %d holds no body that died in it (%s, %s)" % [_snapshot_tick, body.name, body.area])
	# Restored into a fresh game: no dead body comes back, and the game plays on as the whole one.
	var whole := Desync.new()
	await _run.play(replay, 0, whole)
	_run.at_restore = _check_restored
	var resumed := Desync.new()
	await _run.resume(replay, _snapshot, _snapshot_tick, 0, resumed)
	_run.at_restore = Callable()
	for problem in _run.problems:
		check(false, problem)
	var from: int = _snapshot_tick + 1
	check_equal(resumed.hashes.size(), whole.hashes.size() - from, "it played on from tick %d to the end" % from)
	# Spells parts for a few ticks, as it does from a snapshot taken after the engine deleted the
	# body (one tick a physics step, before this change too): the dash that killed it keeps the body
	# it struck (`_passes[..].struck`), a freed node a snapshot cannot hold, until the dash ends.
	# Every other area plays on as the whole game at every tick, and Spells too once the dash is over.
	for at in resumed.hashes.size():
		var played: Dictionary = resumed.hashes[at]
		var as_whole: Dictionary = whole.hashes[from + at]
		var parted: PackedStringArray = PackedStringArray()
		for area: String in as_whole:
			if area != "Spells" and as_whole[area] != played.get(area):
				parted.append(area)
		if not parted.is_empty():
			check(false, "restored after tick %d, the game parts from the whole one at tick %d in %s" % [_snapshot_tick, from + at, ", ".join(parted)])
			break
	if not resumed.hashes.is_empty():
		var last: int = resumed.hashes.size() - 1
		check_equal(resumed.hashes[last].get("Spells"), whole.hashes[from + last].get("Spells"), "Spells plays on as the whole game's by the end")


## Right after the snapshot is restored: no body in play died in its tick, and none is dying.
func _check_restored() -> void:
	var table: ActorsScript = (root.get_node("Tick") as TickScript).actors
	var ids := PackedInt32Array()
	for at in table.open_ids(ids):
		var body := table.node_of(ids[at]) as Actor
		if body != null:
			check(not body.is_dying() and not _snapshot_dead.has(body.name), "restored, actor %d (%s) is no dead body" % [ids[at], body.name])


## `replay` played live from a fresh game, every tick there from the first physics step, `per_step`
## ticks a step: each tick's hashes to `into` at its close.
func _play_live(replay: Replay, per_step: int, into: Desync) -> void:
	await _run.fresh()
	_frames = root.get_node("Frames")
	_tick = root.get_node("Tick") as TickScript
	var bus: EventBus = EventBus.of(root)
	_into = into
	_played = 0
	_in_step = 0
	_deaths = []
	_dead = []
	_snapshot = null
	_snapshot_tick = -1
	_snapshot_dead = []
	_tick.ticked.connect(_on_ticked)
	bus.enemy_died.connect(_on_enemy_died)
	await physics_frame
	var feed := AllThere.new(0, 0)
	feed.host = replay
	feed.replay = Replay.from_bytes(replay.header_bytes())
	feed.per_step = per_step
	feed.at_pump = func() -> void: _in_step = 0
	if not bool(_frames.call("play_live", feed)):
		check(false, "the live replay did not play")
	var steps: int = 0
	while bool(_frames.call("is_playing")) and steps < replay.tick_count() + 10:
		await physics_frame
		steps += 1
	check(not bool(_frames.call("is_playing")), "the live replay ended")
	_tick.ticked.disconnect(_on_ticked)
	bus.enemy_died.disconnect(_on_enemy_died)


func _on_enemy_died(_player: int, enemy: Node, _position: Vector2, _shot: int) -> void:
	if not bool(_frames.call("is_playing")):
		return
	_deaths.append(Vector2i(_played, _in_step))
	_dead.append(enemy.name)


func _on_ticked() -> void:
	if not bool(_frames.call("is_playing")):
		return
	_into.capture(_tick.state_areas())
	if _snapshot_wanted and _snapshot == null and not _dead.is_empty():
		_snapshot = Snapshot.take(_tick.state_areas(), root)
		_snapshot_tick = _played
		_snapshot_dead = _dead.duplicate()
	_dead.clear()
	_played += 1
	_in_step += 1

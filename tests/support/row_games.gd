extends "res://tests/support/thread_guard_games.gd"
## Runs played in rows of ticks (`TickRow`; forced, `Tick.row_ahead`) and recorded, then their recordings played
## one tick at a time on one thread: the state the same wherever a row closed.

const ThreadErrors := preload("res://tests/support/thread_errors.gd")


## Another source's frames, held on for a row's further ticks as a player's are.
class Held:
	extends FrameSource
	var inner: FrameSource

	func _init(source: FrameSource) -> void:
		inner = source

	func fill_frame(frame: InputFrame, delta: float) -> void:
		inner.fill_frame(frame, delta)

	func repeats() -> bool:
		return true


func after_each() -> void:
	TickRow.on = true
	game_tick().row_ahead = 0
	await super.after_each()


## The row under way has run all it was asked for, or stopped by itself (or its steps ask the main thread for work,
## a world swapped: `settle` does it).
func _let_row_end(tick: TickScript) -> void:
	for i in 20000:
		if not tick._close_owed or not tick.row._open or tick.thread._asking:
			return
		OS.delay_usec(100)
	check(false, "the row ends by itself")


## What the last run recorded in rows came to (`_play_in_rows`).
var _rows: Desync = null
var _closed_at: PackedInt32Array = PackedInt32Array()
var _replay: Replay = null
## The ticks its stopped rows left to the next step.
var _left: int = 0


## What plays each seat of a run.
func _player() -> FrameSource:
	return ReplayRun.Scripted.new()


## A run of `seats` scripted players (`_player`) recorded in rows (`ahead` further ticks after each first), for at most `steps` physics steps, hashed
## as every `every`th step's row closed (`_rows`, at `_closed_at` ticks). `at_step(step) -> bool` acts between
## rows, as a HUD would, and says when the run has shown enough.
func _play_in_rows(seats: int, steps: int, every: int, at_step: Callable, ahead: int = 2) -> void:
	replays.threaded = true
	await replays.fresh()
	var tick := game_tick()
	var frames: Node = root.get_node("Frames")
	for seat in seats:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
		frames.call("set_source", seat, Held.new(_player()))
	await tree.physics_frame
	tick.settle()
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	var doors_before: int = SimDoors.found
	watch_waits()
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	frames.call("record", &"play_requested", 0, SEED)
	tick.row_ahead = ahead
	var from: int = tick.opened
	var ran_from: int = tick.row.ran_total
	var left_from: int = tick.row.left_total
	_rows = Desync.new()
	_closed_at = PackedInt32Array()
	var done: bool = false
	for step in steps:
		await tree.physics_frame
		_let_row_end(tick)
		tick.settle()
		var ticks: int = tick.opened - from
		if step % every == every - 1 and (_closed_at.is_empty() or _closed_at[_closed_at.size() - 1] != ticks):
			_closed_at.append(ticks)
			_rows.capture(tick.state_areas())
		if done:
			break
		done = bool(at_step.call(step))
	tick.row_ahead = 0
	tick.settle()
	waits_done()
	OS.remove_logger(errors)
	_replay = frames.call("stop_recording")
	var ran: int = tick.row.ran_total - ran_from
	_left = tick.row.left_total - left_from
	print("TICKS IN A ROW: %d ticks, %d of them after a row's first, %d left to the next step" % [tick.opened - from, ran, _left])
	# (With no row stopped, `ahead` of every `ahead` + 1 ticks.)
	check(ran * (ahead + 2) > (tick.opened - from) * ahead, "most rows ran on after their first tick (%d ticks of %d)" % [ran, tick.opened - from])
	check_equal(_replay.tick_count(), tick.opened - from, "every tick is recorded once")
	check_equal(errors.total(), 0, "nothing is logged: %s %s" % [errors.refused.keys(), errors.others.keys()])
	check_equal(SimDoors.found - doors_before, 0, "no door was called beside open steps")


## The recording of the last run in rows, played a tick at a time on one thread: the same state wherever a row
## closed.
func _check_played_singly() -> void:
	replays.threaded = false
	var plain := Desync.new()
	await replays.play(_replay, 0, plain)
	# (The helper looks for its own recording's pause, at its own ticks.)
	for problem in replays.problems:
		check(problem.contains("the pause menu"), "the recording played out: %s" % problem)
	var single := Desync.new()
	check(not _closed_at.is_empty(), "the state was compared at some rows")
	for ticks in _closed_at:
		single.hashes.append(plain.hashes[ticks - 1])
	var parted: int = Desync.first_parting(single, _rows)
	check_equal(parted, -1, "the run in rows is its recording played a tick at a time (parted at tick %d: %s)" % [_closed_at[parted] if parted >= 0 else -1, Desync.members_parting(single.hashes[parted], _rows.hashes[parted]) if parted >= 0 else PackedStringArray()])


## Seat 0's staff `at` (its second) rebuilt of `cards` by the next tick, each given to its wizard first (`Inventory.set_cards`
## refuses a card it does not own).
func _rebuild(cards: Array[StringName], at: int = 1) -> void:
	var wizard: Actor = root.get_node("Flow").call("get_wizard", 0) as Actor
	for id: StringName in cards:
		EventBus.of(root).emit_signal("dev_give_requested", 0, &"card", id, 1)
	EventBus.of(root).emit_signal("staff_cards_requested", 0, at, cards, wizard.key() if wizard != null else 0, PackedInt32Array())


## The cards seat 0's staff `at` (its second) holds, its empty slots left out.
func _staff_cards(at: int = 1) -> Array[StringName]:
	var wizard: Actor = root.get_node("Flow").call("get_wizard", 0) as Actor
	var held: Array[StringName] = wizard.caster.cards_of(at) if wizard != null else ([] as Array[StringName])
	return held.filter(func(id: StringName) -> bool: return id != &"")

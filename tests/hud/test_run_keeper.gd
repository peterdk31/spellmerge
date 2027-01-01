extends "res://tests/support/suite.gd"
## The keeper of the run in play (hud/panels/run_keeper.gd; run saves RS5): written after the steps a little at a
## time and whole or not at all, by a used slot alone, never for a replay or a trial run; gone with the run's end,
## which is counted once and its Runedust paid once through a stop at any moment.

const EventsScript := preload("res://core/events/events.gd")
const SaveKeeperScript := preload("res://hud/panels/save_keeper.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const PREFIX: String = "user://test_run_keeper_slot_"
const SEED: int = 77


class PlayingFrames extends FramesScript:
	func is_playing() -> bool:
		return true


## A part of the game with something to keep.
class Part extends RefCounted:
	const SAVED: Array[StringName] = [&"room", &"numbers"]
	var room: int = 0
	var numbers: PackedInt32Array = PackedInt32Array()


var _bus: EventsScript
var _slots: SaveSlots
var _keeper: SaveKeeperScript


func before_each() -> void:
	_slots = SaveSlots.new(PREFIX)
	_clean()
	_slots.create(0)
	_start()


func after_each() -> void:
	_stop()
	_clean()


func _clean() -> void:
	for slot in SaveSlots.COUNT:
		_slots.delete(slot)


## The game starts: nothing is known but the files.
func _start() -> void:
	_bus = EventsScript.new()
	_keeper = SaveKeeperScript.new()
	root.add_child(_keeper)
	_keeper.bind(_bus, null, root.get_node("Registry") as SaveKeeperScript.RegistryScript, _slots)
	_keeper.set_process(false)
	_keeper.run.set_process(false)
	_bus.save_slot_chosen.emit(0)


func _stop() -> void:
	if is_instance_valid(_keeper):
		_keeper.free()


## The game is killed: nothing it had under way is written.
func _kill() -> void:
	_keeper.run.set(&"_writing", null)
	_stop()


func _run_in(room: int, run_seed: int = SEED) -> RunCheckpoint:
	var checkpoint := RunCheckpoint.new()
	var start := RunStart.new()
	start.run_id = &"crypt"
	start.run_seed = run_seed
	checkpoint.run = start.told_as()
	checkpoint.take(RunStart.RECORD, start)
	var part := Part.new()
	part.room = room
	part.numbers.resize(3000)
	checkpoint.take(&"part", part)
	return checkpoint


func _frames(count: int) -> void:
	for _i in count:
		_keeper.run._process(0.016)


## The room of the saved run of slot 0 (-1: none).
func _room() -> int:
	var read: RunCheckpoint = _keeper.run.saved(0)
	if read == null:
		return -1
	var part := Part.new()
	check_equal(read.give_back(&"part", part), "", "read")
	return part.room


func _end(run_seed: int = SEED) -> void:
	_bus.run_summary_told.emit([{"seat": 0, "victory": false, "run": &"crypt", "seed": run_seed, "stats": {"rooms": 4}}] as Array[Dictionary])


func test_a_new_room_is_written_after_the_steps_a_little_at_a_time() -> void:
	ViewLater.holding = true
	_bus.run_checkpoint_told.emit(_run_in(2))
	check(not _keeper.run.is_writing(), "nothing in the step")
	ViewLater.run()
	check(_keeper.run.is_writing() and not _slots.run_of(0).exists(), "under way")
	_frames(200)
	check(not _keeper.run.is_writing(), "done")
	check_equal(_room(), 2, "saved")
	_bus.run_checkpoint_told.emit(_run_in(3))
	check_equal(_room(), 2, "the room before stays until the next is whole")
	_frames(200)
	check_equal(_room(), 3, "then the next")


func test_a_stop_while_it_is_written_leaves_the_room_before() -> void:
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	_bus.run_checkpoint_told.emit(_run_in(3))
	_kill()
	_start()
	check_equal(_room(), 2, "the room before")


func test_the_menu_and_the_window_closing_write_what_is_under_way() -> void:
	_bus.run_checkpoint_told.emit(_run_in(2))
	_bus.main_menu_requested.emit(0)
	check_equal(_room(), 2, "the main menu")
	_bus.save_slot_chosen.emit(0)
	_bus.run_checkpoint_told.emit(_run_in(3))
	_keeper.run.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check_equal(_room(), 3, "the window closed")
	_bus.run_checkpoint_told.emit(_run_in(4))
	_stop()
	_start()
	check_equal(_room(), 4, "the game left")


func test_it_goes_on_while_the_game_is_paused() -> void:
	check_equal(_keeper.run.process_mode, Node.PROCESS_MODE_ALWAYS, "the pause menu stops no save")


func test_nobody_listens_with_no_used_slot() -> void:
	check(_bus.run_checkpoint_told.has_connections(), "a slot in play: told")
	_bus.main_menu_requested.emit(0)
	check(not _bus.run_checkpoint_told.has_connections(), "at the menu: the game makes none")
	_bus.save_slot_chosen.emit(1)
	check(not _bus.run_checkpoint_told.has_connections(), "nor for an unused slot")
	_bus.save_slot_chosen.emit(SaveSlots.NONE)
	check(not _bus.run_checkpoint_told.has_connections(), "nor for a guest")


func test_no_replay_and_no_trial_run_is_kept() -> void:
	_keeper.run.frames = own(PlayingFrames.new()) as FramesScript
	_bus.run_checkpoint_told.emit(_run_in(2))
	_keeper.run.frames = null
	_bus.run_begun.emit(&"rake_trial", 1)
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	check_equal(_room(), -1, "neither")
	check_equal(_keeper.run.standing(), _keeper.run.Standing.NONE, "and the pause menu says nothing")
	_bus.hub_changed.emit(true)
	_bus.run_begun.emit(&"crypt", 1)
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	check_equal(_room(), 2, "the next run is")


## Only the developer menu's trial runs are not kept.
func test_a_dev_run_is_kept() -> void:
	_bus.run_begun.emit(&"crypt", 1)
	_bus.dev_run_marked.emit()
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	check_equal(_room(), 2, "saved")


func test_what_cannot_be_kept_leaves_the_one_before() -> void:
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	var bad: RunCheckpoint = _run_in(3)
	bad.problem = "something"
	_bus.run_checkpoint_told.emit(bad)
	_frames(200)
	check_equal(_room(), 2, "the room before")


func test_the_end_takes_it_away_and_is_counted_once() -> void:
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	_end()
	check_equal([_room(), _slots.open(0).runs()], [-1, 1], "over")
	check(not _slots.run_of(0).exists(), "no file")


## Killed between the end's count and the file's going: the saved run is known to be over.
func test_a_stop_at_the_end_counts_it_once() -> void:
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	_slots.open(0).record_run("The Crypt", 4, false, SEED)
	_kill()
	_start()
	check_equal(_room(), -1, "it does not go on")
	check(not _slots.run_of(0).exists(), "and its file goes")
	# Killed before the count: it goes on, and ends again.
	_bus.run_checkpoint_told.emit(_run_in(2, SEED + 1))
	_frames(200)
	_kill()
	_start()
	_bus.run_checkpoint_chosen.emit(_keeper.run.saved(0))
	_end(SEED + 1)
	_end(SEED + 1)
	check_equal([_slots.open(0).runs(), _room()], [2, -1], "each run once")


func test_the_end_of_another_run_leaves_it() -> void:
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	_kill()
	_start()
	_end(SEED + 5)
	check_equal(_room(), 2, "a run that never saved took nothing of it")


## A run that could not be written is over: the slot's file is another run's still.
func test_the_end_of_a_run_never_written_leaves_the_file() -> void:
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	var bad: RunCheckpoint = _run_in(3, SEED + 1)
	bad.problem = "something"
	_bus.run_checkpoint_told.emit(bad)
	_frames(200)
	check(_keeper.run.problem != "", "not written")
	_end(SEED + 1)
	check_equal(_room(), 2, "the other run's is there")
	# One under way as its run ends is never written.
	_bus.run_checkpoint_told.emit(_run_in(4, SEED + 2))
	_end(SEED + 2)
	_frames(200)
	check_equal(_room(), 2, "still")


## A room played again pays only what was not paid: the run says its total each time.
func test_runedust_is_paid_once_through_a_stop() -> void:
	_bus.run_runedust_taken.emit(SEED, 10)
	_bus.run_checkpoint_told.emit(_run_in(2))
	_frames(200)
	_bus.run_runedust_taken.emit(SEED, 18)
	check_equal(_slots.open(0).meta().runedust, 18, "paid at once")
	_kill()
	_start()
	# The room again, from the 10 it had as it entered.
	_bus.run_runedust_taken.emit(SEED, 14)
	_bus.run_runedust_taken.emit(SEED, 18)
	check_equal(_slots.open(0).meta().runedust, 18, "nothing twice")
	_bus.run_runedust_taken.emit(SEED, 25)
	check_equal(_slots.open(0).meta().runedust, 25, "what is new, yes")
	_slots.open(0).add_runedust(-20)
	_bus.run_runedust_taken.emit(SEED + 1, 4)
	check_equal(_slots.open(0).meta().runedust, 9, "the next run from its own nothing")


func test_a_file_that_cannot_be_read_is_none_and_stays() -> void:
	_slots.run_of(0).write("no run".to_ascii_buffer())
	check(_keeper.run.saved(0) == null and _keeper.run.problem != "", "none, and why")
	check(_slots.run_of(0).exists(), "a later build may read it")
	check(_keeper.run.saved(1) == null, "an unused slot has none")


## A game left open through an update writes nothing over what the newer version saved, and says so once.
func test_a_newer_versions_run_is_never_written_over() -> void:
	var told: Array[bool] = []
	_keeper.run.refused_newer.connect(func() -> void: told.append(true))
	_bus.run_checkpoint_told.emit(_run_in(2))
	_keeper.run.flush()
	var later: PackedByteArray = _run_in(5).encode().get_string_from_ascii().replace('"version":%d}' % RunCheckpoint.VERSION, '"version":%d}' % (RunCheckpoint.VERSION + 1)).to_ascii_buffer()
	check(RunCheckpoint.is_newer(later) and not RunCheckpoint.is_newer(_run_in(5).encode()), "a later version is known")
	check(_slots.run_of(0).write(later), "saved by it")
	for room: int in [3, 4]:
		_bus.run_checkpoint_told.emit(_run_in(room))
		_keeper.run.flush()
	check_equal(_slots.run_of(0).read(), later, "it stays")
	check_equal(told.size(), 1, "said once")
	check_equal(_keeper.run.standing(), _keeper.run.Standing.NEWER, "and in the pause menu")
	_end()
	check_equal(_slots.run_of(0).read(), later, "this run's end does not take it away either")
	_stop()
	_start()
	check_equal(_keeper.run.standing(), _keeper.run.Standing.NEWER, "said from the first room on")
	_slots.run_of(0).delete()
	_bus.run_checkpoint_told.emit(_run_in(3))
	_keeper.run.flush()
	check_equal(_keeper.run.standing(), _keeper.run.Standing.SAVED, "saved again once that one is gone")


## The same for a file whose own format is a later one.
func test_a_newer_format_is_never_written_over() -> void:
	_slots.run_of(0).write(_run_in(5).encode())
	var path: String = _slots.run_of(0).path
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	bytes[4] = RunFile.FORMAT + 1
	bytes.resize(RunFile.HEAD + RunFile.MAX_BYTES + 5)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	_bus.run_checkpoint_told.emit(_run_in(3))
	_keeper.run.flush()
	check_equal(FileAccess.get_file_as_bytes(path), bytes, "it stays")


## Any other run this build cannot read stays until a new run's first save takes its place.
func test_an_unreadable_run_stays_until_the_next_save() -> void:
	_slots.run_of(0).write("{}".to_ascii_buffer())
	check_equal(_room(), -1, "cannot go on")
	_stop()
	_start()
	_bus.hub_changed.emit(true)
	_end(SEED + 1)
	check_equal(_slots.run_of(0).read(), "{}".to_ascii_buffer(), "untouched")
	_bus.run_checkpoint_told.emit(_run_in(2, SEED + 2))
	_keeper.run.flush()
	check_equal(_room(), 2, "the next run's save takes its place")


func _staff(id: StringName) -> KeptStaff:
	return KeptStaff.of(ItemStack.of_staff((root.get_node("Registry") as SaveKeeperScript.RegistryScript).get_resource(&"wizard", id) as StaffBase), SEED)


func _rack() -> Array:
	return _slots.open(0).meta().rack.map(func(hung: KeptStaff) -> StringName: return hung.id)


## A staff sent home (kept staffs KS3) hangs on the rack only as the run's file no longer holds it: left and gone on with
## from before, it is in its player's hand, and sent again it hangs there once.
func test_a_staff_sent_home_hangs_as_the_next_room_is_written() -> void:
	_bus.run_begun.emit(&"crypt", 1)
	_bus.run_checkpoint_told.emit(_run_in(2))
	_bus.staff_sent_home.emit(0, _staff(&"curl"), null, Vector2.ZERO)
	_frames(200)
	check_equal(_rack(), [], "the room was taken with it in hand")
	_bus.main_menu_requested.emit(0)
	check_equal(_rack(), [], "left: it is in hand as the run goes on")
	_bus.save_slot_chosen.emit(0)
	_bus.run_checkpoint_chosen.emit(_keeper.run.saved(0))
	_bus.run_begun.emit(&"crypt", 1)
	_bus.staff_sent_home.emit(0, _staff(&"curl"), null, Vector2.ZERO)
	_bus.run_checkpoint_told.emit(_run_in(3))
	_bus.staff_sent_home.emit(0, _staff(&"star"), null, Vector2.ZERO)
	_frames(200)
	check_equal(_rack(), [&"curl"], "sent again and the next room written: once")
	_end()
	check_equal(_rack(), [&"curl", &"star"], "the run over: the last one too")


func test_a_run_with_no_file_hangs_its_staffs_as_it_is_left() -> void:
	_bus.run_begun.emit(&"crypt", 1)
	_bus.staff_sent_home.emit(0, _staff(&"curl"), null, Vector2.ZERO)
	_bus.main_menu_requested.emit(0)
	check_equal(_rack(), [&"curl"], "nobody can go on with it")


## A save that could not be written keeps the staff waiting for the next write.
class FullDisk extends SaveFile:
	var full: bool = true
	func hang_staff(staff: KeptStaff, instead: KeptStaff = null) -> bool:
		return false if full else super(staff, instead)


func test_a_staff_that_could_not_be_written_waits() -> void:
	var save := FullDisk.new(_slots.path_of(0))
	var sent := SaveKeeperScript.SentHomeScript.new()
	sent.add(_staff(&"curl"), null)
	sent.mark()
	sent.add(_staff(&"star"), null)
	sent.hang_on(save)
	check_equal(_rack(), [], "not written")
	save.full = false
	sent.hang_on(save)
	check(_rack() == [&"curl"] and not sent.is_empty(), "the next time, and the other still waits")
	sent.hang_on(save, true)
	check(_rack() == [&"curl", &"star"] and sent.is_empty(), "then all")

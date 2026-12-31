extends "res://tests/support/continue_suite.gd"
## A saved run goes on with the tick's steps on their own thread, as the game plays (run saves,
## docs/milestones/run-saves.md; perf plan change 4): the world is swapped in on the main thread,
## the engine refuses no call, and a call of the swap's own from a step says so.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
# It counts the engine's errors itself, and its last test asks for two on purpose (the swap's calls from a step).
# unit-test-logs-engine-errors

const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const ThreadErrors := preload("res://tests/support/thread_errors.gd")
const PLAYED: int = 240


func after_each() -> void:
	tick.waited = false
	tick.waited_checked = false
	super()


## Every tick from here on steps on the tick's own thread, the engine's checks on.
func _on_the_thread() -> void:
	tick.waited = true
	tick.waited_checked = true


## The run of `bytes` goes on on the thread and is played `PLAYED` ticks: it is told again at the room it was
## saved in, and no error is logged.
func _check_goes_on(bytes: PackedByteArray) -> void:
	_fresh()
	_told.clear()
	_on_the_thread()
	tick.run(DT)
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	_continue(bytes, 1)
	_wizard(0).health.invincible = true
	for _at in PLAYED:
		tick.run(DT)
	OS.remove_logger(errors)
	check(tick.thread != null and tick.thread.checked and not tick.thread.is_lost(), "stepped on the thread, the engine's checks on")
	check_equal(_told.size(), 1, "it is told again as its room is entered")
	if _told.size() == 1:
		_check_same(bytes, _told[0], "the same as it was saved")
	check_equal(errors.total(), 0, "nothing is refused or logged: %s %s" % [errors.refused.keys(), errors.others.keys()])


func test_a_chamber_run_goes_on_on_the_ticks_own_thread() -> void:
	if not TickThread.available():
		return
	_start_run(ChamberMaps.RUN, 1, 5)
	_give_things()
	_win(flow.chamber_doors.room)
	_wizard(0).set_place(flow.chamber_doors.zone_of(flow.chamber_doors.doors_here()[0]).get_center())
	for _at in 360:
		if not _told.is_empty():
			break
		tick.run(DT)
	check_equal(_told.size(), 1, "told at the next room")
	if not _told.is_empty():
		_check_goes_on(_told[0])


## Its props with it: one of a room visited is gone, so the start frees and stands bodies.
func test_a_world_goes_on_on_the_ticks_own_thread() -> void:
	if not TickThread.available():
		return
	_start_run(FlowScript.DEFAULT_RUN_ID, 1, 5)
	var way: PackedInt32Array = _way()
	_visit(way[0], 1)
	var broken: int = 0
	for number in flow.biome.room_places(way[0]).placed.size():
		var body := flow.contents.bodies[flow.contents.starts[way[0]] + number] as Actor
		if body != null and body.prop != null and not body.is_dying():
			body.die(-1)
			broken += 1
	_ticks(5)
	check(broken > 0, "a prop is gone")
	_visit(way[1], 1)
	_check_goes_on(_told.back())
	check(not KeptProps.of(flow.contents, flow.far_props, flow.biome, flow.life).rooms.is_empty(), "and gone it is")


## A second player joins the run, leaves, comes back and picks the wizard that waited.
func test_a_player_joins_a_run_on_the_ticks_own_thread() -> void:
	if not TickThread.available():
		return
	_start_run(ChamberMaps.RUN, 1, 5)
	_on_the_thread()
	_ticks(2)
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	var input: Node = root.get_node("PlayerInput")
	input.call(&"add_virtual_device", 1)
	_ticks(30)
	check(_wizard(1) != null, "in the run")
	input.call(&"leave", 1)
	_ticks(30)
	check(_wizard(1) == null and flow.left_players.has(1), "gone, its wizard waits")
	input.call(&"add_virtual_device", 1)
	_ticks(5)
	check(flow.joins.is_choosing(1), "choosing")
	events.wizard_pick_requested.emit(1, 1)
	_ticks(30)
	OS.remove_logger(errors)
	check(_wizard(1) != null and not flow.left_players.has(1), "back with it")
	check_equal(errors.total(), 0, "nothing is refused or logged: %s %s" % [errors.refused.keys(), errors.others.keys()])


## The swap's own functions called in a step, off it: each says so.
func test_a_prop_is_swapped_only_with_its_world() -> void:
	_start_run(FlowScript.DEFAULT_RUN_ID, 1, 5)
	var room: int = flow.contents.starts.size() - 1
	var slot: int = -1
	for at in range(flow.contents.starts[room], flow.contents.end_of(room)):
		slot = at if flow.contents.bodies[at] is Actor or flow.far_props.has(at) else slot
	check(slot >= 0, "a prop stands in the last room")
	if slot < 0:
		return
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	var was: bool = TreeLater.holding
	TreeLater.holding = true
	flow.far_props.drop(slot)
	flow.contents.stand_changed(flow.world, flow.biome.room_places(room), slot - flow.contents.starts[room], slot, &"")
	TreeLater.holding = was
	OS.remove_logger(errors)
	var said: String = " ".join(PackedStringArray(errors.others.keys()))
	check(said.contains("FarProps: a prop freed") and said.contains("RoomContents: a prop swapped"), "both say so: %s" % said)

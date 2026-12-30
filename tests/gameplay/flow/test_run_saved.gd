extends "res://tests/support/chamber_continue_suite.gd"
## A run saved in its slot's file and gone on with (run saves RS5): the real save keeper writes it as the party
## enters a room, the game is closed, and a fresh one goes on from the file alone; the Runedust of the room
## played again is paid once, and the run's end counted once and its file gone.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const SaveKeeperScript := preload("res://hud/panels/save_keeper.gd")
const SavedRunsScript := preload("res://hud/panels/saved_runs.gd")
const MenuScript := preload("res://hud/menus/main_menu/main_menu.gd")
const PREFIX: String = "user://test_run_saved_slot_"

var _slots: SaveSlots
var _keeper: SaveKeeperScript


func before_each() -> void:
	super()
	_slots = SaveSlots.new(PREFIX)
	_slots.delete(0)
	_slots.create(0)
	_open()


func after_each() -> void:
	_keeper.free()
	super()
	_slots.delete(0)


## The keeper of the game as it is started: slot 0 is chosen.
func _open() -> void:
	_keeper = SaveKeeperScript.new()
	root.add_child(_keeper)
	_keeper.bind(events, null, root.get_node("Registry") as SaveKeeperScript.RegistryScript, _slots)
	_keeper.set_process(false)
	_keeper.run.set_process(false)
	_keeper._on_save_slot_chosen(0)


func _written() -> void:
	for _at in 2000:
		if not _keeper.run.is_writing():
			return
		_keeper.run._process(DT)
	check(false, "the save is written in time")


func test_a_run_goes_on_from_its_slot_s_file() -> void:
	_start(1)
	_play_on(1)
	_written()
	_play_on(1)
	_written()
	var room: int = flow.chamber_doors.room
	var run_seed: int = tick.sim.run_seed
	events.dust_taken.emit(0, 7)
	check_equal(_slots.open(0).meta().runedust, 7, "taken in the room, kept at once")
	var saved: PackedByteArray = _told.back()
	_keeper.free()
	_fresh()
	_told.clear()
	_open()
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	var read: RunCheckpoint = _keeper.run.saved(0)
	check(read != null, "the slot has a run: %s" % _keeper.run.problem)
	if read == null:
		return
	_check_same(saved, read.encode(), "the one told as the last room was entered")
	events.run_checkpoint_chosen.emit(read)
	events.run_continue_requested.emit(0)
	check(flow.state == FlowScript.State.RUNNING, "the run goes on")
	_ticks(3)
	check_equal([flow.chamber_doors.room, tick.sim.run_seed], [room, run_seed], "in that room of that run")
	events.dust_taken.emit(0, 7)
	check_equal(_slots.open(0).meta().runedust, 7, "the same pile again: nothing twice")
	events.dust_taken.emit(0, 2)
	check_equal(_slots.open(0).meta().runedust, 9, "another: paid")
	events.run_outcome_reached.emit(false)
	check_equal(_slots.open(0).runs(), 1, "its end is counted")
	check(_keeper.run.saved(0) == null and not _slots.run_of(0).exists(), "and the saved run is gone")


## From the main menu: two played, and one goes on, with the second's wizard; the first's waits with all it has.
func test_the_menu_goes_on_with_a_saved_run() -> void:
	_start(2)
	_wizard(1).health.reset(41.0)
	_play_on(2)
	_written()
	var room: int = flow.chamber_doors.room
	_keeper.free()
	_fresh()
	_open()
	var input: Node = root.get_node("PlayerInput")
	var menu := (load("res://hud/menus/main_menu/main_menu.tscn") as PackedScene).instantiate() as MenuScript
	menu.slots = _slots
	root.add_child(own(menu))
	menu._on_play_pressed()
	menu.picker.cards()[0].pressed.emit()
	check(menu.party.visible and flow.state == FlowScript.State.IDLE, "the party screen first")
	var party: MenuScript.PartyScript = menu.party
	party.set_process(false)
	check_equal([party.choice.to_be_had()[0] != null, party.choice.to_be_had()[1] != null, party.choice.to_be_had()[2] != null], [true, true, false], "both wizards")
	for key: Key in [KEY_D, KEY_ENTER, KEY_ENTER]:
		for down: bool in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			event.pressed = down
			input.call(&"handle_event", event)
			party.step(DT)
	check(not party.visible, "started")
	await process_frame
	check(flow.state == FlowScript.State.RUNNING, "the run goes on")
	_ticks(3)
	check_equal(flow.chamber_doors.room, room, "in its room")
	check(flow.get_wizard(0) == null and flow.left_players.has(0), "the first's wizard waits")
	check(flow.get_wizard(1) != null and is_equal_approx(_wizard(1).health.health, 41.0), "the second's plays, as hurt as it was")


## A saved run this build cannot read keeps nobody out: Play goes to the hub, and the file stays.
func test_the_menu_goes_to_the_hub_with_a_run_it_cannot_read() -> void:
	_slots.run_of(0).write("{\"no\": \"run\"}".to_utf8_buffer())
	var menu := (load("res://hud/menus/main_menu/main_menu.tscn") as PackedScene).instantiate() as MenuScript
	menu.slots = _slots
	root.add_child(own(menu))
	menu._on_play_pressed()
	menu.picker.cards()[0].pressed.emit()
	check(not menu.party.visible, "no party screen")
	await process_frame
	check_equal(flow.mode, FlowScript.MODE_HUB, "the hub")
	check(_slots.run_of(0).exists(), "nothing is lost")


## Giving up (the owner, 2026-12-30: "just like when you die"): the hub, a lost run counted once, no saved run.
func test_a_run_given_up_is_a_lost_run() -> void:
	_start(1)
	_play_on(1)
	_written()
	check(_slots.run_of(0).exists() and _keeper.run.standing() == _keeper.run.Standing.SAVED, "saved")
	events.dust_taken.emit(0, 5)
	flow.last_foe.stage = flow.last_foe.Stage.FELL
	events.run_give_up_requested.emit(0)
	_ticks(2)
	check(not flow.departure.is_under_way(), "won already: nothing to give up")
	flow.last_foe.stage = flow.last_foe.Stage.NONE
	events.run_give_up_requested.emit(0)
	events.run_give_up_requested.emit(0)
	for _at in 400:
		tick.run(DT)
		if flow.mode == FlowScript.MODE_HUB:
			break
	check_equal(flow.mode, FlowScript.MODE_HUB, "home")
	check_equal([_slots.open(0).runs(), _slots.open(0).wins(), _slots.open(0).meta().runedust], [1, 0, 5], "lost, and what was earned is kept")
	check(not _slots.run_of(0).exists(), "the saved run is gone")
	check_equal(_keeper.run.standing(), _keeper.run.Standing.NOT_YET, "nothing saved in the hub")
	events.run_give_up_requested.emit(0)
	check(not flow.departure.is_under_way(), "nothing to give up there")
	# The next test begins from a game just started, as every other.
	_keeper.free()
	_fresh()
	_open()


## The last player gone (its gamepad off, let go): nobody loses the run, which waits in its file.
func test_a_run_nobody_plays_any_more_is_kept() -> void:
	_start(1)
	_play_on(1)
	_written()
	root.get_node("PlayerInput").call(&"leave", 0)
	for _at in 300:
		tick.run(DT)
	check_equal(flow.mode, FlowScript.MODE_RUN, "not lost")
	events.main_menu_requested.emit(0)
	check_equal(_slots.open(0).runs(), 0, "not counted")
	check(_slots.run_of(0).exists(), "still there")
	_keeper.free()
	_fresh()
	_open()


## What the save picker's card shows of it.
func test_a_saved_run_says_where_it_goes_on() -> void:
	_start(2)
	_play_on(2)
	_play_on(2)
	_written()
	var bytes: PackedByteArray = _slots.run_of(0).read()
	_keeper.free()
	_fresh()
	_open()
	var told: SavedRun = SavedRunsScript.new(events, _slots).shown(0)
	check(told != null and not bytes.is_empty(), "one")
	if told != null:
		check_equal([told.problem, told.rooms, told.players(), told.is_world], ["", 2, 2, false], "the second room, two players, a chamber run")
		check_equal(told.place, (root.get_node("Registry").call(&"get_resource", &"runs", told.run_id) as RunDefinition).level_rules()[0].shown_name(), "its place by name")

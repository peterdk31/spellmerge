extends "res://tests/support/suite.gd"
## A run on trial (BJ1; `RunDefinition.trial`, the developer menu's Tools): the command
## `dev_run_requested` sends the party from the hub into it, its room stands with what its scene places,
## its tide runs, and the circle's run is the default one again after it; the run switch never offers one.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DT: float = 1.0 / 60.0
const TRIAL: StringName = &"shore_trial"
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"lightning", &"storm", &"water", &"oil", &"void", &"mend"]

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.add_virtual_device(0)
	events.hub_requested.emit(0)
	flow.step(DT)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	input.leave(0)
	await commands_applied()
	tick.begin_run()


func _ask(id: StringName) -> void:
	events.apply_command(&"dev_run_requested", [0, id])


func _enter(id: StringName = TRIAL) -> void:
	_ask(id)
	for i in 900:
		if flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING:
			return
		flow.step(DT)
		await physics_frame


func test_only_a_run_on_trial_starts_so() -> void:
	_ask(FlowScript.DEFAULT_RUN_ID)
	_ask(&"no_such_run")
	check(not flow.departure.is_under_way(), "neither the circle's run nor none")
	_ask(TRIAL)
	check(flow.departure.is_under_way() and flow.run_id_to_play == TRIAL, "the trial: the party leaves for it")


func test_a_hub_started_anew_on_the_way_forgets_it() -> void:
	_ask(TRIAL)
	events.hub_requested.emit(0)
	flow.step(DT)
	check_equal(flow.run_id_to_play, FlowScript.DEFAULT_RUN_ID, "the circle starts its own run")
	check(not flow.departure.is_under_way(), "and nobody is leaving")


func test_the_switch_never_offers_one() -> void:
	check(not RunSwitch.choices(root.get_node("Registry")).has(TRIAL), "no trial among the switch's runs")


func test_the_beach_stands_with_all_there_is_to_try_and_the_circle_is_left_as_it_was() -> void:
	await _enter()
	check_equal(flow.mode, FlowScript.MODE_RUN, "in the run")
	check(flow.biome.map != null and flow.biome.map.room_templates[0] == TRIAL, "in the beach's room")
	var foes: Array[StringName] = []
	for body: Node in flow.contents.bodies:
		if body is Actor and (body as Actor).data != null:
			foes.append((body as Actor).data.id)
	for id: StringName in [&"training_dummy", &"shooting_dummy", &"splinter", &"storm_fork", &"paddle", &"blowpipe", &"rain_stick", &"palm_crook", &"torch"] as Array[StringName]:
		check(foes.has(id), "%s stands there" % id)
	var room := root.get_node("Registry").call("get_resource", &"rooms", TRIAL) as RoomBase
	var thrown: Array[StringName] = []
	for item: Resource in room.places().placed_of(StaffItem):
		thrown.append_array((item as StaffItem).cards)
		check_equal((item as StaffItem).problems(), PackedStringArray(), "%s is sound" % (item as StaffItem).display_name)
	for element in ELEMENTS:
		check(thrown.has(element), "a staff of %s lies there" % element)
	check(root.get_node("Tide").call("run_of", 0) != null, "its tide runs")
	flow._return_to_hub(0)
	check_equal(flow.run_id_to_play, FlowScript.DEFAULT_RUN_ID, "back to the circle's own run")
	for i in 5:
		await physics_frame
	check(flow.mode == FlowScript.MODE_HUB and flow.get_wizard(0) != null, "and the party in the hub")


## A boss on trial (BJ7): its run is its hall alone, the boss in it asleep.
func test_a_boss_on_trial_waits_in_its_hall() -> void:
	await _enter(&"castaway_trial")
	check_equal(flow.mode, FlowScript.MODE_RUN, "in the run")
	check(flow.biome.map != null and flow.biome.map.room_templates[0] == &"boss_castaway", "in its hall")
	check_equal(flow.entrances.bodies.size(), 1, "one boss")
	var boss := flow.entrances.bodies[0] as Actor
	check(boss.data.id == &"castaway" and boss.is_spawning(), "the Castaway, asleep")


## A snapshot taken with the wave on the sand and foes in it, then played on twice: the same game.
func test_a_snapshot_in_the_middle_of_a_wave_plays_on_the_same() -> void:
	await _enter()
	var run := root.get_node("Tide").call("run_of", 0) as TideRun
	run.clock = run.wait
	for i in 180:
		tick.run(DT)
	var tide: RoomTide = (root.get_node("Registry").call("get_resource", &"rooms", TRIAL) as RoomBase).tide
	check(run.is_breaking() and run.wetted > 0, "the wave is on the sand")
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "it is taken whole")
	var first: Array[int] = _hashes(120)
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "and written back whole")
	check_equal(_hashes(120), first, "the same game, tick for tick")
	check(run.waves >= 1 and run.phase == TideRun.Phase.REST, "to the wave's end")


## The whole state's hash after each tenth of `ticks` ticks.
func _hashes(ticks: int) -> Array[int]:
	var found: Array[int] = []
	for i in ticks:
		tick.run(DT)
		if i % 10 == 9:
			var walk := StateWalk.new()
			walk.with_paths = false
			found.append(SimHash.whole(SimHash.areas(tick.state_areas(), walk)))
	return found

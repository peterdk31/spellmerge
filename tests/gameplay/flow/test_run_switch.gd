extends "res://tests/support/suite.gd"
## The hub's run switch (chamber runs CH1c, gameplay/flow/run_switch.gd): a
## rune stone beside the circle that stands only with two named runs or more, which a hit of any element
## turns to the next run once, whose choice is Flow's, taken by the run from the circle, kept through a
## snapshot and in a recording, kept by the save and taken up again with it. The games here begin on the world run, the
## other run made up, but for the last test's: a new game's, which begins on the chamber run.
# unit-test-heavy

const ReplayRun := preload("res://tests/support/replay_run.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const LoadingScript := preload("res://core/loading/loading.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const EventsScript := preload("res://core/events/events.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const SWITCH: PropBase = preload("res://content/props/run_switch/run_switch.tres")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const ELEMENTS: Array[StringName] = [&"", &"fire", &"frost", &"lightning", &"oil", &"storm", &"void", &"water"]

const DT: float = 1.0 / 60.0

var _run: ReplayRun
## The runs' names hidden for the test, by id (given back after it).
var _hidden: Dictionary[StringName, String] = {}
var _told: Array = []


func before_each() -> void:
	_run = ReplayRun.new(tree)
	_run.at_fresh = _two_runs
	await _run.fresh()
	_told.clear()


func after_each() -> void:
	_run.at_fresh = Callable()
	await _run.fresh()
	_name_all()


func _registry() -> Node:
	return root.get_node("Registry")


func _flow() -> FlowScript:
	return root.get_node("Flow") as FlowScript


func _run_of(id: StringName) -> RunDefinition:
	return _registry().call("get_resource", RunKinds.FOLDER, id) as RunDefinition


func _other() -> StringName:
	return PinnedRun.room_id(ARENA)


## The world run and one made up are the only runs with a name in this fresh game.
func _two_runs() -> void:
	_name_all()
	PinnedRun.pin(_registry(), ARENA)
	for id: StringName in _registry().call("get_ids", RunKinds.FOLDER):
		if id != RunKinds.WORLD:
			_hidden[id] = _run_of(id).display_name
			_run_of(id).display_name = ""
	_run_of(_other()).display_name = "The Other Run"
	_flow().run_id_to_play = RunKinds.WORLD


func _name_all() -> void:
	for id: StringName in _hidden:
		if _run_of(id) != null:
			_run_of(id).display_name = _hidden[id]
	_hidden.clear()


## The hub with one wizard, and the switch in it (null for none).
func _hub() -> Actor:
	var flow: FlowScript = _flow()
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).run_switch_changed.connect(func(standing: bool, at: Vector2, run: StringName, next: StringName) -> void: _told.append([standing, at, run, next]))
	EventBus.of(root).emit_signal("hub_requested", 0)
	check_equal(flow.mode, FlowScript.MODE_HUB, "the hub runs")
	return _switch()


func _switch() -> Actor:
	var found: Array[Node2D] = _flow().contents.with_role(RunSwitch.ROLE)
	return found[0] as Actor if not found.is_empty() else null


func _hit(stone: Actor) -> void:
	root.get_node("Combat").call("hit", ActorsScript.NONE, stone, 1.0)


func _steps(count: int) -> void:
	for i in count:
		_flow().step(DT)


## The wizard steps onto the circle and asks for the run.
func _depart() -> void:
	var centre: Vector2 = HubRules.area_of((_registry().call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase).places(), HubRules.ROLE_RUN_START).get_center()
	Actor.set_local_place_of(_flow().get_wizard(0), centre)
	_steps(1)
	EventBus.of(root).apply_command(&"run_requested", [0])


func test_its_data_is_sound_and_every_element_strikes_it() -> void:
	for line in SWITCH.problems(PropNames.known(_registry())):
		check(false, line)
	for state: StringName in [RunSwitch.WORLD, RunSwitch.OTHER, RunSwitch.STRUCK] as Array[StringName]:
		var rows: Array[PropTrigger] = SWITCH.states.list[SWITCH.states.state_at(state)].triggers
		for element in ELEMENTS:
			check(rows.any(func(row: PropTrigger) -> bool: return row.element == element and row.then == RunSwitch.STRUCK), "%s: a hit of '%s' strikes it" % [state, element])
	# A new element needs its rows (mend heals, which is no hit).
	for card: Resource in _registry().call("get_all", &"spells"):
		if card is ElementBase and card.get("id") != &"mend":
			check(ELEMENTS.has(card.get("id") as StringName), "the element %s has a row in run_switch_states.tres" % card.get("id"))


func test_it_stands_only_with_a_choice() -> void:
	_run_of(_other()).display_name = ""
	check(_hub() == null, "one run: no switch")
	check(_told.is_empty(), "and nothing told of one")


func test_a_hit_steps_to_the_next_run_and_round_again() -> void:
	var stone: Actor = _hub()
	check(stone != null, "it stands with two runs")
	if stone == null:
		return
	check_equal(_flow().run_id_to_play, RunKinds.WORLD, "the world run, as chosen")
	check_equal(_told.back().slice(2), [RunKinds.WORLD, _other()], "told, with what a hit gives")
	_steps(1)
	check_equal(stone.state_triggers.state_id(), RunSwitch.WORLD, "showing the world run")
	_hit(stone)
	check_equal(_flow().run_id_to_play, _other(), "one hit: the other run")
	_hit(stone)
	check_equal(_flow().run_id_to_play, _other(), "a second hit of the same spell turns nothing")
	_steps(1)
	check_equal(_told.back().slice(2), [_other(), RunKinds.WORLD], "told at once")
	check_equal(stone.state_triggers.state_id(), RunSwitch.STRUCK, "turning")
	_steps(RunSwitch.TURN_TICKS)
	check_equal(stone.state_triggers.state_id(), RunSwitch.OTHER, "showing the other run")
	_hit(stone)
	_steps(RunSwitch.TURN_TICKS + 1)
	check_equal(_flow().run_id_to_play, RunKinds.WORLD, "and round again")
	check_equal(stone.state_triggers.state_id(), RunSwitch.WORLD, "shown so")


## The save keeps what was chosen and its circle starts it again; a save that never chose, one whose run is gone and a game
## with no save (a guest's) start the chamber run.
func test_the_choice_comes_back_with_its_save() -> void:
	_name_all()
	var flow: FlowScript = _flow()
	var before: SaveSlots = flow.slots
	var slots := SaveSlots.new("user://test_run_switch_slot_")
	flow.slots = slots
	slots.create(0).choose_run(RunKinds.WORLD)
	slots.create(1)
	slots.create(2).choose_run(&"no_such_run")
	var events: EventBus = EventBus.of(root)
	events.save_slot_chosen.emit(0)
	check_equal(flow.run_id_to_play, RunKinds.WORLD, "the world run, chosen on it")
	events.save_slot_chosen.emit(1)
	check_equal(flow.run_id_to_play, RunKinds.CHAMBERS, "a save that never chose: the chamber run")
	events.save_slot_chosen.emit(2)
	check_equal(flow.run_id_to_play, RunKinds.CHAMBERS, "one whose run is gone too")
	events.save_slot_chosen.emit(0)
	events.save_slot_chosen.emit(SaveSlots.NONE)
	check_equal(flow.run_id_to_play, RunKinds.CHAMBERS, "and a game on no save")
	for slot in SaveSlots.COUNT:
		slots.delete(slot)
	flow.slots = before
	flow.save = null


## Each run chosen is told once for the save, and the circle is in the world run's guise only while it starts that.
func test_a_choice_is_told_and_the_circle_shows_it() -> void:
	var chosen: Array[StringName] = []
	var guises: Array = []
	EventBus.of(root).run_chosen.connect(func(run: StringName) -> void: chosen.append(run))
	EventBus.of(root).prop_guise_changed.connect(func(prop: int, guise: StringName) -> void: guises.append([prop, guise]))
	var stone: Actor = _hub()
	_steps(2)
	var circle: int = (_flow().contents.with_role(HubRules.ROLE_RUN_START)[0] as Actor).id
	check_equal(chosen, [] as Array[StringName], "nothing chosen as the hub stands")
	check_equal(guises, [[circle, RunSwitch.WORLD]], "the circle in the world run's guise, told once")
	var body := _flow().contents.with_role(HubRules.ROLE_RUN_START)[0] as Actor
	body.state_triggers.enter(HubRules.UNLIT)
	body.get_node("PropLook").call(&"_process", 3.0)
	check_equal(String((body.get_node("PropLook") as PropLook).shown.guise), String(RunSwitch.WORLD), "and it shows it")
	_hit(stone)
	_hit(stone)
	_steps(1)
	check_equal(chosen, [_other()] as Array[StringName], "one hit, one choice")
	check_equal(guises.back(), [circle, &""], "the circle as it is")
	var kept: Snapshot = Snapshot.take(_run.areas(), root)
	kept.restore(_run.areas(), root)
	var told: int = guises.size()
	_steps(1)
	check_equal(guises.size(), told + 1, "told again after a restore")


## A spell that lingers (a pool, a beam, a saw) turns it once, however long it goes on.
func test_a_spell_that_goes_on_hitting_turns_it_once() -> void:
	var stone: Actor = _hub()
	for i in 10:
		_hit(stone)
		_steps(RunSwitch.TURN_TICKS / 2)
	check_equal(_flow().run_id_to_play, _other(), "turned once")
	check_equal(stone.state_triggers.state_id(), RunSwitch.STRUCK, "still turning")
	_steps(RunSwitch.TURN_TICKS)
	check_equal(stone.state_triggers.state_id(), RunSwitch.OTHER, "settled once the hits end")


## The Runekeeper's rings pass over it as the hub wakes, and only touch it: no wizard hit it.
func test_the_hubs_awakening_leaves_it_alone() -> void:
	var stone: Actor = _hub()
	var keeper: Actor = null
	for node: Node in _flow().room_props():
		if (node as Actor).prop.id == &"runekeeper":
			keeper = node as Actor
	check(keeper != null and stone != null, "both stand")
	if keeper == null or stone == null:
		return
	var touches: Array[float] = []
	stone.damaged.connect(func(_by: int, amount: float, _element: StringName) -> void: touches.append(amount))
	# Every state it entered: two rings would turn it round to where it was.
	var entered: Array[StringName] = []
	stone.state_triggers.entered.connect(func(to: StringName) -> void: entered.append(to))
	for i in 3:
		_hit(keeper)
		for k in 120:
			await tree.physics_frame
	check_equal(keeper.state_triggers.state_id(), &"awake", "the Runekeeper woke")
	check(not touches.is_empty() and touches.max() == 0.0, "its rings touched the stone, with no damage (%s)" % [touches])
	check_equal(_flow().run_id_to_play, RunKinds.WORLD, "the run chosen is as it was")
	check_equal(entered, [] as Array[StringName], "and the stone never turned")


## The run the circle would start is told while the party is about the hub, so its world is made by then
## (gameplay/run/world_ahead.gd).
func test_the_hub_says_which_run_comes_and_each_change_of_it() -> void:
	var flow: FlowScript = _flow()
	var foreseen: Array = []
	EventBus.of(root).run_foreseen.connect(func(run: StringName, players: int) -> void: foreseen.append([run, players]))
	flow.loading_enabled = true
	# As in a game, but with a loader that takes nothing, so the hub stands at once.
	var busy := LoadingScript.new()
	busy.set(&"_loading", true)
	flow.loading = busy
	var stone: Actor = _hub()
	check_equal(foreseen, [[RunKinds.WORLD, 1]], "as the hub stands")
	_steps(30)
	check_equal(foreseen.size(), 1, "once, not every tick")
	_hit(stone)
	_steps(1)
	check_equal(foreseen.back(), [_other(), 1], "the switch chose another")
	root.get_node("PlayerInput").call("add_virtual_device", 1)
	_steps(1)
	check_equal(foreseen.back(), [_other(), 2], "a seat came")
	root.get_node("PlayerInput").call("leave", 1)
	_steps(1)
	check_equal(foreseen.back(), [_other(), 1], "and went")
	var before: int = foreseen.size()
	_depart()
	check_equal(foreseen.size(), before + 1, "and as the party departs")
	flow.loading_enabled = false
	flow.loading = null
	busy.free()
	# The seed dealt ahead goes: a later test may seed its own.
	root.get_node("Frames").call("next_run_seed")


func test_three_runs_step_in_the_order_of_their_ids() -> void:
	var third := RunDefinition.new()
	third.id = &"zz_third"
	third.display_name = "Third"
	_registry().call("add", RunKinds.FOLDER, third)
	var registry := _registry() as RunSwitch.RegistryScript
	check_equal(RunSwitch.choices(registry), [RunKinds.WORLD, _other(), &"zz_third"] as Array[StringName], "the named runs, by id")
	check_equal(RunSwitch.after(_other(), registry), &"zz_third", "the next")
	check_equal(RunSwitch.after(&"zz_third", registry), RunKinds.WORLD, "round to the first")
	check_equal(RunSwitch.after(&"no_such_run", registry), RunKinds.WORLD, "from a run not offered: the first")


func test_the_choice_holds_while_the_party_departs_and_goes_at_the_main_menu() -> void:
	var stone: Actor = _hub()
	_hit(stone)
	_steps(RunSwitch.TURN_TICKS + 1)
	_depart()
	check(_flow().departure.is_under_way(), "the party departs")
	_hit(stone)
	check_equal(_flow().run_id_to_play, _other(), "a stray hit then changes nothing")
	_steps(Departure.ticks_to(Departure.To.RUN))
	check_equal(_flow().mode, FlowScript.MODE_RUN, "the run began")
	check_equal(_flow().room_id, _other(), "of the kind chosen")
	check_equal(_told.back(), [false, Vector2.ZERO, &"", &""], "the switch told gone")
	EventBus.of(root).emit_signal("main_menu_requested", 0)
	check_equal(_flow().run_id_to_play, FlowScript.DEFAULT_RUN_ID, "the next game starts on the chamber run")


func test_a_snapshot_keeps_the_choice_and_the_turn() -> void:
	var stone: Actor = _hub()
	_hit(stone)
	_steps(3)
	var left: int = _flow().run_switch.turn_left
	var kept: Snapshot = Snapshot.take(_run.areas(), root)
	_steps(RunSwitch.TURN_TICKS)
	_hit(stone)
	check_equal(_flow().run_id_to_play, RunKinds.WORLD, "changed since")
	check_equal(kept.restore(_run.areas(), root).size(), 0, "restored")
	check_equal(_flow().run_id_to_play, _other(), "the run chosen then")
	check_equal(_flow().run_switch.turn_left, left, "still turning")
	_steps(1)
	check_equal(_told.back().slice(2), [_other(), RunKinds.WORLD], "and told again")


## A restore from the hub into a run tells the switch gone, so its sign does not stay up.
func test_a_restore_into_a_run_tells_it_gone() -> void:
	_hub()
	_flow().run_id_to_play = _other()
	_depart()
	_steps(Departure.ticks_to(Departure.To.RUN))
	check_equal(_flow().mode, FlowScript.MODE_RUN, "a run")
	var kept: Snapshot = Snapshot.take(_run.areas(), root)
	EventBus.of(root).emit_signal("main_menu_requested", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	check_equal(_flow().mode, FlowScript.MODE_HUB, "the hub again")
	check(_told.back()[0], "the hub's switch told")
	kept.restore(_run.areas(), root)
	check_equal(_flow().mode, FlowScript.MODE_RUN, "back in the run")
	check(not _told.back()[0], "the switch told gone")


## Walks to the switch, hits it with staff RB until it turns, then walks onto the circle. It reads the
## game, so only while recording: the replay plays its frames.
class Chooser:
	extends FrameSource
	const FlowType := preload("res://gameplay/flow/flow.gd")
	var flow: FlowType
	var tick: int = 0
	## Whether it turns the switch first.
	var waits: bool = true

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		tick += 1
		var wizard: Node2D = flow.get_wizard(0)
		if flow.mode != FlowType.MODE_HUB or wizard == null:
			return
		var from: Vector2 = Actor.local_place_of(wizard)
		var chosen: bool = not waits or flow.run_id_to_play != RunKinds.WORLD
		var role: StringName = HubRules.ROLE_RUN_START if chosen else RunSwitch.ROLE
		var to: Vector2 = Actor.local_place_of(flow.contents.with_role(role)[0]) - from
		if to.length() > (8.0 if chosen else 30.0):
			frame.set_move(to.normalized())
		elif not chosen:
			frame.set_aim(to.normalized())
			if tick % 20 == 0:
				frame.press(0)


## A recording that begins on the world run, turns the switch and starts the other from the circle
## plays the same on a machine that knows only the frames.
func test_a_choice_made_in_a_recording_replays() -> void:
	_run.ticks = 420
	_run.run_seed = 0x5eed
	# Its own source and requests (below); the hub's scripted player is replaced.
	_run.stone_press_at = 100000
	_run.at_tick = func(i: int, events: EventBus) -> void:
		if i == 0:
			var source := Chooser.new()
			source.flow = _flow()
			root.get_node("Frames").call("set_source", 0, source)
		if _flow().is_stone_lit() and _flow().run_id_to_play == _other() and not _flow().departure.is_under_way():
			events.emit_signal("run_requested", 0)
	var recorded := Desync.new()
	var replay: Replay = await _run.record(&"hub_requested", 0, 1, recorded)
	check_equal(_flow().mode, FlowScript.MODE_RUN, "the recording reached the run")
	check_equal(_flow().room_id, _other(), "of the kind chosen in it")
	check_equal(RunKinds.id_at(replay.rules.run, _registry()), RunKinds.WORLD, "its header is the hub's start's")
	_run.at_tick = Callable()
	var played := Desync.new()
	await _run.play(replay, 0, played)
	check_equal(_flow().room_id, _other(), "replayed as chosen")
	check_equal(Desync.first_parting(recorded, played), -1, "the same at every tick")


## `Chooser`, and in a chamber run it walks to its room's first door and stands there.
class ChamberChooser:
	extends Chooser

	func _init() -> void:
		waits = false

	func fill_frame(frame: InputFrame, delta: float) -> void:
		super.fill_frame(frame, delta)
		var wizard: Node2D = flow.get_wizard(0)
		if flow.mode != FlowType.MODE_RUN or wizard == null or not flow.chamber_doors.is_on():
			return
		var doors: PackedInt32Array = (flow.biome.map as ChamberMap).doors_from(flow.chamber_doors.room)
		if doors.is_empty():
			return
		var to: Vector2 = flow.chamber_doors.zone_of(doors[0]).get_center() - Actor.local_place_of(wizard)
		if to.length() > 8.0:
			frame.set_move(to.normalized())


## A new game: its circle starts the real chamber run with nothing struck, its first room's door is taken; and the recording
## of it plays the same.
func test_a_new_games_circle_starts_the_chamber_run_played_through_a_door_and_replayed() -> void:
	_run.at_fresh = Callable()
	await _run.fresh()
	_name_all()
	check_equal(_flow().run_id_to_play, RunKinds.CHAMBERS, "a new game's run")
	check_equal(RunSwitch.choices(_registry() as RunSwitch.RegistryScript), [&"chambers", RunKinds.WORLD] as Array[StringName], "the two runs on offer")
	_run.ticks = 800
	_run.run_seed = 0x5eed
	_run.stone_press_at = 100000
	var moved: Array[int] = []
	_run.at_tick = func(i: int, events: EventBus) -> void:
		if i == 0:
			var source := ChamberChooser.new()
			source.flow = _flow()
			root.get_node("Frames").call("set_source", 0, source)
		if _flow().is_stone_lit() and _flow().run_id_to_play == &"chambers" and not _flow().departure.is_under_way():
			events.emit_signal("run_requested", 0)
		if moved.is_empty() and _flow().chamber_doors.room > EventsScript.FIRST_ROOM:
			moved.append(i)
	var recorded := Desync.new()
	var replay: Replay = await _run.record(&"hub_requested", 0, 1, recorded)
	check_equal(_flow().run_id_to_play, &"chambers", "the chamber run")
	check(_flow().biome.map is ChamberMap, "on its own map")
	check(not moved.is_empty(), "a door took the party on")
	var room: int = _flow().chamber_doors.room
	_run.at_tick = Callable()
	var played := Desync.new()
	await _run.play(replay, 0, played)
	check_equal(_flow().chamber_doors.room, room, "replayed into the same room")
	check_equal(Desync.first_parting(recorded, played), -1, "the same at every tick")
	for problem in _run.problems:
		check(false, problem)

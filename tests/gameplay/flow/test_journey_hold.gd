extends "res://tests/support/suite.gd"
## The party's way to a chamber run's next place (gameplay/flow/journey_hold.gd, docs/milestones/journey-map.md): the
## game stops as the party comes into a later place, any seat's word lets it go on, nobody can hold it for good, and
## nothing of it shows for automation.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const EventsScript := preload("res://core/events/events.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const DT: float = 1.0 / 60.0

var flow: FlowScript
var events: EventsScript
var tick: TickScript
var registry: Node
## What the view was told: [places, from, to, fresh] as it opened, [] as it closed.
## By seat, the staffs it was last told with.
var held: Array[StringName] = []
var told: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	told.clear()
	events.journey_opened.connect(_on_opened)
	events.journey_closed.connect(_on_closed)


func after_each() -> void:
	events.journey_opened.disconnect(_on_opened)
	events.journey_closed.disconnect(_on_closed)
	SessionRules.machine().screen_waits = 0
	flow.stop_run()
	flow.world_parent = null
	root.get_node("PlayerInput").call(&"leave", 0)
	root.get_node("PlayerInput").call(&"leave", 1)
	tick.begin_run()


func _on_opened(places: Array[StringName], from: int, to: int, fresh: bool, staffs: Array[StringName]) -> void:
	held = staffs
	told.append([places, from, to, fresh])


func _on_closed() -> void:
	told.append([])


## Two places joined by doors: the start room's in the first; room 1 in the first too, room 2 in the second.
func _map() -> ChamberMap:
	var map: ChamberMap = ChamberMaps.three(registry)
	map.biome_ids = [&"crypt", &"graveyard"] as Array[StringName]
	map.room_biomes = PackedByteArray([0, 0, 1])
	return map


## The map's run begun with `screens` (the rule), its world shown.
func _start(screens: int = 1, seats: int = 1) -> void:
	SessionRules.machine().screen_waits = screens
	tick.begin_run()
	for seat in seats:
		root.get_node("PlayerInput").call(&"add_virtual_device", seat)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, _map(), fights), "the run begins")
	# A HUD an earlier run left would say at once that it has shown the way.
	for screen: Node in root.find_children("Journey", "Control", true, false):
		screen.set(&"seats_here", func() -> int: return 0)
	flow.screen_wait.clear(tick.sim)
	told.clear()
	tick.run(DT)


## The party through the start room's door to `to`.
func _go(to: int) -> void:
	var doors: ChamberDoors = flow.chamber_doors
	var map := flow.biome.map as ChamberMap
	for door: int in doors.doors_here():
		if map.door_to(door) == to:
			for seat in 4:
				var wizard := flow.get_wizard(seat) as Actor
				if wizard != null:
					wizard.set_place(doors.zone_of(door).get_center())
	for _at in 180:
		if doors.room == to:
			return
		tick.run(DT)
	check(false, "the party came to room %d" % to)


func _say(seat: int, place: int) -> void:
	events.journey_walked_requested.emit(seat, place)
	tick.run(DT)


func test_the_game_stops_on_the_way_to_the_next_place_and_any_seat_moves_it_on() -> void:
	_start(1, 2)
	_go(2)
	check(tick.sim.stopped_for(Sim.JOURNEY), "it stops")
	check(not tick.sim.stops_picture(), "its picture runs on: the new place is drawn behind it")
	check_equal(told, [[[&"crypt", &"graveyard"] as Array[StringName], 0, 1, true]] as Array[Array], "told once: from the first place to the second")
	for seat in 2:
		check(held[seat] != &"", "with the staff seat %d holds" % seat)
	check_equal(held[2], &"", "and none where nobody plays")
	_say(0, 0)
	_say(3, 1)
	check(flow.journey.opened, "a word about another place, or of a seat with no wizard, moves nothing")
	_say(1, 1)
	check(not tick.sim.is_stopped(), "the second player's word: the game goes on for both")
	check_equal(told.size(), 2, "told closed")
	_say(0, 1)
	check_equal(told.size(), 2, "the first player's, later, does nothing more")


func test_a_door_inside_a_place_shows_no_way() -> void:
	_start()
	_go(1)
	check(not tick.sim.is_stopped() and told.is_empty(), "the game goes on at once")


func test_nothing_of_it_for_automation() -> void:
	_start(0)
	_go(2)
	check(not tick.sim.is_stopped() and told.is_empty(), "the rule is off: no stop, nothing told")


func test_it_lets_go_by_itself() -> void:
	_start()
	_go(2)
	for _at in JourneyHold.MOST - 2:
		tick.run(DT)
	check(flow.journey.opened, "it stands")
	tick.run(DT)
	tick.run(DT)
	check(not flow.journey.opened and not tick.sim.is_stopped(), "with nobody's word it goes on after its limit")


func test_it_closes_with_the_last_wizard_and_with_the_run() -> void:
	var hold := JourneyHold.new()
	var game := Sim.new()
	game.rules.screen_waits = 1
	check(hold.begin(_map(), 0, 2, game), "it opens")
	check(not hold.watch(1, game), "a wizard is there")
	check(hold.watch(0, game) and not game.is_stopped(), "none is left: it closes")
	hold.begin(_map(), 0, 2, game)
	check(hold.clear(game) and not game.is_stopped(), "the run ends: it closes")
	check(not hold.begin(_map(), 2, 0, game), "never on the way back")


func test_a_snapshot_on_the_way_comes_back_told_again() -> void:
	_start()
	_go(2)
	var snapshot: Snapshot = Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	_say(0, 1)
	told.clear()
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored")
	check(flow.journey.opened and tick.sim.stopped_for(Sim.JOURNEY), "on the way again")
	check(not told.is_empty() and told.all(func(line: Array) -> bool: return line == [[&"crypt", &"graveyard"] as Array[StringName], 0, 1, false]), "told again, not fresh")
	_say(0, 1)
	check(not tick.sim.is_stopped(), "and it goes on")


## A run's start opens no stop of its own (the world waits for its screens): the view is told where the party stands.
func test_a_runs_start_is_told_and_only_with_screens() -> void:
	for screens: int in [1, 0]:
		told.clear()
		SessionRules.machine().screen_waits = screens
		root.get_node("PlayerInput").call(&"add_virtual_device", 0)
		flow.run_id_to_play = ChamberMaps.RUN
		check(flow.start_run(0), "the run begins")
		check(not flow.journey.opened, "no stop of its own")
		var opened: Array = told.filter(func(line: Array) -> bool: return not line.is_empty())
		check_equal(opened.size(), screens, "told only when there are screens to wait for")
		if screens == 1 and opened.size() == 1:
			check_equal([(opened[0][0] as Array).size(), opened[0][1], opened[0][2], opened[0][3]], [5, JourneyHold.NONE, 0, true], "five places, the first steps into the first")
		flow.stop_run()
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID


func test_each_seat_brings_the_first_staff_in_its_hands() -> void:
	var brought := PlayerLoadout.new()
	var bagged: int = 3
	brought.add_staff(bagged, &"moon", [] as Array[StringName])
	brought.add_staff(5, &"star", [] as Array[StringName])
	check(brought.set_hands(PackedInt32Array([PlayerLoadout.NO_STAFF, 5])), "its hands")
	var party := PartyLoadout.new()
	party.put(1, brought)
	check_equal(JourneyHold.staffs_of(party, 3, &"curl"), [&"curl", &"star", &"curl"] as Array[StringName], "the plain one where nothing is brought")

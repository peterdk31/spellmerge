extends "res://tests/support/suite.gd"
## The world's last place in play (the wizard's castle CS8b; `WorldBosses`, `WorldJoins`, `GatherDoors.hold`),
## on the real autoloads, in the trial run that has one:
##
## - its door is shut, none of it is laid and the views are told what it waits for, until every boss
##   outside it is down, and one still standing keeps it shut;
## - each boss's gate in it waits for the one before;
## - the run ends as its last boss falls, not before: by the last gate, the place's own ending not made yet;
## - a snapshot (a late joiner's too) keeps the door, the gates and the laying, played on the same.

# unit-test-shards: 4

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DT: float = 1.0 / 60.0
const TRIAL: StringName = &"last_place_trial"
const PLACE: int = 4
const SEED: int = 0xca57

var flow: FlowScript
var tick: TickScript
var input: Node


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	flow.mode = FlowScript.MODE_RUN
	SessionRules.machine().boss_intros = 0
	flow.run_id_to_play = TRIAL
	input.add_virtual_device(0)
	seed(SEED)
	check(flow.start_run(0), "the run starts")
	tick.run(DT)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	input.leave(0)
	await commands_applied()
	tick.begin_run()


func _bosses(of_last: bool) -> Array[int]:
	var found: Array[int] = []
	var bosses: WorldBosses = flow.world_joins.bosses
	for at in bosses.rooms.size():
		if (bosses.places[at] == PLACE) == of_last:
			found.append(bosses.rooms[at])
	return found


## Boss room `room` said to be down, its rewards left out, and the joins followed as its clearing does.
func _down(room: int) -> void:
	flow.life.set_flag(room, RoomLife.CLEARED, true)
	flow.call(&"_follow_joins")


func _held(room: int) -> bool:
	return (flow.call(&"_held_pieces") as PackedByteArray)[room] != 0


func _hash() -> int:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.whole(SimHash.areas(tick.state_areas(), walk))


func test_the_door_opens_once_every_boss_outside_is_down() -> void:
	var map: BiomeMap = flow.biome.map
	var first: int = map.first_room(PLACE)
	var outside: Array[int] = _bosses(false)
	check_equal(outside.size(), PLACE, "a boss in each place outside")
	for boss: int in outside:
		check_equal(flow.world_joins.last_room_shut(), first, "shut while the boss in room %d stands" % boss)
		check(flow.passed_gates.gate_of(first) == GateRule.GATE_BOSSES and not flow.passed_gates.is_passed(first), "and told so")
		for room in range(first, map.first_room(PLACE + 1)):
			check(_held(room) and flow.biome.laid_set()[room] == 0, "room %d of it is not there" % room)
		_down(boss)
	check_equal(flow.world_joins.last_room_shut(), WorldJoins.NONE, "open")
	check(flow.passed_gates.is_passed(first), "the mark passed")
	check(not _held(first), "and the place may be laid")


## A party at the door has nothing behind it: neither the bridge nor the room it leads to is laid, so nobody
## crosses to it, and the hall's edge is closed there.
func test_nothing_is_laid_behind_the_shut_door() -> void:
	var map: BiomeMap = flow.biome.map
	var first: int = map.first_room(PLACE)
	var door: int = -1
	for join in flow.world_joins.joins():
		if flow.world_joins.is_last_door(join):
			door = flow.world_joins.bridges[join]
	var near: int = map.end_room(door, 0) if map.end_room(door, 0) != first else map.end_room(door, 1)
	# The boss of that hall is down already, the others stand; the wizard is at the door.
	flow.life.set_flag(near, RoomLife.ENTERED, true)
	_down(near)
	var mouth: Vector2 = flow.biome.mouth_rect(door, 0 if map.end_room(door, 0) == near else 1).get_center()
	var place: Vector2 = flow.biome.room_rect(near).get_center().lerp(mouth, 0.7)
	for at in 120:
		(flow.get_wizard(0) as Actor).set_local_place(place)
		tick.run(DT)
	check(flow.biome.laid_set()[near] != 0, "the hall is laid")
	check(flow.biome.laid_set()[map.rooms() + door] == 0 and flow.biome.laid_set()[first] == 0, "nothing behind the door")
	check((flow.projectiles.grid() as RoomGrid).circle_blocked(mouth, 6.0), "the hall's edge closed there")
	check(not (flow.projectiles.grid() as RoomGrid).is_mouth(mouth), "no mouth in it yet")
	for boss: int in _bosses(false):
		if boss != near:
			_down(boss)
	_stand_until_laid(place, first)
	check(flow.biome.laid_set()[first] != 0 and flow.biome.laid_set()[map.rooms() + door] != 0, "both once the door is open")
	var grid: RoomGrid = flow.projectiles.grid()
	check(grid.is_mouth(mouth) and not grid.is_shut_mouth(mouth), "and a mouth to walk through")


## The wizard held at `place` until piece `piece` is laid (pieces come in stages), at most ten seconds.
func _stand_until_laid(place: Vector2, piece: int) -> void:
	for at in 600:
		(flow.get_wizard(0) as Actor).set_local_place(place)
		tick.run(DT)
		if flow.biome.laid_set()[piece] != 0:
			return


func test_entering_the_place_does_not_open_its_door() -> void:
	# Another main join opens as the biome behind it is reached; the last place's waits for the bosses.
	flow.life.set_flag(flow.biome.map.first_room(PLACE), RoomLife.ENTERED, true)
	flow.call(&"_follow_joins")
	check(flow.world_joins.last_room_shut() != WorldJoins.NONE, "still shut")


func test_each_boss_s_gate_waits_for_the_one_before() -> void:
	for boss: int in _bosses(false):
		check(not flow.gates.is_waiting(boss), "a place's one boss waits for none")
		_down(boss)
	var order: Array[int] = _bosses(true)
	check_equal(order.size(), 3, "three bosses")
	check(not flow.gates.is_waiting(order[0]) and flow.gates.is_waiting(order[1]) and flow.gates.is_waiting(order[2]), "the first one's turn")
	check(flow.call(&"_gate_held", order[1]), "the second's gate is held, to a step over it too")
	_down(order[0])
	check(not flow.gates.is_waiting(order[1]) and flow.gates.is_waiting(order[2]), "the second's")
	check(not flow.call(&"_gate_held", order[1]), "its gate free")
	_down(order[1])
	check(not flow.gates.is_waiting(order[2]), "the third's")


func test_the_run_ends_where_the_last_of_them_falls() -> void:
	check_equal(flow.biome.map.last_ending, WorldRules.ENDING_OWN, "the trial asks for an ending of its own")
	for boss: int in _bosses(false):
		_down(boss)
	var order: Array[int] = _bosses(true)
	var ends: Array[bool] = []
	for boss: int in order:
		flow.life.set_flag(boss, RoomLife.CLEARED, true)
		ends.append(flow.world_joins.last_boss_fell_in(boss, flow.life))
	check_equal(ends, [false, false, true] as Array[bool], "as the third falls, not before")
	check_equal(flow.gates.portal_room, GatherDoors.NONE, "no gate yet")
	flow.call(&"_end_world", order[2])
	check_equal(flow.gates.portal_room, GatherDoors.NONE, "nor then")
	check(flow.ending.opened, "the run's own ending opens instead")


func test_a_snapshot_keeps_the_door_and_the_order() -> void:
	var outside: Array[int] = _bosses(false)
	var order: Array[int] = _bosses(true)
	var last: int = outside.pop_back()
	for boss: int in outside:
		_down(boss)
	tick.run(DT)
	var areas: Dictionary = tick.state_areas()
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	var played: PackedInt64Array = _play_on(last, order[0])
	check_equal(flow.world_joins.last_room_shut(), WorldJoins.NONE, "opened after the snapshot")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored")
	var first: int = flow.biome.map.first_room(PLACE)
	check(flow.world_joins.last_room_shut() == first and _held(first), "the door shut again, the place not there")
	check(not flow.passed_gates.is_passed(first), "and marked again")
	check(flow.gates.is_waiting(order[1]), "the second boss waits again")
	check_equal(_play_on(last, order[0]), played, "played on the same")


## The door opened by `last` falling, then the first boss inside down, each a while played: each tick's state.
func _play_on(last: int, inside: int) -> PackedInt64Array:
	var hashes := PackedInt64Array()
	for boss: int in [last, inside]:
		_down(boss)
		for at in 15:
			tick.run(DT)
			hashes.append(_hash())
	return hashes

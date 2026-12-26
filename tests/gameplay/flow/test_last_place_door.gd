extends "res://tests/support/suite.gd"
## The world's last place in play (the wizard's castle CS8b; `WorldBosses`, `WorldJoins`, `GatherDoors.hold`),
## on the real autoloads, in the trial run that has one:
##
## - it is come to by its doorstep, whose way on is its door (the wizard's castle CS8a);
## - its door is shut, nothing behind it is laid and the views are told what it waits for, until every boss
##   outside it is down, and one still standing keeps it shut;
## - each boss's gate in it waits for the one before;
## - the run ends as its last boss falls, not before: by the last gate, the place's own ending not made yet;
## - the views are told its bosses, who is down, as each falls and again after a restore (`last_door_shown`);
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


## The room behind the door: past the doorstep, the place's first room (CS8a).
func _behind() -> int:
	return flow.world_joins.door_room


## The bridge from the doorstep to it.
func _flap_way() -> int:
	var map: BiomeMap = flow.biome.map
	for bridge in map.bridges():
		if map.end_room(bridge, 0) == _behind() and map.end_room(bridge, 1) == map.first_room(PLACE) or map.end_room(bridge, 1) == _behind() and map.end_room(bridge, 0) == map.first_room(PLACE):
			return bridge
	return -1


func test_the_door_is_the_way_on_from_the_doorstep() -> void:
	var map: BiomeMap = flow.biome.map
	var step: int = map.first_room(PLACE)
	check(flow.world_joins.has_doorstep() and _behind() != step, "a doorstep before the door")
	check_equal(map.room_templates[step], &"castle_doorstep", "the castle's")
	check_equal(map.room_templates[_behind()], &"castle_hall", "the front hall behind it")
	check(_flap_way() >= 0 and map.bridge_templates[_flap_way()] == &"castle_flap_way", "by the flap's own way")
	check_equal(map.joins_of(step), 2, "one way in, and the flap")
	for join in flow.world_joins.joins():
		check(not flow.world_joins.is_last_door(join), "the join into the place is no door of the bosses'")


func test_the_door_opens_once_every_boss_outside_is_down() -> void:
	var map: BiomeMap = flow.biome.map
	var step: int = map.first_room(PLACE)
	var outside: Array[int] = _bosses(false)
	check_equal(outside.size(), PLACE, "a boss in each place outside")
	for boss: int in outside:
		check_equal(flow.world_joins.last_room_shut(), _behind(), "shut while the boss in room %d stands" % boss)
		check(flow.passed_gates.gate_of(_behind()) == GateRule.GATE_BOSSES and not flow.passed_gates.is_passed(_behind()), "and told so")
		for room in range(step + 1, map.first_room(PLACE + 1)):
			check(_held(room) and flow.biome.laid_set()[room] == 0, "room %d behind it is not there" % room)
		check(_held(map.rooms() + _flap_way()), "nor the way to it")
		check(not _held(step), "the doorstep may be laid")
		_down(boss)
	check_equal(flow.world_joins.last_room_shut(), WorldJoins.NONE, "open")
	check(flow.passed_gates.is_passed(_behind()), "the mark passed")
	check(not _held(_behind()) and not _held(map.rooms() + _flap_way()), "and the place may be laid")


## A skull a boss is told in the places' order, once as each falls, with a cue at the door, and again as it
## stands after a restore.
func test_the_view_is_told_who_is_down() -> void:
	var told: Array = []
	var cues: Array[StringName] = []
	var on_door := func(room: int, mouth: Rect2, way: Vector2, down: PackedByteArray, again: bool) -> void:
		told.append([room, mouth, way, down, again])
	var on_cue := func(_caster: int, cue: StringName, _at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if cue == WorldJoins.LIGHT_CUE or cue == WorldJoins.OPEN_CUE:
			cues.append(cue)
	flow.events.last_door_shown.connect(on_door)
	flow.events.cue_shown.connect(on_cue)
	var outside: Array[int] = _bosses(false)
	var areas: Dictionary = tick.state_areas()
	var before: Snapshot = null
	# The second place's boss first: its own skull, not the first in the row.
	for at: int in [1, 0, 2, 3]:
		if at == 3:
			before = Snapshot.take(areas, root)
		_down(outside[at])
		_down(outside[at])
	check_equal(told.size(), 4, "told once as each falls")
	check_equal(told.map(func(one: Array) -> Array: return Array(one[3] as PackedByteArray)), [[0, 1, 0, 0], [1, 1, 0, 0], [1, 1, 1, 0], [1, 1, 1, 1]], "in the places' order")
	check_equal(cues, [WorldJoins.LIGHT_CUE, WorldJoins.LIGHT_CUE, WorldJoins.LIGHT_CUE, WorldJoins.OPEN_CUE] as Array[StringName], "heard as each lights, the last as the door opens")
	var room: int = told[0][0]
	check_equal(room, flow.biome.map.first_room(PLACE), "at the doorstep, the room before the door")
	check_equal(told[0][2], Vector2.UP, "the flap in its north")
	check(flow.biome.room_rect(room).grow(1.0).encloses(told[0][1] as Rect2) and (told[0][2] as Vector2).length() == 1.0, "at its mouth, the way out of it")
	told.clear()
	cues.clear()
	check_equal(before.restore(areas, root), PackedStringArray(), "restored")
	check_equal(told.size(), 1, "told again after a restore")
	check_equal([Array(told[0][3] as PackedByteArray), told[0][4], cues.size()], [[1, 1, 1, 0], true, 0], "as it stands, nothing heard")
	flow.events.last_door_shown.disconnect(on_door)
	flow.events.cue_shown.disconnect(on_cue)


## The doorstep is come to as any place is, once the boss before it is down; the flap in its door stays shut.
func test_a_party_on_the_doorstep_finds_nothing_behind_the_shut_door() -> void:
	var map: BiomeMap = flow.biome.map
	var step: int = map.first_room(PLACE)
	var before: int = _bosses(false).back()
	var into: int = -1
	for join in flow.world_joins.joins():
		if flow.world_joins.hidden[join] == 0 and flow.world_joins.biome_b[join] == PLACE:
			into = join
	check(not flow.world_joins.is_open(into), "shut while the boss before it stands")
	flow.life.set_flag(before, RoomLife.ENTERED, true)
	_down(before)
	check(flow.world_joins.is_open(into), "open as it falls, the others standing")
	var way: int = _flap_way()
	var mouth: Vector2 = flow.biome.mouth_rect(way, 0 if map.end_room(way, 0) == step else 1).get_center()
	var place: Vector2 = mouth + Vector2(0, 60)
	_stand_until_laid(place, step)
	for at in 60:
		_stand(place)
	check(flow.biome.laid_set()[step] != 0, "the doorstep is laid")
	check(flow.life.has(step, RoomLife.ENTERED), "and entered")
	check_equal(flow.world_scaling.scales[PLACE], 0.0, "which fixes no scale: bosses still stand")
	# A pocket opened from there (a rift shard's) is as deep as the place all the same.
	var now: float = WorldRules.biome_scale(flow.world_scaling.depth_of(PLACE), flow.world_joins.bosses.places_done(flow.life), map.depth_step(), map.boss_step())
	check(now > 1.0, "deep already")
	check_equal(flow.world_scaling.scale_now(PLACE, flow.world_joins.bosses.places_done(flow.life), map), now, "as strong as the place stands now")
	check_equal(flow.world_scaling.scales[PLACE], 0.0, "and still not fixed")
	check(flow.biome.laid_set()[map.rooms() + way] == 0 and flow.biome.laid_set()[_behind()] == 0, "nothing behind the door")
	check((flow.projectiles.grid() as RoomGrid).circle_blocked(mouth, 6.0), "the flap shut")
	for boss: int in _bosses(false):
		if boss != before:
			_down(boss)
	_stand_until_laid(place, _behind())
	check(flow.biome.laid_set()[_behind()] != 0 and flow.biome.laid_set()[map.rooms() + way] != 0, "both once the door is open")
	check((flow.projectiles.grid() as RoomGrid).is_mouth(mouth), "and a mouth to walk through")
	# Through the flap: whoever is in it is in the hall next, with the pair.
	for at in 240:
		if flow.life.has(_behind(), RoomLife.ENTERED):
			break
		_stand(mouth + Vector2(0, -24))
	check(flow.life.has(_behind(), RoomLife.ENTERED), "the hall entered")
	check_equal(flow.world_scaling.scales[PLACE], WorldRules.biome_scale(flow.world_scaling.depth_of(PLACE), _bosses(false).size(), map.depth_step(), map.boss_step()), "the place as strong as every boss outside it down makes it")
	for at in 30:
		tick.run(DT)
	var hall: Rect2 = flow.biome.room_rect(_behind())
	check(hall.has_point((flow.get_wizard(0) as Actor).place()), "the wizard in it")


func _stand(place: Vector2) -> void:
	(flow.get_wizard(0) as Actor).set_local_place(place)
	tick.run(DT)


## The wizard held at `place` until piece `piece` is laid (pieces come in stages), at most ten seconds.
func _stand_until_laid(place: Vector2, piece: int) -> void:
	for at in 600:
		(flow.get_wizard(0) as Actor).set_local_place(place)
		tick.run(DT)
		if flow.biome.laid_set()[piece] != 0:
			return


func test_entering_the_place_does_not_open_its_door() -> void:
	# Another main join opens as the biome behind it is reached; the last place's waits for the bosses.
	flow.life.set_flag(_behind(), RoomLife.ENTERED, true)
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
	var first: int = _behind()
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

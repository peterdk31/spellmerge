extends "res://tests/support/suite.gd"
## A biome's gates passed (open-world OW4, docs/milestones/open-world.md, "A. Come back with the right
## build: gates"; gameplay/flow/gates.gd): on the real autoloads, in the split test map
## (tests/support/biome_maps.gd: the nave room 0, the antechamber west, room 1, the court east, room 2).
## Flow's doors follow the map's gates (a rock's element its need), a map made by hand is gated by the
## run's rules, a gate passed is told once (`gate_passed`) and stays passed, through a snapshot too, and
## the view is told every gate (`gates_shown`) as the biome begins, after a restore and as it goes.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const WEST: int = 1
const EAST: int = 2

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var projectiles: Node
var passed_told: Array = []
var shown: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	passed_told.clear()
	shown.clear()
	events.connect("gate_passed", _on_passed)
	events.connect("gates_shown", _on_shown)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.disconnect("gate_passed", _on_passed)
	events.disconnect("gates_shown", _on_shown)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	frames.call("begin_step", DT)
	flow.stop_run()
	flow.mode = FlowScript.MODE_RUN
	tick.begin_run()


func _on_passed(room: int, gate: StringName) -> void:
	passed_told.append([room, gate])


func _on_shown(gates: Array[StringName], needs: Array[StringName], passed: PackedByteArray, again: bool) -> void:
	shown.append([gates, needs, passed, again])


## The split map, the antechamber of `west_kind` and the court of `east_kind`, one seat; `gates` (by
## room: [gate, need]) placed on it first, or none (a map made by hand).
func _start(west_kind: StringName, east_kind: StringName, gates: Dictionary = {}) -> BiomeMap:
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[WEST] = west_kind
	map.room_kinds[EAST] = east_kind
	if not gates.is_empty():
		map.clear_gates()
		for room: int in gates:
			map.set_gate(room, gates[room][0], gates[room][1])
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, map, fights), "the biome starts")
	return map


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


## `element` touches the floor at room `room`'s first door's rock (the next tick breaks it).
func _touch(room: int, element: StringName) -> void:
	for door in flow.locks.doors():
		if flow.locks.door_rooms[door] == room:
			events.emit_signal("floor_touched", 0, element, flow.locks.rock_of(door).get_center(), 8.0, 0)
			return


func test_flows_doors_follow_the_maps_gates_and_a_rocks_need() -> void:
	_start(&"fight", &"fight", {WEST: [GateRule.GATE_ROCK, &"frost"], EAST: [GateRule.GATE_KEY, GateRule.NEED_KEY]})
	_ticks(1)
	check_equal(flow.locks.rule_of(WEST), LockDoors.RULE_ROCK, "a rock before the antechamber, though a fight kind: in its own mouth")
	check_equal(flow.locks.element_of(WEST), &"frost", "broken by its need")
	check_equal(flow.locks.rule_of(EAST), LockDoors.RULE_KEY, "a key door before the court")
	check_equal(flow.passed_gates.gate_of(WEST), GateRule.GATE_ROCK, "the gates kept")
	check_equal(flow.passed_gates.need_of(WEST), &"frost", "with their needs")
	check(not shown.is_empty() and shown.back()[0] == [&"", GateRule.GATE_ROCK, GateRule.GATE_KEY] and not shown.back()[3], "the view told every gate as the biome begins: %s" % [shown])
	check_equal(shown.back()[1][WEST], &"frost", "and each need")


func test_a_treasure_rooms_rock_ends_its_shown_way_and_a_lairs_hides_it() -> void:
	var map: BiomeMap = _start(&"treasure", &"lair", {WEST: [GateRule.GATE_ROCK, &"frost"], EAST: [GateRule.GATE_ROCK, &"fire"]})
	_ticks(1)
	check_equal(flow.locks.rule_of(WEST), LockDoors.RULE_ROCK, "a treasure room's rock: its way kept visible (the owner, 2026-12-10)")
	check_equal(flow.locks.rule_of(EAST), LockDoors.RULE_SECRET, "a lair's rock: its way hidden, as before")
	check(flow.locks.is_rock(WEST) and flow.locks.is_rock(EAST), "both rocks")
	var seen: Dictionary = {}
	for door in flow.locks.doors():
		var room: int = flow.locks.door_rooms[door]
		var bridge: int = flow.locks.door_bridges[door]
		if bridge < 0:
			continue
		seen[room] = true
		var at: int = map.end_room(bridge, flow.locks.door_ends[door])
		if room == WEST:
			check_equal(at, WEST, "the treasure room's rock stands in its own mouth, at the end of its bridge")
			check_equal(flow.locks.rock_of(door), flow.locks.mouth_of(door), "the rock is its mouth, as a key door's")
		else:
			check(at != EAST, "the lair's rock stands where its bridge leaves the room it hangs off (the bridge hidden)")
	check(seen.has(WEST) and seen.has(EAST), "a door for each: %s" % [seen.keys()])
	_touch(WEST, &"frost")
	_ticks(2)
	check(flow.locks.is_open(WEST), "frost at the treasure room's rock breaks it")
	check(flow.passed_gates.is_passed(WEST), "and its gate is passed")
	check(not flow.locks.is_open(EAST), "the lair's stays shut")


func test_a_map_made_by_hand_is_gated_by_the_runs_rules() -> void:
	var map: BiomeMap = _start(&"treasure", &"secret")
	_ticks(1)
	check(flow.biome.map.has_gates(), "its gates placed as it began")
	check_equal(flow.biome.map.gate_of(WEST), GateRule.GATE_KEY, "a treasure room behind a key door (the crypt's rules)")
	check_equal(flow.biome.map.gate_of(EAST), GateRule.GATE_ROCK, "a secret room behind a rock")
	check(flow.biome.map.need_of(EAST) != &"", "its element rolled")
	check_equal(flow.biome.map.gate_of(0), &"", "the start room behind none")
	check(not map.has_gates(), "the map handed in is not changed")


func test_a_gate_passed_is_told_once_and_stays_passed_through_a_snapshot() -> void:
	_start(&"fight", &"secret", {EAST: [GateRule.GATE_ROCK, &"fire"]})
	_ticks(1)
	check(not flow.passed_gates.is_passed(EAST), "not passed yet")
	var before := Snapshot.take(tick.state_areas(), root)
	_touch(EAST, &"fire")
	_ticks(1)
	check(flow.locks.is_open(EAST), "its rock broke")
	check(flow.passed_gates.is_passed(EAST), "its gate passed")
	check_equal(passed_told, [[EAST, GateRule.GATE_ROCK]], "told once")
	_ticks(5)
	check_equal(passed_told.size(), 1, "and never again")
	var after := Snapshot.take(tick.state_areas(), root)
	shown.clear()
	check(before.restore(tick.state_areas(), root).is_empty(), "the snapshot before restored")
	check(not flow.passed_gates.is_passed(EAST) and not flow.locks.is_open(EAST), "its gate not passed then")
	check(not shown.is_empty() and shown.back()[3] and shown.back()[2][EAST] == 0, "the view told again, not passed: %s" % [shown])
	shown.clear()
	check(after.restore(tick.state_areas(), root).is_empty(), "the snapshot after restored")
	check(flow.passed_gates.is_passed(EAST) and flow.locks.is_open(EAST), "a gate passed stays passed through a snapshot")
	check(not _grid().is_shut_mouth(flow.locks.mouth_of(0).get_center()), "its door open in the grid again")
	check(not shown.is_empty() and shown.back()[3] and shown.back()[2][EAST] == 1, "the view told again, passed")
	_ticks(3)
	check_equal(passed_told.size(), 1, "nothing told twice after the restore")
	flow.stop_run()
	check(not shown.is_empty() and (shown.back()[0] as Array).is_empty(), "the biome gone: no gate")


func test_a_key_door_spent_passes_its_gate() -> void:
	_start(&"treasure", &"fight")
	_ticks(1)
	flow.locks.open(WEST, _grid())
	_ticks(1)
	check(flow.passed_gates.is_passed(WEST), "its door open: its gate passed")
	check_equal(passed_told, [[WEST, GateRule.GATE_KEY]], "told as a key door's")


## A water gate (open-world OW5, `WaterGates`): its band of still water lies across the bridge into its
## room, no door; frost on it passes the gate (told once, through a snapshot too), and the water comes
## back as the ice melts while the gate stays passed. Nothing else opens it.
func test_a_water_gate_is_passed_once_frozen_and_its_water_comes_back() -> void:
	_start(&"fight", &"treasure", {EAST: [GateRule.GATE_WATER, GateRule.NEED_FROST]})
	_ticks(1)
	check_equal(flow.water_gates.bands(), 1, "a band across the court's one bridge")
	check_equal(flow.locks.rule_of(EAST), LockDoors.RULE_NONE, "no door of the locks")
	var band: Rect2 = flow.water_gates.band_rect(0)
	var grid: RoomGrid = _grid()
	check(grid.is_open_water(band.get_center()), "its band is open water")
	check(not flow.passed_gates.is_passed(EAST), "not passed yet")
	events.emit_signal("floor_touched", 0, &"fire", band.get_center(), 16.0, 0)
	_ticks(2)
	check(not flow.passed_gates.is_passed(EAST), "fire passes nothing")
	var before := Snapshot.take(tick.state_areas(), root)
	events.emit_signal("floor_touched", 0, &"frost", band.get_center(), 16.0, 0)
	_ticks(30)
	check(grid.water.is_ice(grid.cell_of(band.get_center())), "the band froze")
	check(flow.passed_gates.is_passed(EAST), "its gate passed")
	check_equal(passed_told, [[EAST, GateRule.GATE_WATER]], "told once")
	check(before.restore(tick.state_areas(), root).is_empty(), "the snapshot before restored")
	check(not flow.passed_gates.is_passed(EAST) and grid.is_open_water(band.get_center()), "not passed then, the water open again")
	check_equal(flow.water_gates.bands(), 1, "its band laid again")
	events.emit_signal("floor_touched", 0, &"frost", band.get_center(), 16.0, 0)
	_ticks(int((RoomWater.ICE_SECONDS + 1.0) / DT))
	check(flow.passed_gates.is_passed(EAST), "passed")
	check(grid.is_open_water(band.get_center()), "the water came back")
	check_equal(passed_told.size(), 2, "told once more after the restore, never again as it melts")

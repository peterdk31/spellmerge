extends "res://tests/support/suite.gd"
## The band gates (open-world OW5b, docs/milestones/open-world.md, "A. Come back with the right build:
## gates"; gameplay/flow/build_gates.gd): on the real autoloads, in the split test map
## (tests/support/biome_maps.gd: the nave room 0, the antechamber west, room 1, the court east, room
## 2), the court gated. Thorn vines burn to fire alone and stay burnt; the heavy block slides a cell a
## shove, out of its gap, and a pull draws it back; the dark way's lamps light to fire and lightning,
## passed once both are lit; a hole lies across the way, its gate passed once a body stands in its
## room. Each one's cells stop a walk and a way-finder (`RoomGrid.walk_blocked`), its gate is told
## passed once, and its state (burnt, slid, lit) and the stones it lays go back and forth through a
## snapshot.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const EAST: int = 2

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var projectiles: Node
var passed_told: Array = []
var bands_told: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	passed_told.clear()
	bands_told.clear()
	events.connect("gate_passed", _on_passed)
	events.connect("gate_band_shown", _on_band)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.disconnect("gate_passed", _on_passed)
	events.disconnect("gate_band_shown", _on_band)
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


func _on_band(band: int, gate: StringName, _area: Rect2, _way: Vector2, state: int, room: int) -> void:
	bands_told.append([band, gate, state, room])


## The split map with the court behind `gate`, one seat, a tick in.
func _start(gate: StringName) -> void:
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[EAST] = &"treasure"
	map.clear_gates()
	map.set_gate(EAST, gate, GateRule.fixed_need(gate))
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, map, fights), "the biome starts")
	_ticks(1)
	check_equal(flow.build_gates.bands(), 1, "a band across the court's one bridge")
	check_equal(flow.build_gates.band_gate(0), gate, "of its gate")
	check_equal(flow.build_gates.band_room(0), EAST, "before the court")
	check_equal(flow.locks.rule_of(EAST), LockDoors.RULE_NONE, "no door of the locks")
	check(not flow.passed_gates.is_passed(EAST), "not passed yet")


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


## True when a walk stops at the cell under `at` (a wall, a stone, a hole: what a way-finder minds,
## `RoomGrid.walk_blocked`).
func _walk_stops(at: Vector2) -> bool:
	return _grid().circle_blocked(at, 1.0, true)


## The doorway's middle cell in band 0, `cells` cells off its middle across the way.
func _across(cells: int) -> Vector2:
	var way: Vector2 = flow.build_gates.band_way(0)
	var rect: Rect2 = flow.build_gates.band_rect(0)
	return rect.get_center() + Vector2(absf(way.y), absf(way.x)) * RoomGrid.WALL_CELL * (float(cells) + 0.5)


func test_thorn_vines_burn_to_fire_alone_and_stay_burnt_through_a_snapshot() -> void:
	_start(GateRule.GATE_VINES)
	var middle: Vector2 = flow.build_gates.band_rect(0).get_center()
	check(_walk_stops(_across(0)) and _walk_stops(_across(-3)), "the vines stop a walk across the doorway")
	check(not bands_told.is_empty() and bands_told.back() == [0, GateRule.GATE_VINES, 0, EAST], "the view told the band: %s" % [bands_told])
	events.emit_signal("floor_touched", 0, &"frost", middle, 8.0, 0)
	events.emit_signal("floor_touched", 0, &"lightning", middle, 8.0, 0)
	_ticks(2)
	check_equal(flow.build_gates.state_of(0), 0, "frost and lightning burn nothing")
	var before := Snapshot.take(tick.state_areas(), root)
	events.emit_signal("floor_touched", 0, &"fire", middle + flow.build_gates.band_way(0) * -12.0, 4.0, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 1, "fire beside them burns them")
	check(not _walk_stops(_across(0)) and not _walk_stops(_across(-3)), "the way open")
	check(flow.passed_gates.is_passed(EAST), "the gate passed")
	check_equal(passed_told, [[EAST, GateRule.GATE_VINES]], "told once")
	check_equal(bands_told.back(), [0, GateRule.GATE_VINES, 1, EAST], "the view told them burnt")
	var after := Snapshot.take(tick.state_areas(), root)
	check(before.restore(tick.state_areas(), root).is_empty(), "the snapshot before restored")
	check_equal(flow.build_gates.state_of(0), 0, "unburnt then")
	check(_walk_stops(_across(0)), "their stones laid again")
	check(after.restore(tick.state_areas(), root).is_empty(), "the snapshot after restored")
	check_equal(flow.build_gates.state_of(0), 1, "they stay burnt")
	check(not _walk_stops(_across(0)), "no stone laid again")
	check(flow.passed_gates.is_passed(EAST), "still passed")
	_ticks(3)
	check_equal(passed_told.size(), 1, "never told again")


func test_the_heavy_block_slides_a_cell_a_shove_out_of_its_gap() -> void:
	_start(GateRule.GATE_BLOCK)
	var way: Vector2 = flow.build_gates.band_way(0)
	var gap: Rect2 = flow.build_gates.block_rect(0)
	check(_walk_stops(gap.get_center()), "the block stands in its gap")
	check(_walk_stops(_across(-3)) and _walk_stops(_across(2)), "rubble either side of it")
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() - way * 20.0, 0.0, false, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 0, "a shove too far off moves nothing")
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() - way * 9.0, 0.0, false, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 1, "a shove from the near side slides it a cell on along the bridge")
	check(not flow.passed_gates.is_passed(EAST), "half out of its gap: not passed")
	var before := Snapshot.take(tick.state_areas(), root)
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() - way * 9.0, 0.0, false, 0)
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() - way * 9.0, 0.0, false, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 2, "a cell a step, though two shoves came in it")
	check(not _walk_stops(gap.get_center()), "the gap clear")
	check(_walk_stops(flow.build_gates.block_rect(0).get_center()), "the block's stones where it stands")
	check(flow.passed_gates.is_passed(EAST), "the gate passed")
	check_equal(passed_told, [[EAST, GateRule.GATE_BLOCK]], "told once")
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() - way * 9.0, 0.0, true, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 2, "its gap clear, it stays out of the way: a pull moves it no more")
	check(flow.passed_gates.is_passed(EAST), "a gate passed stays passed")
	check(before.restore(tick.state_areas(), root).is_empty(), "the snapshot restored")
	check_equal(flow.build_gates.state_of(0), 1, "slid a cell, as it was")
	check(not flow.passed_gates.is_passed(EAST), "not passed then")
	check(_walk_stops(flow.build_gates.block_rect(0).get_center()), "its stones laid where it stood")
	var middle_of_gap: Vector2 = gap.get_center() - way * RoomGrid.WALL_CELL * 0.5
	check(not _walk_stops(middle_of_gap), "its gap's first row open")
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() - way * 9.0, 0.0, true, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 0, "a pull from the near side draws it back a cell, into its gap")
	var side := Vector2(way.y, -way.x)
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() + side * 10.0 - way * 2.0, 0.0, false, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 0, "a shove from its side moves it not at all")


func test_the_block_never_slides_onto_a_body() -> void:
	_start(GateRule.GATE_BLOCK)
	var way: Vector2 = flow.build_gates.band_way(0)
	var wizard: Node2D = flow.get_wizard(0)
	# Where the simulation reads it: its row (`Actor.set_place_of`), the world's place carried out of it.
	Actor.set_place_of(wizard, flow.world.to_global(flow.build_gates.block_rect(0).get_center() + way * 12.0))
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() - way * 9.0, 0.0, false, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 0, "a body where it would go: it stays")
	# Nor onto one that has vanished there: it would come back in the stones.
	check((wizard as Actor).fade.start(FadeMove.new()), "it vanishes")
	_ticks(15)
	check((wizard as Actor).is_gone(), "gone")
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() - way * 9.0, 0.0, false, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 0, "it stays all the same")


## A foe freed may stay listed in Flow: the block looks past it for bodies in its way, and slides.
func test_a_freed_foe_still_listed_does_not_hold_the_block() -> void:
	_start(GateRule.GATE_BLOCK)
	var gone := Node2D.new()
	flow._enemies.push_front(gone)
	gone.free()
	var way: Vector2 = flow.build_gates.band_way(0)
	events.emit_signal("floor_shoved", 0, flow.build_gates.block_rect(0).get_center() - way * 9.0, 0.0, false, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 1, "the shove slides it a cell")


func test_the_dark_ways_lamps_light_to_fire_and_lightning() -> void:
	_start(GateRule.GATE_DARK)
	var lamps: PackedVector2Array = flow.build_gates.lamps_of(0)
	check_equal(lamps.size(), BuildGates.LAMPS, "two lamps")
	check(not _walk_stops(flow.build_gates.band_rect(0).get_center()), "the dark is never a wall")
	events.emit_signal("floor_touched", 0, &"frost", lamps[0], 8.0, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 0, "frost lights nothing")
	var elements: Array[StringName] = [&"lightning"]
	events.emit_signal("floor_passed", PackedInt32Array([0]), PackedInt64Array([0]), elements, PackedVector2Array([lamps[0]]))
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 1, "a lightning shot passing over the first lights it")
	check(not flow.passed_gates.is_passed(EAST), "one lamp of two: not passed")
	var before := Snapshot.take(tick.state_areas(), root)
	events.emit_signal("floor_touched", 0, &"fire", lamps[1], 0.0, 0)
	_ticks(1)
	check_equal(flow.build_gates.state_of(0), 3, "fire on the second lights it")
	check(flow.passed_gates.is_passed(EAST), "every lamp lit: passed")
	check_equal(passed_told, [[EAST, GateRule.GATE_DARK]], "told once")
	check(before.restore(tick.state_areas(), root).is_empty(), "the snapshot restored")
	check_equal(flow.build_gates.state_of(0), 1, "one lamp lit, as it was")


func test_a_hole_lies_across_the_way_and_its_gate_passes_once_a_body_stands_in_its_room() -> void:
	_start(GateRule.GATE_HOLE)
	var grid: RoomGrid = _grid()
	check(grid.is_hole(flow.build_gates.band_rect(0).get_center()), "a hole across the doorway")
	check(_walk_stops(_across(0)) and _walk_stops(_across(-3)), "a walk stops at it, and a way-finder")
	check(not flow.passed_gates.is_passed(EAST), "not passed")
	var wizard: Node2D = flow.get_wizard(0)
	Actor.set_place_of(wizard, flow.world.to_global(flow.biome.room_rect(EAST).get_center()))
	_ticks(1)
	check(flow.passed_gates.is_passed(EAST), "a body in its room: passed")
	check_equal(passed_told, [[EAST, GateRule.GATE_HOLE]], "told once")
	var before := Snapshot.take(tick.state_areas(), root)
	check(before.restore(tick.state_areas(), root).is_empty(), "a snapshot restored")
	check(grid.is_hole(flow.build_gates.band_rect(0).get_center()), "the hole laid again")
	flow.stop_run()
	check(not bands_told.is_empty() and bands_told.back()[0] == -1, "the biome gone: every band forgotten")


## A step checks only the bands that may pass now (open, or a hole's), worked out again whenever the
## bands' states or the gates passed change, also when written from outside (a restore): the
## performance pass of 2026-12-13, a world's many bands never each checked a tick.
func test_a_step_checks_the_bands_that_may_pass_and_follows_their_states() -> void:
	_start(GateRule.GATE_VINES)
	_ticks(1)
	check_equal(flow.build_gates.checked(), 0, "vines not burnt: nothing to check")
	# Burnt as a restore would write it, with no touch heard.
	flow.build_gates.states[0] = 1
	_ticks(1)
	check(flow.passed_gates.is_passed(EAST), "the state written is followed: the gate passed")
	check_equal(passed_told, [[EAST, GateRule.GATE_VINES]], "told once")
	_ticks(1)
	check_equal(flow.build_gates.checked(), 0, "a band passed is checked no more")


func test_a_holes_band_is_checked_every_step_until_passed() -> void:
	_start(GateRule.GATE_HOLE)
	_ticks(1)
	check_equal(flow.build_gates.checked(), 1, "a hole's band waits for a body in its room")
	check(not flow.passed_gates.is_passed(EAST), "nobody there: not passed")

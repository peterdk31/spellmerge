extends "res://tests/support/suite.gd"
## The puzzle gates (open-world OW6, docs/milestones/open-world.md, "A. Come back with the right build:
## gates"; gameplay/flow/puzzles.gd): on the real autoloads, in the split test map
## (tests/support/biome_maps.gd: the nave room 0, its template marking a puzzle zone, the antechamber
## west, room 1, the court east, room 2), the court behind a puzzle gate and its puzzle in the nave.
## Each puzzle solved by one wizard alone, driven through its seat's frames: the runes walked in the
## clue's order, the braziers lit by every starter build's own staffs, the stones pushed onto two plates
## and the wizard standing on the third. A wrong step resets each (a rune out of order, the braziers'
## time running out, a stone pushed off the zone), nothing counting while it resets; solving one lifts
## its seal (its cells stop a walk until then) and passes its gate, told once; a puzzle's state goes
## back and forth through a snapshot, its stones' cells on the grid too; the runes' order is rolled
## under the puzzle purpose, keyed by the room, the same for the same seed.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const NAVE: int = 0
const EAST: int = 2
## How long a walk to a spot may take, in ticks.
const WALK_TICKS: int = 240

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var projectiles: Node
var passed_told: Array = []
var shown_told: Array = []
var order_told: PackedInt32Array = PackedInt32Array()
var drive: Drive = null


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	passed_told.clear()
	shown_told.clear()
	events.connect("gate_passed", _on_passed)
	events.connect("puzzle_shown", _on_shown)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.disconnect("gate_passed", _on_passed)
	events.disconnect("puzzle_shown", _on_shown)
	frames.call("set_source", 0, null)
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


func _on_shown(puzzle: int, gate: StringName, _area: Rect2, _pieces: PackedVector2Array, order: PackedInt32Array, progress: int, _left: float, resetting: float, solved: bool, room: int) -> void:
	shown_told.append([puzzle, gate, progress, resetting > 0.0, solved, room])
	order_told = order


## The split map with the court behind the puzzle gate `gate`, one seat driven by `drive` (wearing
## `build`, when given), a tick in.
func _start(gate: StringName, build: StarterBuild = null) -> void:
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[EAST] = &"treasure"
	map.clear_gates()
	map.set_gate(EAST, gate, &"")
	input.add_virtual_device(0)
	drive = Drive.new()
	frames.call("set_source", 0, drive)
	var party: PartyLoadout = null
	if build != null:
		party = PartyLoadout.new()
		party.put(0, build.loadout(registry))
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, map, fights, party), "the biome starts")
	_ticks(1)
	check_equal(flow.puzzles.puzzles(), 1, "one puzzle")
	check_equal(flow.puzzles.gate_of(0), gate, "of its gate")
	check_equal(flow.puzzles.room_of(0), EAST, "for the court")
	check_equal(flow.puzzles.host_of(0), NAVE, "in the nave beside it, whose template marks a puzzle zone")
	check(flow.biome.room_rect(NAVE).encloses(flow.puzzles.zone_of(0)), "its zone in the nave")
	check_equal(flow.build_gates.bands(), 1, "a seal across the court's one bridge")
	check(_walk_stops(flow.build_gates.band_rect(0).get_center()), "the seal stops a walk")
	check(not flow.passed_gates.is_passed(EAST), "not passed yet")


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


func _walk_stops(at: Vector2) -> bool:
	return _grid().circle_blocked(at, 1.0, true)


func _wizard() -> Actor:
	return flow.get_wizard(0) as Actor


func _feet() -> Vector2:
	return Actor.local_place_of(_wizard())


## The wizard put at `at` (world pixels), standing still.
func _put(at: Vector2) -> void:
	drive.move = Vector2.ZERO
	Actor.set_local_place_of(_wizard(), at)
	_ticks(1)


## The wizard walks to `at` by its frames (within 1.5 px), then stands; false when it never got there.
func _walk_to(at: Vector2) -> bool:
	for _i in WALK_TICKS:
		var off: Vector2 = at - _feet()
		if off.length() <= 1.5:
			drive.move = Vector2.ZERO
			_ticks(1)
			return true
		drive.move = off.normalized() if off.length() > 4.0 else off / 4.0
		_ticks(1)
	drive.move = Vector2.ZERO
	return false


## Piece `piece`'s rectangle of puzzle 0 (its runes, braziers or plates, then its stones).
func _piece(piece: int) -> Rect2:
	return flow.puzzles.pieces_of(0)[piece]


## The wizard steps onto rune `rune` from below and off again.
func _step_rune(rune: int) -> void:
	var middle: Vector2 = _piece(rune).get_center()
	check(_walk_to(middle + Vector2(0.0, 18.0)), "the wizard walks below rune %d" % rune)
	check(_walk_to(middle), "and onto it")
	check(_walk_to(middle + Vector2(0.0, 18.0)), "and off it")


func test_the_runes_are_stepped_in_the_clues_order_by_one_wizard() -> void:
	_start(GateRule.GATE_RUNES)
	var order: PackedInt32Array = flow.puzzles.order.slice(0, Puzzles.RUNES)
	check_equal(order, Puzzles.roll_order(tick.sim, EAST), "its order rolled under the puzzle purpose, keyed by its room")
	var sorted: Array = Array(order)
	sorted.sort()
	check_equal(sorted, [0, 1, 2, 3], "every rune once")
	_put(_piece(order[0]).get_center() + Vector2(0.0, 30.0))
	# A wrong step: a rune out of order.
	_step_rune(order[1])
	check(flow.puzzles.is_resetting(0), "a rune out of order: it resets")
	check_equal(flow.puzzles.progress[0], 0, "nothing stepped")
	check(shown_told.back()[3], "the view told it resets")
	_put(_piece(order[0]).get_center())
	_put(_piece(order[0]).get_center() + Vector2(0.0, 18.0))
	check_equal(flow.puzzles.progress[0], 0, "nothing counts while it resets")
	_ticks(roundi(Puzzles.RESET_SECONDS / DT) + 1)
	check(not flow.puzzles.is_resetting(0), "the reset over")
	_step_rune(order[0])
	_step_rune(order[1])
	check_equal(flow.puzzles.progress[0], 2, "two runes stepped in order")
	_step_rune(order[0])
	check_equal(flow.puzzles.progress[0], 2, "a rune lit already: stepped again, nothing")
	var before := Snapshot.take(tick.state_areas(), root)
	_step_rune(order[2])
	_step_rune(order[3])
	check(flow.puzzles.is_solved(0), "every rune in order: solved")
	check(flow.passed_gates.is_passed(EAST), "its gate passed")
	check_equal(passed_told, [[EAST, GateRule.GATE_RUNES]], "told once")
	_ticks(1)
	check(not _walk_stops(flow.build_gates.band_rect(0).get_center()), "its seal lifted")
	check(before.restore(tick.state_areas(), root).is_empty(), "the snapshot restored")
	check_equal(flow.puzzles.progress[0], 2, "two runes stepped, as it was")
	check_equal(flow.puzzles.order.slice(0, Puzzles.RUNES), order, "its order kept")
	check(not flow.passed_gates.is_passed(EAST) and not flow.puzzles.is_solved(0), "not solved then")
	check(_walk_stops(flow.build_gates.band_rect(0).get_center()), "its seal laid again")
	check_equal(shown_told.back()[2], 2, "the view told it as it stands")


## A room in a row whose only room with a puzzle zone lies beyond it, farther from the start: no host
## (the seal would block the only way to its puzzle), so its puzzle gate stands open from the start.
func test_a_puzzle_never_lies_beyond_its_own_gate() -> void:
	var map: BiomeMap = BiomeMaps._row(registry, [&"arena_01", &"arena_01", &"arena_05"] as Array[StringName], [0, 0, 0] as Array[int])
	map.room_kinds[1] = &"treasure"
	map.clear_gates()
	map.set_gate(1, GateRule.GATE_RUNES, &"")
	var shapes: Dictionary = registry.call(&"piece_shapes", &"crypt")
	check(map.room_shape(2, shapes).puzzle.has_area(), "the room beyond marks a puzzle zone")
	check_equal(GateRule.puzzle_hosts(map, shapes)[1], -1, "but lies beyond the gate: no host")
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, map, fights), "the biome starts")
	_ticks(1)
	check_equal(flow.puzzles.puzzles(), 0, "no puzzle laid")
	check(flow.passed_gates.is_passed(1), "its gate stands open: never a seal nobody can lift")
	_ticks(1)
	check(not _walk_stops(flow.build_gates.band_rect(0).get_center()), "no seal across its way")


func test_the_clue_is_told_as_rolled_and_two_runes_stepped_at_once_both_count() -> void:
	_start(GateRule.GATE_RUNES)
	var order: PackedInt32Array = flow.puzzles.order.slice(0, Puzzles.RUNES)
	check_equal(order_told, order, "the view told the order rolled as the biome began")
	# The next two runes stepped in one step (two seats): both count, whatever their numbers.
	var second := Actor.new()
	second.position = _piece(order[1]).get_center()
	var both: Array[Node2D] = [own(second) as Node2D]
	Actor.set_local_place_of(_wizard(), _piece(order[0]).get_center())
	both.push_front(_wizard())
	flow.puzzles.step(DT, flow.passed_gates, _grid(), both, PackedVector2Array())
	check_equal(flow.puzzles.progress[0], 2, "two runes stepped at once, in order")
	check(not flow.puzzles.is_resetting(0), "no wrong step")


func test_the_runes_order_is_the_same_for_a_seed_and_differs_by_room() -> void:
	var game := Sim.seeded(11)
	check_equal(Puzzles.roll_order(game, 3), Puzzles.roll_order(Sim.seeded(11), 3), "the same seed and room: the same order")
	var orders: Dictionary = {}
	for room in 12:
		orders[Puzzles.roll_order(game, room)] = true
	check(orders.size() > 3, "orders differ by room: %d of 12" % orders.size())


func test_every_starter_build_lights_the_braziers_alone() -> void:
	for build: StarterBuild in StarterBuild.all_of(registry):
		_start(GateRule.GATE_BRAZIERS, build)
		check(_walk_stops(_piece(0).get_center()), "%s: a brazier is a square of stones" % build.id)
		# Every staff it has, its dash too: the warden only dashes (its souls fight for it), and a dash
		# ending against a brazier strikes it.
		drive.staffs = (1 << build.staffs.size()) - 1
		for brazier in Puzzles.BRAZIERS:
			var rect: Rect2 = _piece(brazier)
			var spot: Vector2 = rect.get_center() + Vector2(0.0, 22.0)
			drive.aim = Vector2.UP
			var lit: bool = false
			for at in roundi(3.0 / DT):
				# Back in its spot every half second (a dash, a cast's knock walks it off), its cast or
				# its dash left to run between.
				if at % 30 == 0:
					drive.firing = false
					Actor.set_local_place_of(_wizard(), spot)
				drive.firing = at % 30 < 20
				_ticks(1)
				if flow.puzzles.is_solved(0) or (flow.puzzles.progress[0] & (1 << brazier)) != 0:
					lit = true
					break
			check(lit, "%s: its staffs light brazier %d" % [build.id, brazier])
		drive.firing = false
		check(flow.puzzles.is_solved(0), "%s: every brazier lit in time, by one wizard: solved" % build.id)
		check(flow.passed_gates.is_passed(EAST), "%s: its gate passed" % build.id)
		frames.call("set_source", 0, null)
		flow.stop_run()
		input.leave(0)
		await commands_applied()
		passed_told.clear()


func test_the_braziers_time_running_out_resets_them() -> void:
	_start(GateRule.GATE_BRAZIERS)
	events.emit_signal("floor_struck", 0, _piece(0).get_center() + Vector2(0.0, 12.0), 0.0, 0)
	_ticks(1)
	check_equal(flow.puzzles.progress[0], 1, "a strike beside the first lights it")
	events.emit_signal("floor_struck", 0, _piece(1).get_center() + Vector2(0.0, 30.0), 4.0, 0)
	_ticks(1)
	check_equal(flow.puzzles.progress[0], 1, "one too far off lights nothing")
	var elements: Array[StringName] = [&"frost"]
	events.emit_signal("floor_passed", PackedInt32Array([0]), PackedInt64Array([0]), elements, PackedVector2Array([_piece(1).get_center() + Vector2(0.0, 9.0)]))
	_ticks(1)
	check_equal(flow.puzzles.progress[0], 3, "any shot passing beside the second lights it")
	var before := Snapshot.take(tick.state_areas(), root)
	var timer: float = flow.puzzles.timers[0]
	_ticks(roundi((Puzzles.BRAZIER_SECONDS - timer) / DT) + 2)
	check(flow.puzzles.is_resetting(0), "the time ran out: it resets")
	check_equal(flow.puzzles.progress[0], 0, "every brazier out")
	_ticks(roundi(Puzzles.RESET_SECONDS / DT) + 1)
	check(not flow.puzzles.is_resetting(0), "the reset over")
	check(before.restore(tick.state_areas(), root).is_empty(), "the snapshot restored")
	check_equal(flow.puzzles.progress[0], 3, "two lit, as it was")
	check_equal(flow.puzzles.timers[0], timer, "their time as it was")
	events.emit_signal("floor_struck", 0, _piece(2).get_center(), 0.0, 0)
	_ticks(1)
	check(flow.puzzles.is_solved(0), "the third lit in time: solved")
	check_equal(passed_told, [[EAST, GateRule.GATE_BRAZIERS]], "told once")


## The wizard pushes stone `stone` a cell `way` (a unit step): it stands behind it and walks into it
## until it slides.
func _push(stone: int, way: Vector2i) -> bool:
	var from: Vector2i = flow.puzzles.stone_cell(0, stone)
	var rect: Rect2 = _piece(Puzzles.PLATES + stone)
	var behind: Vector2 = rect.get_center() - Vector2(way) * (rect.size.x * 0.5 + 7.0)
	if not _walk_to(behind):
		return false
	drive.move = Vector2(way)
	for _i in 60:
		_ticks(1)
		if flow.puzzles.stone_cell(0, stone) != from or flow.puzzles.is_resetting(0):
			drive.move = Vector2.ZERO
			return true
	drive.move = Vector2.ZERO
	return false


func test_one_wizard_pushes_the_stones_onto_the_plates_and_holds_the_last() -> void:
	_start(GateRule.GATE_PLATES)
	var home: Rect2 = _piece(Puzzles.PLATES)
	check(_walk_stops(home.get_center()), "a stone is a square of stones")
	_put(home.get_center() + Vector2(24.0, 0.0))
	# Stone 0 two cells west, then three north onto the first plate.
	for _i in 2:
		check(_push(0, Vector2i(-1, 0)), "the wizard pushes stone 0 west")
	check_equal(flow.puzzles.stone_cell(0, 0), Vector2i(1, 3), "it slid two cells")
	check(not _walk_stops(home.get_center()), "its home's cells free")
	check(_walk_stops(_piece(Puzzles.PLATES).get_center()), "its cells where it lies")
	var before := Snapshot.take(tick.state_areas(), root)
	for _i in 3:
		check(_push(0, Vector2i(0, -1)), "the wizard pushes stone 0 north")
	check_equal(flow.puzzles.stone_cell(0, 0), Puzzles.PLATE_CELLS[0], "it lies on the first plate")
	check_equal(flow.puzzles.progress[0] & 1, 1, "the first plate held")
	check(not _push(0, Vector2i(0, -1)) or flow.puzzles.stone_cell(0, 0) == Puzzles.PLATE_CELLS[0], "a stone on its plate stays in it")
	check(not flow.puzzles.is_resetting(0), "pushing a stone set on its plate is no wrong step")
	for _i in 2:
		check(_push(1, Vector2i(1, 0)), "the wizard pushes stone 1 east")
	for _i in 3:
		check(_push(1, Vector2i(0, -1)), "the wizard pushes stone 1 north")
	check_equal(flow.puzzles.stone_cell(0, 1), Puzzles.PLATE_CELLS[1], "it lies on the second plate")
	check(not flow.puzzles.is_solved(0), "two plates of three: not solved")
	check(_walk_to(_piece(2).get_center() + Vector2(0.0, 20.0)), "the wizard walks below the third plate")
	check(_walk_to(_piece(2).get_center()), "and onto it")
	check(flow.puzzles.is_solved(0), "every plate held at once, by one wizard and the stones: solved")
	check_equal(passed_told, [[EAST, GateRule.GATE_PLATES]], "told once")
	check(before.restore(tick.state_areas(), root).is_empty(), "the snapshot restored")
	check_equal(flow.puzzles.stone_cell(0, 0), Vector2i(1, 3), "stone 0 where it was")
	check(_walk_stops(_piece(Puzzles.PLATES).get_center()), "its cells laid there again")
	check(not _walk_stops(_piece(0).get_center()), "and none on the plate")
	check(not flow.puzzles.is_solved(0) and not flow.passed_gates.is_passed(EAST), "not solved then")


func test_a_stone_pushed_off_the_zone_resets_the_stones_home() -> void:
	_start(GateRule.GATE_PLATES)
	var home: Rect2 = _piece(Puzzles.PLATES)
	_put(home.get_center() + Vector2(0.0, -24.0))
	for _i in 3:
		check(_push(0, Vector2i(0, 1)), "the wizard pushes stone 0 south")
	check_equal(flow.puzzles.stone_cell(0, 0), Vector2i(3, 6), "at the zone's foot")
	check(_push(0, Vector2i(0, 1)), "pushed once more")
	check(flow.puzzles.is_resetting(0), "off the zone: a wrong step, it resets")
	check(not _walk_stops(_piece(Puzzles.PLATES).get_center()), "the stone lifted")
	# Somebody where a stone comes home: it waits.
	_put(home.get_center())
	_ticks(roundi(Puzzles.RESET_SECONDS / DT) + 2)
	check(flow.puzzles.is_resetting(0), "a body where a stone comes home: the reset waits")
	_put(home.get_center() + Vector2(0.0, 40.0))
	_ticks(2)
	check(not flow.puzzles.is_resetting(0), "it comes home once clear")
	check_equal(flow.puzzles.stone_cell(0, 0), Puzzles.STONE_HOMES[0], "stone 0 home")
	check(_walk_stops(home.get_center()), "laid there")
	check_equal(flow.puzzles.progress[0], 0, "nothing held")
	flow.stop_run()
	check(not shown_told.is_empty() and shown_told.back()[0] == -1, "the biome gone: every puzzle forgotten")


## A seat's frames: moving along `move`, aimed along `aim`, the staffs of `staffs` pressed and held
## while `firing`.
class Drive extends FrameSource:
	var move: Vector2 = Vector2.ZERO
	var aim: Vector2 = Vector2.DOWN
	var staffs: int = 0
	var firing: bool = false

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)
		frame.set_aim(aim)
		if not firing:
			return
		for staff in InputFrame.STAFFS:
			if staffs & (1 << staff) != 0:
				frame.press(staff)
				frame.hold(staff, true)

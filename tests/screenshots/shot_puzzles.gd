extends "res://tests/support/screenshot.gd"
## Screenshots of the puzzle gates (open-world OW6, docs/milestones/open-world.md, "A. Come back with
## the right build: gates"): the split test map (tests/support/biome_maps.gd: the nave the start room,
## its template marking a puzzle zone, the ossuary court east), the court a treasure room behind each
## puzzle gate in turn (placed by hand), its puzzle in the nave's zone and its seal across the court's
## bridge. One wizard solves each by its seat's frames (it walks onto the runes, pushes the stones) or
## by strikes told on the bus (the braziers).
##
## Shots, for each puzzle (runes, braziers, plates), each a crop round its zone and, for the first and
## the last, the whole screen: unsolved (puzzle_<gate>_unsolved), mid-solve (_mid), a wrong step's
## reset under way (_resetting) and after it (_reset), solved (_solved); and the seal across the
## court's bridge, shut and lifted (puzzle_<gate>_seal_shut, _seal_lifted).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const EAST: int = 2
const CROP := Vector2i(64, 44)
const SEAL_CROP := Vector2i(56, 36)

var _drive: Drive = null


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Frames"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	_drive = Drive.new()
	for gate: StringName in GateRule.PUZZLE_GATES:
		if not await _show(gate):
			return


func _flow() -> Node:
	return root.get_node("Flow")


func _puzzles() -> Puzzles:
	return _flow().get("puzzles") as Puzzles


func _wizard() -> Actor:
	return _flow().call("get_wizard", 0) as Actor


func _piece(piece: int) -> Rect2:
	return _puzzles().pieces_of(0)[piece]


func _shoot(image_name: String, at: Vector2, whole: bool = false, half: Vector2i = CROP) -> void:
	var image: Image = await grab()
	if whole:
		save(image, image_name)
	save_crop(image, on_screen(at), image_name + "_crop" if whole else image_name, half)


func _show(gate: StringName) -> bool:
	var flow: Node = _flow()
	var registry: Node = root.get_node("Registry")
	var frames: Node = root.get_node("Frames")
	frames.call("set_source", 0, null)
	flow.call("stop_run")
	await settle(5)
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[EAST] = &"treasure"
	map.clear_gates()
	map.set_gate(EAST, gate, &"")
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start (%s)" % gate)
		return false
	frames.call("set_source", 0, _drive)
	_drive.move = Vector2.ZERO
	await settle()
	if _puzzles().puzzles() != 1:
		fail("no %s puzzle was laid" % gate)
		return false
	var zone: Rect2 = _puzzles().zone_of(0)
	var middle: Vector2 = zone.get_center()
	var whole: bool = gate != GateRule.GATE_BRAZIERS
	Actor.set_place_of(_wizard(), zone.get_center() + Vector2(0.0, 52.0))
	await settle(40)
	await _shoot("puzzle_%s_unsolved" % gate, middle, whole)
	var seal: Rect2 = (flow.get("build_gates") as BuildGates).band_rect(0)
	match gate:
		GateRule.GATE_RUNES:
			if not await _runes(middle):
				return false
		GateRule.GATE_BRAZIERS:
			if not await _braziers(middle):
				return false
		GateRule.GATE_PLATES:
			if not await _plates(middle):
				return false
	if not (flow.get("passed_gates") as Gates).is_passed(EAST):
		fail("the %s gate was not passed" % gate)
		return false
	await settle(50)
	await _shoot("puzzle_%s_solved" % gate, middle, whole)
	if gate == GateRule.GATE_RUNES:
		# The seal, lifted (the shut one was shot before: below).
		Actor.set_place_of(_wizard(), seal.get_center() + Vector2(-60.0, 24.0))
		await settle(40)
		await _shoot("puzzle_seal_lifted", seal.get_center(), true, SEAL_CROP)
	return true


func _step(at: Vector2, frames: int = 12) -> void:
	Actor.set_place_of(_wizard(), at)
	await settle(frames)


func _runes(middle: Vector2) -> bool:
	var puzzles: Puzzles = _puzzles()
	var order: PackedInt32Array = puzzles.order.slice(0, Puzzles.RUNES)
	var seal: Rect2 = (_flow().get("build_gates") as BuildGates).band_rect(0)
	Actor.set_place_of(_wizard(), seal.get_center() + Vector2(-60.0, 24.0))
	await settle(40)
	await _shoot("puzzle_seal_shut", seal.get_center(), true, SEAL_CROP)
	var below := Vector2(0.0, 20.0)
	for step in 2:
		await _step(_piece(order[step]).get_center())
		await _step(_piece(order[step]).get_center() + below)
	await settle(20)
	await _shoot("puzzle_runes_mid", middle)
	# A wrong step: the last rune before its turn.
	await _step(_piece(order[3]).get_center(), 18)
	if not puzzles.is_resetting(0):
		fail("a rune out of order did not reset the runes")
		return false
	await _shoot("puzzle_runes_resetting", middle)
	await _step(_piece(order[3]).get_center() + below, 60)
	await _shoot("puzzle_runes_reset", middle)
	for step in Puzzles.RUNES:
		await _step(_piece(order[step]).get_center())
		await _step(_piece(order[step]).get_center() + below)
	return true


func _braziers(middle: Vector2) -> bool:
	var events: EventBus = EventBus.of(root)
	var puzzles: Puzzles = _puzzles()
	var id: int = _wizard().id
	events.floor_struck.emit(id, _piece(0).get_center() + Vector2(0.0, 9.0), 0.0, 0)
	await settle(30)
	events.floor_struck.emit(id, _piece(1).get_center() + Vector2(0.0, 9.0), 0.0, 0)
	await settle(150)
	await _shoot("puzzle_braziers_mid", middle)
	var left: int = roundi((Puzzles.BRAZIER_SECONDS - puzzles.timers[0]) * 60.0) + 12
	await settle(left)
	if not puzzles.is_resetting(0):
		fail("the braziers' time ran out but they did not reset")
		return false
	await _shoot("puzzle_braziers_resetting", middle)
	await settle(60)
	await _shoot("puzzle_braziers_reset", middle)
	for brazier in Puzzles.BRAZIERS:
		events.floor_struck.emit(id, _piece(brazier).get_center() + Vector2(0.0, 9.0), 0.0, 0)
		await settle(10)
	return true


## The wizard walks to `at` by its frames.
func _walk_to(at: Vector2) -> bool:
	for _i in 240:
		var off: Vector2 = at - Actor.local_place_of(_wizard())
		if off.length() <= 1.5:
			_drive.move = Vector2.ZERO
			await settle(1)
			return true
		_drive.move = off.normalized() if off.length() > 4.0 else off / 4.0
		await settle(1)
	_drive.move = Vector2.ZERO
	return false


## The wizard pushes stone `stone` a cell `way`.
func _push(stone: int, way: Vector2i) -> bool:
	var puzzles: Puzzles = _puzzles()
	var from: Vector2i = puzzles.stone_cell(0, stone)
	var rect: Rect2 = _piece(Puzzles.PLATES + stone)
	if not await _walk_to(rect.get_center() - Vector2(way) * (rect.size.x * 0.5 + 7.0)):
		return false
	_drive.move = Vector2(way)
	for _i in 60:
		await settle(1)
		if puzzles.stone_cell(0, stone) != from or puzzles.is_resetting(0):
			_drive.move = Vector2.ZERO
			return true
	_drive.move = Vector2.ZERO
	return false


func _plates(middle: Vector2) -> bool:
	var puzzles: Puzzles = _puzzles()
	Actor.set_place_of(_wizard(), _piece(Puzzles.PLATES).get_center() + Vector2(24.0, 0.0))
	await settle(2)
	for way: Vector2i in [Vector2i(-1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, -1), Vector2i(0, -1)]:
		if not await _push(0, way):
			fail("the wizard could not push stone 0")
			return false
	await _walk_to(middle + Vector2(0.0, 44.0))
	await settle(20)
	await _shoot("puzzle_plates_mid", middle)
	# A wrong step: stone 1 pushed off the zone's foot.
	Actor.set_place_of(_wizard(), _piece(Puzzles.PLATES + 1).get_center() + Vector2(0.0, -24.0))
	await settle(2)
	for _i in 4:
		if not await _push(1, Vector2i(0, 1)):
			fail("the wizard could not push stone 1")
			return false
	if not puzzles.is_resetting(0):
		fail("a stone off the zone did not reset the stones")
		return false
	Actor.set_place_of(_wizard(), middle + Vector2(0.0, 52.0))
	await settle(14)
	await _shoot("puzzle_plates_resetting", middle)
	await settle(60)
	await _shoot("puzzle_plates_reset", middle)
	Actor.set_place_of(_wizard(), _piece(Puzzles.PLATES).get_center() + Vector2(24.0, 0.0))
	await settle(2)
	for way: Vector2i in [Vector2i(-1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, -1), Vector2i(0, -1)]:
		if not await _push(0, way):
			fail("the wizard could not push stone 0 again")
			return false
	Actor.set_place_of(_wizard(), _piece(Puzzles.PLATES + 1).get_center() + Vector2(-24.0, 0.0))
	await settle(2)
	for way: Vector2i in [Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, -1), Vector2i(0, -1)]:
		if not await _push(1, way):
			fail("the wizard could not push stone 1")
			return false
	await _walk_to(_piece(2).get_center() + Vector2(0.0, 20.0))
	await _walk_to(_piece(2).get_center())
	return true


## The seat's frames: moving along `move`.
class Drive extends FrameSource:
	var move: Vector2 = Vector2.ZERO

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)

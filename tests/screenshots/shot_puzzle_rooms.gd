extends "res://tests/support/screenshot.gd"
## Screenshots of the puzzle rooms (open-world OW6, docs/milestones/open-world.md, "Puzzle rooms"): the
## split test map (tests/support/biome_maps.gd) with a puzzle room east of the nave, its puzzle rolled
## as the biome begins. One wizard solves each: the mirrors turned by strikes told on the bus (as a
## spell striking near one is), the runes stepped on by its feet.
##
## Shots, each the whole screen and a crop round the board: the beam board unsolved
## (puzzle_beam_unsolved), mid-solve (_mid: some mirrors turned, the beam on its way), re-routing
## (_turning: a mirror half turned, the beam growing), solved (_solved: every target lit, the room
## glowing); the rune grid unsolved (puzzle_runes_unsolved), mid-solve (_mid), the reset stone's
## ripple (_reset), solved (_solved); the tablet's clue (puzzle_runes_tablet); the reward on the altar
## and the wizard at it (puzzle_reward), and its offer opened (puzzle_reward_offer: a sigil or a relic).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const EAST: int = 2
const CROP := Vector2i(150, 84)

var _drive: Drive = null


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Frames", "Rewards", "Hud"]):
		return
	settle_frames = 30
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_drive = Drive.new()
	if not await _beam():
		return
	await _runes()


func _flow() -> Node:
	return root.get_node("Flow")


func _puzzles() -> PuzzleRooms:
	return _flow().get("puzzles") as PuzzleRooms


func _wizard() -> Actor:
	return _flow().call("get_wizard", 0) as Actor


func _shoot(image_name: String, at: Vector2, half: Vector2i = CROP, zoom: int = 2) -> void:
	var image: Image = await grab()
	save(image, image_name)
	save_crop(image, on_screen(at), image_name + "_crop", half, zoom)


func _start(template: StringName) -> bool:
	var flow: Node = _flow()
	var registry: Node = root.get_node("Registry")
	var frames: Node = root.get_node("Frames")
	frames.call("set_source", 0, null)
	flow.call("stop_run")
	await settle(5)
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, template] as Array[StringName], [&"fight", &"start", &"puzzle"] as Array[StringName])
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start (%s)" % template)
		return false
	frames.call("set_source", 0, _drive)
	_drive.move = Vector2.ZERO
	await settle()
	if _puzzles().puzzles() != 1:
		fail("no puzzle was laid in %s" % template)
		return false
	return true


func _put(at: Vector2, frames: int = 12) -> void:
	Actor.set_place_of(_wizard(), at)
	await settle(frames)


## A way of the mirrors that solves the board, the fewest turned.
func _solution() -> PackedByteArray:
	var puzzles: PuzzleRooms = _puzzles()
	var cols: int = puzzles.cols_of(0)
	var rows: int = puzzles.rows_of(0)
	var pieces: PackedByteArray = puzzles.board_row(0, puzzles.pieces)
	var ways: PackedByteArray = puzzles.board_row(0, puzzles.ways)
	var mirrors := PackedInt32Array()
	for cell in pieces.size():
		if pieces[cell] == PuzzleLook.MIRROR:
			mirrors.append(cell)
	var best := PackedByteArray()
	var best_turns: int = mirrors.size() + 1
	for choice in 1 << mirrors.size():
		var trial: PackedByteArray = ways.duplicate()
		var turns: int = 0
		for at in mirrors.size():
			if (choice >> at) & 1 != 0:
				trial[mirrors[at]] = 1 - trial[mirrors[at]]
				turns += 1
		if turns < best_turns and BeamPuzzle.solves(cols, rows, pieces, trial):
			best = trial
			best_turns = turns
	return best


func _strike(cell: int) -> void:
	var events: EventBus = EventBus.of(root)
	events.floor_struck.emit(0, _puzzles().cell_middle(0, cell) + Vector2(0.0, PuzzleLook.PIECE * 0.5 + 1.0), 1.0, 0)


func _beam() -> bool:
	if not await _start(&"crypt_puzzle_beam"):
		return false
	var puzzles: PuzzleRooms = _puzzles()
	var board: Rect2 = puzzles.board_of(0)
	var middle: Vector2 = board.get_center() + Vector2(48.0, 0.0)
	await _put(board.position + Vector2(board.size.x * 0.5, board.size.y + 18.0), 40)
	await _shoot("puzzle_beam_unsolved", middle)
	var want: PackedByteArray = _solution()
	var to_turn := PackedInt32Array()
	var ways: PackedByteArray = puzzles.board_row(0, puzzles.ways)
	for cell in want.size():
		if want[cell] != ways[cell]:
			to_turn.append(cell)
	if to_turn.size() < 2:
		fail("the board needs too few turns to show")
		return false
	for at in to_turn.size() - 1:
		_strike(to_turn[at])
		await settle(30)
		if at == to_turn.size() / 2 - 1:
			await _shoot("puzzle_beam_mid", middle)
	_strike(to_turn[-1])
	await settle(9)
	await _shoot("puzzle_beam_turning", middle)
	await settle(60)
	if not puzzles.is_solved(0):
		fail("the beam board was not solved")
		return false
	await settle(30)
	await _shoot("puzzle_beam_solved", middle)
	var altar: Vector2 = puzzles.altar_of(0)
	await _put(altar + Vector2(-60.0, 48.0), 40)
	await _shoot("puzzle_reward", altar + Vector2(0.0, 20.0), Vector2i(100, 56), 3)
	# At its reward: A opens the offer (a choice of a sigil or a relic).
	var rewards: Node = root.get_node("Rewards")
	var offers: Array = rewards.get(&"_offers")
	if offers.is_empty():
		fail("no reward was offered")
		return false
	await _put((offers[0] as RewardOffer).at + Vector2(0.0, 4.0), 4)
	if not await wait_for(func() -> bool: return int(rewards.get(&"_reward_near")[0]) >= 0, 30):
		fail("the wizard never reached its reward")
		return false
	# The seat's own device's frames again, so its A reaches the seat.
	root.get_node("Frames").call("set_source", 0, null)
	await settle(4)
	tap(0, &"take")
	var hud: Node = root.get_node("Hud")
	if not await wait_for(func() -> bool: return hud.call("get_reward", 0).call("is_open"), 60):
		fail("the reward offer did not open")
		return false
	await wait_for(func() -> bool: return not hud.call("get_reward", 0).call("is_moving"), 60)
	await settle(4)
	await shot("puzzle_reward_offer")
	tap(0, &"back")
	await settle(8)
	return true


func _runes() -> bool:
	if not await _start(&"crypt_puzzle_runes"):
		return false
	var puzzles: PuzzleRooms = _puzzles()
	var board: Rect2 = puzzles.board_of(0)
	var cols: int = puzzles.cols_of(0)
	var rows: int = puzzles.rows_of(0)
	var middle: Vector2 = board.get_center() + Vector2(40.0, 0.0)
	var groove: Vector2 = board.position + Vector2(board.size.x + 14.0, 0.0)
	await _put(groove, 40)
	await _shoot("puzzle_runes_unsolved", middle)
	var tablet: Vector2 = puzzles.tablet_of(0)
	var image: Image = await grab()
	save_crop(image, on_screen(tablet + Vector2(0.0, -36.0)), "puzzle_runes_tablet", Vector2i(48, 48), 4)
	var steps: int = RunePuzzle.solution(cols, rows, puzzles.rune_bits(0, puzzles.starts), puzzles.rune_bits(0, puzzles.goals))
	var cells := PackedInt32Array()
	for cell in cols * rows:
		if (steps >> cell) & 1 != 0:
			cells.append(cell)
	# A wrong step first, and the reset stone.
	var wrong: int = 0
	while (steps >> wrong) & 1 != 0:
		wrong += 1
	await _put(puzzles.cell_middle(0, wrong), 8)
	await _put(groove, 20)
	await _put(puzzles.reset_of(0) + Vector2(0.0, 20.0), 8)
	await _put(puzzles.reset_of(0), 14)
	await _shoot("puzzle_runes_reset", middle)
	await _put(puzzles.reset_of(0) + Vector2(20.0, 20.0), 40)
	for at in cells.size():
		await _put(puzzles.cell_middle(0, cells[at]), 6)
		await _put(groove + Vector2(0.0, 12.0), 6)
		if at == cells.size() / 2:
			await settle(10)
			await _put(puzzles.cell_middle(0, cells[at]) + Vector2(0.0, -PuzzleLook.CELL * 0.5), 20)
			await _shoot("puzzle_runes_mid", middle)
	if not puzzles.is_solved(0):
		fail("the rune grid was not solved")
		return false
	await settle(80)
	await _shoot("puzzle_runes_solved", middle)
	return true


## A seat's frames: moving along `move`.
class Drive extends FrameSource:
	var move: Vector2 = Vector2.ZERO

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)

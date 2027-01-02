extends "res://tests/support/suite.gd"
## Snapshots on the real game (online-ready N10, core/sim/snapshot.gd): a run on the real autoloads
## (Flow, Coop, the wizards' PlayerControllers, the spell runtime, the projectile manager, Combat,
## the AI) is recorded with a snapshot after one of its ticks; a fresh game then starts
## the replay's run, restores the snapshot and plays the replay's frames on from the next tick, as a
## player joining the run online would. Every tick from there agrees with the recorded run's in every
## area. When they part, the desync report names the first tick, the areas and each member.
##
## Every room template the registry finds (a room that hosts a run's kind: run generation RG3) is
## played so, as the one room of a pinned run filled by the run's map (online-ready N12): a new room
## is covered the day its folder lands, with no test written for it. The hub hosts none; its own
## start is resumed from a snapshot on its stone. Cards and enemies are covered the same way, in a
## scripted fight each (tests/core/test_content_determinism.gd). Every room of a biome is played under
## a stand-in grass that fills it (ground cover GC5), so fire spreads in it and the snapshot holds one.
##
## The runs are the replay test's (tests/support/replay_run.gd). Each takes seconds: the runner plays
## them in processes of their own (tests/support/suite.gd):
# unit-test-shards: 5

const SnapshotSame := preload("res://tests/support/snapshot_same.gd")
const ReplayRun := preload("res://tests/support/replay_run.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const StandInGrass := preload("res://tests/support/stand_in_grass.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const LaidWalk := preload("res://tests/support/laid_walk.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")

## Ticks recorded, and the tick the snapshot is taken after (past the scripted player's rebuild and
## pause in the hub, so the frames after it hold neither).
const TICKS: int = 260
const SNAPSHOT_AT: int = 180
const RUN_SEED: int = 0x5eed
## The rooms are played in so many tests, each in a shard of its own.
const ROOM_PARTS: int = 4

var _run: ReplayRun


func before_each() -> void:
	_run = ReplayRun.new(tree)
	_run.ticks = TICKS
	# One seed, so a run recorded again for the report is the same run.
	_run.run_seed = RUN_SEED
	_run.run_id = RunKinds.WORLD
	# Ground cover over every open cell of every room of a biome (ground cover GC5), so the scripted
	# player's fire lights it and the snapshot holds a fire.
	var grass: CoverKind = StandInGrass.make(_biomes(), 1.0, 1)
	grass.wall_gap = 0
	_run.cover = [grass] as Array[CoverKind]


func after_each() -> void:
	_run.cover = [] as Array[CoverKind]
	await _run.fresh()


## Every room's biome the registry finds.
func _biomes() -> Array[StringName]:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var found: Array[StringName] = []
	for room: RoomBase in registry.run_content().rooms:
		if room.biome != &"" and not found.has(room.biome):
			found.append(room.biome)
	return found


func test_a_scripted_hub_run_restored_plays_on_the_same() -> void:
	await _check_resumed(&"hub_requested", 0, 1)


## A run in every room template the registry finds, with a scripted player, not bots: a bot reads
## the game through queries that fill the services' caches, which count as state (core/sim/README.md,
## "Input"), so a run of bots goes on the same only with the same bots watching from the same state.
## A player joining a run never runs the host's bots; its frames come from the host.
func test_a_run_in_the_rooms_restored_plays_on_the_same_part_1() -> void:
	await _check_rooms(0)


## The second part of the rooms, a part a shard.
func test_a_run_in_the_rooms_restored_plays_on_the_same_part_2() -> void:
	await _check_rooms(1)


## The third.
func test_a_run_in_the_rooms_restored_plays_on_the_same_part_3() -> void:
	await _check_rooms(2)


## The fourth.
func test_a_run_in_the_rooms_restored_plays_on_the_same_part_4() -> void:
	await _check_rooms(3)


## Every `ROOM_PARTS`th of the rooms a run has, from the `part`th on: a run in each, resumed.
func _check_rooms(part: int) -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var rooms: Array[RoomBase] = []
	for room: RoomBase in registry.run_content().rooms:
		# A room that hosts no kind is no run's room (the hub: its own tests).
		if not room.kinds.is_empty():
			rooms.append(room)
	check(rooms.size() >= 1, "it finds the rooms (%d)" % rooms.size())
	var burnt: PackedStringArray = PackedStringArray()
	for at in range(part, rooms.size(), ROOM_PARTS):
		var room: RoomBase = rooms[at]
		_run.room = room
		await _check_resumed(&"play_requested", 0, 1)
		# The resumed game holds the run's cover from the snapshot on: a fire there rolled to spread.
		if int(root.get_node("Cover").call(&"rolls")) > 0:
			burnt.append(String(room.id))
	print("part %d: %d rooms, burnt: %s" % [part, ceili((rooms.size() - part) / float(ROOM_PARTS)), burnt])
	check(not burnt.is_empty(), "fire burnt in some room's cover (%s)" % ", ".join(burnt))
	_run.room = null


## A fight snapshot while the enemies' time stands still (`StoppedTime`; the Pocket Watch): the resumed game
## stands as long, lets go on the same tick and plays on the same.
func test_a_fight_restored_while_time_stands_plays_on_the_same() -> void:
	_run.room = ARENA
	_run.at_tick = func(tick: int, _bus: EventBus) -> void:
		if tick == SNAPSHOT_AT - 20:
			var actors: Node = root.get_node("Actors")
			actors.stopped.stop_all_but(actors.TEAM_WIZARDS, 1.0)
	var left: Array[float] = []
	var note := func() -> void: left.append(root.get_node("Actors").stopped.left)
	_run.at_snapshot = note
	_run.at_restore = note
	await _check_resumed(&"play_requested", 0, 1)
	check_equal(left.size(), 2, "a snapshot and a restore")
	check(left[0] > 0.0 and left[1] == left[0], "time stood in both: %s" % [left])
	check(not root.get_node("Actors").stopped.is_on(), "and went on in the resumed game")
	_run.room = null


## The hub (online-lobby L1), snapshot while its player stands on the lit stone, resumed: the
## resumed game starts the run on the same tick (the press after the snapshot) and plays on
## the same.
func test_the_hub_restored_starts_its_run_on_the_same_tick() -> void:
	# After the snapshot, early enough for the departure (its beams and its cover, 72 ticks since the
	# owner's 2026-12-04 beams of light) to end in the recording, a few ticks of the run after it.
	_run.stone_press_at = mini(SNAPSHOT_AT + 20, TICKS - Departure.ticks_to(Departure.To.RUN) - 5)
	check(_run.stone_press_at > SNAPSHOT_AT, "the press comes after the snapshot")
	await _check_resumed(&"hub_requested", 0, 1)
	_run.stone_press_at = -1
	check_equal(root.get_node("Flow").get(&"mode"), &"run", "the resumed game started the run from the stone")


## A biome on the real game (connected biomes CB2, docs/milestones/connected-biomes.md, "The wall
## grid"): a twelve-room biome laid over the real projectile manager costs the whole game's hash and
## snapshot its map, a few kilobytes, never the grid's layers (DERIVED: laid again from the map); a
## snapshot of every area with it restores to the same hashes and the same grid.
func test_a_twelve_room_biome_costs_the_games_hash_and_snapshot_its_map() -> void:
	var tick: Node = root.get_node("Tick")
	var projectiles: Node = root.get_node("Projectiles")
	var before: int = BiomeMaps.state_bytes(tick.call(&"state_areas"))
	var into := Node2D.new()
	root.add_child(into)
	var biome: BiomeWorld = BiomeMaps.laid(root.get_node("Registry"), projectiles, into)
	var areas: Dictionary = tick.call(&"state_areas")
	areas["Biome"] = biome
	var grid_layers: int = BiomeMaps.grid_layer_bytes(projectiles.call(&"grid"))
	var walk := StateWalk.new()
	walk.with_paths = false
	var started: int = Time.get_ticks_usec()
	var hashes: Dictionary = SimHash.areas(areas, walk)
	var hash_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	check_equal(walk.problems, PackedStringArray(), "the state walks without problems")
	var grown: int = BiomeMaps.state_bytes(areas) - before
	started = Time.get_ticks_usec()
	var snapshot := SnapshotSame.take(areas, root)
	var take_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	started = Time.get_ticks_usec()
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	var restore_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	var again := StateWalk.new()
	again.with_paths = false
	check_equal(SimHash.areas(areas, again), hashes, "every area hashes as it did")
	print("CB2 a 12-room biome on the real game: the state grows by %d bytes (the grid's layers, not hashed: %d bytes); the whole hash %.1f ms, the snapshot taken in %.1f ms and restored in %.1f ms" % [grown, grid_layers, hash_ms, take_ms, restore_ms])
	check(grown < 8192, "the game's state grows by the map's few kilobytes: %d bytes" % grown)
	biome.clear()
	into.free()


## A world of two biomes through a snapshot (open-world OW11b): a walk across the main join into the
## second biome is snapshotted before the start biome's boss falls (the join sealed), played on across
## the join, then restored and played on again: the same joins open, the same pieces laid and the same
## state at every tick.
func test_a_walk_across_two_biomes_restored_plays_on_the_same() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var walk := WorldWalk.new(root)
	check(walk.start(2), "the world starts")
	var snapshot_at: int = walk.places.size() / 4
	for at in snapshot_at:
		walk.play(at)
	var areas: Dictionary = root.get_node("Tick").call(&"state_areas")
	var joins: WorldJoins = root.get_node("Flow").get(&"world_joins") as WorldJoins
	check(not joins.open.has(1), "every join shut at the snapshot")
	var snapshot := SnapshotSame.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var hashes := PackedInt64Array()
	var laid: Array[PackedByteArray] = []
	var end: int = walk.places.size() + 4
	for at in range(snapshot_at, end):
		walk.play(at)
		hashes.append(walk.state_hash())
		laid.append(walk.laid())
	joins = root.get_node("Flow").get(&"world_joins") as WorldJoins
	check(joins.open.has(1), "a join opened after the snapshot")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	for at in range(snapshot_at, end):
		walk.play(at)
		check_equal(walk.laid(), laid[at - snapshot_at], "tick %d: the same pieces laid" % at)
		check_equal(walk.state_hash(), hashes[at - snapshot_at], "tick %d: the same state" % at)
		if walk.state_hash() != hashes[at - snapshot_at]:
			break
	root.get_node("Flow").call(&"stop_run")
	input.leave(0)


## The rest room's campfire through a snapshot (open-world OW11; the owner, 2026-12-11: a campfire, its
## heal, in each later biome's rest room): a walk into the second biome's rest room, snapshotted with its
## pool full and the wizard hurt, then healed in the pool; restored and played again, the same pool, the
## same health and the same state at every tick.
func test_a_rest_room_s_campfire_restored_plays_on_the_same() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var walk := WorldWalk.new(root)
	check(walk.start(3), "the world starts")
	var flow: Node = root.get_node("Flow")
	var rewards: Node = root.get_node("Rewards")
	var rest: int = walk.map.first_room(1)
	for at in walk.places.size() + 2:
		walk.play(at)
	var wizard := flow.call(&"get_wizard", 0) as Actor
	check_equal(wizard.room, rest, "the wizard stands in the rest room")
	check(float(rewards.call(&"pool_left", rest)) > 0.0, "its pool full")
	wizard.health.health = wizard.health.health * 0.5
	var hurt: float = wizard.health.health
	var areas: Dictionary = root.get_node("Tick").call(&"state_areas")
	var snapshot := SnapshotSame.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var play := func() -> Array:
		var hashes := PackedInt64Array()
		var pools := PackedFloat32Array()
		for step in 90:
			if step == 2:
				(flow.call(&"get_wizard", 0) as Actor).set_local_place(_pool_middle(flow, rest))
			walk.play(walk.places.size() + 2 + step)
			hashes.append(walk.state_hash())
			pools.append(float(rewards.call(&"pool_left", rest)))
		return [hashes, pools, (flow.call(&"get_wizard", 0) as Actor).health.health]
	var first: Array = play.call()
	check(float(first[2]) > hurt, "the wizard healed in the pool")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	var again: Array = play.call()
	check_equal(again[1], first[1], "the same pool at every tick")
	check_equal(again[2], first[2], "the same health")
	for at in (first[0] as PackedInt64Array).size():
		check_equal((again[0] as PackedInt64Array)[at], (first[0] as PackedInt64Array)[at], "tick %d: the same state" % at)
		if (again[0] as PackedInt64Array)[at] != (first[0] as PackedInt64Array)[at]:
			break
	flow.call(&"stop_run")
	input.leave(0)


## The middle of room `room`'s campfire pool (its template's `fountain` zone), as Flow lays it.
func _pool_middle(flow: Node, room: int) -> Vector2:
	var biome: BiomeWorld = flow.get(&"biome") as BiomeWorld
	return SpecialPlaces.pool(biome.room_places(room), biome.room_rect(room).get_center()).get_center()


## A boss gate's invitation through a snapshot (open-world OW12, decision 17): in a world of two biomes
## the start biome's boss gate opens with one wizard at it while the other stands in the second biome;
## the far one is offered the prompt, takes it, and the snapshot is taken with the prompt open and its
## teleport waiting for its room to be laid; played on, restored and played on again: the same wizard
## arrives on the same tick, the seal closes alike and the state hashes the same at every tick.
func test_a_boss_gate_s_invitation_taken_restored_plays_on_the_same() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	input.add_virtual_device(1)
	var walk := WorldWalk.new(root)
	check(walk.begin(1), "the world starts")
	var flow: Node = root.get_node("Flow")
	var tick: Node = root.get_node("Tick")
	var gates: GatherDoors = flow.get(&"gates") as GatherDoors
	var boss: int = walk.boss_room(0)
	var door: int = gates.door_rooms.find(boss)
	var far: Actor = flow.call(&"get_wizard", 1) as Actor
	far.set_local_place((flow.get(&"biome") as BiomeWorld).room_rect(walk.map.first_room(1)).get_center())
	for _tick in 30:
		tick.call(&"run", 1.0 / 60.0)
	(flow.call(&"get_wizard", 0) as Actor).set_local_place((flow.get(&"biome") as BiomeWorld).bridge_rect(gates.door_bridges[door]).get_center())
	for _tick in 240:
		tick.call(&"run", 1.0 / 60.0)
		if gates.is_open(boss):
			break
	check(gates.is_open(boss), "the gate opened with the near wizard")
	tick.call(&"run", 1.0 / 60.0)
	var joins: BossJoins = flow.get(&"boss_joins") as BossJoins
	check(joins.is_open(), "the invitation stands: the prompt is open")
	EventBus.of(root).call(&"apply_command", &"boss_join_requested", [1])
	check_equal(joins.wanted[1], 1, "the far wizard took it: its teleport waits")
	var areas: Dictionary = tick.call(&"state_areas")
	var snapshot := SnapshotSame.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var hashes := PackedInt64Array()
	var rooms := PackedInt32Array()
	var end: int = ceili(BossJoins.SEAL_SECONDS * 60.0) + 8
	for at in end:
		walk.play(walk.places.size() + at)
		hashes.append(walk.state_hash())
		rooms.append((flow.call(&"get_wizard", 1) as Actor).room)
	check(rooms.has(boss), "the far wizard arrived in the boss's room")
	check(not (flow.get(&"boss_joins") as BossJoins).is_open(), "the seal closed")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	check_equal((flow.get(&"boss_joins") as BossJoins).wanted[1], 1, "the waiting teleport is restored")
	for at in end:
		walk.play(walk.places.size() + at)
		check_equal((flow.call(&"get_wizard", 1) as Actor).room, rooms[at], "tick %d: the far wizard where it was" % at)
		check_equal(walk.state_hash(), hashes[at], "tick %d: the same state" % at)
		if walk.state_hash() != hashes[at]:
			break
	flow.call(&"stop_run")
	input.leave(0)
	input.leave(1)


## A pocket world through a snapshot (open-world OW13): a rift shard's pocket opened and walked into,
## snapshotted with the wizard inside, then its rooms cleared, its way out taken and its close played;
## restored and played again, the wizard is where it was, the pocket closes on the same tick and the
## state hashes the same at every tick.
func test_a_pocket_world_restored_plays_on_the_same_through_its_close() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var walk := WorldWalk.new(root)
	check(walk.begin(2, 1), "the world starts")
	var flow: Node = root.get_node("Flow")
	var tick: Node = root.get_node("Tick")
	var map: BiomeMap = walk.map
	var pocket: int = map.pocket_sources.find(PocketMaker.shard_source(0))
	var wizard := flow.call(&"get_wizard", 0) as Actor
	EventBus.of(root).pocket_open_requested.emit(wizard.id, wizard.place(), &"curio", &"rift_shard")
	tick.call(&"run", 1.0 / 60.0)
	var pockets: PocketWorlds = flow.get(&"pockets") as PocketWorlds
	check(pockets.is_open(pocket), "the shard opened its pocket")
	var entry: Vector2 = pockets.entries[pocket]
	walk.places = PackedVector2Array([entry + Vector2(40.0, 0.0), entry + Vector2(40.0, 0.0), entry])
	for at in 30:
		walk.play(at)
	check_equal(map.pocket_of(wizard.room), pocket, "walked in")
	var areas: Dictionary = tick.call(&"state_areas")
	var snapshot := SnapshotSame.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	# Its rooms walked onto in turn (no fights: each cleared as entered), then its last room's way out.
	var biome: BiomeWorld = flow.get(&"biome") as BiomeWorld
	var span: Vector2i = PocketWorlds.rooms_of(map, pocket)
	var order := PackedInt32Array([span.x])
	var head: int = 0
	while head < order.size():
		for next: int in map.neighbours(order[head]):
			if next >= span.x and next < span.y and not order.has(next):
				order.append(next)
		head += 1
	var places := PackedVector2Array()
	for room: int in order:
		for _tick in 20:
			places.append(biome.room_rect(room).get_center())
	var way_out: Vector2 = pockets.exits[order[order.size() - 1] - pockets.first_room]
	for _tick in 3:
		places.append(way_out + Vector2(40.0, 0.0))
	places.append(way_out)
	walk.places = places
	var end: int = places.size() + 40
	var hashes := PackedInt64Array()
	var states := PackedByteArray()
	for at in end:
		walk.play(at)
		hashes.append(walk.state_hash())
		states.append(pockets.states[pocket])
	check_equal(pockets.states[pocket], PocketWorlds.GONE, "the pocket closed once cleared and empty")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	pockets = flow.get(&"pockets") as PocketWorlds
	check(pockets.is_open(pocket), "restored open, the wizard inside")
	check_equal(map.pocket_of((flow.call(&"get_wizard", 0) as Actor).room), pocket, "the wizard restored inside")
	for at in end:
		walk.play(at)
		check_equal(pockets.states[pocket], states[at], "tick %d: the pocket as it was" % at)
		check_equal(walk.state_hash(), hashes[at], "tick %d: the same state" % at)
		if walk.state_hash() != hashes[at]:
			break
	flow.call(&"stop_run")
	input.leave(0)


## Pieces laid and freed through a snapshot (open-world OW10a, "Snapshots and joiners"): a walk down a
## twelve-room row is snapshotted after pieces behind were freed and some ahead laid, played on, then
## restored and played on again: the same pieces are laid and the state hashes the same at every tick.
func test_pieces_laid_and_freed_restored_play_on_the_same() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var walk := LaidWalk.new(root)
	check(walk.start(8), "the row starts")
	var snapshot_at: int = walk.places.size() / 2
	for at in snapshot_at:
		walk.play(at)
	var areas: Dictionary = root.get_node("Tick").call(&"state_areas")
	check(walk.laid().has(0), "pieces are not laid at the snapshot")
	var snapshot := SnapshotSame.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var hashes := PackedInt64Array()
	var laid: Array[PackedByteArray] = []
	var end: int = walk.places.size() + PieceLaying.UNLAY_TICKS + 4
	for at in range(snapshot_at, end):
		walk.play(at)
		hashes.append(walk.state_hash())
		laid.append(walk.laid())
	check(laid.back() != laid.front(), "the laid set changed after the snapshot")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	for at in range(snapshot_at, end):
		walk.play(at)
		check_equal(walk.laid(), laid[at - snapshot_at], "tick %d: the same pieces laid" % at)
		check_equal(walk.state_hash(), hashes[at - snapshot_at], "tick %d: the same state" % at)
		if walk.state_hash() != hashes[at - snapshot_at]:
			break
	root.get_node("Flow").call(&"stop_run")
	input.leave(0)


## A puzzle room in play through a snapshot (open-world OW6): the split map with a beam puzzle room
## east of the nave, the wizard in it, its mirrors struck by turns; snapshotted mid-solve, played on,
## then restored and played on again with the same strikes: the puzzle's state and the whole game's
## hash the same at every tick.
func test_a_puzzle_room_in_play_restored_plays_on_the_same() -> void:
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var tick: Node = root.get_node("Tick")
	var events: EventBus = EventBus.of(root)
	flow.set(&"world_parent", root)
	input.add_virtual_device(0)
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"), [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, &"crypt_puzzle_beam"] as Array[StringName], [&"fight", &"start", &"puzzle"] as Array[StringName])
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.call(&"start_biome", 0, map, fights), "the biome with a puzzle room starts")
	tick.call(&"run", 1.0 / 60.0)
	var puzzles: PuzzleRooms = flow.get(&"puzzles") as PuzzleRooms
	check_equal(puzzles.puzzles(), 1, "its puzzle laid")
	Actor.set_local_place_of(flow.call(&"get_wizard", 0) as Actor, (flow.get(&"biome") as BiomeWorld).room_places(2).player_spawns[0])
	var mirrors := PackedInt32Array()
	var pieces: PackedByteArray = puzzles.board_row(0, puzzles.pieces)
	for cell in pieces.size():
		if pieces[cell] == PuzzleLook.MIRROR:
			mirrors.append(cell)
	var areas: Dictionary = tick.call(&"state_areas")
	var play := func(at: int) -> void:
		# A strike on a mirror every 20 ticks, in turn.
		if at % 20 == 0:
			events.floor_struck.emit(0, puzzles.cell_middle(0, mirrors[(at / 20) % mirrors.size()]), 2.0, 0)
		tick.call(&"run", 1.0 / 60.0)
	for at in 50:
		play.call(at)
	var snapshot := SnapshotSame.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var walk := StateWalk.new()
	walk.with_paths = false
	var hashes := PackedInt64Array()
	var ways: Array[PackedByteArray] = []
	for at in range(50, 170):
		play.call(at)
		hashes.append(SimHash.whole(SimHash.areas(areas, walk)))
		ways.append(puzzles.board_row(0, puzzles.ways))
	check(ways.back() != ways.front(), "its mirrors turned after the snapshot")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	for at in range(50, 170):
		play.call(at)
		check_equal(puzzles.board_row(0, puzzles.ways), ways[at - 50], "tick %d: the same mirrors" % at)
		var now: int = SimHash.whole(SimHash.areas(areas, walk))
		check_equal(now, hashes[at - 50], "tick %d: the same state" % at)
		if now != hashes[at - 50]:
			break
	flow.call(&"stop_run")
	flow.set(&"world_parent", null)
	input.leave(0)


## The Magician's tricks through a snapshot (docs/milestones/magician.md): taken in a shuffle, with the scarf's
## knots standing or a card given, played on, restored and played on again: the same trick and the same state each tick.
func test_a_trick_restored_plays_on_the_same() -> void:
	_check_trick_restored(&"hats", TrickLook.Phase.SHUFFLE)


func test_a_scarf_restored_plays_on_the_same() -> void:
	_check_trick_restored(&"scarf", TrickLook.Phase.SCARF)


func test_a_card_trick_restored_plays_on_the_same() -> void:
	_check_trick_restored(&"card", TrickLook.Phase.CARD)


func _check_trick_restored(id: StringName, phase: int) -> void:
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var tick: Node = root.get_node("Tick")
	flow.set(&"world_parent", root)
	input.add_virtual_device(0)
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"), [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, &"crypt_magician"] as Array[StringName], [&"fight", &"start", &"magician"] as Array[StringName])
	check(flow.call(&"start_biome", 0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome with his room starts")
	tick.call(&"run", 1.0 / 60.0)
	var tricks: TrickRooms = flow.get(&"tricks") as TrickRooms
	var rules := root.get_node("Registry").call(&"get_resource", TrickBase.FOLDER, id) as TrickBase
	tricks.begin(flow.get(&"biome") as BiomeWorld, root.get_node("Projectiles").call(&"grid") as RoomGrid, PackedInt32Array([2]), [rules] as Array[TrickBase])
	Actor.set_local_place_of(flow.call(&"get_wizard", 0) as Actor, tricks.middle_of(0) + TrickLook.PLACES[TrickLook.MIDDLE])
	for _i in 1200:
		if tricks.phases[0] == phase and tricks.seconds[0] > 1.0:
			break
		tick.call(&"run", 1.0 / 60.0)
	check_equal(int(tricks.phases[0]), phase, "in the trick")
	var areas: Dictionary = tick.call(&"state_areas")
	var snapshot := SnapshotSame.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var walk := StateWalk.new()
	walk.with_paths = false
	var hashes := PackedInt64Array()
	if id == &"scarf":
		# One knot open as it is taken, the wizard shooting at the next.
		tricks.scarf.hit(tricks, tricks.scarf.bodies[0], 0)
		check(tricks.scarf.has_knots(), "knots stand")
		input.send_virtual_aim(0, Vector2(1.0, -0.4).normalized())
		input.send_virtual(0, &"staff_1", 1.0)
		# Held as it is taken: a press after it would be no press the second time.
		tick.call(&"run", 1.0 / 60.0)
		snapshot = SnapshotSame.take(tick.call(&"state_areas"), root)
		check_equal(snapshot.problems, PackedStringArray(), "taken without problems, knots and all")
	if id == &"card":
		# At the hat with a card given, what came out of it still being shown.
		var wizard := flow.call(&"get_wizard", 0) as Actor
		Actor.set_local_place_of(wizard, tricks.middle_of(0) + TrickLook.HAT_AREA.get_center())
		wizard.inventory.add(ItemStack.card(&"bolt", 2))
		tick.call(&"run", 1.0 / 60.0)
		EventBus.of(root).card_give_requested.emit(0, &"bolt", 1)
		tick.call(&"run", 1.0 / 60.0)
		check_equal(int(tricks.played[0]), 1, "a card given")
		snapshot = SnapshotSame.take(tick.call(&"state_areas"), root)
		check_equal(snapshot.problems, PackedStringArray(), "taken without problems, the card given")
	# The areas anew each tick: the scarf's knots come and go.
	for _i in 900:
		tick.call(&"run", 1.0 / 60.0)
		hashes.append(SimHash.whole(SimHash.areas(tick.call(&"state_areas"), walk)))
	var ended: Array = [tricks.phases[0], tricks.play_of(0).round_of(0), tricks.rights_of(0)]
	check_equal(snapshot.restore(tick.call(&"state_areas"), root), PackedStringArray(), "restored without problems")
	check_equal(int(tricks.phases[0]), phase, "back in it")
	for at in 900:
		tick.call(&"run", 1.0 / 60.0)
		var now: int = SimHash.whole(SimHash.areas(tick.call(&"state_areas"), walk))
		if now != hashes[at]:
			check_equal(now, hashes[at], "tick %d: the same state" % at)
			break
	check_equal([tricks.phases[0], tricks.play_of(0).round_of(0), tricks.rights_of(0)], ended, "the same trick")
	flow.call(&"stop_run")
	flow.set(&"world_parent", null)
	input.leave(0)


## A run started by `start` with `bots` fighter bots and `scripted` scripted players, recorded with a
## snapshot after SNAPSHOT_AT, then resumed from it in a fresh game: the two agree from there on.
func _check_resumed(start: StringName, bots: int, scripted: int) -> void:
	var label: String = start if _run.room == null else "%s in %s" % [start, _run.room.id]
	var recorded := Desync.new()
	var resumed := Desync.new()
	var replay: Replay = await _record(start, bots, scripted, recorded)
	if replay == null:
		return
	var snapshot: Snapshot = _run.snapshot
	for problem in snapshot.problems:
		check(false, "%s: %s" % [label, problem])
	await _run.resume(replay, snapshot, SNAPSHOT_AT, bots, resumed)
	for problem in _run.problems:
		check(false, problem)
	_run.problems.clear()
	check_equal(resumed.hashes.size(), TICKS - SNAPSHOT_AT - 1, "%s: the resumed run played every tick after the snapshot" % label)
	var tick: int = Desync.first_parting(recorded, resumed)
	if tick < 0:
		return
	# Again, keeping the parting tick's leaves, so the report names the members.
	var recorded2 := Desync.new(SNAPSHOT_AT + 1 + tick)
	var resumed2 := Desync.new(tick)
	replay = await _record(start, bots, scripted, recorded2)
	await _run.resume(replay, _run.snapshot, SNAPSHOT_AT, bots, resumed2)
	check(false, "%s: the run resumed from its snapshot parts from it %d ticks after: %s" % [label, tick + 1, Desync.compare(recorded2, resumed2)])


## The run recorded with its snapshot; `into` keeps the ticks after the snapshot only, as the
## resumed run's.
func _record(start: StringName, bots: int, scripted: int, into: Desync) -> Replay:
	_run.snapshot_at = SNAPSHOT_AT
	var replay: Replay = await _run.record(start, bots, scripted, into)
	check(replay != null and _run.snapshot != null, "%s: the run was recorded with its snapshot" % start)
	into.hashes = into.hashes.slice(SNAPSHOT_AT + 1)
	if into.keep_tick >= 0:
		into.keep_tick -= SNAPSHOT_AT + 1
	return replay if _run.snapshot != null else null

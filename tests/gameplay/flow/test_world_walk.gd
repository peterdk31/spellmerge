extends "res://tests/support/suite.gd"
## The whole world played (open-world OW11b, docs/milestones/open-world.md, "C. The world"): every biome
## of a run's world laid side by side as one map (`WorldMap.combined`), numbered across the world, the
## joins between biomes (gameplay/flow/world_joins.gd), on the real autoloads:
## - a world of one biome is its biome's map, and a world's start biome rolls as a run of one biome
##   always did (`Run._fill_rooms`: world-wide numbers keep a one-biome world's rolls; one biome's map
##   never shifts another's);
## - a main join is sealed (both mouths shut, told to the views) until its biome's boss falls, then
##   opens; the run's end (the last gate, OW12) waits for every biome's boss;
## - a hidden join is never laid and on no map until both its biomes' bosses are down, then shows and
##   is laid as any piece;
## - walking across the main join enters the second biome's rest room;
## - a teleport across biomes lays its target first;
## - a biome left keeps its cleared rooms and its ground, its pieces freed and laid again;
## - the joins come back through a snapshot.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")
const DT: float = 1.0 / 60.0
## A world of two crypt biomes with a hidden join (its seed: hidden joins are rare, so pinned; the
## test says so if the generator changes them).
const HIDDEN_SEED: int = 20
## A world whose hidden join is a corner walkway (its box's middle is the corner's void, not floor).
const CORNER_SEED: int = 39
## Worlds of two biomes whose numbers and rolls are checked.
const SEEDS: Array[int] = [1, 2, 3]

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var registry: Node
var _shown: Array = []
var _entered: Array[int] = []
var _teleported: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_shown.clear()
	_entered.clear()
	_teleported.clear()
	events.world_joins_shown.connect(_on_joins_shown)
	events.room_entered.connect(_on_entered)
	events.wizard_teleported.connect(_on_teleported)
	input.add_virtual_device(0)


func after_each() -> void:
	events.world_joins_shown.disconnect(_on_joins_shown)
	events.room_entered.disconnect(_on_entered)
	events.wizard_teleported.disconnect(_on_teleported)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _on_joins_shown(sealed: PackedInt32Array, mouths: Array[Rect2], hidden: PackedInt32Array, again: bool) -> void:
	_shown.append([sealed, mouths, hidden, again])


func _on_entered(_room_id: StringName, room: int) -> void:
	_entered.append(room)


func _on_teleported(seat: int, _from: Vector2, to: Vector2) -> void:
	_teleported.append([seat, flow.laying.ready_at(to, flow.biome.laid_set()), flow.biome.is_laid(flow.projectiles.grid().place_at(to))])


func _grid() -> RoomGrid:
	return flow.projectiles.grid()


## Seat 0's wizard put at `at` (world) and the world ticked `ticks` times.
func _put(at: Vector2, ticks: int = 1) -> void:
	(flow.get_wizard(0) as Actor).set_local_place(at)
	for _tick in ticks:
		tick.run(DT)


## The rows `run_room_filled` told for `world` made from `seed_value` (`Run._fill_rooms`), by room.
func _filled(world: WorldMap, held: int, seed_value: int) -> Dictionary:
	var rows: Dictionary = {}
	var hear := func(room: int, enemies: Array[StringName], scale: float, group: int, refill_at: int, stagger: float, elites: Array[StringName], staffs: Array, loot: float) -> void:
		rows[room] = [enemies, scale, group, refill_at, stagger, elites, staffs, loot]
	events.run_room_filled.connect(hear)
	var run: Node = root.get_node("Run")
	run.call(&"_fill_rooms", world, WorldWalk.crypt_holding(registry, held), registry.call(&"run_content"), Sim.seeded(seed_value))
	events.run_room_filled.disconnect(hear)
	return rows


## `world` with its pocket worlds left out (a copy).
static func _without_pockets(world: WorldMap) -> WorldMap:
	var out: WorldMap = world.copy()
	out.pocket_maps.clear()
	out.pocket_offsets.resize(0)
	out.pocket_sources.resize(0)
	out.pocket_hosts.resize(0)
	out.pocket_lifts.resize(0)
	return out


func test_a_world_of_one_biome_is_its_biome_s_map_and_rolls_alike() -> void:
	for seed_value: int in SEEDS:
		var alone: WorldMap = WorldWalk.world_of(registry, seed_value, 1)
		var two: WorldMap = WorldWalk.world_of(registry, seed_value, 2)
		check(alone.is_made() and two.is_made(), "seed %d: both worlds made" % seed_value)
		# Its pocket worlds (open-world OW13) come after every biome's rooms and bridges: without them a
		# world of one biome is its biome's map, row for row.
		check(_without_pockets(alone).combined().same_as(alone.biome_maps[0]), "seed %d: a world of one biome is its biome's map, row for row" % seed_value)
		check(_without_pockets(alone).combined().room_biomes.is_empty() and _without_pockets(alone).combined().bridge_joins.is_empty(), "seed %d: and carries no world rows" % seed_value)
		var whole: BiomeMap = alone.combined()
		check_equal(whole.room_templates.slice(0, alone.biome_maps[0].rooms()), alone.biome_maps[0].room_templates, "seed %d: with its pockets, its own rooms first" % seed_value)
		check_equal(whole.bridge_places.slice(0, alone.biome_maps[0].bridges()), alone.biome_maps[0].bridge_places, "seed %d: and its own bridges" % seed_value)
		var map: BiomeMap = _without_pockets(two).combined()
		var crypt: RunDefinition = WorldWalk.crypt_holding(registry, 2)
		check_equal(map.problems(registry.call(&"run_shapes", crypt)), PackedStringArray(), "seed %d: the world played as one map is sound" % seed_value)
		var first: int = two.biome_maps[0].rooms()
		check_equal(map.rooms(), first + two.biome_maps[1].rooms(), "seed %d: every biome's rooms" % seed_value)
		check_equal(map.first_room(1), first, "seed %d: the second biome numbered after the first" % seed_value)
		check_equal(map.biome_of(first - 1), 0, "seed %d: the start biome's last room" % seed_value)
		check_equal(map.biome_of(first), 1, "seed %d: the second biome's first room, its rest room" % seed_value)
		check_equal(map.room_kinds[first], &"rest", "seed %d: whose kind is rest" % seed_value)
		for room in first:
			check_equal(map.room_places[room], two.biome_maps[0].room_places[room], "seed %d: the start biome's room %d where its own map has it" % [seed_value, room])
		check_equal(map.bridges(), two.biome_maps[0].bridges() + two.biome_maps[1].bridges() + two.joins(), "seed %d: every bridge and join" % seed_value)
		# The rolls: the start biome's rooms filled as a run of one biome fills them, the second
		# biome's under world-wide numbers of its own.
		var one_rows: Dictionary = _filled(alone, 1, seed_value)
		var two_rows: Dictionary = _filled(two, 2, seed_value)
		check_equal(one_rows.size(), alone.combined().rooms(), "seed %d: a run of one biome fills its rooms, its pockets' too" % seed_value)
		check_equal(two_rows.size(), two.combined().rooms(), "seed %d: a world's run fills every room of the world, its pockets' too" % seed_value)
		for room in first:
			check_equal(str(two_rows[room]), str(one_rows[room]), "seed %d: room %d's fight and its elites' staffs rolled as in a run of one biome" % [seed_value, room])


func test_a_main_join_is_sealed_until_its_biome_s_boss_falls() -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(SEEDS[0]), "the world starts")
	var map: BiomeMap = walk.map
	var join: int = walk.main_join()
	var piece: int = map.rooms() + join
	check(join >= 0, "a main join")
	check_equal(flow.world_joins.joins(), walk.world.joins(), "every join is the flow's")
	check(not _shown.is_empty() and _shown.back()[0].has(piece), "the view is told the main join is sealed")
	var feel: Node = root.get_node("Feel")
	var hearing: Object = feel.call(&"room_hearing")
	# A wizard on the join (it leaves the start biome's boss room, the owner's 2026-12-15; standing in
	# that room would clear it, no fight here): the join is laid, its mouths shut.
	_put(_floor_of(join, 12.0), 2)
	check(flow.biome.is_laid(piece), "the join is laid, a wizard near it")
	for end in 2:
		var mouth: Rect2 = flow.biome.mouth_rect(join, end)
		check(_grid().is_shut_mouth(mouth.get_center()), "its mouth %d is shut" % end)
	var boss: int = walk.boss_room(0)
	var later_boss: int = walk.boss_room(1)
	check(boss >= 0 and later_boss >= map.first_room(1), "each biome has its boss room")
	flow.call(&"_enter_biome_room", boss)
	check(flow.life.has(boss, RoomLife.CLEARED), "the start biome's boss is down (no fight: cleared as entered)")
	check(flow.world_joins.is_open(0) or flow.world_joins.is_open(flow.world_joins.bridges.find(join)), "the main join opened")
	for end in 2:
		check(not _grid().is_shut_mouth(flow.biome.mouth_rect(join, end).get_center()), "its mouth %d is open" % end)
	check(not _shown.back()[0].has(piece), "the view is told it is open")
	check(flow.gates.portal_room == GatherDoors.NONE, "the start biome's boss opens no portal home: no last gate while the second biome's boss lives (OW12)")
	tick.run(DT)
	check(not bool(hearing.call(&"is_join_sealed", piece)), "Feel hears it open")
	flow.call(&"_enter_biome_room", later_boss)
	check(flow.gates.portal_room == later_boss, "the last boss to fall opens the last gate, in its own room: the run's end (OW12)")


func test_a_join_to_a_biome_reached_stays_open() -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(SEEDS[1]), "the world starts")
	var join: int = walk.main_join()
	var at: int = flow.world_joins.bridges.find(join)
	check(not flow.world_joins.is_open(at), "sealed at the start")
	# A wizard came into the second biome some other way (a Void Step wearer across the dark).
	flow.call(&"_enter_biome_room", walk.map.first_room(1))
	check(flow.world_joins.is_open(at), "a join to a biome reached opens: the way back is never shut")


## A point of bridge `bridge`'s floor as its shape lays it (no wall of its own, its void's edge
## neither, a body's radius clear): a corner walkway's box middle is the corner's void.
func _floor_of(bridge: int, radius: float) -> Vector2:
	var map: BiomeMap = flow.biome.map
	var shape: PieceShape = map.bridge_shape(bridge, flow.biome.shapes_of(map))
	var rect: Rect2 = flow.biome.bridge_rect(bridge)
	var walls: Array[Rect2] = []
	walls.append_array(shape.walls)
	walls.append_array(shape.edge_walls)
	walls.append_array(shape.own_walls)
	var best: Vector2 = rect.get_center()
	var best_distance: float = INF
	var y: float = rect.position.y + RoomGrid.WALL_CELL * 0.5
	while y < rect.end.y:
		var x: float = rect.position.x + RoomGrid.WALL_CELL * 0.5
		while x < rect.end.x:
			var at := Vector2(x, y)
			var clear: bool = rect.grow(-radius - RoomGrid.WALL_CELL).has_point(at)
			for wall: Rect2 in walls:
				if Rect2(wall.position + map.bridge_places[bridge], wall.size).grow(radius + RoomGrid.WALL_CELL).has_point(at):
					clear = false
					break
			if clear and at.distance_squared_to(rect.get_center()) < best_distance:
				best = at
				best_distance = at.distance_squared_to(rect.get_center())
			x += RoomGrid.WALL_CELL
		y += RoomGrid.WALL_CELL
	return best


func test_a_hidden_join_is_closed_and_on_no_map_until_both_bosses_fall() -> void:
	_hidden_join_shown_by_both_bosses(HIDDEN_SEED)


func test_a_hidden_corner_join_is_walked_onto_once_shown() -> void:
	_hidden_join_shown_by_both_bosses(CORNER_SEED)


## The run its hidden joins' seeds are pinned on: the crypt alone, so an edit of the graveyard's rooms
## moves none of them.
func _all_crypt() -> RunDefinition:
	return WorldHashes.pinned_run(root.get_node("Registry").call(&"get_resource", &"runs", &"crypt") as RunDefinition)


func _hidden_join_shown_by_both_bosses(seed_value: int) -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(seed_value, 2, _all_crypt()), "the world starts")
	var map: BiomeMap = walk.map
	var hidden: int = map.bridge_joins.find(BiomeMap.JOIN_HIDDEN)
	check(hidden >= 0, "seed %d's world has a hidden join (pinned: if the generator changed, pick another seed)" % seed_value)
	if hidden < 0:
		return
	var piece: int = map.rooms() + hidden
	check(_shown.back()[2].has(piece), "the view is told it is hidden")
	check(flow.laying.is_held(piece), "it is held unlaid")
	var rect: Rect2 = flow.biome.bridge_rect(hidden)
	# Where a body would walk on it: a floor point of its shape (a corner's box middle is void).
	var on: Vector2 = _floor_of(hidden, 6.0)
	# Every room's place round it laid, a wizard standing right at it.
	_put(flow.biome.room_rect(map.end_room(hidden, 0)).get_center(), 2)
	check(flow.biome.is_laid(map.end_room(hidden, 0)), "the room beside it is laid")
	check(not flow.biome.is_laid(piece), "the hidden join is not, a wizard beside it")
	check(_grid().circle_blocked(on, 6.0), "nothing walks onto it (a Void Step wearer walks the dark there as anywhere)")
	flow.laying.want_near(PackedVector2Array([rect.get_center()]))
	flow.call(&"_lay_pieces")
	check(flow.laying.ready_at(rect.get_center(), flow.biome.laid_set()), "a move beside it waits for nothing it may never lay")
	check(not flow.biome.is_laid(piece), "wanted round its middle, still not laid")
	tick.run(DT)
	var feel: Node = root.get_node("Feel")
	var hearing: Object = feel.call(&"room_hearing")
	var party_map: Object = feel.call(&"party_map")
	check(bool(hearing.call(&"is_join_hidden", piece)), "Feel hears it hidden")
	for room in map.rooms():
		flow.party_map.seen[room] = PartyMap.ENTERED
	flow.call(&"_tell_seen", false)
	tick.run(DT)
	check(not bool(party_map.call(&"draws", piece)), "the Y map never draws it, every room seen")
	var a: int = map.biome_of(map.end_room(hidden, 0))
	var b: int = map.biome_of(map.end_room(hidden, 1))
	flow.call(&"_enter_biome_room", walk.boss_room(a))
	check(flow.laying.is_held(piece), "one boss down: still hidden")
	flow.call(&"_enter_biome_room", walk.boss_room(b))
	check(not flow.laying.is_held(piece), "both bosses down: it shows")
	check(not _shown.back()[2].has(piece), "the view is told it shows")
	_put(flow.biome.room_rect(map.end_room(hidden, 0)).get_center(), 2)
	check(flow.biome.is_laid(piece), "laid as any piece, in reach")
	check(not _grid().circle_blocked(on, 6.0), "walked onto (seed %d, %s)" % [seed_value, map.bridge_templates[hidden]])
	tick.run(DT)
	check(not bool(hearing.call(&"is_join_hidden", piece)), "Feel hears it shown")
	check(bool(party_map.call(&"draws", piece)), "the Y map draws it")


func test_walking_across_the_main_join_enters_the_second_biome() -> void:
	var walk := WorldWalk.new(root)
	check(walk.start(SEEDS[0]), "the world and its walk start")
	var rest: int = walk.map.first_room(1)
	for at in walk.places.size() + 2:
		walk.play(at)
	check(_entered.has(walk.boss_room(0)), "the start biome's boss room was entered on the way")
	check(_entered.has(rest), "the second biome's rest room entered, by its world-wide number")
	check_equal((flow.get_wizard(0) as Actor).room, rest, "the wizard stands in it")
	check(flow.biome.is_laid(rest), "laid round the wizard")
	var behind: int = _farthest(walk.map, rest)
	# Freed in two stages, one piece at a time between the early lays (open-world OW10c): the frees
	# behind may still be under way as the walk ends.
	var waited: int = 0
	while flow.biome.is_laid(behind) and waited < flow.laying.pieces() * PieceLaying.SPREAD_TICKS * 2:
		tick.run(DT)
		waited += 1
	check(not flow.biome.is_laid(behind), "the start biome's room farthest behind (%d) freed (%d ticks after the walk)" % [behind, waited])


func test_a_teleport_across_biomes_lays_its_target_first() -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(SEEDS[0]), "the world starts")
	var far: int = walk.map.first_room(1) + 1
	check(not flow.biome.is_laid(far), "a room of the second biome is not laid")
	flow.life.set_flag(far, RoomLife.ENTERED, true)
	flow.life.set_flag(far, RoomLife.CLEARED, true)
	events.map_teleport_requested.emit(0, far)
	# The moving seat's view darkens first: MoveFade.
	for _tick in MoveFade.STEPS:
		tick.run(DT)
	check_equal(flow.fades.darkness[0], MoveFade.STEPS, "its view darkens first")
	check(not flow.biome.is_laid(far) and _teleported.is_empty(), "nothing laid nor moved while it darkens")
	tick.run(DT)
	check_equal(_teleported.size(), 0, "the dark tick lays it at the boundary and moves nobody")
	check(flow.biome.is_laid(far), "laid at the boundary")
	tick.run(DT)
	check_equal(_teleported.size(), 1, "the tick after, the wizard goes")
	check(_teleported.size() == 1 and _teleported[0][1] and _teleported[0][2], "everything round where it lands was laid before the move")
	check_equal((flow.get_wizard(0) as Actor).room, far, "it stands in the second biome")


func test_a_biome_left_keeps_its_cleared_rooms_and_ground() -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(SEEDS[2]), "the world starts")
	var map: BiomeMap = walk.map
	var items: Node = root.get_node("Items")
	# A room of the start biome far from the second biome cleared, and a card lying on its floor.
	var far: int = map.first_room(1)
	var room: int = _farthest(map, far)
	flow.call(&"_enter_biome_room", room)
	# Cleared, as a map teleport's target must be (a puzzle room is not cleared by entering it, open-world
	# OW6).
	flow.life.set_flag(room, RoomLife.CLEARED, true)
	var at: Vector2 = flow.biome.room_rect(room).get_center()
	items.call(&"lay", ItemStack.card(&"bolt"), at)
	tick.run(DT)
	var flags: PackedByteArray = flow.life.flags.duplicate()
	var ground: String = _ground(items)
	check(ground.contains("bolt"), "the card lies there")
	var before: Dictionary = SimHash.areas({"Items": items}, StateWalk.new())
	# Off to the second biome, long enough for the start biome's pieces to be freed: their counts run
	# out about together, then they are freed one at a time, SPREAD_TICKS apart, the last by number first
	# (`PieceLaying`, open-world OW10c), so the room may wait behind every other piece freed with it.
	flow.life.set_flag(far, RoomLife.CLEARED, true)
	events.map_teleport_requested.emit(0, far)
	var most: int = PieceLaying.UNLAY_TICKS + 8 + PieceLaying.SPREAD_TICKS * (flow.laying.pieces() + 1)
	var ticks: int = 0
	while ticks < most and (ticks < PieceLaying.UNLAY_TICKS + 8 or flow.biome.is_laid(room)):
		tick.run(DT)
		ticks += 1
	check_equal((flow.get_wizard(0) as Actor).room, far, "the wizard is in the second biome")
	check(not flow.biome.is_laid(room), "the room left is freed (%d ticks)" % ticks)
	check(not flow.laying.is_laid(room), "the laying says so too")
	check_equal(_ground(items), ground, "its ground kept while freed")
	# And back.
	events.map_teleport_requested.emit(0, room)
	# The moving seat's view darkens first: MoveFade.
	for _tick in 4 + MoveFade.STEPS:
		tick.run(DT)
	check_equal((flow.get_wizard(0) as Actor).room, room, "back in the start biome")
	check(flow.biome.is_laid(room), "laid again")
	for at_room in map.first_room(1):
		check_equal(flow.life.flags[at_room] & (RoomLife.CLEARED | RoomLife.ENTERED), flags[at_room] & (RoomLife.CLEARED | RoomLife.ENTERED), "room %d's life as it was" % at_room)
	check_equal(_ground(items), ground, "the ground as it was")
	check_equal(SimHash.areas({"Items": items}, StateWalk.new()), before, "the Items area hashes as it did")


## The start biome's room farthest from room `from` (out of reach of a wizard there).
func _farthest(map: BiomeMap, from: int) -> int:
	var best: int = 0
	var most: float = -1.0
	for room in map.first_room(1):
		var away: float = flow.biome.room_rect(room).get_center().distance_to(flow.biome.room_rect(from).get_center())
		if away > most:
			most = away
			best = room
	check(most > PieceLaying.LAY_DISTANCE.x * 1.5, "a room of the start biome lies out of reach of room %d" % from)
	return best


func _ground(items: Node) -> String:
	var out: Array = []
	for row: GroundItem in items.call(&"lying"):
		out.append([row.number, row.at, row.stack.id])
	return str(out)


func test_the_joins_come_back_through_a_snapshot() -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(HIDDEN_SEED, 2, _all_crypt()), "the world starts")
	var map: BiomeMap = walk.map
	var join: int = walk.main_join()
	var hidden: int = map.bridge_joins.find(BiomeMap.JOIN_HIDDEN)
	var areas: Dictionary = tick.state_areas()
	var hashes: Dictionary = SimHash.areas(areas, StateWalk.new())
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	flow.call(&"_enter_biome_room", walk.boss_room(0))
	flow.call(&"_enter_biome_room", walk.boss_room(1))
	var near: int = map.end_room(join, 0) if map.biome_of(map.end_room(join, 0)) == 0 else map.end_room(join, 1)
	_put(flow.biome.room_rect(near).get_center(), 2)
	check(not _grid().is_shut_mouth(flow.biome.mouth_rect(join, 0).get_center()), "opened since")
	_shown.clear()
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored")
	check_equal(SimHash.areas(areas, StateWalk.new()), hashes, "every area hashes as it did")
	check(_grid().is_shut_mouth(flow.biome.mouth_rect(join, 0).get_center()) or not flow.biome.is_laid(map.rooms() + join), "the main join shut again (or not laid, as the snapshot had it)")
	check(not flow.world_joins.is_open(flow.world_joins.bridges.find(join)), "and sealed in Flow's state")
	if hidden >= 0:
		check(flow.laying.is_held(map.rooms() + hidden), "the hidden join held again")
	check(not _shown.is_empty() and _shown.back()[3], "the view told again")
	check(not _shown.is_empty() and _shown.back()[0].has(map.rooms() + join), "the main join sealed to the view")

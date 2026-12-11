extends "res://tests/support/suite.gd"
## A laying lays again only what changed (open-world OW10c): the pieces laid or freed at a tick's
## boundary lay the grid again through its relay window (`RoomGrid.open_relay`, `BiomeWorld.lay_pieces`),
## and the grid that comes out is the grid a whole relay lays, byte for byte:
## - on a grid alone: one lay changed into another through a window over what differs equals the
##   other laid fresh (walls, the void, mouths shut and open, cuts, holes, water, a solid shot's stones);
## - writes outside an open window land nowhere, and the window closes;
## - on the real game: a long walk across both biomes of a world (several seeds), at every laying the
##   grid laid by the window (in the native relay where the module is loaded) equals the whole grid laid
##   again from the same state by the GDScript writers.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const DT: float = 1.0 / 60.0
## The worlds walked, and how many rooms the walk visits at random in each biome past the fixed way.
const SEEDS: Array[int] = [1, 2, 3]
const WANDER: int = 5
const BOUNDS: Rect2 = Rect2(-64.0, -32.0, 960.0, 640.0)

var flow: FlowScript
var tick: TickScript
var input: Node
var registry: Node


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.add_virtual_device(0)


func after_each() -> void:
	RoomGrid.use_native_relay(true)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


## Every layer of `grid` a laying writes, as values (the marks and counts, the void, the shut mouths,
## the holes, the walking and ground grids, the water and its ice) and its answers that read the flags.
static func layers(grid: RoomGrid) -> Dictionary:
	var shut: Array = (grid.get(&"_shut_cells") as Dictionary).keys()
	shut.sort()
	return {
		"walls": (grid.get(&"_wall_cells") as PackedByteArray).duplicate(),
		"void": (grid.get(&"_void_cells") as PackedByteArray).duplicate(),
		"holes": (grid.get(&"_hole_cells") as PackedByteArray).duplicate(),
		"walk": (grid.get(&"_walk_cells") as PackedByteArray).duplicate(),
		"ground": (grid.get(&"_ground_cells") as PackedByteArray).duplicate(),
		"shut": shut,
		"water": grid.water.cells().duplicate(),
		"water count": grid.water.count(),
		"has water": grid.has_water(),
		"has holes": grid.has_holes(),
		"ice": grid.water.ice_cells.duplicate(),
	}


## Where `got` differs from `want` (`layers`), each layer's first differing cell; empty when the same.
static func differences(got: Dictionary, want: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for key: String in want:
		var a: Variant = got[key]
		var b: Variant = want[key]
		if a == b:
			continue
		if a is PackedByteArray and b is PackedByteArray and (a as PackedByteArray).size() == (b as PackedByteArray).size():
			for cell in (a as PackedByteArray).size():
				if a[cell] != b[cell]:
					out.append("%s: cell %d is %d, a whole relay lays %d" % [key, cell, a[cell], b[cell]])
					break
		else:
			out.append("%s: %s, a whole relay lays %s" % [key, str(a).left(120), str(b).left(120)])
	return out


## Two rooms and a bridge between them on a grid alone, the second room and the bridge laid or not
## (`far`), laid as `BiomeWorld` lays a biome (walls, the void's edge, holes, water, the dark outside,
## the unlaid built, the cuts, the bridge, its mouths), then a door shut on the near mouth and a solid
## shot's stones put back.
static func _lay_alone(grid: RoomGrid, far: bool) -> void:
	var near_room := Rect2(0.0, 0.0, 320.0, 256.0)
	var far_room := Rect2(448.0, 64.0, 320.0, 256.0)
	var bridge := Rect2(312.0, 128.0, 144.0, 64.0)
	grid.add_wall(Rect2(0.0, 0.0, 320.0, 16.0), false)
	grid.add_wall(Rect2(0.0, 240.0, 320.0, 16.0))
	grid.add_wall(Rect2(96.0, 96.0, 24.0, 40.0))
	grid.add_hole(Rect2(160.0, 32.0, 40.0, 24.0))
	grid.add_water(Rect2(40.0, 160.0, 48.0, 40.0))
	var laid: Array[Rect2] = [near_room]
	var unlaid: Array[Rect2] = []
	if far:
		grid.add_wall(Rect2(448.0, 64.0, 16.0, 256.0))
		grid.add_hole(Rect2(560.0, 200.0, 32.0, 32.0))
		grid.add_water(Rect2(640.0, 96.0, 64.0, 48.0))
		laid.append_array([far_room, bridge])
	else:
		unlaid.append_array([far_room, bridge])
	grid.wall_outside(laid)
	if not unlaid.is_empty():
		grid.build_unlaid(laid, unlaid)
	if far:
		grid.cut(Rect2(304.0, 136.0, 16.0, 48.0))
		grid.cut(Rect2(448.0, 136.0, 16.0, 48.0))
		grid.add_wall(Rect2(312.0, 128.0, 144.0, 8.0))
		grid.add_wall(Rect2(312.0, 184.0, 144.0, 8.0))
		grid.add_mouth(Rect2(304.0, 136.0, 8.0, 48.0))
		grid.add_mouth(Rect2(456.0, 136.0, 8.0, 48.0))
		grid.shut_mouth(Rect2(304.0, 136.0, 8.0, 48.0), true)
	grid.relay_solid(PackedInt32Array([grid.cell_of(Vector2(204.0, 100.0)), grid.cell_of(Vector2(500.0, 100.0))]))


func test_a_lay_changed_through_a_window_is_the_other_lay_fresh() -> void:
	for far: bool in [true, false]:
		var fresh := RoomGrid.new()
		fresh.size_to(BOUNDS)
		_lay_alone(fresh, far)
		var changed := RoomGrid.new()
		changed.size_to(BOUNDS)
		_lay_alone(changed, not far)
		# The window over what the far room and the bridge reach, their mouths' room's lip with it.
		changed.open_relay([Rect2(288.0, 48.0, 496.0, 288.0)] as Array[Rect2])
		check(changed.relay_open(), "the window is open")
		_lay_alone(changed, far)
		changed.close_relay()
		check(not changed.relay_open(), "and closes")
		check_equal(differences(layers(changed), layers(fresh)), PackedStringArray(), "%s laid through a window is the grid laid fresh" % ("the far room and its bridge" if far else "the far room freed"))
		if far:
			check(changed.has_mouths(), "a mouth laid in the window is told")


func test_writes_outside_an_open_window_land_nowhere() -> void:
	var grid := RoomGrid.new()
	grid.size_to(BOUNDS)
	_lay_alone(grid, true)
	var before: Dictionary = layers(grid)
	grid.open_relay([Rect2(560.0, 400.0, 64.0, 64.0)] as Array[Rect2])
	# Lay the box's own cells as they were (outside every piece: the dark), then write elsewhere.
	grid.wall_outside([Rect2(0.0, 0.0, 320.0, 256.0), Rect2(448.0, 64.0, 320.0, 256.0), Rect2(312.0, 128.0, 144.0, 64.0)] as Array[Rect2])
	grid.add_wall(Rect2(16.0, 16.0, 64.0, 64.0))
	grid.add_hole(Rect2(16.0, 16.0, 64.0, 64.0))
	grid.add_water(Rect2(200.0, 100.0, 32.0, 32.0))
	grid.shut_mouth(Rect2(456.0, 136.0, 8.0, 48.0), true)
	grid.cut(Rect2(96.0, 96.0, 24.0, 40.0))
	grid.relay_solid(PackedInt32Array([grid.cell_of(Vector2(204.0, 100.0))]))
	grid.close_relay()
	check_equal(differences(layers(grid), before), PackedStringArray(), "nothing outside the window changed, and its own cells laid back as they were")
	grid.open_relay([Rect2(4000.0, 4000.0, 64.0, 64.0)] as Array[Rect2])
	check(grid.relay_open() and not grid.relay_touches(Rect2(0.0, 0.0, 900.0, 600.0)), "a window off the grid is open over no cell")
	grid.add_wall(Rect2(16.0, 16.0, 64.0, 64.0))
	grid.close_relay()
	check_equal(differences(layers(grid), before), PackedStringArray(), "and lets nothing through")


## The rooms of biome `of_biome` of `walk`'s map in a random order of `rng` (`count` of them; never a
## boss's: the last boss down ends the run), each one's way from the last: the pieces' middles
## (`WorldWalk._way`), from room `from`.
static func _wander(walk: WorldWalk, biome: BiomeWorld, rng: RandomNumberGenerator, of_biome: int, from: int, count: int) -> Array:
	var way := PackedVector2Array()
	var at: int = from
	var first: int = walk.map.first_room(of_biome)
	var last: int = walk.map.first_room(of_biome + 1)
	for n in count:
		var to: int = rng.randi_range(first, last - 1)
		while walk.map.room_kinds[to] == &"boss":
			to = rng.randi_range(first, last - 1)
		way.append_array(walk._way(biome, at, to))
		at = to
	return [way, at]


## `walk`'s places past its fixed way: `way`'s points, STEP apart, from `from`.
static func _stepped(from: Vector2, way: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var at: Vector2 = from
	for point in way:
		var steps: int = maxi(ceili(at.distance_to(point) / WorldWalk.STEP), 1)
		for step in steps:
			out.append(at.lerp(point, float(step + 1) / steps))
		at = point
	return out


func test_a_long_walk_s_layings_lay_the_grid_a_whole_relay_lays() -> void:
	for seed_value: int in SEEDS:
		var walk := WorldWalk.new(root)
		check(walk.start(seed_value), "seed %d: the world starts" % seed_value)
		var biome: BiomeWorld = flow.biome
		var map: BiomeMap = walk.map
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		# Past the fixed way (the start biome's boss, across the main join into the rest room): about
		# the second biome, back across the join, and about the start biome.
		var join: int = walk.main_join()
		var far: int = map.end_room(join, 0) if map.biome_of(map.end_room(join, 0)) == 1 else map.end_room(join, 1)
		var near: int = map.end_room(join, 1) if far == map.end_room(join, 0) else map.end_room(join, 0)
		var there: Array = _wander(walk, biome, rng, 1, far, WANDER)
		var way: PackedVector2Array = there[0]
		way.append_array(walk._way(biome, there[1], far))
		way.append(biome.bridge_rect(join).get_center())
		way.append(biome.room_rect(near).get_center())
		var back: Array = _wander(walk, biome, rng, 0, near, WANDER)
		way.append_array(back[0])
		walk.places.append_array(_stepped(walk.places[walk.places.size() - 1], way))
		var layings: int = 0
		var wrong: PackedStringArray = PackedStringArray()
		var laid: PackedByteArray = walk.laid()
		var crossed: PackedByteArray = PackedByteArray()
		crossed.resize(2)
		for at in walk.places.size():
			walk.play(at)
			var wizard := flow.get_wizard(0) as Actor
			if wizard != null and wizard.room >= 0 and wizard.room < map.rooms():
				crossed[map.biome_of(wizard.room)] = 1
			var now: PackedByteArray = walk.laid()
			if now == laid:
				continue
			# A laying: the window's grid, then the whole grid laid again from the same state.
			var changed: int = 0
			for piece in now.size():
				if now[piece] != laid[piece]:
					changed += 1
			laid = now
			layings += 1
			var got: Dictionary = layers(flow.projectiles.grid())
			# The whole grid laid by the GDScript writers (with the module loaded, the window's laying
			# ran in the native relay: tests/core/test_native_relay.gd).
			RoomGrid.use_native_relay(false)
			biome.lay_pieces(now, true)
			RoomGrid.use_native_relay(true)
			var found: PackedStringArray = differences(got, layers(flow.projectiles.grid()))
			if not found.is_empty() and wrong.is_empty():
				wrong = found
				wrong.insert(0, "tick %d, %d pieces changed" % [at, changed])
		check(flow.get_wizard(0) != null and not (flow.get_wizard(0) as Actor).is_down(), "seed %d: the walk ends standing in the world, the run on" % seed_value)
		# The placed shapes kept once a template and mirroring (`BiomeWorld._shape_of`) are, after the
		# walk's layings, what a fresh mirroring makes.
		var shapes: Dictionary = biome.get(&"_shapes")
		var unlike: Array[int] = []
		for room in map.rooms():
			var kept: PieceShape = biome.call(&"_room_shape", room)
			var fresh: PieceShape = map.room_shape(room, shapes)
			if kept.walls != fresh.walls or kept.edge_walls != fresh.edge_walls or kept.own_walls != fresh.own_walls or kept.holes != fresh.holes or kept.water != fresh.water or kept.socket_at != fresh.socket_at or kept.socket_facing != fresh.socket_facing or kept.size != fresh.size:
				unlike.append(room)
		check_equal(unlike, [] as Array[int], "seed %d: every room's kept shape is its fresh mirroring" % seed_value)
		check(layings >= 10, "seed %d: the walk lays and frees pieces again and again (%d layings)" % [seed_value, layings])
		check(crossed[0] != 0 and crossed[1] != 0, "seed %d: the walk is in both biomes" % seed_value)
		check_equal(wrong, PackedStringArray(), "seed %d: at every laying the grid is the grid a whole relay lays" % seed_value)
		flow.stop_run()
		tick.begin_run()


## Open-world OW6 with OW10c: a beam puzzle room laid, freed and laid again through the relay window
## (its stones relaid by `PuzzleRooms.relay` in Flow's retell, each write bound to the window): at each
## laying the grid is the grid a whole relay lays, the stones there while it is laid.
func test_a_puzzle_rooms_stones_relay_through_the_window() -> void:
	var walk := WorldWalk.new(root)
	var puzzle: int = -1
	for seed_value in range(1, 12):
		if not walk.begin(seed_value):
			continue
		for at in flow.puzzles.puzzles():
			if flow.puzzles.type_of(at) == PuzzleLook.BEAM:
				puzzle = at
		if puzzle >= 0:
			break
		flow.stop_run()
		tick.begin_run()
	check(puzzle >= 0, "a world with a beam puzzle room")
	if puzzle < 0:
		return
	var biome: BiomeWorld = flow.biome
	var room: int = flow.puzzles.room_of(puzzle)
	var mirror: int = flow.puzzles.board_row(puzzle, flow.puzzles.pieces).find(PuzzleLook.MIRROR)
	var at_mirror: Vector2 = flow.puzzles.cell_middle(puzzle, mirror)
	for on: bool in [true, false, true]:
		flow.laying.out_ticks[room] = 0 if on else PieceLaying.UNLAY_TICKS
		if not on:
			# Its bridges go with it.
			for bridge in walk.map.bridges():
				if walk.map.end_room(bridge, 0) == room or walk.map.end_room(bridge, 1) == room:
					flow.laying.out_ticks[walk.map.rooms() + bridge] = PieceLaying.UNLAY_TICKS
		flow.call(&"_lay_pieces")
		check_equal(biome.is_laid(room), on, "the puzzle room laid or freed (%s)" % on)
		var got: Dictionary = layers(flow.projectiles.grid())
		var walls: PackedByteArray = got["walls"]
		var cell: int = flow.projectiles.grid().cell_of(at_mirror)
		if on:
			check(flow.projectiles.grid().circle_blocked(at_mirror, 1.0, true), "laid: its mirror's stones on the grid")
		biome.lay_pieces(biome.laid_set(), true)
		check_equal(differences(got, layers(flow.projectiles.grid())), PackedStringArray(), "laid %s through the window: the grid a whole relay lays (the mirror's cell %d is %d)" % [on, cell, walls[cell]])

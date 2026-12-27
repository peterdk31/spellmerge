extends "res://tests/support/suite.gd"
## A crypt map's making is quick, and the same as before it was (#972: seed 4242's map took 2.3 s on
## the web, other seeds 0.11 to 0.14 s; gameplay/run/biome_generator.gd, `Growth._closable`). A style
## with a loop pull weighs every placement of every template off every room, tens of thousands a map,
## each by how many loops it leaves to close; that count looked each of the placement's sockets'
## crossings up in `free_at`, and now looks the socket up once among the crossings that reach a free
## socket (`Growth._loop_ends`), asking `_loop_keeps` once a room pair while the map stands as it is.
##
## - The count is the same: every free socket of every placement weighed while the slow seed's and
##   other crypt maps grow is also counted the way it was before (`Checked._closable_before`: each
##   crossing looked up, each bridge checked, and `_loop_keeps` asked afresh) and matches; the growth
##   checked is `BiomeGenerator.generate`'s (its tries and dice), so its map is the generator's. (The
##   count is asked socket by socket since the world's making was made faster, 2026-12-11:
##   `Growth._closable_at`, each spot's clear bridges kept while the map stands as it is; since
##   2026-12-27 a placement at a time, `Growth._loops_left`, only the sockets a crossing takes to a free
##   one asked.)
## - The other shortcuts of 2026-12-27 answer as the plain way: a room's ways out kept as pieces are laid
##   (`Growth._ways_out`), what stands near a spot (`Growth.Near`), the pockets left (`Growth._pockets_left`);
##   also for a biome grown toward its neighbours, which has the rest of the world to keep clear of.
## - Quick: the slowest seed's map within `USUAL` times `SLACK` interpreted-GDScript references
##   (tests/support/wall_clock.gd).
##
## Since the short bridges (2026-12-08: two walkways, the 64 px necks, and the compact pull's
## pockets) a map weighs a few thousand placements, not tens of thousands, and the count worked out as
## before costs about what it does now (29 references against 26 for seed 55): the test that the
## budget caught the old count went; the count is still checked placement by placement.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
# unit-test-alone
const WallClock := preload("res://tests/support/wall_clock.gd")

## The run the departure makes, and the seed whose map is the slowest (seeds 0 to 399, 2026-12-08:
## 0.26 s here, the mean 0.06 s; it was 4242 before the short bridges, #974's measurements).
const RUN: StringName = &"crypt"
const SLOW_SEED: int = 55
## Other crypt seeds whose growth is checked placement by placement (a few loop-pull styles among them).
const SEEDS: Array[int] = [1, 3, 7, 42, 100]
## The slow seed's map in GDScript references (measured on a quiet 4-core container, 2026-12-08: 26;
## seed 4242's was 66 before the short bridges; 2026-12-11, the world's making made faster: 11), and
## the slack. (Kept at 13 for a busy machine's sake.)
const USUAL: float = 13.0
const SLACK: float = 1.5
const RUNS: int = 3
## One in so many asks of a room's ways out is checked against every room there is (`Checked._ways_out`).
const WAYS_EVERY: int = 25
## The run's whole world (every place, joined): how many seeds of it are made (enough that a new room, which
## makes every seed's world another, changes the mean little), and what one takes on average, a place,
## in GDScript references: a standing guard (2026-12-27: 86 a place with four places, 127 before; 84 with five, the castle's branch; the web makes it while the party is in the hub).
const WORLD_SEEDS: int = 12
const WORLD_USUAL: float = 86.0
const WORLD_SLACK: float = 1.4


var registry: Node = null


func before_each() -> void:
	super.before_each()
	registry = root.get_node("Registry")


## A growth that also counts every placement's loops the way it was counted before, and keeps
## whether the two counts ever differed; with `as_before`, it counts only that way.
class Checked:
	extends BiomeGenerator.Growth
	var counted: int = 0
	var differed: int = 0
	var as_before: bool = false

	## What was asked of `Growth`'s shortcuts, and how often one answered otherwise than the plain way.
	var ways_asked: int = 0
	var ways_shut: int = 0
	var ways_differed: int = 0
	var pocketed: int = 0
	var sought: int = 0
	var pockets_differed: int = 0

	func _loops_left(hang: GrowthTables.Hang, place: Vector2, parent: int, kind: StringName, ends: Dictionary) -> int:
		var before: int = 0
		for other in hang.others_at.size():
			before += _closable_before(place + hang.others_at[other], hang.others_facing[other], parent, kind)
		if as_before:
			return before
		var now: int = super._loops_left(hang, place, parent, kind, ends)
		counted += hang.others_at.size()
		if now != before:
			differed += 1
		return now

	## Each other socket's spot looked up by itself.
	func _worth(hang: GrowthTables.Hang, place: Vector2) -> int:
		var before: int = 0
		for other in hang.others_at.size():
			var spot: Vector3i = JoinSpots.key_of(place + hang.others_at[other], hang.others_facing[other])
			before = maxi(before, 2 if _meeting_at(spot) != null else (1 if spots.leads.has(spot) else 0))
		var now: int = super._worth(hang, place)
		sought += now
		if now != before:
			differed += 1
		return now

	## Each socket's pockets looked for through every free socket (`_pocket_rects_made`), none passed over.
	func _pockets_left(hang: GrowthTables.Hang, place: Vector2, rect: Rect2) -> int:
		var before: int = 0
		for other in hang.others_at.size():
			var at: Vector2 = place + hang.others_at[other]
			var leaves: bool = false
			for crossing: BiomeGenerator.Crossing in crossings[hang.others_facing[other]]:
				for fit: Rect2 in _pocket_rects_made(at + crossing.span, RoomSocket.opposite(crossing.far_facing)):
					leaves = leaves or not fit.intersects(rect)
			before += 1 if leaves else 0
		var now: int = super._pockets_left(hang, place, rect)
		pocketed += now
		if now != before:
			pockets_differed += 1
		return now

	## Every way kept open lets in the same rooms (those the biome may hold) as asked of all that stands; every one left out,
	## none.
	func _ways_out(parent: int) -> Array[BiomeGenerator.WayOut]:
		var ways: Array[BiomeGenerator.WayOut] = super._ways_out(parent)
		ways_asked += 1
		if ways_asked % WAYS_EVERY != 0 or placing != MapRules.SECRET_BRIDGE:
			return ways
		var shape: PieceShape = room_shapes[parent]
		var at_way: int = 0
		for socket in shape.sockets():
			if room_free[parent][socket] == 0:
				continue
			var at: Vector2 = room_places[parent] + shape.socket_at[socket]
			for crossing: BiomeGenerator.Crossing in tables.crossings_from(shape, socket):
				var open: BiomeGenerator.WayOut = null
				if at_way < ways.size() and ways[at_way].socket == socket and ways[at_way].crossing == crossing:
					open = ways[at_way]
					at_way += 1
				var clear: bool = _bridge_clear(Rect2(at - crossing.from_at, crossing.size), parent, -1)
				if open != null and not clear:
					ways_differed += 1
				if not clear:
					continue
				ways_shut += 1 if open == null else 0
				for room: RoomBase in content.rooms:
					if room.walkway or not shapes.has(room.id) or not rules.may_hold(content, room):
						continue
					for hang: GrowthTables.Hang in tables.hangs(room.id, RoomSocket.opposite(crossing.far_facing)):
						var rect := Rect2(at + crossing.span - hang.at, hang.size)
						var fits: bool = _room_clear(rect) and not _crosses_bridges(rect)
						if fits != (open != null and open.near.is_clear(rect)):
							ways_differed += 1
		ways_differed += ways.size() - at_way
		return ways


	## The count as it was before #972, line for line, for one free socket at `at` facing `facing`:
	## each crossing looked up in `free_at`, and `_loop_keeps` asked afresh each time (no cache of
	## this growth's read).
	func _closable_before(at: Vector2, facing: int, parent: int, kind: StringName) -> int:
		var count: int = 0
		for crossing: BiomeGenerator.Crossing in crossings[facing]:
			var far: Vector2 = at + crossing.span
			var key := Vector3i(roundi(far.x), roundi(far.y), RoomSocket.opposite(crossing.far_facing))
			if not free_at.has(key):
				continue
			var other: int = (free_at[key] as Vector2i).x
			if other == parent or not _bridge_clear(Rect2(at - crossing.from_at, crossing.size), other, -1):
				continue
			if _loop_keeps(parent, kind, other):
				count += 1
		return count


## The map of seed `seed_value` grown as `generate` grows it (its tries, its dice), by `Checked`
## growths; `growths` gets each try's.
func _grown(seed_value: int, growths: Array[Checked], as_before: bool = false) -> BiomeMap:
	var definition := registry.get_resource(&"runs", RUN) as RunDefinition
	var rules: MapRules = definition.biomes[0]
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(definition)
	for attempt in BiomeGenerator.ATTEMPTS:
		var growth := Checked.new(rules, content, shapes, MapDice.new(Sim.seeded(seed_value), BiomeGenerator.PURPOSE, attempt, BiomeGenerator.Step.size()))
		growth.as_before = as_before
		growth.secret_dice = MapDice.new(Sim.seeded(seed_value), BiomeGenerator.SECRET_PURPOSE, attempt, 1)
		growth.replace_dice = MapDice.new(Sim.seeded(seed_value), BiomeGenerator.REPLACE_PURPOSE, attempt, 1)
		growths.append(growth)
		if growth.grow() == "":
			return growth.to_map()
	return null


func _generated(seed_value: int) -> BiomeMap:
	var definition := registry.get_resource(&"runs", RUN) as RunDefinition
	return BiomeGenerator.generate(definition, registry.run_content(), registry.run_shapes(definition), Sim.seeded(seed_value))


func test_every_placement_counts_its_loops_as_before() -> void:
	var slow_weighed: int = 0
	for seed_value: int in [SLOW_SEED] + SEEDS:
		var growths: Array[Checked] = []
		var grown: BiomeMap = _grown(seed_value, growths)
		if seed_value == SLOW_SEED and not growths.is_empty():
			slow_weighed = growths[-1].counted
		check(grown != null, "seed %d: a map grown" % seed_value)
		var counted: int = 0
		var differed: int = 0
		for growth: Checked in growths:
			counted += growth.counted
			differed += growth.differed
		check_equal(differed, 0, "seed %d: of %d sockets of placements weighed, none counts its loops otherwise" % [seed_value, counted])
		if grown != null:
			# The checked growth takes `generate`'s tries and dice (the rooms' fights and rewards are
			# rolled after the growth: its rooms and bridges are compared).
			var made: BiomeMap = _generated(seed_value)
			check_equal(grown.room_templates, made.room_templates, "seed %d: the generator's rooms" % seed_value)
			check_equal(grown.room_places, made.room_places, "seed %d: where they stand" % seed_value)
			check_equal(grown.room_mirrors, made.room_mirrors, "seed %d: their mirrorings" % seed_value)
			check_equal(grown.bridge_ends, made.bridge_ends, "seed %d: its bridges' ends" % seed_value)
	# The slow seed weighs the most (a loop-pull style): the check covers the case that is slowest.
	check(slow_weighed > 1000, "seed %d weighs over a thousand placements' sockets (%d)" % [SLOW_SEED, slow_weighed])


func test_ways_and_pockets_are_the_plain_ways() -> void:
	var asked: int = 0
	var shut: int = 0
	var pockets: int = 0
	for seed_value: int in SEEDS:
		var growths: Array[Checked] = []
		_grown(seed_value, growths)
		for growth: Checked in growths:
			asked += growth.ways_asked
			shut += growth.ways_shut
			pockets += growth.pocketed
			check_equal([growth.ways_differed, growth.pockets_differed], [0, 0], "seed %d: ways out, pockets that answer otherwise" % seed_value)
	check(asked > WAYS_EVERY * 20 and shut > 0 and pockets > 0, "each met: %d asks, %d ways with room for none, %d pockets" % [asked, shut, pockets])


func test_a_growth_keeps_clear_of_the_world_as_the_plain_way() -> void:
	var definition := registry.get_resource(&"runs", RUN) as RunDefinition
	var rules: MapRules = definition.biomes[1]
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(definition)
	var tables := GrowthTables.new(rules, content, shapes)
	var dice := RandomNumberGenerator.new()
	var differed: int = 0
	var asked: int = 0
	var shut: int = 0
	var sought: int = 0
	for seed_value in 12:
		dice.seed = seed_value
		var growth := Checked.new(rules, content, shapes, MapDice.new(Sim.seeded(seed_value), BiomeGenerator.PURPOSE, 0, BiomeGenerator.Step.size()), tables)
		var rooms: Array[Rect2] = []
		var pieces: Array[Rect2] = []
		for k in 14:
			var rect := Rect2(Vector2(dice.randi_range(-120, 120), dice.randi_range(-120, 120)) * 32.0, Vector2(dice.randi_range(4, 30), dice.randi_range(4, 30)) * 32.0)
			if rect.grow(1300.0).has_point(Vector2.ZERO):
				continue
			rooms.append(rect.grow(rules.room_gap))
			pieces.append(rect)
		growth.keep_clear_of(rooms, pieces, BiomeGenerator.Avoided.new(rooms, pieces, tables.largest + Vector2.ONE))
		growth.entrance = true
		# Doorways of a neighbour's all round, so the rooms off the way look for them.
		growth.spots = JoinSpots.new()
		growth.wants = {0: 2}
		for k in 40:
			var at := Vector2(dice.randi_range(-90, 90), dice.randi_range(-90, 90)) * 32.0
			growth.spots.add(at, k % 4, Vector3i(0, k, 0), at, Rect2(at, Vector2(64.0, 64.0)))
		growth.spots.work_out_leads(tables)
		growth.secret_dice = MapDice.new(Sim.seeded(seed_value), BiomeGenerator.SECRET_PURPOSE, 0, 1)
		growth.replace_dice = MapDice.new(Sim.seeded(seed_value), BiomeGenerator.REPLACE_PURPOSE, 0, 1)
		growth.grow()
		asked += growth.ways_asked
		shut += growth.ways_shut
		sought += growth.sought
		differed += growth.ways_differed + growth.pockets_differed + growth.differed
	check_equal(differed, 0, "of %d asks among a world's rooms, none answers otherwise" % asked)
	check(asked > WAYS_EVERY * 20 and shut > 0 and sought > 0, "each met: %d asks, %d ways with room for none, %d worth of doorways" % [asked, shut, sought])


func test_a_world_is_made_quickly() -> void:
	var definition := registry.get_resource(&"runs", RUN) as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(definition)
	var timed: WallClock.Timed = WallClock.against(func() -> void:
		for seed_value in WORLD_SEEDS:
			check(WorldGenerator.generate(definition, content, shapes, Sim.seeded(seed_value)).is_made(), "the world is made"), WallClock.gdscript_reference, 1)
	var each: float = timed.multiple / float(WORLD_SEEDS * definition.world_biomes())
	print("BENCH: a world of %d places: %.0f GDScript references a place (a world %.0f ms, the mean of %d)" % [definition.world_biomes(), each, timed.work_usec / 1000.0 / WORLD_SEEDS, WORLD_SEEDS])
	check(each <= WORLD_USUAL * WORLD_SLACK, "a world in %.0f GDScript references a place, within %.0f" % [each, WORLD_USUAL * WORLD_SLACK])


func test_the_slow_seeds_map_is_made_quickly() -> void:
	var timed: WallClock.Timed = WallClock.against(func() -> void:
		check(_generated(SLOW_SEED).is_made(), "the map is made"), WallClock.gdscript_reference, RUNS)
	print("BENCH: crypt seed %d's map: %.1f GDScript references (%d us; a reference %d us)" % [SLOW_SEED, timed.multiple, timed.work_usec, timed.reference_usec])
	check(timed.multiple <= USUAL * SLACK, "seed %d's map in %.1f GDScript references, within %.1f" % [SLOW_SEED, timed.multiple, USUAL * SLACK])


## A place's tables turn and measure the rooms it may hold and no others (`GrowthTables._measure_rooms`): what other places
## bring costs it nothing. Every room of a made world is one its place may hold, so none is laid that was not measured.
func test_only_the_rooms_a_place_may_hold_are_measured() -> void:
	var definition := registry.get_resource(&"runs", RUN) as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(definition)
	for rules: MapRules in definition.biomes:
		var tables: GrowthTables = GrowthTables.of({}, rules, content, shapes)
		var others: Array[StringName] = []
		for room: RoomBase in content.rooms:
			if tables._hangs.has(room.id) and not rules.may_hold(content, room):
				others.append(room.id)
		check(others.is_empty(), "%s measures no room it may not hold (%s)" % [rules.level_id(), others])
		check(not tables._hangs.is_empty(), "%s measures its own" % rules.level_id())
	for seed_value in 3:
		var world: WorldMap = WorldGenerator.generate(definition, content, shapes, Sim.seeded(seed_value))
		for biome in world.biomes():
			for id: StringName in world.biome_maps[biome].room_templates:
				check(definition.biomes[biome].may_hold(content, registry.get_resource(&"rooms", id) as RoomBase), "seed %d: %s may hold %s" % [seed_value, world.levels[biome], id])

extends "res://tests/support/suite.gd"
## A run's world as data (open-world OW11a, docs/milestones/open-world.md, "C. The world";
## `WorldGenerator`, `WorldMap`, `GraphBuilder`): over many seeds of the crypt's world (the Vaults, the
## Graveyard, the beach and jungle and the gardens: four places), every
## world keeps its rules at both levels (`WorldGenerator.rule_problems`, which reads each biome by
## `BiomeGenerator.rule_problems`, both through the one graph builder): every biome reached by the main
## joins, no room of two biomes overlapping, every join an ordinary bridge, each main join leaving its
## near biome's boss room (the owner, 2026-12-15) and its far end its biome's rest room, hidden joins there and marked hidden; the start biome's
## map is the one a run of one biome always made, and one biome's map never shifts another's rolls;
## the graph builder's answers on a made-up graph; and the rule check names what a world breaks.
##
## The seeds take seconds: the runner plays the file in processes of their own (tests/support/suite.gd):
# unit-test-shards: 4

const RegistryScript := preload("res://core/registry/registry.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")

## Seeds each world size is made from.
const SEEDS: int = 24
## Seeds the whole world, every place of it, is made from (each takes seconds).
const WHOLE_SEEDS: int = 12
## The most seeds looked through for worlds with hidden joins (their free border doorways line up a
## walkway apart), and how many such worlds are checked.
const HIDDEN_SEEDS: int = 20
const HIDDEN_WORLDS: int = 6
## The seeds the share of neighbouring pairs with a hidden join is held over, for worlds of two and of
## three biomes, and the least it may be (the owner, 2026-12-09: "There should be multiple ways into a
## biome"; the aim is 80%, about 84% when last measured over 100 seeds of the run itself).
const SHARE_SEEDS: Dictionary = {2: 24, 3: 12}
const HIDDEN_SHARE: float = 0.75
## A world made in at most this many tries has its first biome as made alone: only once the tenth try
## fails is a parent, the start biome too, made afresh (`WorldGenerator`, "odd tries of the second half").
const FIRST_KEPT: int = WorldGenerator.ATTEMPTS / 2 + 2

var _registry: RegistryScript = null
var _crypt: RunDefinition = null
var _content: RunContent = null
var _shapes: Dictionary = {}


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_crypt = _registry.get_resource(&"runs", &"crypt") as RunDefinition
	_content = _registry.run_content()
	_shapes = _registry.run_shapes(_crypt)


## The crypt's world rules holding `held` biomes.
func _holding(held: int) -> RunDefinition:
	var made: RunDefinition = _crypt.copied()
	made.world.biomes_held = held
	return made


func _world(definition: RunDefinition, seed_value: int) -> WorldMap:
	return WorldGenerator.generate(definition, _content, _shapes, Sim.seeded(seed_value), 1)


func test_the_crypt_s_world_is_its_five_levels() -> void:
	check(_crypt.world != null, "the crypt run has world rules")
	var levels: Array[StringName] = []
	for rules: MapRules in _crypt.biomes:
		levels.append(rules.level_id())
	check_equal(levels, [&"vaults", &"deep_vaults", &"lower_vaults", &"gardens", &"castle"] as Array[StringName], "the Vaults, the Graveyard, the Lost Shore, the Castle Gardens and the Wizard's Castle (the first three levels keep the ids of the Vaults that stood there)")
	var biomes: Array[StringName] = []
	for rules: MapRules in _crypt.biomes:
		biomes.append(rules.biome)
	check_equal(biomes, [&"crypt", &"graveyard", &"shore", &"gardens", &"castle"] as Array[StringName], "five places")
	check_equal(_crypt.world_biomes(), 5, "every world holds all of them, the first run's too")
	check_equal(_crypt.biomes[1].start_kind, _crypt.world.rest_kind, "the Graveyard starts at a rest room")
	check_equal(_crypt.biome_problems(_content, _shapes), PackedStringArray(), "the crypt's world can be made")


func test_two_biome_worlds_keep_their_rules() -> void:
	_sound_worlds(2)


func test_three_biome_worlds_keep_their_rules() -> void:
	_sound_worlds(3)


func test_worlds_of_every_place_keep_their_rules() -> void:
	_sound_worlds(4, WHOLE_SEEDS)


## Every world holding `held` biomes over `seeds` seeds keeps every rule.
func _sound_worlds(held: int, seeds: int = SEEDS) -> void:
	var definition: RunDefinition = _holding(held)
	var styles: Dictionary = {}
	for seed_value in seeds:
		var world: WorldMap = _world(definition, seed_value)
		var problems: PackedStringArray = WorldGenerator.rule_problems(world, definition, _content, _shapes)
		check_equal(problems, PackedStringArray(), "seed %d's %d-biome world keeps its rules" % [seed_value, held])
		if not world.is_made():
			continue
		styles[world.style] = true
		check_equal(world.biomes(), held, "seed %d: %d biomes" % [seed_value, held])
		check_equal(GraphBuilder.unreached(GraphBuilder.depths(world.joined(), 0)), PackedInt32Array(), "seed %d: every biome reached by the main joins" % seed_value)
		var mains: int = 0
		for join in world.joins():
			if world.is_hidden(join):
				continue
			mains += 1
			var far: int = 0 if world.end_biome(join, 0) > world.end_biome(join, 1) else 1
			var far_map: BiomeMap = world.biome_maps[world.end_biome(join, far)]
			check(world.end_room(join, far) == 0 and far_map.room_kinds[0] == &"rest", "seed %d: main join %d's far end is its biome's rest room" % [seed_value, join])
			var walkway: PieceShape = _shapes[world.join_templates[join]]
			check(walkway.walkway and not walkway.seam, "seed %d: main join %d is one of the crypt's bridges" % [seed_value, join])
		check_equal(mains, held - 1, "seed %d: one main join into each later biome" % seed_value)
	check(styles.size() >= 2 or held == 2, "the %d-biome worlds roll more than one style (%s)" % [held, styles.keys()])


## Seeds each style's worlds are made from, for the boss room's joins.
const STYLE_SEEDS: int = 6


## The owner, 2026-12-15 ("The barred doorway should be in the boss room"): in every world style, 2- and
## 3-biome worlds alike, every main join leaves its near biome's boss room (the room of the line
## standing deepest), every hidden join stays between border rooms, and the boss room stays a dead end
## of its own biome (one bridge of its biome's own).
func test_every_main_join_leaves_its_parent_s_boss_room() -> void:
	for held: int in [2, 3]:
		for style in WorldRules.STYLES.size():
			var definition: RunDefinition = _holding(held)
			var weights := PackedFloat32Array()
			weights.resize(WorldRules.STYLES.size())
			weights[style] = 1.0
			definition.world.style_weights = weights
			var made: int = 0
			for seed_value in STYLE_SEEDS:
				var world: WorldMap = _world(definition, seed_value)
				var named: String = "%s %d-biome world of seed %d" % [WorldRules.STYLES[style], held, seed_value]
				if not world.is_made():
					continue
				made += 1
				check_equal(WorldGenerator.rule_problems(world, definition, _content, _shapes), PackedStringArray(), "the %s keeps its rules" % named)
				for join in world.joins():
					var a: int = world.end_biome(join, 0)
					var b: int = world.end_biome(join, 1)
					for end in 2:
						var biome: int = world.end_biome(join, end)
						var map: BiomeMap = world.biome_maps[biome]
						var boss: int = WorldGenerator.boss_room(map, definition.biomes[biome])
						check(boss > 0 and map.room_kinds[boss] == &"boss", "the %s: biome %d has a boss room" % [named, biome])
						var near: bool = biome == mini(a, b)
						if world.is_hidden(join) or not near:
							check(world.end_room(join, end) != boss, "the %s: join %d's end in biome %d is no boss room" % [named, join, biome])
						else:
							check_equal(world.end_room(join, end), boss, "the %s: main join %d leaves biome %d's boss room" % [named, join, biome])
				for biome in world.biomes():
					var map: BiomeMap = world.biome_maps[biome]
					check_equal(map.joins_of(WorldGenerator.boss_room(map, definition.biomes[biome])), 1, "the %s: biome %d's boss room is a dead end of its own biome" % [named, biome])
			check(made * 2 >= STYLE_SEEDS, "most %s %d-biome worlds are made (%d of %d)" % [WorldRules.STYLES[style], held, made, STYLE_SEEDS])


func test_no_room_of_two_biomes_overlaps_and_every_join_is_an_ordinary_bridge() -> void:
	var definition: RunDefinition = _holding(3)
	for seed_value in 6:
		var world: WorldMap = _world(definition, seed_value)
		check(world.is_made(), "seed %d's world is made" % seed_value)
		var rects: Array[Rect2] = []
		var owner: PackedInt32Array = PackedInt32Array()
		for biome in world.biomes():
			var map: BiomeMap = world.biome_maps[biome]
			for room in map.rooms():
				rects.append(map.room_shape(room, _shapes).rect_at(world.room_place(biome, room)))
				owner.append(biome)
		var overlaps: int = 0
		for a in rects.size():
			for b in range(a + 1, rects.size()):
				if owner[a] != owner[b] and rects[a].intersects(rects[b]):
					overlaps += 1
		check_equal(overlaps, 0, "seed %d: no room of one biome overlaps another's" % seed_value)
		for join in world.joins():
			var shape: PieceShape = _shapes[world.join_templates[join]]
			check(shape.walkway and not shape.seam, "seed %d: join %d is a walkway, no seam" % [seed_value, join])
			check(world.end_biome(join, 0) != world.end_biome(join, 1), "seed %d: join %d is between two biomes" % [seed_value, join])
		check_equal(world.problems(_shapes), PackedStringArray(), "seed %d: the world is sound (sockets meet, nothing overlaps)" % seed_value)


func test_the_start_biome_is_the_map_a_run_of_one_biome_made() -> void:
	var one: RunDefinition = _crypt.copied()
	one.biomes = [one.biomes[0]] as Array[MapRules]
	one.world = null
	for seed_value in 12:
		var world: WorldMap = _world(_holding(3), seed_value)
		var alone: BiomeMap = BiomeGenerator.generate(one, _content, _shapes, Sim.seeded(seed_value))
		check(world.start_biome().same_as(alone), "seed %d: the world's start biome is the map of the Vaults alone" % seed_value)


func test_one_biome_s_map_never_shifts_another_s_rolls() -> void:
	var first_tries: int = 0
	var both_first: int = 0
	var first_kept: int = 0
	for seed_value in 4:
		var world: WorldMap = _world(_holding(3), seed_value)
		check(world.is_made(), "seed %d: the world is made" % seed_value)
		# The Lost Shore's rules changed: the biomes before them keep their maps.
		var changed: RunDefinition = _holding(3)
		changed.biomes[2].rooms_min = 21
		changed.biomes[2].rooms_max = 22
		changed.biomes[2].elite_chance = 0.9
		var other: WorldMap = _world(changed, seed_value)
		check(other.is_made(), "seed %d: the changed world is made" % seed_value)
		if not other.is_made() or not world.is_made():
			continue
		# But for a world that took more than FIRST_KEPT tries: the start biome too may then be made afresh.
		if maxi(world.tries, other.tries) <= FIRST_KEPT:
			check(other.biome_maps[0].same_as(world.biome_maps[0]), "seed %d: the Vaults' map is as before" % seed_value)
			first_kept += 1
		# The middle one too, when both worlds found their places at the first try: a later try makes a
		# biome that found no place afresh (`WorldGenerator`), and which one hangs on the biome after it.
		if world.tries == 1 and other.tries == 1:
			check(other.biome_maps[1].same_as(world.biome_maps[1]), "seed %d: the Graveyard's map is as before" % seed_value)
			both_first += 1
		check(not other.biome_maps[2].same_as(world.biome_maps[2]), "seed %d: the Lost Shore's own map changed" % seed_value)
		# The Graveyard's rules changed: the Vaults' map is as before (a later biome never changes an
		# earlier one's; one set beside a changed biome may be made afresh, under keys of its own).
		var deeper: RunDefinition = _holding(3)
		deeper.biomes[1].elite_chance = 0.9
		var deeper_world: WorldMap = _world(deeper, seed_value)
		if maxi(world.tries, deeper_world.tries) <= FIRST_KEPT:
			check(deeper_world.biome_maps[0].same_as(world.biome_maps[0]), "seed %d: the Vaults' map is as before when the Graveyard changes" % seed_value)
		# A world holding fewer biomes makes the ones it holds as before, when the world of three found
		# its places at the first try: a later try makes a biome that found no place afresh
		# (`WorldGenerator`), and which one may differ with a biome more to place (seed 0 since the
		# Rune Hollow's line, meta progression MP5c).
		if world.tries == 1:
			var fewer: WorldMap = _world(_holding(2), seed_value)
			check(fewer.biome_maps[1].same_as(world.biome_maps[1]), "seed %d: the Graveyard's map is the same in a world of two" % seed_value)
			first_tries += 1
	check(first_kept >= 2, "worlds made in few enough tries to compare their first biome (%d)" % first_kept)
	check(both_first > 0, "two worlds of three made at their first try among the seeds, to compare (%d)" % both_first)
	check(first_tries > 0, "a world of three made at its first try among the seeds, to compare (%d)" % first_tries)


func test_the_same_seed_is_the_same_world() -> void:
	var first: WorldMap = _world(_holding(3), 7)
	var again: WorldMap = _world(_holding(3), 7)
	check(first.same_as(again), "the same seed makes the same world")
	check(first.copy().same_as(first), "a copy is the same world")
	check(not _world(_holding(3), 8).same_as(first), "another seed makes another world")


func test_hidden_joins_are_marked_and_join_neighbours_only() -> void:
	var seen: int = 0
	var found: int = 0
	var definition: RunDefinition = _holding(3)
	for seed_value in HIDDEN_SEEDS:
		if found >= HIDDEN_WORLDS:
			break
		var world: WorldMap = _world(definition, seed_value)
		if not world.join_hidden.has(1):
			continue
		found += 1
		check_equal(WorldGenerator.rule_problems(world, definition, _content, _shapes), PackedStringArray(), "seed %d's world with hidden joins keeps its rules" % seed_value)
		var joined: Array[PackedInt32Array] = world.joined()
		var with_hidden: Array[PackedInt32Array] = world.joined_with_hidden()
		for join in world.joins():
			if not world.is_hidden(join):
				continue
			seen += 1
			var a: int = world.end_biome(join, 0)
			var b: int = world.end_biome(join, 1)
			var home: bool = world.style == WorldRules.STYLE_LOOP and mini(a, b) == 0 and maxi(a, b) == world.biomes() - 1
			check(joined[a].has(b) or home, "seed %d: hidden join %d joins neighbours (or the loop's way home)" % [seed_value, join])
			check(with_hidden[a].has(b), "seed %d: hidden join %d is among the joins with the hidden ones" % [seed_value, join])
			check(not world.neighbours(a).has(b) or joined[a].has(b), "seed %d: hidden join %d is no main join (the way reads main joins alone)" % [seed_value, join])
		# The depths by main joins are the world's way; the hidden joins never count on it.
		check(GraphBuilder.unreached(GraphBuilder.depths(joined, 0)).is_empty(), "seed %d: every biome reached without the hidden joins" % seed_value)
	check_equal(found, HIDDEN_WORLDS, "worlds with hidden joins are made over %d seeds" % HIDDEN_SEEDS)
	check(seen >= found, "each such world's hidden joins are marked (%d)" % seen)


func test_most_neighbours_of_two_biome_worlds_have_a_hidden_join() -> void:
	_hidden_share(2)


func test_most_neighbours_of_three_biome_worlds_have_a_hidden_join() -> void:
	_hidden_share(3)


## At least HIDDEN_SHARE of the neighbouring pairs of worlds of `held` biomes have a hidden join, on the
## pinned rooms (tests/support/world_hashes.gd), so a room added to a biome later moves nothing here.
func _hidden_share(held: int) -> void:
	var definition: RunDefinition = WorldHashes.pinned_run(_holding(held))
	var content: RunContent = WorldHashes.pinned_content(_registry.run_content())
	var shapes: Dictionary = WorldHashes.pinned_shapes(_registry.run_shapes(definition))
	var pairs: int = 0
	var with_hidden: int = 0
	for seed_value in int(SHARE_SEEDS[held]):
		var world: WorldMap = WorldGenerator.generate(definition, content, shapes, Sim.seeded(seed_value), 1)
		check(world.is_made(), "seed %d's %d-biome world is made" % [seed_value, held])
		var hidden: Dictionary = {}
		for join in world.joins():
			if world.is_hidden(join):
				hidden[Vector2i(mini(world.end_biome(join, 0), world.end_biome(join, 1)), maxi(world.end_biome(join, 0), world.end_biome(join, 1)))] = true
		var joined: Array[PackedInt32Array] = world.joined()
		for a in world.biomes():
			for b: int in joined[a]:
				if a < b:
					pairs += 1
					with_hidden += 1 if hidden.has(Vector2i(a, b)) else 0
	check(float(with_hidden) >= HIDDEN_SHARE * float(pairs), "%d of %d neighbouring pairs of %d-biome worlds have a hidden join (%d%% at least)" % [with_hidden, pairs, held, roundi(HIDDEN_SHARE * 100.0)])


func test_a_room_kept_for_a_hidden_join_stands_behind_no_gate() -> void:
	# The crypt's map of one biome, gated by its own dice: any room, asked to be kept, is reached past no gate.
	var rules: MapRules = _crypt.biomes[0]
	var shut: int = 0
	for seed_value in 6:
		var map: BiomeMap = _world(_holding(1), seed_value).start_biome()
		for room in range(1, map.rooms()):
			if WorldGenerator.open_rooms(map)[room] == 1:
				continue
			shut += 1
			var kept: BiomeMap = map.copy()
			BiomeGenerator.place_gates(kept, rules, _content, _shapes, MapDice.new(Sim.seeded(seed_value), &"test_gates", 0, 1), null, PackedInt32Array([room]))
			check_equal(int(WorldGenerator.open_rooms(kept)[room]), 1, "seed %d: room %d, kept, is reached past no gate" % [seed_value, room])
	check(shut > 0, "rooms behind a gate among the seeds, to ask for (%d)" % shut)


func test_the_rule_check_names_what_a_world_breaks() -> void:
	var definition: RunDefinition = _holding(3)
	var world: WorldMap = _world(definition, 3)
	check(world.is_made(), "the world is made")
	_breaks(world, definition, func(w: WorldMap) -> void: w.offsets[1] = w.offsets[0], "overlap")
	_breaks(world, definition, func(w: WorldMap) -> void: w.join_hidden.fill(1), "cannot be reached")
	_breaks(world, definition, func(w: WorldMap) -> void:
		var main: int = w.join_hidden.find(0)
		w.join_templates[main] = &"crypt_seam", "ordinary bridge")
	_breaks(world, definition, func(w: WorldMap) -> void:
		var main: int = w.join_hidden.find(0)
		w.join_places[main] += Vector2(32, 0), "meet at one point")
	_breaks(world, definition, func(w: WorldMap) -> void: w.biome_maps[1].room_kinds[0] = &"start", "not the start room ('rest')")
	_breaks(world, definition, func(w: WorldMap) -> void: w.levels[2] = &"vaults", "not 'lower_vaults'")


func _breaks(world: WorldMap, definition: RunDefinition, change: Callable, says: String) -> void:
	var broken: WorldMap = world.copy()
	change.call(broken)
	var problems: PackedStringArray = WorldGenerator.rule_problems(broken, definition, _content, _shapes)
	var named: bool = false
	for line: String in problems:
		named = named or line.contains(says)
	check(named, "the rule check names '%s' (%s)" % [says, problems.slice(0, 3)])


func test_the_validator_names_a_world_that_cannot_be_made() -> void:
	var definition: RunDefinition = _holding(3)
	definition.biomes[1].start_kind = &"start"
	check(", ".join(definition.biome_problems(_content, _shapes)).contains("not the world's rest room"), "a later biome starting elsewhere than a rest room is named")
	definition = _holding(3)
	definition.world.rest_kind = &"no_such_kind"
	check(", ".join(definition.biome_problems(_content, _shapes)).contains("is no room kind"), "a rest kind that is no kind is named")
	definition = _holding(3)
	definition.biomes[2].level = &"deep_vaults"
	check(", ".join(definition.biome_problems(_content, _shapes)).contains("'deep_vaults' twice"), "a level twice is named")
	definition = _holding(3)
	definition.world.hidden_least = 3
	definition.world.hidden_most = 1
	check(", ".join(definition.biome_problems(_content, _shapes)).contains("hidden joins 3 to 1"), "a hidden range the wrong way round is named")
	var made: WorldMap = WorldGenerator.generate(definition, _content, _shapes, Sim.seeded(0))
	check(not made.is_made() and not made.not_made.is_empty(), "a world with problems is not made, and says why")


# --- The graph builder, on a made-up graph -----------------------------------------------------

## A graph of joins: 0-1, 1-2, 2-3, 1-4, 4-3 (a loop), 3-5 (a dead end), 6 alone.
func _graph() -> Array[PackedInt32Array]:
	var joined: Array[PackedInt32Array] = []
	for node in 7:
		joined.append(PackedInt32Array())
	for pair: Vector2i in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(1, 4), Vector2i(4, 3), Vector2i(3, 5)]:
		joined[pair.x].append(pair.y)
		joined[pair.y].append(pair.x)
	return joined


func test_the_graph_builder_works_out_depths_ways_and_reach() -> void:
	var joined: Array[PackedInt32Array] = _graph()
	var depths: PackedInt32Array = GraphBuilder.depths(joined)
	check_equal(depths, PackedInt32Array([0, 1, 2, 3, 2, 4, -1]), "the depths, the fewest joins from node 0")
	check_equal(GraphBuilder.unreached(depths), PackedInt32Array([6]), "node 6 is not reached")
	check_equal(GraphBuilder.not_shallower(depths, 5), PackedInt32Array(), "node 5 stands deepest")
	check_equal(GraphBuilder.not_shallower(depths, 3), PackedInt32Array([5]), "node 5 stands deeper than node 3")
	check_equal(GraphBuilder.way_distances(joined, 5), PackedInt32Array([0, 0, 0, 0, 0, 0, -1]), "both ways round the loop are shortest ways to node 5")
	check_equal(GraphBuilder.way_distances(joined, 2), PackedInt32Array([0, 0, 0, 1, 1, 2, -1]), "nodes off the way to node 2 by their joins to it")
	var blocked := PackedByteArray([0, 0, 1, 0, 0, 0, 0])
	check_equal(GraphBuilder.reached_past(joined, blocked), PackedByteArray([1, 1, 0, 1, 1, 1, 0]), "past node 2, node 3 is reached round the loop")
	var costs := PackedInt32Array([0, 1, 1, 0, 3, 0, 0])
	check_equal(GraphBuilder.cheapest_way(joined, 5, costs), 2, "the cheapest way to node 5 enters nodes 1 and 2")
	var dead := PackedByteArray([0, 0, 0, 0, 0, 1, 0])
	check_equal(GraphBuilder.not_dead_ends(joined, dead), PackedInt32Array(), "node 5 is a dead end")
	dead[3] = 1
	check_equal(GraphBuilder.not_dead_ends(joined, dead), PackedInt32Array([3]), "node 3 is no dead end")
	check(not GraphBuilder.is_tree(joined), "a graph with a loop and a node alone is no tree")
	var tree: Array[PackedInt32Array] = [PackedInt32Array([1, 2]), PackedInt32Array([0]), PackedInt32Array([0])]
	check(GraphBuilder.is_tree(tree), "a star of three is a tree")


func test_a_biome_map_and_a_world_answer_the_same_interface() -> void:
	var world: WorldMap = _world(_holding(3), 1)
	var map: BiomeMap = world.start_biome()
	check_equal(map.nodes(), map.rooms(), "a biome's nodes are its rooms")
	check_equal(GraphBuilder.depths(map.joined()), map.depths, "the graph builder's depths are the map's")
	check_equal(world.nodes(), world.biomes(), "the world's nodes are its biomes")
	check(GraphBuilder.is_tree(world.joined()), "the world's main joins are a tree")


## A world's one map taken apart (a saved run has no more) is the world again: joined up it is the same map,
## each place's own map as it was made but for where it stands.
func test_a_combined_world_comes_apart_again() -> void:
	for seed_value in [1, 2]:
		var world: WorldMap = _world(_holding(3), seed_value)
		var whole: BiomeMap = world.combined()
		var again: WorldMap = WorldMap.apart(whole)
		check(again != null and again.combined().same_as(whole), "seed %d: the same map" % seed_value)
		if again == null:
			continue
		check_equal([again.biomes(), again.pockets(), again.joins()], [world.biomes(), world.pockets(), world.joins()], "its places, pockets and joins")
		for biome in world.biomes():
			var own: BiomeMap = again.biome_maps[biome]
			check_equal(own.depths, world.biome_maps[biome].depths, "each room as deep in its place")
			check_equal(own.room_kinds, world.biome_maps[biome].room_kinds, "and of its kind")
		whole.room_biomes[0] = 1
		check(WorldMap.apart(whole) == null, "rows that are no world's come to none")
	var alone: BiomeMap = _world(_holding(1), 1).start_biome()
	check(WorldMap.apart(alone).combined().same_as(alone), "one place's map is its world")

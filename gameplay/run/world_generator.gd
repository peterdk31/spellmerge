class_name WorldGenerator
extends RefCounted
## Makes a run's world (open-world OW11, docs/milestones/open-world.md, "C. The world"): one pure
## function from a run definition (its `biomes` and `world` rules, `WorldRules`), the content there
## is, the templates' shapes, the run's chance and its players to a `WorldMap`. It reads no node and
## plays nothing, so the same inputs give the same world on every machine. Its steps:
##
## 1. **The biomes' maps:** the first `WorldRules.held` biomes of the definition, each made by its own
##    rules (`BiomeGenerator.made_biome`) under purpose `biome_map`, its rolls keyed by its index, so
##    one biome's map never shifts another's and the start biome's map is the one a run of one biome
##    always made. Every biome past the first keeps its start room's entrance free (its rest room).
## 2. **The style** (under PURPOSE, `world_map`, keyed by the attempt): one of `WorldRules.STYLES` by
##    weight, and from it each biome's parent: `long` the biome before, `hub` the start biome,
##    `branching` any biome before by chance, `loop` as long, the last biome also joined home to the
##    start biome by hidden joins where their edges allow.
## 3. **Side by side** (the owner, 2026-12-09: "a biome could easily just be located next to another
##    in any direction that fits. Like rooms"): each biome in order set beside its parent, wherever a
##    walkway of the parent's biome (`BiomeGenerator.walkway_crossings`, the crypt's bridge templates,
##    up to `WorldRules.longest_join`)
##    spans from a free socket of the parent's boss room (the owner, 2026-12-15: "the barred doorway
##    should be in the boss room"; `boss_room`) to the biome's kept entrance (its start room, the rest
##    room), with every room of it the larger `MapRules.room_gap` clear of every room placed, none over
##    a bridge and no bridge over a room: the **main join**. Every main join out of a biome leaves its
##    boss room (a hub's or a branching world's up to as many as its free sockets). A placement is
##    picked by chance among all that fit, each weighed by how many hidden joins it leaves room for.
## 4. **Grown toward its neighbour** (open-world OW11b, the owner's option (c) of 2026-12-10): a
##    biome placed with fewer hidden joins than it wants is made again from the same start room
##    (`BiomeGenerator.grown_toward`), its rooms drawn toward the free doorways of its parent's border
##    rooms (and the loop's way home) and kept clear of everything placed; the new map is taken where it
##    fits and leaves more hidden joins. The start biome is never grown so: its maps stay as they are.
## 5. **Hidden joins** (the owner, 2026-12-09: many ways between two biomes, hidden): `hidden_least`
##    to `hidden_most` (rolled) more walkways between free sockets of border rooms of the two biomes
##    that a walkway spans clear of every other piece, by chance among those that fit.
## 6. **Pocket worlds** (open-world OW13, `PocketMaker`): the secret rooms' portals and the rift
##    shards' pockets, each made under its own purposes keyed by its source, placed past every biome.
##
## A **border room** is a room that may take a hidden join, or be a main join's far end: no dead end,
## not the boss's, no secret room, reached from its biome's start room past no gate. A main join's
## near end is its near biome's boss room, never a border room. A world where a biome finds no placement is tried again with the next attempt's
## rolls, that biome's map made afresh under keys of its own (every biome before it kept as made, so a
## later biome never changes an earlier one's; from the second half of the tries, every other try its
## parent made afresh instead, the start biome too, for a boss room whose doorways all face in), up to
## ATTEMPTS; then it is not made and says why.
## `rule_problems` checks a made world (the tests read every seed by it).

## What the world's rolls are named by (the biomes' own: `BiomeGenerator.PURPOSE`).
const PURPOSE: StringName = &"world_map"
## How many times a world's placement is tried before it is given up.
const ATTEMPTS: int = 16
## How much a placement leaving room for the hidden joins wanted is favoured, for each.
const HIDDEN_PULL: float = 4.0
## How many maps a biome grown toward its neighbour is made again at most before it is kept as made.
const GROWN_CANDIDATES: int = 3
## How many spots beside the parent's boss room a biome that fits nowhere as made is grown into at most
## (`Layout._grown_spot`) before its attempt fails.
const GROWN_SPOTS: int = 4

## The steps, each rolling under a key of its own.
enum Step { STYLE, PARENTS, PLACE, HIDDEN }


## The world of `definition`, made from `content` and `shapes` by `sim`'s chance for a run of
## `players` players. A world not made (`WorldMap.is_made` false) says why in `WorldMap.not_made`.
static func generate(definition: RunDefinition, content: RunContent, shapes: Dictionary, sim: Sim, players: int = 1) -> WorldMap:
	# What every try at a biome's or a pocket's map reads of its rules, worked out once for this
	# making (`GrowthTables`).
	var tables: Dictionary = {}
	var world: WorldMap = _biomes_joined(definition, content, shapes, sim, players, tables)
	# Its pocket worlds (open-world OW13), each under purposes of its own: out past every biome.
	PocketMaker.add_pockets(world, definition, content, shapes, sim, players, tables)
	return world


## Steps 1 to 5 (the class doc): the biomes' maps, set side by side and joined, their growths' tables
## from the book `tables` (`GrowthTables.of`).
static func _biomes_joined(definition: RunDefinition, content: RunContent, shapes: Dictionary, sim: Sim, players: int, tables: Dictionary) -> WorldMap:
	var world := WorldMap.new()
	if definition == null:
		world.not_made = PackedStringArray(["No run definition."])
		return world
	var problems: PackedStringArray = definition.biome_problems(content, shapes)
	if not problems.is_empty():
		world.not_made = problems
		return world
	var count: int = definition.world_biomes()
	var maps: Array[BiomeMap] = []
	for index in count:
		var map: BiomeMap = BiomeGenerator.made_biome(definition, index, content, shapes, sim, players, index > 0, 0, tables)
		if not map.is_made():
			world.not_made = map.not_made
			return world
		maps.append(map)
	if count == 1:
		world.add_biome(definition.biomes[0].level_id(), maps[0], Vector2.ZERO)
		return world
	var why: String = ""
	var remade := PackedInt32Array()
	remade.resize(count)
	for attempt in ATTEMPTS:
		# Each attempt from the biomes as made (a biome grown toward its neighbour in a failed attempt
		# is not carried into the next).
		var layout := Layout.new(definition, content, shapes, maps.duplicate(), MapDice.new(sim, PURPOSE, attempt, Step.size()))
		layout.sim = sim
		layout.players = players
		layout.remade = remade
		layout.tables = tables
		why = layout.lay()
		if why == "":
			layout.world.tries = attempt + 1
			return layout.world
		# The biome that found no place is made afresh under keys of its own (`BiomeGenerator.dice_attempt`),
		# every biome before it kept as made. From the second half of the tries, every other try its
		# parent is made afresh instead: the parent's boss room may leave no doorway a join can take
		# (all facing in among its own rooms). The start biome too, only then: its map is then no
		# longer the one a run of one biome makes (about one world in a hundred of the crypt's).
		var failed: int = layout.failed
		if attempt >= ATTEMPTS / 2 and attempt % 2 == 1 and layout.failed_parent >= 0:
			failed = layout.failed_parent
		remade[failed] += 1
		var map: BiomeMap = BiomeGenerator.made_biome(definition, failed, content, shapes, sim, players, failed > 0, remade[failed], tables)
		if not map.is_made():
			why = "; ".join(map.not_made)
			break
		maps[failed] = map
	world.not_made = PackedStringArray(["%s: no world after %d tries (the biomes' shapes leave none beside another; the last try: %s)." % [definition.id, ATTEMPTS, why]])
	return world


## What breaks `definition`'s rules in `world` (made of `content`, with `shapes`), one line each; empty
## for a world that keeps them: as many biomes as the world holds, each its level's; every biome's map
## by its own rules (`BiomeGenerator.rule_problems`); the world sound (`WorldMap.problems`); the main
## joins a tree from the start biome (`GraphBuilder`, as a biome's rooms are read), every biome reached
## by them, shaped as the style says; each main join's far end the start room of the deeper biome, a
## rest room (`WorldRules.rest_kind`), and its near end the near biome's boss room (`boss_room`); each
## hidden join between neighbours (or the loop's way home); every join an ordinary bridge of its biome
## (`MapRules.biome_walkways`), every other end of a join a border room; and every room of a biome
## `MapRules.room_gap` clear of every other biome's.
static func rule_problems(world: WorldMap, definition: RunDefinition, content: RunContent, shapes: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if not world.is_made():
		found.append("no world: %s" % "; ".join(world.not_made))
		return found
	var count: int = definition.world_biomes()
	if world.biomes() != count:
		found.append("%d biomes; the world holds %d." % [world.biomes(), count])
		return found
	for biome in count:
		var rules: MapRules = definition.biomes[biome]
		if world.levels[biome] != rules.level_id():
			found.append("biome %d is '%s', not '%s'." % [biome, world.levels[biome], rules.level_id()])
		for line: String in BiomeGenerator.rule_problems(world.biome_maps[biome], rules, content, shapes):
			found.append("biome %d (%s): %s" % [biome, rules.level_id(), line])
	found.append_array(world.problems(shapes))
	if not found.is_empty() or count == 1:
		return found
	var joined: Array[PackedInt32Array] = world.joined()
	var depths: PackedInt32Array = GraphBuilder.depths(joined, 0)
	for biome: int in GraphBuilder.unreached(depths):
		found.append("biome %d cannot be reached from the start biome by main joins." % biome)
	if not GraphBuilder.is_tree(joined):
		found.append("the main joins make no tree from the start biome: one main join into each later biome.")
	for biome in count:
		if world.style == WorldRules.STYLE_LONG or world.style == WorldRules.STYLE_LOOP:
			if joined[biome].size() > 2:
				found.append("biome %d has %d main joins in a %s world: one in, one on." % [biome, joined[biome].size(), world.style])
		elif world.style == WorldRules.STYLE_HUB and biome > 0 and (joined[biome].size() != 1 or joined[biome][0] != 0):
			found.append("biome %d is joined to %s in a hub world: to the start biome alone." % [biome, joined[biome]])
	var rules_of: WorldRules = definition.world
	var pairs: Dictionary = {}
	for join in world.joins():
		var a: int = world.end_biome(join, 0)
		var b: int = world.end_biome(join, 1)
		var pair := Vector2i(mini(a, b), maxi(a, b))
		var near: int = 0 if depths[a] < depths[b] else 1
		var near_rules: MapRules = definition.biomes[world.end_biome(join, near)]
		var walkways: Array[StringName] = []
		for walkway: RoomBase in near_rules.walkways_up_to(content, shapes, rules_of.longest_join):
			walkways.append(walkway.id)
		if not walkways.has(world.join_templates[join]):
			found.append("join %d is a '%s', no bridge of %s (MapRules.walkways_up_to): every join an ordinary bridge." % [join, world.join_templates[join], near_rules.level_id()])
		for end in 2:
			var biome: int = world.end_biome(join, end)
			var room: int = world.end_room(join, end)
			if end == near and not world.is_hidden(join):
				var boss: int = boss_room(world.biome_maps[biome], definition.biomes[biome])
				if room != boss:
					found.append("main join %d leaves room %d of biome %d, a '%s', not its boss room %d: every main join leaves its near biome's boss room." % [join, room, biome, world.biome_maps[biome].room_kinds[room], boss])
				continue
			if not border_room(world.biome_maps[biome], room, definition.biomes[biome], content) or open_rooms(world.biome_maps[biome])[room] == 0:
				found.append("join %d meets room %d of biome %d, a '%s', which is no border room (a dead end, the boss's, a secret room or behind a gate)." % [join, room, biome, world.biome_maps[biome].room_kinds[room]])
		if world.is_hidden(join):
			var loop_home: bool = world.style == WorldRules.STYLE_LOOP and pair == Vector2i(0, count - 1)
			if not joined[a].has(b) and not loop_home:
				found.append("hidden join %d joins biomes %d and %d, which are not neighbours." % [join, a, b])
			continue
		if pairs.has(pair):
			found.append("biomes %d and %d have two main joins (%d and %d)." % [pair.x, pair.y, pairs[pair], join])
		pairs[pair] = join
		var far: int = 1 - near
		var far_biome: int = world.end_biome(join, far)
		if depths[far_biome] != depths[world.end_biome(join, near)] + 1:
			found.append("main join %d's far biome %d is not one join deeper than its near one." % [join, far_biome])
		var far_room: int = world.end_room(join, far)
		var far_kind: StringName = world.biome_maps[far_biome].room_kinds[far_room]
		if far_room != 0 or far_kind != rules_of.rest_kind:
			found.append("main join %d's far end is room %d of biome %d, a '%s': it meets the biome's start room, its rest room ('%s')." % [join, far_room, far_biome, far_kind, rules_of.rest_kind])
	found.append_array(_gap_problems(world, definition, shapes))
	return found


## Every room of `world`'s biomes kept `MapRules.room_gap` (the larger of the two biomes') clear of
## every other biome's rooms, one line for each pair that is not.
static func _gap_problems(world: WorldMap, definition: RunDefinition, shapes: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	var rects: Array = []
	for biome in world.biomes():
		var of_biome: Array[Rect2] = []
		var map: BiomeMap = world.biome_maps[biome]
		for room in map.rooms():
			of_biome.append(map.room_shape(room, shapes).rect_at(world.room_place(biome, room)))
		rects.append(of_biome)
	for a in world.biomes():
		for b in range(a + 1, world.biomes()):
			var gap: float = maxf(definition.biomes[a].room_gap, definition.biomes[b].room_gap)
			for ra: Rect2 in rects[a]:
				for rb: Rect2 in rects[b]:
					if ra.grow(gap * 0.5).intersects(rb.grow(gap * 0.5)):
						found.append("a room of biome %d and one of biome %d are less than %d px apart." % [a, b, int(gap)])
	return found


## The rooms of `map` reached from its start room past no gate, 1 each: only such a room is a border
## room (`border_room`), so a join never leads out of a pocket a gate shuts.
static func open_rooms(map: BiomeMap) -> PackedByteArray:
	var gated := PackedByteArray()
	gated.resize(map.rooms())
	for room in map.rooms():
		gated[room] = 1 if map.gate_of(room) != &"" else 0
	return GraphBuilder.reached_past(map.joined(), gated)


## The boss's room of `map` (made by `rules`): the room of the line standing deepest
## (`KindRule.stands_deepest`), the one every main join into a next biome leaves (the owner,
## 2026-12-15); -1 for a map with none.
static func boss_room(map: BiomeMap, rules: MapRules) -> int:
	for room in range(1, map.rooms()):
		var line: KindRule = rules.line_of(map.room_kinds[room])
		if line != null and line.stands_deepest():
			return room
	return -1


## True when room `room` of `map` (made by `rules`) may take a hidden join to another biome, or be a
## main join's far end: not a dead end's
## line, not the boss's, with no door of its own (entered by no secret, no gather door), behind no gate (reaching it past no gate is
## `open_rooms`').
static func border_room(map: BiomeMap, room: int, rules: MapRules, content: RunContent) -> bool:
	if map.gate_of(room) != &"":
		return false
	var kind: StringName = map.room_kinds[room]
	var of_kind: RoomKind = content.kind(kind)
	# No room with a door of its own (a secret room, a gather door, the boss's gate): its door shuts
	# the same mouths a sealed join does (open-world OW11b, `WorldJoins`), so the two never share one.
	if of_kind != null and of_kind.door != RoomKind.DOOR_NONE and of_kind.door != RoomKind.DOOR_PORTAL_HOME:
		return false
	var line: KindRule = rules.line_of(kind) if room > 0 else null
	return line == null or not (line.dead_end or line.stands_deepest())


## One attempt's world as its biomes are set side by side: a generator's scratch, never state.
class Layout:
	extends RefCounted
	const DERIVED: Array[StringName] = [&"definition", &"content", &"shapes", &"maps", &"dice", &"world", &"crossings", &"room_rects", &"bridge_rects", &"free_sockets", &"boss_sockets", &"gap", &"placed_rooms", &"placed_owners", &"placed_bridges", &"taken", &"failed", &"failed_parent", &"sim", &"players", &"remade", &"tables"]

	var definition: RunDefinition = null
	var content: RunContent = null
	var shapes: Dictionary = {}
	var maps: Array[BiomeMap] = []
	var dice: MapDice = null
	var world: WorldMap = null
	## Each biome's walkway crossings by facing (`BiomeGenerator.walkway_crossings`).
	var crossings: Array = []
	## Each biome's rooms' and bridges' rectangles in its own map's pixels.
	var room_rects: Array = []
	var bridge_rects: Array = []
	## Each biome's free sockets of its border rooms: [room, socket, place in its map, facing] each.
	var free_sockets: Array = []
	## Each biome's free sockets of its boss room (`WorldGenerator.boss_room`), as `free_sockets`: where
	## its main joins into later biomes leave.
	var boss_sockets: Array = []
	## The gap every two rooms of two biomes keep (the largest `MapRules.room_gap`).
	var gap: float = 0.0
	## What stands in the world so far: rooms (and whose: Vector2i(biome, room)), bridges and joins.
	var placed_rooms: Array[Rect2] = []
	var placed_owners: Array[Vector2i] = []
	var placed_bridges: Array[Rect2] = []
	## The sockets joins take, Vector3i(biome, room, socket).
	var taken: Dictionary = {}
	## The biome that found no placement (`lay` not ""; -1: none).
	var failed: int = -1
	## The parent of the biome that found no placement (-1: none).
	var failed_parent: int = -1
	## What a biome grown toward its neighbour is made again by (`_grown`): the run's chance, its
	## players and how many times each biome was made afresh (null chance: never grown).
	var sim: Sim = null
	var players: int = 1
	var remade: PackedInt32Array = PackedInt32Array()
	## The book of `GrowthTables` the world's making shares.
	var tables: Dictionary = {}

	func _init(of_definition: RunDefinition, of_content: RunContent, of_shapes: Dictionary, of_maps: Array[BiomeMap], of_dice: MapDice) -> void:
		definition = of_definition
		content = of_content
		shapes = of_shapes
		maps = of_maps
		dice = of_dice
		world = WorldMap.new()
		for biome in maps.size():
			var rules: MapRules = definition.biomes[biome]
			gap = maxf(gap, rules.room_gap)
			crossings.append(BiomeGenerator.walkway_crossings(rules.walkways_up_to(content, shapes, definition.world.longest_join), shapes))
			room_rects.append([] as Array[Rect2])
			bridge_rects.append([] as Array[Rect2])
			free_sockets.append([])
			boss_sockets.append([])
			_read(biome)

	## Biome `biome`'s map read (as made, or grown again): its rooms' and bridges' rectangles in its
	## own map's pixels, its border rooms' free sockets and its boss room's.
	func _read(biome: int) -> void:
		var rules: MapRules = definition.biomes[biome]
		var map: BiomeMap = maps[biome]
		var rooms_of: Array[Rect2] = []
		var shapes_of: Array[PieceShape] = []
		for room in map.rooms():
			var shape: PieceShape = map.room_shape(room, shapes)
			shapes_of.append(shape)
			rooms_of.append(shape.rect_at(map.room_places[room]))
		room_rects[biome] = rooms_of
		var bridges_of: Array[Rect2] = []
		var joined: Dictionary = {}
		for bridge in map.bridges():
			bridges_of.append(map.bridge_shape(bridge, shapes).rect_at(map.bridge_places[bridge]))
			for end in 2:
				joined[Vector2i(map.end_room(bridge, end), map.end_socket(bridge, end))] = true
		bridge_rects[biome] = bridges_of
		var free: Array = []
		var open: PackedByteArray = WorldGenerator.open_rooms(map)
		var boss: int = WorldGenerator.boss_room(map, rules)
		var of_boss: Array = []
		for room in map.rooms():
			var is_boss: bool = room == boss
			if not is_boss and (open[room] == 0 or not WorldGenerator.border_room(map, room, rules, content)):
				continue
			for socket in shapes_of[room].sockets():
				if not joined.has(Vector2i(room, socket)):
					var row: Array = [room, socket, map.room_places[room] + shapes_of[room].socket_at[socket], shapes_of[room].socket_facing[socket]]
					if is_boss:
						of_boss.append(row)
					else:
						free.append(row)
		free_sockets[biome] = free
		boss_sockets[biome] = of_boss

	## Sets every biome in place and joins them: "" when the world is made, else why not.
	func lay() -> String:
		var rules: WorldRules = definition.world
		var count: int = maps.size()
		var style: StringName = WorldRules.style_at(dice.pick(Step.STYLE, rules.style_weights))
		world.style = style
		var parents := PackedInt32Array([-1])
		for biome in range(1, count):
			match style:
				WorldRules.STYLE_HUB:
					parents.append(0)
				WorldRules.STYLE_BRANCHING:
					parents.append(dice.below(Step.PARENTS, biome))
				_:
					parents.append(biome - 1)
		world.add_biome(definition.biomes[0].level_id(), maps[0], Vector2.ZERO)
		_stand(0, Vector2.ZERO)
		for biome in range(1, count):
			# The loop's last biome is joined home to the start biome too, by hidden joins alone, where
			# their edges allow.
			var home: int = 0 if style == WorldRules.STYLE_LOOP and biome == count - 1 and parents[biome] != 0 else -1
			var why: String = _place(biome, parents[biome], home, rules)
			if why != "":
				failed = biome
				failed_parent = parents[biome]
				return "biome %d (%s): %s" % [biome, definition.biomes[biome].level_id(), why]
		return ""

	## Biome `biome` set beside biome `parent` (step 3), its main join and its hidden joins to it, and
	## with `home` (0 or more) its hidden joins to that biome too. "" when placed, else why not.
	func _place(biome: int, parent: int, home: int, rules: WorldRules) -> String:
		var wanted: int = rules.hidden_least + dice.below(Step.HIDDEN, rules.hidden_most - rules.hidden_least + 1)
		var found: Array = []  # [the parent's boss room's free socket, crossing, the biome's entrance socket, its offset, the join's place]
		var weights := PackedFloat32Array()
		var parent_at: Vector2 = world.offsets[parent]
		for near: Array in boss_sockets[parent]:
			if taken.has(Vector3i(parent, near[0], near[1])):
				continue
			var at: Vector2 = parent_at + (near[2] as Vector2)
			for crossing: BiomeGenerator.Crossing in crossings[parent][near[3]]:
				var far: Vector2 = at + crossing.span
				var facing: int = RoomSocket.opposite(crossing.far_facing)
				for entrance: Array in free_sockets[biome]:
					if entrance[0] != 0 or entrance[3] != facing:
						continue
					var offset: Vector2 = far - (entrance[2] as Vector2)
					var join_rect := Rect2(at - crossing.from_at, crossing.size)
					if not _fits(biome, offset, join_rect, Vector2i(parent, near[0])):
						continue
					var main_ends: Array[Vector3i] = [Vector3i(parent, near[0], near[1]), Vector3i(biome, entrance[0], entrance[1])]
					var hidden: int = mini(_hidden_joins(biome, offset, parent, main_ends, join_rect).size(), wanted)
					if home >= 0:
						hidden += mini(_hidden_joins(biome, offset, home, main_ends, join_rect).size(), wanted)
					found.append([near, crossing, entrance, offset, at - crossing.from_at])
					weights.append(1.0 + HIDDEN_PULL * float(hidden))
		if found.is_empty():
			# Nowhere as made (the boss room stands deepest, often among its own biome's rooms): the
			# biome grown into a spot where the join and its rest room fit, clear of everything placed.
			var spot: Array = _grown_spot(biome, parent, home)
			if spot.is_empty():
				return "no placement beside biome %d: no walkway spans from its boss room's free sockets to the start room's kept socket clear of every room." % parent
			var main_ends: Array[Vector3i] = [Vector3i(parent, (spot[0] as Array)[0], (spot[0] as Array)[1]), Vector3i(biome, (spot[2] as Array)[0], (spot[2] as Array)[1])]
			var join_rect := Rect2(spot[4], (spot[1] as BiomeGenerator.Crossing).size)
			var hidden: int = mini(_hidden_joins(biome, spot[3], parent, main_ends, join_rect).size(), wanted)
			if home >= 0:
				hidden += mini(_hidden_joins(biome, spot[3], home, main_ends, join_rect).size(), wanted)
			found.append(spot)
			weights.append(1.0 + HIDDEN_PULL * float(hidden))
		var pick_at: int = dice.pick(Step.PLACE, weights)
		var pick: Array = found[pick_at]
		var near_socket: Array = pick[0]
		var crossing: BiomeGenerator.Crossing = pick[1]
		var entrance_socket: Array = pick[2]
		var offset: Vector2 = pick[3]
		if (weights[pick_at] - 1.0) / HIDDEN_PULL < float(rules.hidden_least):
			offset = _grown(biome, parent, home, offset, Rect2(pick[4], crossing.size), near_socket, entrance_socket, wanted, maxi(roundi((weights[pick_at] - 1.0) / HIDDEN_PULL), 0))
		world.add_biome(definition.biomes[biome].level_id(), maps[biome], offset)
		_stand(biome, offset)
		_add_join(crossing, dice.below(Step.PLACE, crossing.mirrors.size()), pick[4], Vector3i(parent, near_socket[0], near_socket[1]), Vector3i(biome, entrance_socket[0], entrance_socket[1]), false)
		_add_hidden(biome, parent, wanted)
		if home >= 0:
			_add_hidden(biome, home, wanted)
		return ""

	## Biome `biome`, set at `offset` with its main join at `join_rect` from the parent's socket
	## `near_socket` to its own `entrance` (step 4), made again toward the free doorways of `parent`'s
	## border rooms (and `home`'s, the loop's way home) by `BiomeGenerator.grown_toward`, kept clear of
	## everything placed and of the main join: taken (`maps`, read again) when it still fits beside the
	## parent there and leaves more hidden joins than the `had` the map as made leaves (up to `wanted`;
	## `had` -1: any map that fits, toward no doorway when none is free). Its offset now (the one given
	## when it is kept as made).
	func _grown(biome: int, parent: int, home: int, offset: Vector2, join_rect: Rect2, near_socket: Array, entrance: Array, wanted: int, had: int) -> Vector2:
		if sim == null:
			return offset
		var start: BiomeMap = maps[biome]
		# The growth's frame: its start room at the origin.
		var origin: Vector2 = offset + start.room_places[0]
		var targets: Dictionary = {}
		for other: int in [parent, home]:
			if other < 0:
				continue
			for socket: Array in free_sockets[other]:
				if taken.has(Vector3i(other, socket[0], socket[1])) or (other == parent and socket[0] == near_socket[0] and socket[1] == near_socket[1]):
					continue
				if not _open_out(other, socket):
					continue
				var at: Vector2 = world.offsets[other] + (socket[2] as Vector2) - origin
				targets[Vector3i(roundi(at.x), roundi(at.y), socket[3])] = true
		if targets.is_empty() and had >= 0:
			return offset
		var avoid_rooms: Array[Rect2] = []
		var avoid_pieces: Array[Rect2] = []
		for rect: Rect2 in placed_rooms:
			var moved := Rect2(rect.position - origin, rect.size)
			avoid_rooms.append(moved.grow(gap))
			avoid_pieces.append(moved)
		for rect: Rect2 in placed_bridges:
			avoid_pieces.append(Rect2(rect.position - origin, rect.size))
		avoid_pieces.append(Rect2(join_rect.position - origin, join_rect.size))
		var made_try := PackedInt32Array([0])
		for candidate in GROWN_CANDIDATES:
			var grown: BiomeMap = BiomeGenerator.grown_toward(definition, biome, content, shapes, sim, players, remade[biome] if biome < remade.size() else 0, start, entrance[1], targets, avoid_rooms, avoid_pieces, made_try[0] + (1 if candidate > 0 else 0), made_try, tables)
			if grown == null:
				break
			var grown_offset: Vector2 = origin - grown.room_places[0]
			maps[biome] = grown
			_read(biome)
			var main_ends: Array[Vector3i] = [Vector3i(parent, near_socket[0], near_socket[1]), Vector3i(biome, 0, entrance[1])]
			if not _fits(biome, grown_offset, join_rect, Vector2i(parent, near_socket[0])):
				continue
			var hidden: int = mini(_hidden_joins(biome, grown_offset, parent, main_ends, join_rect).size(), wanted)
			if home >= 0:
				hidden += mini(_hidden_joins(biome, grown_offset, home, main_ends, join_rect).size(), wanted)
			if hidden > had:
				return grown_offset
		maps[biome] = start
		_read(biome)
		return offset

	## A spot for biome `biome` beside `parent` when none fits as made (step 3): a walkway from a free
	## socket of the parent's boss room to its rest room's socket where the join and the rest room stand
	## clear of everything placed, the biome grown there (`_grown`, any map that fits) in up to
	## GROWN_SPOTS such spots tried by chance. The spot as `_place` finds one (its offset the grown
	## map's; `maps` and the biome's rows read again), or empty when none took.
	func _grown_spot(biome: int, parent: int, home: int) -> Array:
		if sim == null:
			return []
		var spots: Array = []
		var parent_at: Vector2 = world.offsets[parent]
		var start: Rect2 = (room_rects[biome] as Array[Rect2])[0]
		for near: Array in boss_sockets[parent]:
			if taken.has(Vector3i(parent, near[0], near[1])):
				continue
			var at: Vector2 = parent_at + (near[2] as Vector2)
			for crossing: BiomeGenerator.Crossing in crossings[parent][near[3]]:
				var far: Vector2 = at + crossing.span
				var facing: int = RoomSocket.opposite(crossing.far_facing)
				for entrance: Array in free_sockets[biome]:
					if entrance[0] != 0 or entrance[3] != facing:
						continue
					var offset: Vector2 = far - (entrance[2] as Vector2)
					var join_rect := Rect2(at - crossing.from_at, crossing.size)
					if _start_clear(Rect2(start.position + offset, start.size), join_rect, Vector2i(parent, near[0])):
						spots.append([near, crossing, entrance, offset, at - crossing.from_at])
		var made: BiomeMap = maps[biome]
		for k in mini(GROWN_SPOTS, spots.size()):
			var spot: Array = spots.pop_at(dice.below(Step.PLACE, spots.size()))
			var crossing: BiomeGenerator.Crossing = spot[1]
			var offset: Vector2 = _grown(biome, parent, home, spot[3], Rect2(spot[4], crossing.size), spot[0], spot[2], 0, -1)
			if maps[biome] != made:
				spot[3] = offset
				return spot
		return []

	## True when a rest room at `rect` stands `gap` clear of every room placed and over no bridge, and a
	## main join at `join_rect` over no room but `near` (the parent's boss room) and no bridge.
	func _start_clear(rect: Rect2, join_rect: Rect2, near: Vector2i) -> bool:
		var grown: Rect2 = rect.grow(gap)
		for at in placed_rooms.size():
			if grown.intersects(placed_rooms[at]) or (placed_owners[at] != near and join_rect.intersects(placed_rooms[at])):
				return false
		for bridge: Rect2 in placed_bridges:
			if rect.intersects(bridge) or join_rect.intersects(bridge):
				return false
		return true

	## True when free socket `socket` of biome `other`'s border room opens out onto the dark: some
	## walkway of the biome spans from it clear of every room and bridge placed, its far end in no room
	## (a doorway a later biome's room could meet; one facing into its own biome never can).
	func _open_out(other: int, socket: Array) -> bool:
		var at: Vector2 = world.offsets[other] + (socket[2] as Vector2)
		for crossing: BiomeGenerator.Crossing in crossings[other][socket[3]]:
			var rect := Rect2(at - crossing.from_at, crossing.size)
			var far: Vector2 = at + crossing.span
			var clear: bool = true
			for at_room in placed_rooms.size():
				var room: Rect2 = placed_rooms[at_room]
				if room.has_point(far) or (placed_owners[at_room] != Vector2i(other, socket[0]) and rect.intersects(room)):
					clear = false
					break
			if not clear:
				continue
			for bridge: Rect2 in placed_bridges:
				if rect.intersects(bridge):
					clear = false
					break
			if clear:
				return true
		return false

	## True when biome `biome` set at `offset` stands clear of everything placed (its rooms `gap`
	## clear of every room, none over a bridge, none of its bridges over a room or a bridge) and its
	## main join at `join_rect` lies over no room but `near` (the parent's border room) and its start
	## room, and over no bridge.
	func _fits(biome: int, offset: Vector2, join_rect: Rect2, near: Vector2i) -> bool:
		var rooms_of: Array[Rect2] = room_rects[biome]
		var bridges_of: Array[Rect2] = bridge_rects[biome]
		for room in rooms_of.size():
			var rect: Rect2 = Rect2(rooms_of[room].position + offset, rooms_of[room].size)
			var grown: Rect2 = rect.grow(gap)
			for other: Rect2 in placed_rooms:
				if grown.intersects(other):
					return false
			for bridge: Rect2 in placed_bridges:
				if rect.intersects(bridge):
					return false
			if room != 0 and rect.intersects(join_rect):
				return false
		for bridge: Rect2 in bridges_of:
			var rect: Rect2 = Rect2(bridge.position + offset, bridge.size)
			if rect.intersects(join_rect):
				return false
			for other: Rect2 in placed_rooms:
				if rect.intersects(other):
					return false
			for other: Rect2 in placed_bridges:
				if rect.intersects(other):
					return false
		for at in placed_rooms.size():
			if placed_owners[at] != near and join_rect.intersects(placed_rooms[at]):
				return false
		for other: Rect2 in placed_bridges:
			if join_rect.intersects(other):
				return false
		return true

	## Every hidden join that would fit between biome `biome` (set at `offset`) and biome `other`
	## (placed): a walkway of `other`'s spanning from a free socket of one of its border rooms to a
	## free socket of one of the biome's, neither of `skip` (Vector3i(biome, room, socket)) nor taken, the walkway
	## over no room but its two and over no bridge (nor `pending`, the main join not yet laid):
	## [crossing, its place, other's socket row, the biome's socket row] each.
	func _hidden_joins(biome: int, offset: Vector2, other: int, skip: Array[Vector3i], pending: Rect2) -> Array:
		var out: Array = []
		var by_place: Dictionary = {}
		for socket: Array in free_sockets[biome]:
			var key := Vector3i(biome, socket[0], socket[1])
			if skip.has(key) or taken.has(key):
				continue
			var at: Vector2 = offset + (socket[2] as Vector2)
			by_place[Vector3i(roundi(at.x), roundi(at.y), socket[3])] = socket
		if by_place.is_empty():
			return out
		var other_at: Vector2 = world.offsets[other]
		for near: Array in free_sockets[other]:
			var near_key := Vector3i(other, near[0], near[1])
			if skip.has(near_key) or taken.has(near_key):
				continue
			var at: Vector2 = other_at + (near[2] as Vector2)
			for crossing: BiomeGenerator.Crossing in crossings[other][near[3]]:
				var far: Vector2 = at + crossing.span
				var key := Vector3i(roundi(far.x), roundi(far.y), RoomSocket.opposite(crossing.far_facing))
				if not by_place.has(key):
					continue
				var place: Vector2 = at - crossing.from_at
				var rect := Rect2(place, crossing.size)
				var socket: Array = by_place[key]
				if rect.intersects(pending) or not _join_clear(rect, Vector2i(other, near[0]), Vector2i(biome, socket[0]), biome, offset):
					continue
				out.append([crossing, place, near, socket])
		return out

	## True when a join at `rect` lies over no bridge or join placed and no room but `a` and `b`
	## (biome, room), biome `biome` read at `offset` whether it stands yet or not.
	func _join_clear(rect: Rect2, a: Vector2i, b: Vector2i, biome: int, offset: Vector2) -> bool:
		for other: Rect2 in placed_bridges:
			if rect.intersects(other):
				return false
		for at in placed_rooms.size():
			if placed_owners[at] != a and placed_owners[at] != b and placed_owners[at].x != biome and rect.intersects(placed_rooms[at]):
				return false
		var rooms_of: Array[Rect2] = room_rects[biome]
		for room in rooms_of.size():
			var owner := Vector2i(biome, room)
			if owner != a and owner != b and rect.intersects(Rect2(rooms_of[room].position + offset, rooms_of[room].size)):
				return false
		for bridge: Rect2 in bridge_rects[biome]:
			if rect.intersects(Rect2(bridge.position + offset, bridge.size)):
				return false
		return true

	## Up to `wanted` hidden joins between biome `biome` and biome `other` (both standing), by chance
	## among those that fit, one at a time (each takes its sockets and its place).
	func _add_hidden(biome: int, other: int, wanted: int) -> void:
		for k in wanted:
			var fits: Array = _hidden_joins(biome, world.offsets[biome], other, [] as Array[Vector3i], Rect2())
			if fits.is_empty():
				return
			var pick: Array = fits[dice.below(Step.HIDDEN, fits.size())]
			var crossing: BiomeGenerator.Crossing = pick[0]
			var near: Array = pick[2]
			var socket: Array = pick[3]
			_add_join(crossing, dice.below(Step.HIDDEN, crossing.mirrors.size()), pick[1], Vector3i(other, near[0], near[1]), Vector3i(biome, socket[0], socket[1]), true)

	## Biome `biome`'s rooms and bridges standing at `offset`.
	func _stand(biome: int, offset: Vector2) -> void:
		var rooms_of: Array[Rect2] = room_rects[biome]
		for room in rooms_of.size():
			placed_rooms.append(Rect2(rooms_of[room].position + offset, rooms_of[room].size))
			placed_owners.append(Vector2i(biome, room))
		for bridge: Rect2 in bridge_rects[biome]:
			placed_bridges.append(Rect2(bridge.position + offset, bridge.size))

	## A join of `crossing` (its `way`th mirroring) at `place`, from socket `from` (biome, room, socket:
	## the crossing's near end) to socket `to`; hidden when `hidden`.
	func _add_join(crossing: BiomeGenerator.Crossing, way: int, place: Vector2, from: Vector3i, to: Vector3i, hidden: bool) -> void:
		var a: Vector3i = from if crossing.ends[way] == 0 else to
		var b: Vector3i = to if crossing.ends[way] == 0 else from
		world.add_join(crossing.template, place, crossing.mirrors[way], a.x, a.y, a.z, b.x, b.y, b.z, hidden)
		placed_bridges.append(Rect2(place, crossing.size))
		taken[from] = true
		taken[to] = true

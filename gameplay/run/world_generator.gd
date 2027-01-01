class_name WorldGenerator
extends RefCounted
## Makes a run's world (open-world OW11, docs/milestones/open-world.md, "C. The world"): one pure
## function from a run definition (its `biomes` and `world` rules, `WorldRules`), the content there
## is, the templates' shapes, the run's chance and its players to a `WorldMap`. It reads no node and
## plays nothing, so the same inputs give the same world on every machine. Its steps:
##
## 1. **The biomes' maps:** the first `WorldRules.held` biomes of the definition, each made by its own
##    rules (`BiomeGenerator`) under purpose `biome_map`, its rolls keyed by its index, so one biome's
##    map never shifts another's rolls. The start biome's is made first, the one a run of one biome
##    always made; each later one as it is set beside its parent (step 4). Every biome past the first
##    keeps its start room's entrance free (its rest room).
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
##    boss room (a hub's or a branching world's up to as many as its free sockets).
## 4. **Grown toward its neighbour** (open-world OW11b, the owner's option (c) of 2026-12-10): the
##    placements its rest room fits at are tried by chance, up to GROWN_PLACES, and from each the biome
##    is grown (`BiomeGenerator.grown_toward`) clear of everything placed, its rooms off the way drawn
##    toward the free doorways of its parent's border rooms (and the loop's way home): a socket that
##    lands a walkway from one (`JoinSpots`) is kept free for a hidden join. The first map that leaves
##    one is taken. Where none does, or it has no tries left (GROWN_TRIES), the biome is
##    made without a thought for its neighbours and set where it fits, by chance, each placement weighed
##    by the hidden joins it happens to leave; and where it fits nowhere so, grown to fit alone. The
##    start biome is never grown: its maps stay as they are. Where the last place fits nowhere beside the
##    biome before it, that biome alone is made and set again (LAST_TRIES), the others kept.
## 5. **Hidden joins** (the owner, 2026-12-09: many ways between two biomes, hidden): `hidden_least`
##    to `hidden_most` (rolled) more walkways between free sockets of border rooms of the two biomes
##    that a walkway spans clear of every other piece, by chance among those that fit.
## 6. **Pocket worlds** (open-world OW13, `PocketMaker`): the secret rooms' portals and the rift
##    shards' pockets, each made under its own purposes keyed by its source, placed past every biome.
##
## A **border room** is a room that may take a hidden join, or be a main join's far end: no dead end,
## not the boss's, no secret room, reached from its biome's start room past no gate. A main join's near
## end is its near biome's boss room, never a border room. A world where a biome finds no placement is
## tried again with the next attempt's rolls, that biome's map made afresh under keys of its own (the
## biomes before it keep their rolls; on the odd tries from PARENT_AFRESH_FROM on its parent made afresh instead,
## the start biome too, for a boss room whose doorways all face in), up to ATTEMPTS; then it is not
## made and says why.
## `rule_problems` checks a made world (the tests read every seed by it).

## What the world's rolls are named by (the biomes' own: `BiomeGenerator.PURPOSE`).
const PURPOSE: StringName = &"world_map"
## How many times a world's placement is tried before it is given up. About half of the start biomes made afresh
## take their neighbours, and each has two tries; at 16 tries one run of the crypt in about 165 had its start
## biome alone (measured 2027-01-01). A try costs about a tenth of a second.
const ATTEMPTS: int = 64
## The attempt from which on a biome's parent is made afresh too, at every other one. Worlds that are made by
## then keep the start biome a run of one biome has.
const PARENT_AFRESH_FROM: int = 8
## How much a placement leaving room for the hidden joins wanted is favoured, for each.
const HIDDEN_PULL: float = 4.0
## How many maps a biome grown at one placement makes at most that do not fit there after all.
const GROWN_CANDIDATES: int = 3
## How many placements beside its parent a biome is grown at, at most, for a hidden join, and how many
## tries at a map it has at each: a doorway in reach from one placement is not from the next, so many
## placements a few tries each find one sooner than many tries at one.
const GROWN_PLACES: int = 12
const GROWN_PLACE_TRIES: int = 12
## How many such tries each biome past the first has, over every attempt at the world: what keeps the
## run's start short. A biome with none left is made without a thought for its
## neighbours. Counted in tries, never in time, so every machine makes the same world.
const GROWN_TRIES: int = 96
## How many placements a biome that fits nowhere as made is grown at, at most, before its attempt fails.
const GROWN_SPOTS: int = 4
## How many times the biome before the last place (`WorldRules.last_level`) is made and set again, with
## everything before it kept, where the last place fits nowhere beside it, before the attempt fails: the
## whole world laid afresh for that costs its longest part once more.
const LAST_TRIES: int = 8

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
	# The start biome's map; each later one is made as it is set beside its parent (`Layout._place`).
	var start: BiomeMap = BiomeGenerator.made_biome(definition, 0, content, shapes, sim, players, false, 0, tables)
	if not start.is_made():
		world.not_made = start.not_made
		return world
	if count == 1:
		world.add_biome(definition.biomes[0].level_id(), start, Vector2.ZERO)
		return world
	var why: String = ""
	var remade := PackedInt32Array()
	remade.resize(count)
	var tries_left: Array[int] = []
	tries_left.resize(count)
	tries_left.fill(GROWN_TRIES)
	var as_made: Dictionary = {}
	var tried: int = 0
	for attempt in ATTEMPTS:
		if sim.is_given_up():
			# Nobody waits for it (`WorldAhead`).
			break
		tried = attempt + 1
		# Each attempt from the start biome alone (a biome set in place in a failed attempt is not
		# carried into the next).
		var layout := Layout.new(definition, content, shapes, start, MapDice.new(sim, PURPOSE, attempt, Step.size()))
		layout.sim = sim
		layout.players = players
		layout.remade = remade
		layout.tries_left = tries_left
		layout.tables = tables
		layout.as_made = as_made
		why = layout.lay()
		if why == "":
			layout.world.tries = tried
			return layout.world
		# The biome that found no place is made afresh under keys of its own (`BiomeGenerator.dice_attempt`),
		# every biome before it keeping its rolls (a later one grown anew at its new place). On the odd tries from PARENT_AFRESH_FROM on, its
		# parent is made afresh instead: the parent's boss room may leave no doorway a join can take
		# (all facing in among its own rooms). The start biome too, only then: its map is then no
		# longer the one a run of one biome makes (about one world in a hundred of the crypt's).
		var failed: int = layout.failed
		if attempt >= PARENT_AFRESH_FROM and attempt % 2 == 1 and layout.failed_parent >= 0:
			failed = layout.failed_parent
		remade[failed] += 1
		if failed == 0:
			start = BiomeGenerator.made_biome(definition, 0, content, shapes, sim, players, false, remade[0], tables)
			if not start.is_made():
				why = "; ".join(start.not_made)
				break
	world.not_made = PackedStringArray(["%s: no world after %d tries (the biomes' shapes leave none beside another; the last try: %s)." % [definition.id, tried, why]])
	return world


## What breaks `definition`'s rules in `world` (made of `content`, with `shapes`), one line each; empty
## for a world that keeps them: as many biomes as the world holds, each its level's; every biome's map
## by its own rules (`BiomeGenerator.rule_problems`); the world sound (`WorldMap.problems`); the main
## joins a tree from the start biome (`GraphBuilder`, as a biome's rooms are read), every biome reached
## by them, shaped as the style says, the last place (`WorldRules.last_level`) aside, which hangs on the
## biome before it by its main join alone; each main join's far end the start room of the deeper biome, a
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
	# The last place hangs on the biome before it whatever the style, by its main join alone; the style
	# shapes the others, read without it.
	var last: int = definition.last_place()
	var shaped: int = last if last >= 0 else count
	if last >= 0:
		if joined[last].size() != 1 or joined[last][0] != last - 1:
			found.append("the last place, biome %d, is joined to %s: to biome %d alone." % [last, joined[last], last - 1])
	for biome in shaped:
		var with: PackedInt32Array = joined[biome].duplicate()
		if last >= 0 and with.has(last):
			with.remove_at(with.find(last))
		if world.style == WorldRules.STYLE_LONG or world.style == WorldRules.STYLE_LOOP:
			if with.size() > 2:
				found.append("biome %d has %d main joins in a %s world: one in, one on." % [biome, with.size(), world.style])
		elif world.style == WorldRules.STYLE_HUB and biome > 0 and (with.size() != 1 or with[0] != 0):
			found.append("biome %d is joined to %s in a hub world: to the start biome alone." % [biome, with])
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
			var loop_home: bool = world.style == WorldRules.STYLE_LOOP and pair == Vector2i(0, shaped - 1)
			if b == last or a == last:
				found.append("hidden join %d leads to the last place, biome %d: only its one door does." % [join, last])
			elif not joined[a].has(b) and not loop_home:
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
	const DERIVED: Array[StringName] = [&"definition", &"content", &"shapes", &"maps", &"dice", &"world", &"crossings", &"room_rects", &"bridge_rects", &"free_sockets", &"boss_sockets", &"gap", &"placed_rooms", &"placed_owners", &"placed_bridges", &"taken", &"failed", &"failed_parent", &"sim", &"players", &"remade", &"tables", &"tries_left", &"as_made"]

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
	## What a biome grown toward its neighbour is made by (`_make`, `_grown`): the run's chance, its
	## players and how many times each biome was made afresh (null chance: never grown).
	var sim: Sim = null
	var players: int = 1
	var remade: PackedInt32Array = PackedInt32Array()
	## How many tries at a map grown for hidden joins each biome still has (GROWN_TRIES in all), one list
	## every attempt's layout shares.
	var tries_left: Array[int] = []
	## The maps later biomes are made without a thought for their neighbours (`_make`), by Vector2i(biome,
	## its `remade`), shared by every attempt's layout.
	var as_made: Dictionary = {}
	## The book of `GrowthTables` the world's making shares.
	var tables: Dictionary = {}

	func _init(of_definition: RunDefinition, of_content: RunContent, of_shapes: Dictionary, of_start: BiomeMap, of_dice: MapDice) -> void:
		definition = of_definition
		content = of_content
		shapes = of_shapes
		maps.resize(of_definition.world_biomes())
		maps[0] = of_start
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
		_read(0)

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
				if not joined.has(Vector2i(room, socket)) and shapes_of[room].is_open_to_any(socket):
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
		# The last place (`WorldRules.last_level`) hangs on the biome before it whatever the style, by its
		# main join alone, and rolls nothing here: the style shapes the others.
		var last: int = definition.last_place()
		var shaped: int = last if last >= 0 else count
		var parents := PackedInt32Array([-1])
		for biome in range(1, count):
			if biome == last:
				parents.append(biome - 1)
				continue
			match style:
				WorldRules.STYLE_HUB:
					parents.append(0)
				WorldRules.STYLE_BRANCHING:
					parents.append(dice.below(Step.PARENTS, biome))
				_:
					parents.append(biome - 1)
		world.add_biome(definition.biomes[0].level_id(), maps[0], Vector2.ZERO)
		_stand(0, Vector2.ZERO)
		var mark: Mark = null
		for biome in range(1, count):
			if last > 1 and biome == last - 1:
				mark = Mark.new(self)
			var home: int = _home_of(biome, shaped, parents[biome], style)
			var why: String = _place(biome, parents[biome], home, rules)
			if why != "" and mark != null and biome == last:
				why = _place_last(last, parents, mark, rules, style, why)
			if why != "":
				failed = biome
				failed_parent = parents[biome]
				return "biome %d (%s): %s" % [biome, definition.biomes[biome].level_id(), why]
		return ""

	## The last place `last`, which fits nowhere beside the biome before it (`why`): that biome made afresh and
	## set again as the layout stood at `mark`, up to LAST_TRIES times, until the last place fits beside it. ""
	## when both are placed, else why not.
	func _place_last(last: int, parents: PackedInt32Array, mark: Mark, rules: WorldRules, style: StringName, why: String) -> String:
		var before: int = last - 1
		var home: int = _home_of(before, last, parents[before], style)
		for again in LAST_TRIES:
			if sim.is_given_up():
				# Nobody waits for it (`WorldAhead`).
				break
			mark.put_back(self)
			remade[before] += 1
			if _place(before, parents[before], home, rules) != "":
				continue
			why = _place(last, before, -1, rules)
			if why == "":
				return ""
		return why

	## The biome whose hidden joins biome `biome` takes too: the loop's last (of `shaped` biomes the style shapes)
	## is joined home to the start biome, where their edges allow; -1 for any other.
	func _home_of(biome: int, shaped: int, parent: int, style: StringName) -> int:
		return 0 if style == WorldRules.STYLE_LOOP and biome == shaped - 1 and parent != 0 else -1

	## Biome `biome` set beside biome `parent` (step 3), its main join and its hidden joins to it, and
	## with `home` (0 or more) its hidden joins to that biome too. "" when placed, else why not.
	func _place(biome: int, parent: int, home: int, rules: WorldRules) -> String:
		var wanted: int = 0 if biome == definition.last_place() else rules.hidden_least + dice.below(Step.HIDDEN, rules.hidden_most - rules.hidden_least + 1)
		var alone: BiomeMap = BiomeGenerator.start_alone(definition, biome, content, shapes, sim, remade[biome], tables)
		if not alone.is_made():
			return "; ".join(alone.not_made)
		_take(biome, alone)
		# Where not even its rest room as first rolled fits, the biome is not made whole to look: the next
		# attempt rolls another.
		var none: bool = _placements(biome, parent).is_empty()
		var place: Placement = null
		if rules.hidden_least > 0 and wanted > 0:
			# Grown toward its neighbours from its rest room, wherever that fits.
			place = _grown_place(biome, parent, home, wanted, true)
		if place == null and not none:
			# As it is made without a thought for them, where it fits so; or, nowhere (the boss room stands
			# deepest, often among its own biome's rooms), grown to fit, whatever joins that leaves.
			var why: String = _make(biome)
			if why != "":
				return why
			place = _fitting_place(biome, parent, home, wanted)
			if place == null:
				place = _grown_place(biome, parent, home, wanted, false)
		if place == null:
			return "no placement beside biome %d: no walkway spans from its boss room's free sockets to the start room's kept socket clear of every room." % parent
		world.add_biome(definition.biomes[biome].level_id(), maps[biome], place.offset)
		_stand(biome, place.offset)
		_add_join(place.crossing, dice.below(Step.PLACE, place.crossing.mirrors.size()), place.join_at, place.near, place.far(biome), false)
		_add_hidden(biome, parent, wanted)
		if home >= 0:
			_add_hidden(biome, home, wanted)
		return ""

	## Biome `biome`'s map is `map` now, and its rows are read from it.
	func _take(biome: int, map: BiomeMap) -> void:
		maps[biome] = map
		_read(biome)

	## Biome `biome` as its rules alone make it (`BiomeGenerator.made_biome`), made once for each time it
	## is made afresh. "" when it is made, else why not.
	func _make(biome: int) -> String:
		var key := Vector2i(biome, remade[biome])
		if not as_made.has(key):
			as_made[key] = BiomeGenerator.made_biome(definition, biome, content, shapes, sim, players, true, remade[biome], tables)
		var map: BiomeMap = as_made[key]
		if not map.is_made():
			return "; ".join(map.not_made)
		_take(biome, map)
		return ""

	## A placement beside `parent` where biome `biome` fits as it stands, by chance, those that leave more
	## hidden joins (up to `wanted`) favoured (HIDDEN_PULL); null when there is none.
	func _fitting_place(biome: int, parent: int, home: int, wanted: int) -> Placement:
		var found: Array[Placement] = []
		var weights := PackedFloat32Array()
		for place: Placement in _placements(biome, parent):
			if _fits(biome, place.offset, place.join_rect(), place.near_room()):
				found.append(place)
				weights.append(1.0 + HIDDEN_PULL * float(_hidden_left(biome, place, parent, home, wanted)))
		return found[dice.pick(Step.PLACE, weights)] if not found.is_empty() else null

	## Every placement of biome `biome` beside `parent` its rest room allows: a walkway from a free
	## socket of the parent's boss room to its entrance, the join and the rest room clear of everything
	## placed (`_start_clear`; whether the whole biome fits there is `_fits`).
	func _placements(biome: int, parent: int) -> Array[Placement]:
		var out: Array[Placement] = []
		var start: Rect2 = (room_rects[biome] as Array[Rect2])[0]
		for near: Array in boss_sockets[parent]:
			var doorway := Vector3i(parent, near[0], near[1])
			if taken.has(doorway):
				continue
			var at: Vector2 = world.offsets[parent] + (near[2] as Vector2)
			for crossing: BiomeGenerator.Crossing in crossings[parent][near[3]]:
				var facing: int = RoomSocket.opposite(crossing.far_facing)
				for entrance: Array in free_sockets[biome]:
					if entrance[0] != 0 or entrance[3] != facing:
						continue
					var place := Placement.new()
					place.near = doorway
					place.crossing = crossing
					place.entrance = entrance[1]
					place.offset = at + crossing.span - (entrance[2] as Vector2)
					place.join_at = at - crossing.from_at
					if _start_clear(Rect2(start.position + place.offset, start.size), place.join_rect(), place.near_room()):
						out.append(place)
		return out

	## How many hidden joins biome `biome` as it stands at `place` leaves with `parent`, and with `home`
	## (the loop's way home, -1: none), up to `wanted` each.
	func _hidden_left(biome: int, place: Placement, parent: int, home: int, wanted: int) -> int:
		var main_ends: Array[Vector3i] = [place.near, place.far(biome)]
		var left: int = 0
		for other: int in [parent, home]:
			if other >= 0:
				left += mini(_hidden_joins(biome, place.offset, other, main_ends, place.join_rect()).size(), wanted)
		return left

	## Biome `biome` grown toward its neighbours (`_grown`) at one after another of its placements beside
	## `parent` by chance, until a map is taken: with `joined` only one that leaves a hidden join to `parent`, at up to
	## GROWN_PLACES of them; else any that fits, at up to GROWN_SPOTS. The placement, its offset
	## the grown map's; null, the biome's map as it was, when none took.
	func _grown_place(biome: int, parent: int, home: int, wanted: int, joined: bool) -> Placement:
		if sim == null:
			return null
		var left: Array[Placement] = _placements(biome, parent)
		for k in mini(GROWN_PLACES if joined else GROWN_SPOTS, left.size()):
			var place: Placement = left.pop_at(dice.below(Step.PLACE, left.size()))
			var grown: Placement = _grown(biome, parent, home, place, wanted, joined)
			if grown != null:
				return grown
		return null

	## Biome `biome` made again at `place` (step 4) toward the free doorways of `parent`'s border rooms
	## (and `home`'s, the loop's way home) by `BiomeGenerator.grown_toward`, kept clear of everything
	## placed and of the main join: taken (`_take`) when it fits beside the parent there and, with
	## `joined`, leaves a hidden join to it. Its placement then; null, the biome's map as it was, when none did.
	func _grown(biome: int, parent: int, home: int, place: Placement, wanted: int, joined: bool) -> Placement:
		var join_rect: Rect2 = place.join_rect()
		var start: BiomeMap = maps[biome]
		# The growth's frame: its start room at the origin.
		var origin: Vector2 = place.offset + start.room_places[0]
		var spots := JoinSpots.new()
		spots.needed = parent if joined else -1
		for other: int in [parent, home]:
			if other < 0:
				continue
			spots.wants[other] = wanted
			for socket: Array in free_sockets[other]:
				_add_meetings(other, socket, join_rect, origin, spots)
		if joined and (spots.meetings.is_empty() or tries_left[biome] <= 0):
			return null
		var avoid_rooms: Array[Rect2] = []
		var avoid_pieces: Array[Rect2] = []
		for rect: Rect2 in placed_rooms:
			var moved := Rect2(rect.position - origin, rect.size)
			avoid_rooms.append(moved.grow(gap))
			avoid_pieces.append(moved)
		for rect: Rect2 in placed_bridges:
			avoid_pieces.append(Rect2(rect.position - origin, rect.size))
		avoid_pieces.append(Rect2(join_rect.position - origin, join_rect.size))
		spots.work_out_leads(GrowthTables.of(tables, definition.biomes[biome], content, shapes))
		var last_try := PackedInt32Array([-1])
		for candidate in GROWN_CANDIDATES:
			var from_try: int = last_try[0] + 1
			# A map asked for hidden joins alone takes no more tries than the biome still has.
			var to_try: int = mini(GROWN_PLACE_TRIES, from_try + tries_left[biome]) if joined else BiomeGenerator.ATTEMPTS
			var grown: BiomeMap = BiomeGenerator.grown_toward(definition, biome, content, shapes, sim, players, remade[biome], start, place.entrance, spots, avoid_rooms, avoid_pieces, from_try, to_try, last_try, tables)
			if joined:
				tries_left[biome] -= last_try[0] + 1 - from_try
			if grown == null:
				break
			_take(biome, grown)
			var stands: Placement = place.at_offset(origin - grown.room_places[0])
			if _fits(biome, stands.offset, join_rect, stands.near_room()) and (not joined or _hidden_left(biome, stands, parent, -1, wanted) > 0):
				return stands
		_take(biome, start)
		return null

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

	## Where a later biome's socket would meet free socket `socket` of biome `other`'s border room, into
	## `spots` (in the frame whose origin is at `origin`): the far
	## end of each walkway of that biome that spans from it clear of every room, bridge and join placed
	## and of the main join at `join_rect`, its far end in no room. None for a doorway facing into its
	## own biome, or one a join takes.
	func _add_meetings(other: int, socket: Array, join_rect: Rect2, origin: Vector2, spots: JoinSpots) -> void:
		var doorway := Vector3i(other, socket[0], socket[1])
		if taken.has(doorway):
			return
		var at: Vector2 = world.offsets[other] + (socket[2] as Vector2)
		for crossing: BiomeGenerator.Crossing in crossings[other][socket[3]]:
			var rect := Rect2(at - crossing.from_at, crossing.size)
			var far: Vector2 = at + crossing.span
			if rect.intersects(join_rect) or not _way_clear(rect, far, Vector2i(other, socket[0])):
				continue
			spots.add(far - origin, RoomSocket.opposite(crossing.far_facing), doorway, at - origin, Rect2(rect.position - origin, rect.size))

	## True when a walkway at `rect` from room `near` (biome, room) to `far` lies over no room placed but
	## that one and no bridge or join, its far end in no room.
	func _way_clear(rect: Rect2, far: Vector2, near: Vector2i) -> bool:
		for at in placed_rooms.size():
			if placed_rooms[at].has_point(far) or (placed_owners[at] != near and rect.intersects(placed_rooms[at])):
				return false
		for bridge: Rect2 in placed_bridges:
			if rect.intersects(bridge):
				return false
		return true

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


## What stood in a layout at one moment, to lay on from there again (`Layout._place_last`): a generator's
## scratch, never state. A biome not yet standing then needs no undoing of its own: it is read afresh as it is set.
class Mark:
	extends RefCounted
	const DERIVED: Array[StringName] = [&"world", &"rooms", &"bridges", &"taken"]

	var world: WorldMap = null
	var rooms: int = 0
	var bridges: int = 0
	var taken: Dictionary = {}

	func _init(layout: Layout) -> void:
		world = layout.world.copy()
		rooms = layout.placed_rooms.size()
		bridges = layout.placed_bridges.size()
		taken = layout.taken.duplicate()

	func put_back(layout: Layout) -> void:
		layout.world = world.copy()
		layout.placed_rooms.resize(rooms)
		layout.placed_owners.resize(rooms)
		layout.placed_bridges.resize(bridges)
		layout.taken = taken.duplicate()


## A place for a biome beside its parent: its offset, and its main join, a walkway of the parent's
## from its boss room's doorway to the biome's entrance.
class Placement:
	extends RefCounted
	## The parent's doorway (Vector3i(biome, room, socket)), the walkway and its place, and the socket
	## of the biome's start room it reaches.
	var near: Vector3i = Vector3i.ZERO
	var crossing: BiomeGenerator.Crossing = null
	var join_at: Vector2 = Vector2.ZERO
	var entrance: int = -1
	var offset: Vector2 = Vector2.ZERO

	func join_rect() -> Rect2:
		return Rect2(join_at, crossing.size)

	func near_room() -> Vector2i:
		return Vector2i(near.x, near.y)

	## The join's far end when biome `biome` stands here.
	func far(biome: int) -> Vector3i:
		return Vector3i(biome, 0, entrance)

	## The same join, the biome's map at `at` (another map of it has another corner).
	func at_offset(at: Vector2) -> Placement:
		var moved := Placement.new()
		moved.near = near
		moved.crossing = crossing
		moved.join_at = join_at
		moved.entrance = entrance
		moved.offset = at
		return moved

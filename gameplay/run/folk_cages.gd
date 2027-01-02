class_name FolkCages
extends RefCounted
## Where a run's folk cage stands (meta progression MP8, docs/milestones/meta-progression.md, "Hub folk
## and islets": "the prop `folk_cage` stands in a special room (treasure, secret, challenge; at most one
## a world), holding the first folk of `FolkBase.order` the meta has not rescued"). Pure rules: Run asks
## them once a run's map is made.
##
## - **Which folk:** the first by order the run's meta has not rescued (`FolkBase.next_caged`); none when
##   every folk is, so a full save's runs stand no cage.
## - **Which room:** one of the world's rooms (never a pocket's, never the start room) whose kind is one
##   of the folk's `cage_kinds`, of the first biome only when it says so (`FolkBase.first_biome`: the
##   Wright, in the first boss's room). One of several is rolled under its own purpose (`PURPOSE`, key
##   0, its one roll), so no other roll of the run shifts. None fits: no cage this run.
##
## **A chamber run** has a room for it (the owner, 2027-01-02: "It should be its own room", docs/milestones/
## rescue-room.md), and holds up to two (`in_chambers`): in the rescue room the first folk by order that is not a
## `first_biome` one, and that one (the Wright) with the first boss, as that boss's own reward; once the others are home
## the Wright waits in the rescue room too, so nobody who can't down the boss is kept from them for good. A chamber run
## without a rescue room (the trials of one level) cages one folk with a boss (`chamber_for`).

const PURPOSE: StringName = &"folk_cage"
## No room.
const NONE: int = -1


## The room of `map` (its world-wide number) the cage of `folk` stands in, rolled by `sim`'s chance;
## NONE when no room of the world fits (or no folk, or no map).
static func room_for(folk: FolkBase, map: BiomeMap, sim: Sim) -> int:
	return _one_of(rooms_for(folk, map), sim)


## The room of a chamber run's `map` (made of `levels`) the cage of `folk` stands in: one of the kinds
## its level cages in (`ChamberRules.cage_kinds`, whatever the folk's own: a party passes only some
## rooms of a level, so its boss's), in the first level for a folk of the first biome, else in the last that
## cages at all.
static func chamber_for(folk: FolkBase, map: ChamberMap, levels: Array[ChamberRules], sim: Sim) -> int:
	if folk == null or map == null or levels.is_empty():
		return NONE
	var level: int = 0 if folk.first_biome else levels.rfind_custom(func(rules: ChamberRules) -> bool: return not rules.cage_kinds.is_empty())
	if level < 0:
		return NONE
	return _one_of(_of_kinds(map, levels[level].cage_kinds, level, level + 1), sim)


## Whether a run of `meta` has somebody to free: none once all are home, and none with a meta that unlocks everything
## whatever its sets say (`RunMeta.all_unlocked`: tests, bots, a game with no save, where nothing could keep a rescue).
static func anyone_left(folk: Array[FolkBase], meta: RunMeta) -> bool:
	return meta != null and not meta.all_unlocked and FolkBase.next_caged(folk, meta) != null


## The cages of a chamber run's `map` (made of `levels`), each guarded: who of `folk` (by order, the freed left out)
## waits where.
static func in_chambers(folk: Array[FolkBase], meta: RunMeta, map: ChamberMap, levels: Array[ChamberRules], sim: Sim) -> Array[CagedFolk]:
	var found: Array[CagedFolk] = []
	var with_boss: FolkBase = FolkBase.next_caged(folk.filter(func(one: FolkBase) -> bool: return one.first_biome), meta)
	var in_room: FolkBase = FolkBase.next_caged(folk.filter(func(one: FolkBase) -> bool: return not one.first_biome), meta)
	var room: int = rescue_room(map, levels)
	if room == NONE:
		# One cage alone, with a boss.
		var one: FolkBase = with_boss if with_boss != null else in_room
		room = chamber_for(one, map, levels, sim)
		return [CagedFolk.of(room, one.id, true)] as Array[CagedFolk] if room != NONE else found
	if in_room == null:
		in_room = with_boss
		with_boss = null
	if in_room != null:
		found.append(CagedFolk.of(room, in_room.id, true))
	var boss: int = chamber_for(with_boss, map, levels, sim)
	if boss != NONE:
		found.append(CagedFolk.of(boss, with_boss.id, true))
	return found


## The rescue room of `map` (made of `levels`); NONE without one.
static func rescue_room(map: ChamberMap, levels: Array[ChamberRules]) -> int:
	for room in map.rooms():
		var level: ChamberRules = levels[map.biome_of(room)]
		if level.rescue_from > 0 and map.room_kinds[room] == level.rescue_kind:
			return room
	return NONE


static func _one_of(rooms: PackedInt32Array, sim: Sim) -> int:
	if rooms.is_empty():
		return NONE
	if rooms.size() == 1 or sim == null:
		return rooms[0]
	return rooms[sim.chance_int(PURPOSE, 0, 0, rooms.size())]


## Every room of `map` the cage of `folk` may stand in, lowest first.
static func rooms_for(folk: FolkBase, map: BiomeMap) -> PackedInt32Array:
	if folk == null or map == null:
		return PackedInt32Array()
	return _of_kinds(map, folk.cage_kinds, 0, 1 if folk.first_biome else map.world_biomes())


## The rooms of `map` of one of `kinds` in its biomes from `from` up to `to` (not it), but the start room.
static func _of_kinds(map: BiomeMap, kinds: Array[StringName], from: int, to: int) -> PackedInt32Array:
	var rooms := PackedInt32Array()
	for room in range(1, map.rooms()):
		var biome: int = map.biome_of(room)
		if biome >= from and biome < to and kinds.has(map.room_kinds[room]):
			rooms.append(room)
	return rooms

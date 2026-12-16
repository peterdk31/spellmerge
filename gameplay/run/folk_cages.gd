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

const PURPOSE: StringName = &"folk_cage"
## No room.
const NONE: int = -1


## The room of `map` (its world-wide number) the cage of `folk` stands in, rolled by `sim`'s chance;
## NONE when no room of the world fits (or no folk, or no map).
static func room_for(folk: FolkBase, map: BiomeMap, sim: Sim) -> int:
	var rooms: PackedInt32Array = rooms_for(folk, map)
	if rooms.is_empty():
		return NONE
	if rooms.size() == 1 or sim == null:
		return rooms[0]
	return rooms[sim.chance_int(PURPOSE, 0, 0, rooms.size())]


## Every room of `map` the cage of `folk` may stand in, lowest first.
static func rooms_for(folk: FolkBase, map: BiomeMap) -> PackedInt32Array:
	var rooms := PackedInt32Array()
	if folk == null or map == null:
		return rooms
	var biomes: int = map.world_biomes()
	for room in range(1, map.rooms()):
		var biome: int = map.biome_of(room)
		if biome >= biomes or (folk.first_biome and biome != 0):
			continue
		if folk.cage_kinds.has(map.room_kinds[room]):
			rooms.append(room)
	return rooms

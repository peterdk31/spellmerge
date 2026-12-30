class_name RoomRefill
extends RefCounted
## A room of a run under way filled again (run saves RS4, docs/milestones/run-saves.md): as the party is
## about to enter it, for another number of players than it was filled for, or because this build has no more
## of a foe a saved run put there. By the same rules as the map's making (`BiomeGenerator.room_fill`: the same
## pool, budget and scale), rolled under a purpose of its own keyed by the room, so no other roll of the run
## shifts. The rooms, doors and depths stay.

const PURPOSE: StringName = &"room_refill"
const DERIVED: Array[StringName] = [&"map", &"definition", &"content", &"sim", &"world", &"rolls", &"room", &"players"]

## The run's one map, what it is filled by, and that map as its world (null: a chamber run's). Worked out once a
## run (`Run`), since they are most of the work.
var map: BiomeMap = null
var definition: RunDefinition = null
var content: RunContent = null
var sim: Sim = null
var world: WorldMap = null
var rolls: EliteRolls = null
## The room filled now, and for how many players.
var room: int = -1
var players: int = 1


func _init(of_map: BiomeMap, of_definition: RunDefinition, of_content: RunContent, of_sim: Sim, of_rolls: EliteRolls) -> void:
	map = of_map
	definition = of_definition
	content = of_content
	sim = of_sim
	rolls = of_rolls
	world = null if map is ChamberMap else WorldMap.apart(map)


## Whether it is what fills `of_map` in the run of `of_sim`.
func is_of(of_map: BiomeMap, of_sim: Sim) -> bool:
	return map == of_map and sim == of_sim


## Room `of_room` is next, for `for_players` players: its elites' staffs roll the same whatever was filled before.
func begin(of_room: int, for_players: int) -> void:
	room = of_room
	players = for_players
	rolls.filled = 0


## The room filled again, in the run's map and in `own`, the map of its biome, where it is room `local`, by its
## biome's `rules`, its scale times `more` (a chamber row's, `ChamberRules.row_scale`).
func roll(own: BiomeMap, local: int, rules: MapRules, more: float = 1.0) -> void:
	var filled: Array = BiomeGenerator.room_fill(own, local, definition, rules, content, players, MapDice.new(sim, PURPOSE, room, BiomeGenerator.Step.size()))
	own.refill_room(local, float(filled[0]) * more, filled[1], filled[2], filled[3])
	if own != map:
		map.refill_room(room, float(filled[0]) * more, filled[1], filled[2], filled[3])


## Whether room `of_room` has a foe or an elite's card that `registry` has no more of.
static func is_gone(of_map: BiomeMap, of_room: int, registry: ItemKinds.RegistryScript) -> bool:
	for id: StringName in of_map.enemies_of(of_room):
		if not EnemyBase.FOLDERS.any(func(folder: StringName) -> bool: return registry.get_resource(folder, id) != null):
			return true
	for id: StringName in of_map.elites_of(of_room):
		if id != &"" and ItemKinds.content(ItemKinds.CARD, id, registry) == null:
			return true
	return false

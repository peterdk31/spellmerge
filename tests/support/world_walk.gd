extends RefCounted
## A walk across a world of two crypt biomes on the real game (open-world OW11b: the whole world laid
## round the party, the joins between biomes; tests/core/test_determinism.gd,
## tests/core/test_snapshot_game.gd, tests/gameplay/flow/test_world_walk.gd): a world made from a seed
## (`WorldGenerator`, the crypt's first two levels) played as one map (`WorldMap.combined`), no fights,
## seat 0's wizard put a few pixels further each tick along the pieces' middles from the start room to
## the start biome's boss (its boss down as it is entered), out of that room across the main join (it
## leaves the boss room, open once the boss is down) and into the second biome's rest room; the same on
## every machine.

const DT: float = 1.0 / 60.0
## How far the wizard goes a tick (pixels).
const STEP: float = 16.0

var root: Node
var flow: Node
var tick: Node
var registry: Node
## The world and the map played.
var world: WorldMap = null
var map: BiomeMap = null
## Where the wizard is put at each tick of the walk.
var places := PackedVector2Array()
## The fights of the rooms that have one (by room number; every other room none), set before `begin`.
var fights_of: Dictionary = {}


func _init(tree_root: Node) -> void:
	root = tree_root
	flow = root.get_node("Flow")
	tick = root.get_node("Tick")
	registry = root.get_node("Registry")


## The crypt's run definition holding `held` biomes (a copy).
static func crypt_holding(from_registry: Node, held: int) -> RunDefinition:
	var made := (from_registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition).duplicate(true) as RunDefinition
	made.world.biomes_held = held
	return made


## The world of `held` crypt biomes (or of `of_run`) made from `seed_value` for one player.
static func world_of(from_registry: Node, seed_value: int, held: int = 2, of_run: RunDefinition = null) -> WorldMap:
	var crypt: RunDefinition = of_run if of_run != null else crypt_holding(from_registry, held)
	return WorldGenerator.generate(crypt, from_registry.call(&"run_content"), from_registry.call(&"run_shapes", crypt), Sim.seeded(seed_value), 1)


## The world of `seed_value` started on a fresh run (seat 0 joined by the caller), no fights; false
## when it did not start. `of_run`: a run's world in place of the crypt's of `held` biomes.
func begin(seed_value: int, held: int = 2, of_run: RunDefinition = null) -> bool:
	tick.call(&"begin_run")
	world = world_of(registry, seed_value, held, of_run)
	if not world.is_made():
		return false
	map = world.combined()
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(fights_of[room] if fights_of.has(room) else RoomFight.new())
	# The run's seed is the machine's chance (`SimSeed.fresh`): pinned, so every walk starts alike.
	seed(0x0b11)
	if not flow.call(&"start_biome", 0, map, fights):
		return false
	tick.call(&"run", DT)
	return true


## The world of `seed_value` started (`begin`) and the walk worked out (see the class doc), `step`
## pixels a tick; false when it did not start.
func start(seed_value: int, held: int = 2, step: float = STEP) -> bool:
	if not begin(seed_value, held):
		return false
	var biome: BiomeWorld = flow.get(&"biome")
	var boss: int = boss_room(0)
	var join: int = main_join()
	var near: int = map.end_room(join, 0) if map.biome_of(map.end_room(join, 0)) == 0 else map.end_room(join, 1)
	var far: int = map.end_room(join, 1) if near == map.end_room(join, 0) else map.end_room(join, 0)
	var route := PackedVector2Array([(flow.call(&"get_wizard", 0) as Actor).local_place()])
	route.append_array(_way(biome, 0, boss))
	route.append_array(_way(biome, boss, near))
	route.append(biome.bridge_rect(join).get_center())
	route.append(biome.room_rect(far).get_center())
	places.clear()
	for leg in range(1, route.size()):
		var steps: int = maxi(ceili(route[leg - 1].distance_to(route[leg]) / step), 1)
		for at in steps:
			places.append(route[leg - 1].lerp(route[leg], float(at + 1) / steps))
	return true


## The start biome's (or biome `of_biome`'s) boss room: the first of its rooms of the boss's kind.
func boss_room(of_biome: int) -> int:
	for room in range(map.first_room(of_biome), map.first_room(of_biome + 1)):
		if map.room_kinds[room] == &"boss":
			return room
	return -1


## The world's main join (the first): its bridge in the map.
func main_join() -> int:
	for bridge in map.bridges():
		if map.join_of(bridge) == BiomeMap.JOIN_MAIN:
			return bridge
	return -1


## The middles of the pieces on a shortest way from room `from` to room `to` by the biome's own bridges
## (not `from`'s own middle): bridge, room, bridge, room...
func _way(biome: BiomeWorld, from: int, to: int) -> PackedVector2Array:
	var back := PackedInt32Array()
	back.resize(map.rooms())
	back.fill(-2)
	back[from] = -1
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var at: int = queue.pop_front()
		if at == to:
			break
		for bridge in map.bridges():
			if map.join_of(bridge) != BiomeMap.JOIN_NONE:
				continue
			for end in 2:
				if map.end_room(bridge, end) == at and back[map.end_room(bridge, 1 - end)] == -2:
					back[map.end_room(bridge, 1 - end)] = bridge
					queue.append(map.end_room(bridge, 1 - end))
	var out := PackedVector2Array()
	var room: int = to
	while room != from and back[room] >= 0:
		var bridge: int = back[room]
		out.insert(0, biome.room_rect(room).get_center())
		out.insert(0, biome.bridge_rect(bridge).get_center())
		room = map.end_room(bridge, 0) if map.end_room(bridge, 1) == room else map.end_room(bridge, 1)
	return out


## How near a hole the wizard is never put (pixels: past its body's radius).
const HOLE_REACH: float = 16.0


## Tick `at` of the walk: the wizard put at its place, then one tick (a standing pause past the walk).
## A place over a hole is stepped over (the wizard stays where it was): put there, it
## would fall in, be downed and in the end die, which ends the run.
func play(at: int) -> void:
	var wizard := flow.call(&"get_wizard", 0) as Actor
	if at < places.size() and wizard != null:
		var grid: RoomGrid = (flow.get(&"projectiles") as Object).call(&"grid")
		if not grid.touches_hole(places[at], HOLE_REACH):
			wizard.set_local_place(places[at])
	tick.call(&"run", DT)


## The world's state hash now.
func state_hash() -> int:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.whole(SimHash.areas(tick.call(&"state_areas"), walk))


## The pieces laid now.
func laid() -> PackedByteArray:
	return (flow.get(&"biome") as BiomeWorld).laid_set()

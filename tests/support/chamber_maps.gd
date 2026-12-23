extends RefCounted
## Chamber runs for the tests (docs/milestones/chamber-runs.md): the spike's hand-made map of three
## crypt rooms joined only by doors (`three`), the run's own map of a seed (`made`), and the way a party
## is moved before the doors' vote does it (`arrival`).

const RUN: StringName = &"chambers"


## The chamber run's definition in `registry`.
static func definition(registry: Object) -> RunDefinition:
	return registry.call(&"get_resource", &"runs", RUN) as RunDefinition


## The chamber run's map of `seed_value` for `players` players.
static func made(registry: Object, seed_value: int, players: int = 1) -> ChamberMap:
	var run: RunDefinition = definition(registry)
	return ChamberGenerator.generate(run, registry.call(&"run_content"), registry.call(&"run_shapes", run), Sim.seeded(seed_value), players)


## Three crypt rooms, the start room with a door to each of two arenas (rooms 1 and 2), both leading
## nowhere: two rows of one level, spaced as the generator spaces them.
static func three(registry: Object) -> ChamberMap:
	var map := ChamberMap.new()
	map.biome = &"crypt"
	map.biome_ids = [&"crypt"] as Array[StringName]
	var step: float = 1024.0 + ChamberGenerator.ROOM_GAP
	map.add_chamber(&"crypt_start", Vector2.ZERO, 0, &"start", ChamberMap.NONE)
	map.add_chamber(&"arena_01", Vector2(step, 0.0), 0, &"chamber_cards", _west(registry, &"arena_01"))
	map.add_chamber(&"arena_06", Vector2(0.0, step), 0, &"chamber_cards", _west(registry, &"arena_06"))
	map.add_door(0, _socket(registry, &"crypt_start", RoomSocket.Facing.NORTH), 1)
	map.add_door(0, _socket(registry, &"crypt_start", RoomSocket.Facing.EAST), 2)
	map.work_out_depths()
	return map


## Where a party arrives in room `room` of the world `biome`: in from its entrance's doorway.
static func arrival(biome: BiomeWorld, registry: Object, room: int) -> Vector2:
	var map := biome.map as ChamberMap
	var shape: PieceShape = map.room_shape(room, registry.call(&"run_shapes", definition(registry)))
	var entrance: int = map.entrance_of(room)
	return map.room_places[room] + shape.mouth_rect(entrance).get_center() - shape.way_of(entrance) * 64.0


static func _west(registry: Object, template: StringName) -> int:
	return _socket(registry, template, RoomSocket.Facing.WEST)


static func _socket(registry: Object, template: StringName, facing: int) -> int:
	return PieceShape.of_room(registry.call(&"get_resource", &"rooms", template) as RoomBase).socket_facing.find(facing)

extends "res://tests/support/screenshot.gd"
## The light, the shade and the air of the place stood in (gameplay/feel/room_lights.gd), on the real
## game: the main join of a world of two biomes, seed SEED, one wizard and then two parted.
## - `room_lights_crypt_start`, `_join`, `_far`: the crypt's own world (every room the same light): in the
##   start room, at the join's end in the second biome and in the room past it;
## - `room_lights_moor_start`, `_before`, `_join`, `_far`: the Vaults, then the made-up moor
##   (tests/support/borrowing_biome.gd: a darker, greener light and air of its own): the start room, the
##   join's end in the Vaults, its end in the moor and the room past it;
## - `room_lights_moor_borrowed`: a room the moor borrows from the crypt, in the crypt's light;
## - `room_lights_moor_split`: two wizards, one in the Vaults and one in the moor, the screen split.

const SEED: int = 1
const WorldWalk := preload("res://tests/support/world_walk.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const BorrowingBiome := preload("res://tests/support/borrowing_biome.gd")

var _walk: WorldWalk = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Tick"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var registry: Node = root.get_node("Registry")
	input.call("add_virtual_device", 0)
	_walk = WorldWalk.new(root)
	if not await _begin(WorldWalk.crypt_holding(registry, 2)):
		return
	await _at(_room_middle(0), "crypt_start")
	await _at(_join_at(1), "crypt_join")
	await _at(_room_middle(_far_room()), "crypt_far")
	var moor: RunDefinition = BorrowingBiome.add_to(registry)
	if not await _begin(moor):
		return
	await _at(_room_middle(0), "moor_start")
	await _at(_room_middle(_far_room()), "moor_far")
	_place(0, _room_middle(_join_room(0)))
	await settle(60)
	await _at(_join_at(0), "moor_before")
	await _at(_join_at(1), "moor_join")
	await _at(_room_middle(_borrowed()), "moor_borrowed")
	input.call("add_virtual_device", 1)
	if not await _begin(moor):
		return
	_place(1, _room_middle(_own_room()))
	await _at(_room_middle(0), "moor_split")
	BorrowingBiome.remove_from(registry)


## The world of `run` started, no fights; false (and failed) when it is not. The world before it is
## ended first, as the game ends one run before the next, and its freed nodes let go.
func _begin(run: RunDefinition) -> bool:
	_walk.flow.call(&"stop_run")
	await settle(2)
	if _walk.begin(SEED, 2, run):
		return true
	fail("no world of %s for seed %d" % [run.id, SEED])
	return false


## The picture with the first wizard at `place`, once the camera, the pieces' looks and the air settled.
func _at(place: Vector2, named: String) -> void:
	_place(0, place)
	await settle(150)
	await shot("room_lights_" + named)


func _place(seat: int, at: Vector2) -> void:
	(_walk.flow.call(&"get_wizard", seat) as Actor).set_local_place(at)


func _biome() -> BiomeWorld:
	return _walk.flow.get(&"biome") as BiomeWorld


func _room_middle(room: int) -> Vector2:
	return _biome().room_rect(room).get_center()


## The second biome's room at the main join, and the first biome's.
func _far_room() -> int:
	return _join_room(1)


func _join_room(of_biome: int) -> int:
	var join: int = _walk.main_join()
	var room: int = _walk.map.end_room(join, 0)
	return room if _walk.map.biome_of(room) == of_biome else _walk.map.end_room(join, 1)


## Where the main join meets its room in biome `of_biome` (0 or 1).
func _join_at(of_biome: int) -> Vector2:
	var hearing := root.get_node("Feel").call(&"room_hearing") as RoomHearingScript
	var piece: int = _walk.map.rooms() + _walk.main_join()
	return hearing.end_at(piece, 0 if hearing.end_room(piece, 0) == _join_room(of_biome) else 1)


## The first fight room of the moor's own, and the first room it borrows.
func _own_room() -> int:
	return _moor_room(BorrowingBiome.BIOME)


func _borrowed() -> int:
	return _moor_room(BorrowingBiome.LENDER)


func _moor_room(of: StringName) -> int:
	for room in range(_walk.map.first_room(1), _walk.map.rooms()):
		var template := _walk.registry.call(&"get_resource", &"rooms", _walk.map.room_templates[room]) as RoomBase
		if template.biome == of and room != _far_room():
			return room
	return -1

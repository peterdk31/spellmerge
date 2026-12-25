extends "res://tests/support/screenshot.gd"
## The way from the Graveyard to the Lost Shore in the world run (docs/milestones/third-place.md, BJ4),
## in the first world whose third place hangs on the second:
##
## - `shore_join_graveyard`: the bridge's end in the Last Mourner's hall, once it is down;
## - `shore_join_bridge`: on the bridge between the two;
## - `shore_join_shore`: its end at the shore's rest room;
## - `shore_join_beach`: a fight room of the shore's own, and `shore_join_hall`: the Castaway's hall;
## - `shore_join_map`: the large map of the three places, every room seen.

const WorldWalk := preload("res://tests/support/world_walk.gd")
## The most seeds looked through for the world, and the shot's places in it.
const SEEDS: int = 60
const GRAVEYARD: int = 1
const SHORE: int = 2
## How far inside a room its end of the bridge is shown from.
const INSIDE: float = 90.0

var _walk: WorldWalk = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Tick", "Hud"]):
		return
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	_walk = WorldWalk.new(root)
	var join: int = -1
	for seed_value in SEEDS:
		var world: WorldMap = WorldWalk.world_of(root.get_node("Registry"), seed_value, 3)
		if not world.is_made():
			continue
		join = _join_of(world.combined())
		if join >= 0:
			if not _walk.begin(seed_value, 3):
				join = -1
			break
	if join < 0:
		fail("no world of %d seeds joins the shore to the graveyard" % SEEDS)
		return
	for place in 3:
		_walk.flow.call(&"_enter_biome_room", _walk.boss_room(place))
	var biome := _walk.flow.get(&"biome") as BiomeWorld
	var hall: Vector2 = biome.room_rect(_end_of(join, GRAVEYARD)).get_center()
	var rest: Vector2 = biome.room_rect(_end_of(join, SHORE)).get_center()
	var bridge: Rect2 = biome.bridge_rect(join)
	await _at(_edge(bridge, hall), "graveyard")
	await _at(_on_floor(bridge), "bridge")
	await _at(_edge(bridge, rest), "shore")
	await _at(biome.room_rect(_room(&"fight")).get_center(), "beach")
	await _at(biome.room_rect(_room(&"boss")).get_center(), "hall")
	await _map()


## The main join of `map` between the graveyard and the shore, or -1.
func _join_of(map: BiomeMap) -> int:
	for bridge in map.bridges():
		if map.join_of(bridge) == BiomeMap.JOIN_MAIN and map.biome_of(map.end_room(bridge, 0)) + map.biome_of(map.end_room(bridge, 1)) == GRAVEYARD + SHORE and map.biome_of(map.end_room(bridge, 0)) != 0 and map.biome_of(map.end_room(bridge, 1)) != 0:
			return bridge
	return -1


## The room of `join` in place `place`.
func _end_of(join: int, place: int) -> int:
	var room: int = _walk.map.end_room(join, 0)
	return room if _walk.map.biome_of(room) == place else _walk.map.end_room(join, 1)


## The point of `bridge` nearest `middle` (a room's), INSIDE nearer it.
func _edge(bridge: Rect2, middle: Vector2) -> Vector2:
	return bridge.get_center().clamp(bridge.position, bridge.end).move_toward(middle, bridge.size.length() * 0.5 + INSIDE)


## The middle of `bridge`, or, where it bends round the void there, the floor nearest it.
func _on_floor(bridge: Rect2) -> Vector2:
	var grid := root.get_node("Projectiles").call(&"grid") as RoomGrid
	var best: Vector2 = bridge.get_center()
	var least: float = INF
	for y in range(int(bridge.position.y) + 32, int(bridge.end.y), 16):
		for x in range(int(bridge.position.x) + 32, int(bridge.end.x), 16):
			var at := Vector2(x, y)
			var far: float = at.distance_squared_to(bridge.get_center())
			if far < least and not grid.circle_blocked(at, 24.0, true):
				least = far
				best = at
	return best


## The first room of `kind` the shore has of its own.
func _room(kind: StringName) -> int:
	for room in range(_walk.map.first_room(SHORE), _walk.map.first_room(SHORE + 1)):
		var template := _walk.registry.call(&"get_resource", &"rooms", _walk.map.room_templates[room]) as RoomBase
		if template.biome == &"shore" and _walk.map.room_kinds[room] == kind:
			return room
	return 0


func _place(seat: int, at: Vector2) -> void:
	(_walk.flow.call(&"get_wizard", seat) as Actor).set_local_place(at)


## The picture with the first wizard at `place`, once the camera and the pieces' looks settled.
func _at(place: Vector2, named: String) -> void:
	_place(0, place)
	await settle(150)
	await shot("shore_join_" + named)


func _map() -> void:
	for room in _walk.map.rooms():
		(_walk.flow.get(&"party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	_walk.flow.call(&"_tell_seen", false)
	await settle(10)
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(60)
	await shot("shore_join_map")
	_key(KEY_M, true)
	await settle(3)
	_key(KEY_M, false)
	await settle(30)


func _key(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	root.get_node("PlayerInput").call("handle_event", press)

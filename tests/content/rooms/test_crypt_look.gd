extends "res://tests/support/suite.gd"
## The crypt's look (content/rooms/README.md, "The crypt"; docs/milestones/crypt-looks.md, "The candle bank"), over
## every room of the crypt, found by folder: each has something on its north lip that lights it (a bank of candles,
## racks of old staffs, or, once, the strongroom's door), clear of every doorway its lip may have in any of the four
## mirrorings, and no two fight rooms are dressed alike.

const RegistryScript := preload("res://core/registry/registry.gd")
const RoomScan := preload("res://tests/content/rooms/room_scan.gd")
const BANK: String = "res://content/rooms/crypt/decals/bank_"
const RACK: String = "res://art/grounds/crypt_floor/rack_"
const STRONGROOM: String = "res://art/grounds/crypt_floor/strongroom@2x.png"
## How far a bank or a wall keeps from a doorway's middle: half its mouth, and a bank a body's step more.
const WALL_CLEAR: float = RoomSocket.MOUTH * 0.5
const BANK_CLEAR: float = 44.0
## Half a piece of the bank (tools/crypt_wall_art.py, BANK_WIDE).
const PIECE: float = 20.0

var _rooms: Array[RoomBase] = []


func before_each() -> void:
	super.before_each()
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	_rooms.clear()
	for room: RoomBase in RoomScan.templates(registry):
		if room.biome == &"crypt":
			_rooms.append(room)


func test_every_room_has_its_light_on_its_north_lip() -> void:
	check(_rooms.size() >= 30, "the crypt's rooms are found: %d" % _rooms.size())
	var strongrooms: int = 0
	for room: RoomBase in _rooms:
		var layout: Node = own(room.scene.instantiate())
		var doors: int = _drawn(layout, STRONGROOM).size()
		strongrooms += doors
		check(not _bank(layout).is_empty() or not _drawn(layout, RACK).is_empty() or doors > 0, "%s has a bank, racks or the strongroom" % room.id)
		check(layout.get_children().any(func(child: Node) -> bool: return child.is_in_group(LightSpot.GROUP)), "%s: which lights the room" % room.id)
		check(room.rim != null, "%s stands on its vaults" % room.id)
	check_equal(strongrooms, 1, "the strongroom is met once")


func test_a_lit_bank_lights_the_floor_before_it() -> void:
	for room: RoomBase in _rooms:
		var layout: Node = own(room.scene.instantiate())
		var lights := PackedFloat32Array()
		for child: Node in layout.get_children():
			if child.is_in_group(LightSpot.GROUP):
				lights.append((child as Node2D).position.x)
		for piece: Node2D in _bank(layout):
			if piece.scene_file_path.ends_with("bank_out.tscn"):
				continue
			var near: float = INF
			for x: float in lights:
				near = minf(near, absf(x - piece.position.x))
			check(near <= 200.0, "%s: a light stands at its bank's piece at x %d" % [room.id, roundi(piece.position.x)])


## A room mirrored top to bottom has its south doorways on its north lip, so both count.
func test_nothing_stands_in_a_doorway() -> void:
	for room: RoomBase in _rooms:
		var layout: Node = own(room.scene.instantiate())
		var places: RoomPlaces = room.places()
		for i in places.socket_at.size():
			if places.socket_facing[i] != RoomSocket.Facing.NORTH and places.socket_facing[i] != RoomSocket.Facing.SOUTH:
				continue
			var door: float = places.socket_at[i].x
			for piece: Node2D in _bank(layout):
				check(absf(piece.position.x - door) >= BANK_CLEAR + PIECE - 0.5, "%s: the bank at x %d is clear of the doorway at %d" % [room.id, roundi(piece.position.x), roundi(door)])
			for child: Node in layout.get_node("NorthWall").get_children():
				var wall := child as Sprite2D
				if wall.is_in_group(&"painted_light"):
					continue
				var half: float = wall.texture.get_width() * wall.scale.x * 0.5
				check(absf(wall.position.x - door) >= WALL_CLEAR + half - 0.5, "%s: %s is clear of the doorway at %d" % [room.id, wall.name, roundi(door)])


func test_no_two_fight_rooms_are_dressed_alike() -> void:
	var seen: Dictionary[String, StringName] = {}
	for room: RoomBase in _rooms:
		if not room.hosts(&"fight"):
			continue
		var layout: Node = own(room.scene.instantiate())
		var kinds := PackedStringArray()
		for piece: Node2D in _bank(layout):
			kinds.append("%s at %d" % [piece.scene_file_path.get_file().trim_suffix(".tscn").trim_suffix("_b"), roundi(piece.position.x)])
		var row: String = ",".join(kinds)
		check(not seen.has(row), "%s's bank is not %s's: %s" % [room.id, seen.get(row, &""), row])
		seen[row] = room.id


## The pieces of a layout's bank.
func _bank(layout: Node) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for node: Node in layout.find_children("*", "Node2D", true, false):
		if node.scene_file_path.begins_with(BANK):
			found.append(node as Node2D)
	return found


## The sprites on a layout's north wall whose picture's path starts so.
func _drawn(layout: Node, path: String) -> Array[Sprite2D]:
	var found: Array[Sprite2D] = []
	for child: Node in layout.get_node("NorthWall").get_children():
		if (child as Sprite2D).texture.resource_path.begins_with(path):
			found.append(child as Sprite2D)
	return found

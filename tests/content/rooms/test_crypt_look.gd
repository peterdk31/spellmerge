extends "res://tests/support/suite.gd"
## The crypt's look (content/rooms/README.md, "The crypt"; docs/milestones/crypt-looks.md, "The candle bank"), over
## every room of the crypt, found by folder: each has something on its north lip that lights it (a bank of candles,
## racks of old staffs, or, once, the strongroom's door), clear of every doorway its lip may have in any of the four
## mirrorings, and no two fight rooms are dressed alike.

const RegistryScript := preload("res://core/registry/registry.gd")
const RoomScan := preload("res://tests/content/rooms/room_scan.gd")
const GroundArtScript := preload("res://gameplay/feel/ground/ground_art.gd")
const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
const BANK: String = "res://content/rooms/crypt/decals/bank_"
const RACK: String = "res://art/grounds/crypt_floor/rack_"
const STRONGROOM: String = "res://art/grounds/crypt_floor/strongroom@2x.png"
## How far a bank or a wall keeps from a doorway's middle: half its mouth, and a bank a body's step more.
const WALL_CLEAR: float = RoomSocket.MOUTH * 0.5
const BANK_CLEAR: float = 44.0
## Half a piece of the bank (tools/crypt_wall_art.py, BANK_WIDE).
const PIECE: float = 20.0
## How far from a room's edge its floor has begun, whatever its lip does.
const FLOOR_FROM: float = 60.0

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
		check(layout.find_children("*", "Node2D", true, false).any(func(child: Node) -> bool: return child.is_in_group(LightSpot.GROUP)), "%s: which lights the room" % room.id)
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


## The wall, the bank and its light stay in the north of a room mirrored top to bottom (`MirroredArt.NORTH_SIDE`), so
## the south lip they stand on then is as near the room's edge as the north one, and what lies before them is on floor.
func test_what_stands_on_the_north_lip_fits_the_south_one() -> void:
	for room: RoomBase in _rooms:
		var layout: Node = own(GroundArtScript.worn(room.scene.instantiate(), root))
		var high: float = PieceShape.of_room(room).size.y
		var solid: Array[Rect2] = RoomScan.wall_rects(layout)
		solid.append_array(RoomPlaces.hole_rects(layout))
		for piece: Node2D in _bank(layout):
			for side: float in [-PIECE + 2.0, PIECE - 2.0]:
				var x: float = piece.position.x + side
				check(not _in(solid, Vector2(x, FLOOR_FROM)), "%s: floor before the bank at x %d" % [room.id, roundi(x)])
				check(not _in(solid, Vector2(x, high - FLOOR_FROM)), "%s: floor before the bank at x %d, mirrored" % [room.id, roundi(x)])
		for wall: Node in layout.get_node("NorthWall").get_children():
			var at: Vector2 = (wall as Node2D).position
			check(not _in(solid, Vector2(at.x, high - FLOOR_FROM)), "%s: floor before %s, mirrored" % [room.id, wall.name])
		for holder: String in ["NorthWall", "Bank", "Lying"]:
			check(not layout.has_node(holder) or layout.get_node(holder).is_in_group(MirroredArtScript.NORTH_SIDE), "%s: its %s stays in the north" % [room.id, holder])
		for child: Node in layout.get_children():
			if child is Sprite2D and child.is_in_group(MirroredArtScript.NORTH_SIDE):
				var at: Vector2 = (child as Sprite2D).position
				check(not _in(solid, Vector2(at.x, high - at.y)), "%s: %s lies on floor, mirrored" % [room.id, child.name])


func test_a_bank_that_burns_throws_the_shades() -> void:
	for room: RoomBase in _rooms:
		var layout: Node = own(room.scene.instantiate())
		var points: Array[Node] = layout.get_children().filter(func(child: Node) -> bool: return child.is_in_group(ShadeLight.GROUP))
		check(room.shade_light == null or not points.is_empty(), "%s: its shades run from a light in it" % room.id)
		for point: Node2D in points:
			check(layout.get_children().any(func(child: Node) -> bool: return child.is_in_group(LightSpot.GROUP) and absf((child as Node2D).position.x - point.position.x) <= 80.0), "%s: which shines at x %d" % [room.id, roundi(point.position.x)])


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


func _in(rects: Array[Rect2], at: Vector2) -> bool:
	return rects.any(func(rect: Rect2) -> bool: return rect.has_point(at))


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

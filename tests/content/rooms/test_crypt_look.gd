extends "res://tests/support/suite.gd"
## The crypt's look (content/rooms/README.md, "The crypt"; docs/milestones/crypt-looks.md, "The candle bank"), over
## every room of the crypt, found by folder: each has one great thing on its north lip (a bank of candles, burnt out in
## the two secret rooms, racks of old staffs, or, once, the strongroom's door), clear of every doorway its lip may have in any of the four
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
## How far a piece of a light is from its middle, at most.
const NEAR: float = 200.0
## Half a piece of the bank (tools/crypt_wall_art.py, BANK_WIDE).
const PIECE: float = 20.0
## How far from a room's edge its floor has begun, whatever its lip does.
const FLOOR_FROM: float = 60.0
## The rooms with a bank and no pillar, and the zones a shade there keeps off.
const PILLARLESS: Array[StringName] = [&"crypt_challenge", &"crypt_fountain", &"crypt_magician", &"crypt_puzzle_beam", &"crypt_puzzle_runes", &"crypt_shop"]
const READ_ZONES: Array[StringName] = [&"puzzle_beam", &"puzzle_runes", &"shelf", &"fountain", &"trick"]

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
				var used: Rect2i = (load(NearPicture.file_of(wall.texture)) as Texture2D).get_image().get_used_rect()
				var from: float = (used.position.x - wall.texture.get_width() * 0.5) * wall.scale.x
				var wide: float = PieceShape.of_room(room).size.x
				# Laid mirrored across, a picture is moved, never flipped.
				for at: Vector2 in [Vector2(wall.position.x, door), Vector2(wide - wall.position.x, wide - door)]:
					check(at.x + from >= at.y + WALL_CLEAR - 0.5 or at.x + from + used.size.x * wall.scale.x <= at.y - WALL_CLEAR + 0.5, "%s: %s at %d is clear of the doorway at %d" % [room.id, wall.name, roundi(at.x), roundi(at.y)])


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


## Every light on a north lip (a burning bank, racks, the strongroom) shines on the floor and throws the room's shades.
func test_what_burns_on_the_lip_throws_the_shades() -> void:
	for room: RoomBase in _rooms:
		var layout: Node = own(room.scene.instantiate())
		var burning: Array[Node2D] = _bank(layout).filter(func(piece: Node2D) -> bool: return not piece.scene_file_path.ends_with("bank_out.tscn"))
		burning.append_array(_drawn(layout, RACK))
		burning.append_array(_drawn(layout, STRONGROOM))
		if burning.is_empty():
			continue
		check(room.shade_light != null, "%s names its shade light" % room.id)
		for piece: Node2D in burning:
			for group: StringName in [ShadeLight.GROUP, LightSpot.GROUP]:
				var near: bool = layout.get_children().any(func(child: Node) -> bool: return child.is_in_group(group) and absf((child as Node2D).position.x - piece.position.x) <= NEAR)
				check(near, "%s: a %s by its light at x %d" % [room.id, group, roundi(piece.position.x)])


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


## Where no pillar stands, a thing of the room's own throws the long shade, over no puzzle, goods or pool.
func test_each_room_without_a_pillar_has_its_own_long_shade() -> void:
	var used: Dictionary[String, StringName] = {}
	var met: int = 0
	for room: RoomBase in _rooms:
		if not PILLARLESS.has(room.id):
			continue
		met += 1
		var layout: Node = own(room.scene.instantiate())
		var lights: Array[Node] = layout.find_children("ShadeLight*", "Marker2D", true, false)
		var own_things: int = 0
		for child: Node in layout.get_children():
			var thing := child as Sprite2D
			if thing == null or not thing.is_in_group(CastShade.GROUP):
				continue
			check(float(thing.get_meta(CastShade.CASTS, 0.0)) > 0.0, "%s: %s says how high it stands" % [room.id, thing.name])
			var path: String = NearPicture.file_of(thing.texture)
			check(not used.has(path), "%s: %s stands in %s too" % [room.id, path, used.get(path, &"")])
			used[path] = room.id
			own_things += 1
			var light: Vector2 = (lights[0] as Node2D).position
			for other: Node in lights:
				if (other as Node2D).position.distance_to(thing.position) < light.distance_to(thing.position):
					light = (other as Node2D).position
			var half: Vector2 = thing.texture.get_size() * thing.scale * 0.5
			var left: Vector2 = thing.position + Vector2(-half.x, half.y)
			var right: Vector2 = thing.position + half
			var shade := PackedVector2Array([left, right, light + (right - light) * 20.0, light + (left - light) * 20.0])
			var places: RoomPlaces = room.places()
			for i in places.zone_names.size():
				if READ_ZONES.has(places.zone_names[i]):
					var zone: Rect2 = places.zone_rects[i]
					var box := PackedVector2Array([zone.position, Vector2(zone.end.x, zone.position.y), zone.end, Vector2(zone.position.x, zone.end.y)])
					check(Geometry2D.intersect_polygons(shade, box).is_empty(), "%s: the shade of %s keeps off the zone %s" % [room.id, thing.name, places.zone_names[i]])
		check(own_things > 0, "%s has a thing that throws a long shade" % room.id)
	check_equal(met, PILLARLESS.size(), "every such room is found")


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
		if NearPicture.file_of((child as Sprite2D).texture).begins_with(path):
			found.append(child as Sprite2D)
	return found

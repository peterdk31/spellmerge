extends "res://tests/support/suite.gd"
## The beach and jungle's rooms (docs/milestones/third-place.md, BJ2, BJ4), found by their biome: eight
## fights and a rest, a light and a sound for each half, the sea on the sand and none under the trees,
## and no ring of thicket shut (whoever cannot burn it still gets in). Each template's own rules are
## test_room_sockets.gd's, test_template_layout.gd's and test_template_art.gd's; how deep each stands,
## tests/gameplay/run/test_rooms_by_depth.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const BakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
const GroundArtScript := preload("res://gameplay/feel/ground/ground_art.gd")
const BIOME: StringName = &"shore"
const THICKET: StringName = &"thicket"
const FIGHT_LEAST := Vector2(704.0, 416.0)
const FIGHT_MOST := Vector2(960.0, 576.0)
## A cell of the walk that looks for a way round the thickets, and half a wizard's footprint.
const CELL: float = 8.0
const HALF_BODY: float = 8.0

var _registry: RegistryScript = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _rooms(kind: StringName) -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.biome == BIOME and room.hosts(kind):
			found.append(room)
	return found


## Under the trees: a fight room with no sea.
func _in_jungle(room: RoomBase) -> bool:
	return room.tide == null


func test_it_has_eight_fights_and_a_rest() -> void:
	check(_rooms(&"fight").size() >= 8, "eight fight rooms at least: %d" % _rooms(&"fight").size())
	check(not _rooms(&"rest").is_empty() and _rooms(&"rest")[0].places().socket_at.size() >= 2, "a rest that is walked through")
	for room: RoomBase in _rooms(&"fight"):
		var size: Vector2 = PieceShape.of_room(room).size
		check(size.x >= FIGHT_LEAST.x and size.y >= FIGHT_LEAST.y and size.x <= FIGHT_MOST.x and size.y <= FIGHT_MOST.y, "%s is of a fight room's sizes: %s" % [room.id, size])
		var facings: Array = Array(PieceShape.of_room(room).socket_facing)
		check(facings.has(RoomSocket.Facing.WEST) and facings.has(RoomSocket.Facing.EAST), "%s is entered from the west, mirrored or not" % room.id)


func test_each_half_has_one_light_and_one_sound() -> void:
	var first: Dictionary = {}
	for room: RoomBase in _rooms(&"fight"):
		var like: RoomBase = first.get_or_add(_in_jungle(room), room)
		check_equal([room.ambient, room.shade, room.soft_light, room.body_lift, room.kind_tint], [like.ambient, like.shade, like.soft_light, like.body_lift, like.kind_tint], "%s: its half's light" % room.id)
		check(room.ambience != null and room.ambience == like.ambience, "%s: its half's sounds" % room.id)
		check(room.music != null and room.music == _rooms(&"rest")[0].music, "%s: the place's music" % room.id)
	check_equal(first.size(), 2, "a beach and a jungle")
	check((first[true] as RoomBase).ambient < (first[false] as RoomBase).ambient, "shade under the trees")


func test_the_place_has_its_own_sounds() -> void:
	for room: RoomBase in _rooms(&"fight"):
		for layer: AmbienceLayer in room.ambience.layers:
			check(_registry.get_sound(layer.sound) != null, "%s: %s has its file" % [room.id, layer.sound])
		for accent: AmbienceAccent in room.ambience.accents:
			for id: StringName in accent.sounds:
				check(_registry.get_sound(id) != null, "%s: %s has its file" % [room.id, id])


## The rooms that stand first have the sea, those that stand last have none: the beach leads to the jungle.
func test_the_sea_is_left_behind() -> void:
	for room: RoomBase in _rooms(&"fight"):
		if room.depth_from <= 0.0:
			check(not _in_jungle(room), "%s stands first: the sea" % room.id)
		if room.depth_to >= 1.0:
			check(_in_jungle(room), "%s stands last: the trees" % room.id)


## With every thicket standing, each foe's place, each player's and each doorway's landing is reached on
## foot from the first player's place.
func test_no_ring_of_thicket_is_shut() -> void:
	var with_thickets: int = 0
	for room: RoomBase in _rooms(&"fight"):
		var places: RoomPlaces = room.places()
		var shape: PieceShape = PieceShape.of_room(room)
		var solid: Array[Rect2] = shape.walls.duplicate()
		var props: Array[Resource] = places.placed_of(PropBase)
		for i in props.size():
			var prop := props[i] as PropBase
			with_thickets += 1 if prop.id == THICKET else 0
			if prop.ground_rect().has_area():
				solid.append(Rect2(places.placed_at_of(PropBase)[i] + prop.ground_rect().position, prop.ground_rect().size))
		var reached: Dictionary = _walked(solid, places.player_spawns[0], shape.size)
		var wanted: PackedVector2Array = places.enemy_spawns + places.player_spawns
		for socket in places.socket_at.size():
			wanted.append(shape.socket_at[socket] - shape.way_of(socket) * 32.0)
		for at: Vector2 in wanted:
			check(reached.has(Vector2i(at / CELL)), "%s: %s is walked to" % [room.id, at])
	check(with_thickets > 0, "thickets are found")


## The cells of `size` a body gets to from `from` past the `solid` rectangles.
func _walked(solid: Array[Rect2], from: Vector2, size: Vector2) -> Dictionary:
	var shut: Dictionary = {}
	for rect: Rect2 in solid:
		var grown: Rect2 = rect.grow(HALF_BODY)
		for x in range(floori(grown.position.x / CELL), ceili(grown.end.x / CELL)):
			for y in range(floori(grown.position.y / CELL), ceili(grown.end.y / CELL)):
				if grown.has_point((Vector2(x, y) + Vector2(0.5, 0.5)) * CELL):
					shut[Vector2i(x, y)] = true
	var room := Rect2i(Vector2i.ZERO, Vector2i(size / CELL))
	var found: Dictionary = {Vector2i(from / CELL): true}
	var next: Array[Vector2i] = [Vector2i(from / CELL)]
	while not next.is_empty():
		var at: Vector2i = next.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to: Vector2i = at + way
			if room.has_point(to) and not shut.has(to) and not found.has(to):
				found[to] = true
				next.append(to)
	return found


## What lies on the sand is part of the floor: baked with it, under all that stands, inside the room.
func test_what_lies_on_the_sand_is_baked_into_the_floor() -> void:
	var dressed: int = 0
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != &"shore" or room.scene == null:
			continue
		var layout: Node = own(room.build())
		var lying := layout.get_node_or_null(NodePath(BakeScript.LYING)) as Node2D
		if lying == null:
			continue
		dressed += 1
		GroundArtScript.wear_now(layout, _registry)
		check(BakeScript.bakeable(layout), "%s: its floor bakes" % room.id)
		check_equal(BakeScript.lying(layout).size(), lying.get_child_count(), "%s: all that lies there with it" % room.id)
		check_equal(lying.z_index, RoomBase.FLOOR_Z, "%s: at the floor's own height" % room.id)
		var within := Rect2(Vector2.ZERO, room.places().size).grow(-16.0)
		for thing: Sprite2D in BakeScript.lying(layout):
			if not String(thing.name).begins_with("PalmShade"):
				check(within.encloses(thing.transform * thing.get_rect()), "%s: %s lies inside the room" % [room.id, thing.name])
	check(dressed >= 5, "the beach's rooms are dressed (%d)" % dressed)


## A palm's shade starts at its foot however the room is mirrored (a sprite is moved, never flipped).
func test_a_palms_shade_starts_at_its_foot_in_a_mirrored_room() -> void:
	var seen: int = 0
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != BIOME or room.scene == null:
			continue
		for mirror in 4:
			var layout := own(room.build()) as Node2D
			var lying: Node = layout.get_node_or_null(NodePath(BakeScript.LYING))
			if lying == null:
				break
			layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i(mirror & 1, mirror >> 1))
			var extent: Vector2 = PieceShape.extent_of(layout)
			var feet := PackedVector2Array()
			for placed: Node in layout.get_node(^"Props").get_children():
				if String(placed.name).begins_with("Palm"):
					var at: Vector2 = (placed as Node2D).position
					feet.append(Vector2(extent.x - at.x if mirror & 1 else at.x, extent.y - at.y if mirror & 2 else at.y))
			MirroredArtScript.place(layout)
			for thing: Node in lying.get_children():
				if String(thing.name).begins_with("PalmShade"):
					var shade: Vector2 = (thing as Node2D).position
					check(Array(feet).any(func(foot: Vector2) -> bool: return foot.distance_to(shade) < 12.0), "%s mirrored %d: %s at a palm's foot" % [room.id, mirror, thing.name])
					seen += 1
	check(seen >= 12, "palms' shades seen (%d)" % seen)

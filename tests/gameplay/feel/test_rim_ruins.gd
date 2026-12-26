extends "res://tests/support/suite.gd"
## What stands along a floating room's rim (gameplay/feel/rim_ruins.gd, `RoomRim`): in every room that
## has a rim, laid any way up, each piece stands on the slab's own top lip or hangs from its bottom lip,
## clear of the doors, over no other piece and out of the way of every body; the same room looks the same
## each time; what is on the place's shared page draws from it; a layout is given its pieces once.
const RimRuinsScript := preload("res://gameplay/feel/rim_ruins.gd")
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SharedPageTask := preload("res://core/loading/shared_page_task.gd")
const CryptRim: RoomRim = preload("res://content/rooms/crypt/crypt_rim.tres")
const Arena02: PackedScene = preload("res://content/rooms/crypt/arena_02.tscn")

## A rim whose pieces are on its place's shared page (the crypt's vaults are too big for one).
const GardensRim: RoomRim = preload("res://content/rooms/gardens/gardens_rim.tres")
const Avenue: PackedScene = preload("res://content/rooms/gardens/gardens_avenue/gardens_avenue.tscn")
const PLACE: StringName = &"gardens"


func _rooms() -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in (root.get_node(^"/root/Registry") as RegistryScript).get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.rim != null:
			found.append(room)
	return found


## The pieces `room` has in the game, mirrored by `mirror` (`shape`).
func _spots(room: RoomBase, shape: PieceShape, mirror: int) -> Array:
	return RimRuinsScript.spots_of(shape, room.rim, hash(RimRuinsScript.key_of(room.scene.resource_path, mirror, room.rim)))


## The box piece `i` of `spots` covers.
func _box(spots: Array, i: int) -> Rect2:
	var picture: Texture2D = (spots[0] as Array[Texture2D])[i]
	var size: Vector2 = picture.get_size() / float(ArtDetail.of(picture))
	return Rect2((spots[1] as PackedVector2Array)[i] - size * 0.5, size)


func test_every_piece_stands_on_its_own_lip_clear_of_the_doors_any_way_up() -> void:
	var rooms: Array[RoomBase] = _rooms()
	check(rooms.size() > 20, "the crypt's rooms have a rim (%d)" % rooms.size())
	for room: RoomBase in rooms:
		var shape: PieceShape = PieceShape.of_room(room)
		for mirror: int in PieceShape.MIRRORINGS:
			var laid: PieceShape = shape.mirrored(mirror)
			var lips: Array[PackedFloat32Array] = RimRuinsScript.lips_of(laid)
			var spots: Array = _spots(room, laid, mirror)
			var pictures: Array[Texture2D] = spots[0]
			var w: int = ceili(laid.size.x / PieceShape.CELL)
			var blocked: PackedByteArray = laid.blocked_cells()
			var named: String = "%s mirrored %d" % [room.id, mirror]
			var hanging: int = 0
			for i in pictures.size():
				var box: Rect2 = _box(spots, i)
				var stands: bool = room.rim.standing.has(pictures[i])
				hanging += 0 if stands else 1
				for column in range(floori(box.position.x / 8.0), ceili(box.end.x / 8.0)):
					var lip: float = lips[0 if stands else 1][column]
					check(lip != RimRuinsScript.NONE, "%s: the slab under all of piece %d" % [named, i])
					var over: float = box.end.y - lip if stands else lip - box.position.y
					check(over >= 0.0 and over <= room.rim.uneven + RimRuinsScript.FOOT_IN + 1.0, "%s: piece %d on the lip, not on the floor (%.1f px in)" % [named, i, over])
					# And as the room grid has it: floor just inside that lip, dark just outside it.
					var inside: int = int(lip / PieceShape.CELL) if stands else int(lip / PieceShape.CELL) - 1
					check(blocked[inside * w + column] == 0, "%s: floor inside the lip at piece %d" % [named, i])
					check(blocked[(inside + (-1 if stands else 1)) * w + column] == 1, "%s: the dark past the lip at piece %d" % [named, i])
				for k in laid.sockets():
					var facing: int = RoomSocket.Facing.NORTH if stands else RoomSocket.Facing.SOUTH
					if laid.socket_facing[k] == facing:
						check(absf(laid.socket_at[k].x - box.get_center().x) >= RoomSocket.MOUTH * 0.5 + box.size.x * 0.5, "%s: piece %d clear of a door" % [named, i])
				for k in i:
					check(not box.grow(-0.5).intersects(_box(spots, k)), "%s: pieces %d and %d apart" % [named, k, i])
			check(hanging <= room.rim.hanging_most, "%s: no more steps down than told (%d)" % [named, hanging])


func test_most_rooms_have_something_on_their_rim() -> void:
	var bare := PackedStringArray()
	for room: RoomBase in _rooms():
		if (_spots(room, PieceShape.of_room(room), 0)[0] as Array).is_empty():
			bare.append(room.id)
	check(bare.size() <= 2, "rooms with a bare rim: %s" % [bare])


func test_a_laid_room_is_given_its_pieces_once_from_the_place_s_page_under_every_body() -> void:
	TexturePage.forget_shared()
	SharedPageTask.built = false
	SharedPageTask.build_now(root)
	var layout := own(Avenue.instantiate()) as Node2D
	var count: int = RimRuinsScript.lay(layout, GardensRim, PLACE)
	check(count >= 3, "the avenue's rim has pieces (%d)" % count)
	check_equal(RimRuinsScript.lay(layout, GardensRim, PLACE), 0, "none laid again on it")
	var holder := layout.get_node(NodePath(RimRuinsScript.HOLDER)) as Node2D
	check_equal(holder.get_child_count(), count, "each a sprite")
	check(holder.z_index < 0, "under the bodies")
	var page: Texture2D = TexturePage.pages_of(PLACE)[0]
	for sprite: Sprite2D in holder.get_children():
		check(sprite.texture is AtlasTexture and (sprite.texture as AtlasTexture).atlas == page, "%s drawn from the gardens' page" % sprite.name)
	RimRuinsScript._spots.clear()
	var again := own(Avenue.instantiate()) as Node2D
	RimRuinsScript.lay(again, GardensRim, PLACE)
	for i in count:
		check_equal((again.get_node(NodePath(RimRuinsScript.HOLDER)).get_child(i) as Sprite2D).position, (holder.get_child(i) as Sprite2D).position, "the same room, the same rim")
	TexturePage.forget_shared()
	SharedPageTask.built = false


## Through the bus, as Feel hears it: a room laid upside down has its walls on the lip that is its top
## now, and Feel's own ground part, which turns a mirrored room's art over, has not moved them.
func test_a_room_laid_upside_down_has_its_walls_on_its_own_top_lip() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var feel := own(FeelScript.new()) as FeelScript
	feel.events = bus
	feel.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	feel.registry = root.get_node(^"/root/Registry") as RegistryScript
	feel.drive_engine = false
	feel.preset = FeelPresetScript.new()
	root.add_child(feel)
	var layout := own(Arena02.instantiate()) as Node2D
	layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i(0, 1))
	root.add_child(layout)
	bus.room_built.emit(&"arena_02", 0, layout)
	ViewLater.run()
	var holder := layout.get_node_or_null(NodePath(RimRuinsScript.HOLDER)) as Node2D
	check(holder != null and holder.get_child_count() >= 3, "laid as the room was built")
	if holder == null:
		return
	var room := (root.get_node(^"/root/Registry") as RegistryScript).get_resource(&"rooms", &"arena_02") as RoomBase
	var spots: Array = _spots(room, PieceShape.of_room(room, PieceShape.MIRROR_Y), PieceShape.MIRROR_Y)
	check_equal(holder.get_child_count(), (spots[0] as Array).size(), "every piece of the upside-down room")
	check_equal(holder.position, Vector2.ZERO, "not moved as one")
	for i in holder.get_child_count():
		check_equal((holder.get_child(i) as Sprite2D).position, (spots[1] as PackedVector2Array)[i], "piece %d where the mirrored room has it" % i)


func test_a_rim_with_nothing_right_names_what_is_wrong() -> void:
	check(CryptRim.problems("crypt").is_empty(), "the crypt's rim: %s" % [CryptRim.problems("crypt")])
	var bad := RoomRim.new()
	bad.gap_least = 50.0
	bad.gap_most = 10.0
	bad.clear = 4.0
	check_equal(bad.problems("x").size(), 3, "no pictures, gaps the wrong way round, too near a door: %s" % [bad.problems("x")])

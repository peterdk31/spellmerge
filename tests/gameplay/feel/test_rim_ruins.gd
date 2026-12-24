extends "res://tests/support/suite.gd"
## What stands along a floating room's rim (gameplay/feel/rim_ruins.gd, `RoomRim`): in every room that
## has a rim, laid any way up, each piece stands on the slab's own top lip or hangs from its bottom lip,
## clear of the doors, over no other piece and out of the way of every body; the same room looks the same
## each time; all of it draws from the place's shared page; a layout is given its pieces once.
const RimRuinsScript := preload("res://gameplay/feel/rim_ruins.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SharedPageTask := preload("res://core/loading/shared_page_task.gd")
const CryptRim: RoomRim = preload("res://content/rooms/crypt/crypt_rim.tres")
const Arena02: PackedScene = preload("res://content/rooms/crypt/arena_02.tscn")

const PLACE: StringName = &"crypt"


func _rooms() -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in (root.get_node(^"/root/Registry") as RegistryScript).get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.rim != null:
			found.append(room)
	return found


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
			var spots: Array = RimRuinsScript.spots_of(laid, room.rim, hash([room.id, mirror]))
			var pictures: Array[Texture2D] = spots[0]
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
		if (RimRuinsScript.spots_of(PieceShape.of_room(room), room.rim, hash([room.id, 0]))[0] as Array).is_empty():
			bare.append(room.id)
	check(bare.size() <= 2, "rooms with a bare rim: %s" % [bare])


func test_a_laid_room_is_given_its_pieces_once_from_the_place_s_page_under_every_body() -> void:
	TexturePage.forget_shared()
	SharedPageTask.built = false
	SharedPageTask.build_now(root)
	var layout := own(Arena02.instantiate()) as Node2D
	var count: int = RimRuinsScript.lay(layout, CryptRim, PLACE)
	check(count >= 3, "the nave's rim has pieces (%d)" % count)
	check_equal(RimRuinsScript.lay(layout, CryptRim, PLACE), 0, "none laid again on it")
	var holder := layout.get_node(NodePath(RimRuinsScript.HOLDER)) as Node2D
	check_equal(holder.get_child_count(), count, "each a sprite")
	check(holder.z_index < 0, "under the bodies")
	var page: Texture2D = TexturePage.pages_of(PLACE)[0]
	for sprite: Sprite2D in holder.get_children():
		check(sprite.texture is AtlasTexture and (sprite.texture as AtlasTexture).atlas == page, "%s drawn from the crypt's page" % sprite.name)
	var again := own(Arena02.instantiate()) as Node2D
	RimRuinsScript.lay(again, CryptRim, PLACE)
	for i in count:
		check_equal((again.get_node(NodePath(RimRuinsScript.HOLDER)).get_child(i) as Sprite2D).position, (holder.get_child(i) as Sprite2D).position, "the same room, the same rim")
	TexturePage.forget_shared()
	SharedPageTask.built = false


func test_a_rim_with_nothing_right_names_what_is_wrong() -> void:
	check(CryptRim.problems("crypt").is_empty(), "the crypt's rim: %s" % [CryptRim.problems("crypt")])
	var bad := RoomRim.new()
	bad.gap_least = 50.0
	bad.gap_most = 10.0
	bad.clear = 4.0
	check_equal(bad.problems("x").size(), 3, "no pictures, gaps the wrong way round, too near a door: %s" % [bad.problems("x")])

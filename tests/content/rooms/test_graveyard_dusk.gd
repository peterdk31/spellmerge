extends "res://tests/support/suite.gd"
## The graveyard's last light (content/rooms/README.md, "The graveyard"; tools/graveyard_dusk.py): the
## sun has set in the north, so the wood, the sky, the strips and the wood's shades stay where they are
## however a room is laid, and the wood stands past the north edge alone.
const RegistryScript := preload("res://core/registry/registry.gd")
const RoomScan := preload("res://tests/content/rooms/room_scan.gd")
const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
const GIANT := ^"BehindGiant"
const FLIPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
## The lowest foot of a staff of the wood (a round room's edge falls away to its sides).
const FEET_MOST: float = 110.0


func _rooms() -> Array[RoomBase]:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var found: Array[RoomBase] = []
	for room: RoomBase in RoomScan.templates(registry):
		if room.biome == &"graveyard":
			found.append(room)
	return found


## Where the light of `layout` is: its wood's place, each strip's and shade's, and the light the stones'
## own long shades fall away from.
func _light(layout: Node) -> Dictionary[String, Vector2]:
	var found: Dictionary[String, Vector2] = {}
	found["Behind"] = (layout.get_node(NodePath(RoomScan.BEHIND)) as Node2D).position
	found["Sun"] = found["Behind"] + (layout.get_node(NodePath("%s/Sun" % RoomScan.BEHIND)) as Node2D).position
	for child: Node in layout.get_node("Lying").get_children():
		if String(child.name).begins_with("Dusk"):
			found[String(child.name)] = (child as Node2D).position
	return found


func test_the_light_stays_in_the_north_however_a_room_is_laid() -> void:
	var rooms: Array[RoomBase] = _rooms()
	check(rooms.size() >= 20, "the graveyard's rooms are found")
	for room in rooms:
		var as_drawn: Dictionary[String, Vector2] = _light(own(room.scene.instantiate()) as Node)
		check(as_drawn.size() > 3, "%s: light falls into it" % room.id)
		for flip in FLIPS:
			var layout := own(room.scene.instantiate()) as Node2D
			layout.set_meta(PieceShape.GROUND_MIRROR_META, flip)
			check(MirroredArtScript.place(layout), "%s %s: its other art is moved" % [room.id, flip])
			var laid: Dictionary[String, Vector2] = _light(layout)
			for part: String in as_drawn:
				check(laid[part].is_equal_approx(as_drawn[part]), "%s %s: %s stays at %s (%s)" % [room.id, flip, part, as_drawn[part], laid[part]])


func test_the_wood_stands_past_the_north_edge_under_the_floor() -> void:
	for room in _rooms():
		check(room.shade_light != null, "%s: its things throw long shades" % room.id)
		var layout := own(room.scene.instantiate()) as Node2D
		var behind := layout.get_node(NodePath(RoomScan.BEHIND)) as Sprite2D
		check(behind.texture == null and behind.z_index < (layout.get_node("Floor") as CanvasItem).z_index, "%s: behind the floor" % room.id)
		for piece: Node in behind.get_children():
			var sprite := piece as Sprite2D
			if sprite == null:
				continue
			var foot: float = behind.position.y + sprite.position.y + sprite.region_rect.size.y * sprite.scale.y * 0.5
			check(foot <= FEET_MOST, "%s: %s ends at the north edge (%.1f)" % [room.id, sprite.name, foot])


## The picture `sprite` draws of its texture's margins, in its layout.
func _drawn(sprite: Sprite2D) -> Rect2:
	var art := sprite.texture as AtlasTexture
	var corner: Vector2 = sprite.position + (art.margin.position - art.get_size() * 0.5) * sprite.scale
	return Rect2(corner, art.region.size * sprite.scale)


func test_a_giant_in_a_bay_is_only_its_foot_where_the_room_is_upside_down() -> void:
	var found: int = 0
	for room in _rooms():
		var layout := own(room.scene.instantiate()) as Node2D
		if not layout.has_node(GIANT):
			continue
		found += 1
		var size: Vector2 = PieceShape.of(layout).size
		var whole: Rect2 = _drawn(layout.get_node(GIANT) as Sprite2D)
		check(whole.position.y < 0.0 and (layout.get_node(GIANT) as Sprite2D).z_index < (layout.get_node("Floor") as CanvasItem).z_index, "%s: it rises past the north edge, behind the floor" % room.id)
		for flip in FLIPS:
			var laid := own(room.scene.instantiate()) as Node2D
			laid.set_meta(PieceShape.GROUND_MIRROR_META, flip)
			MirroredArtScript.place(laid)
			var now: Rect2 = _drawn(laid.get_node(GIANT) as Sprite2D)
			var across: float = size.x - whole.end.x if flip.x == 1 else whole.position.x
			check(absf(now.position.x - across) < 1.0, "%s %s: it stands over its foot (%.1f, %.1f)" % [room.id, flip, now.position.x, across])
			if flip.y == 0:
				check(is_equal_approx(now.position.y, whole.position.y), "%s %s: as high as it was" % [room.id, flip])
			else:
				check(now.position.y > 64.0 and now.end.y < size.y - 64.0, "%s %s: under the floor, out of sight (%s)" % [room.id, flip, now])
	check(found == 4, "the four rooms with a bay (%d)" % found)

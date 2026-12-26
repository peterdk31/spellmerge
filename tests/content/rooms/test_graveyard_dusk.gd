extends "res://tests/support/suite.gd"
## The graveyard's last light (content/rooms/README.md, "The graveyard"; tools/graveyard_dusk.py): the
## sun has set in the north, so the wood, the sky, the strips and the wood's shades stay where they are
## however a room is laid, and the wood stands past the north edge alone.
const RegistryScript := preload("res://core/registry/registry.gd")
const RoomScan := preload("res://tests/content/rooms/room_scan.gd")
const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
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

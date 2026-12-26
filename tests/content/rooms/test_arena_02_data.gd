extends "res://tests/support/suite.gd"
## The nave's data (content/rooms/crypt/arena_02, crypt rework CR4, docs/milestones/crypt-rework.md):
## a floating room drawn from its shape, its two colonnades `crypt_pillar` props and its two sockets;
## its landmark the sarcophagus in the middle of the nave (a low wall in its own `Walls`, drawn by a
## sprite of its box's size); the floor of its south-west
## aisle fallen in, a pit in the edge style `crypt_pit`, clear of every spawn and placement.

const GroundArtScript := preload("res://gameplay/feel/ground/ground_art.gd")
const RoomData := preload("res://content/rooms/crypt/arena_02.tres")
const RoomScan := preload("res://tests/content/rooms/room_scan.gd")

## How far every spawn stands from the pit: a body's width and more.
const SPAWN_CLEAR: float = 32.0

var room_root: Node


func before_each() -> void:
	room_root = own(GroundArtScript.worn((RoomData as RoomBase).scene.instantiate(), root)) as Node


func test_resource_has_an_id_a_scene_and_spawns() -> void:
	var room: RoomBase = RoomData
	check_equal(room.id, &"arena_02", "the id")
	check_equal(room.places().player_spawns.size(), 4, "player spawns")
	check(room.places().enemy_spawns.size() >= 4, "at least four enemy spawns")


func test_it_is_a_floating_room_drawn_from_its_shape() -> void:
	check_equal(RoomScan.floating_room_problems(RoomData as RoomBase, room_root, 8), PackedStringArray(), "a floating room with its two colonnades")


## The sarcophagus: one low wall of the room's own `Walls`, its sprite its box's size.
func test_a_sarcophagus_stands_in_its_middle() -> void:
	var walls: Node = room_root.get_node_or_null("Walls")
	var sprite: Sprite2D = walls.get_node_or_null("Sarcophagus") as Sprite2D if walls != null else null
	check(sprite != null, "the sarcophagus is drawn on the room's Walls")
	if sprite == null:
		return
	var box: Rect2 = RoomScan.sprite_rect(sprite)
	check(RoomScan.wall_rects(room_root).has(box), "it is a wall of its sprite's size: %s" % box)


## The pit: holes in the ground's own `Holes` body, all in the south-west aisle, every spawn well
## clear of them, and ringed by floor: no wall touches a hole, so its lip and its rim are
## the pit's own and never the slab's edge (a body falls into a pit, never off the edge). A prop's ground
## on open floor is test_template_layout.gd's.
func test_its_south_west_aisle_has_fallen_into_a_pit() -> void:
	var ground: Node = room_root.get_node("Floor")
	var holes: Array[Rect2] = RoomPlaces.hole_rects(room_root)
	check(not holes.is_empty(), "it has a pit")
	check(ground.get_node_or_null("Holes") != null, "its holes are the ground's own")
	var size: Vector2 = (RoomData as RoomBase).places().size
	var places: RoomPlaces = (RoomData as RoomBase).places()
	var spawns: PackedVector2Array = places.player_spawns + places.enemy_spawns
	for hole in holes:
		check(hole.end.x <= size.x * 0.25 and hole.position.y >= size.y * 0.5, "the hole %s lies in the south-west aisle" % hole)
		for point in spawns:
			check(not hole.grow(SPAWN_CLEAR).has_point(point), "the spawn %s stands clear of the hole %s" % [point, hole])
	var walls: Array[Rect2] = RoomPlaces.wall_rects(room_root)
	for hole in holes:
		for wall in walls:
			check(not hole.grow(8.0).intersects(wall.grow(-0.5)), "the hole %s has floor between it and the wall %s" % [hole, wall])
	for hole in holes:
		check(RoomScan.shaft_shown(ground, hole), "one sees down its shaft at %s" % hole)

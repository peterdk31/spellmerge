extends "res://tests/support/suite.gd"
## The castle's lit rooms (docs/milestones/wizards-castle.md, CS4b; content/rooms/README.md, "The castle's halls"):
## Under the Table, the Library, the Broom Cupboard and the Stairs, each a trial of its own. Read as they are laid.

const RegistryScript := preload("res://core/registry/registry.gd")
const CatScript := preload("res://gameplay/feel/sleeping_cat.gd")
const HandScript := preload("res://gameplay/feel/reaching_hand.gd")
const EyesScript := preload("res://gameplay/feel/watching_eyes.gd")
const BakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")

const ROOMS: Dictionary[StringName, StringName] = {&"castle_table": &"table_trial", &"castle_library": &"library_trial", &"castle_cupboard": &"cupboard_trial", &"castle_stairs": &"stairs_trial"}
const FIGHTS: Array[StringName] = [&"castle_table", &"castle_library"]
## The most of a room's flames (docs/milestones/wizards-castle.md: what the lights cost on the web).
const LIGHTS: int = 12
## How wide a step's way up is: four abreast.
const ABREAST: float = 112.0

var _registry: RegistryScript = null


func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _room(id: StringName) -> RoomBase:
	return _registry.get_resource(&"rooms", id) as RoomBase


func _layout(id: StringName) -> Node:
	return own(_room(id).scene.instantiate()) as Node


func _in_group(layout: Node, group: StringName) -> int:
	var found: int = 0
	for node: Node in layout.find_children("*", "", true, false):
		found += 1 if node.is_in_group(group) else 0
	return found


## What lies on the floor is cut off at its edge by the bake alone (a picture cut by a region keeps a room from it).
func test_each_floor_can_be_baked() -> void:
	for id: StringName in ROOMS:
		check(BakeScript.bakeable(_layout(id)), "%s's floor is baked, and what lies on it ends with it" % id)


## They have a painted north, so they are never laid upside down, and a doorway to the south the near side's edge leaves open.
func test_each_is_upright_with_an_open_doorway_south() -> void:
	for id: StringName in ROOMS:
		check(_room(id).upright, "%s is never laid upside down" % id)
		var layout: Node = _layout(id)
		var south := layout.get_node_or_null(^"SocketSouth") as RoomSocket
		check(south != null and south.facing == RoomSocket.Facing.SOUTH, "%s has a doorway south" % id)
		if south == null:
			continue
		var mouth := Rect2(south.position.x - RoomSocket.MOUTH * 0.5, south.position.y, RoomSocket.MOUTH, 24.0)
		for node: Node in layout.get_node(^"Lying").get_children():
			var edge := node as Sprite2D
			if edge != null and not edge.is_in_group(&"on_floor"):
				check(not (edge.transform * edge.get_rect()).grow(-0.1).intersects(mouth), "%s: %s leaves the doorway open" % [id, edge.name])


func test_each_is_a_lit_room_of_a_trial_run() -> void:
	for id: StringName in ROOMS:
		var room: RoomBase = _room(id)
		check(room != null and not room.dark_hall and room.shade_light != null, "%s: lit, and what stands throws a long shade" % id)
		var run := _registry.get_resource(&"runs", ROOMS[id]) as RunDefinition
		check(run != null and run.trial, "%s: from the developer menu" % id)
		check(run != null and run.biomes.size() == 1 and run.biomes[0].start_room == id and room.kinds.has(run.biomes[0].start_kind), "%s: that run is this room" % id)


func test_every_flame_burns_from_the_start_and_there_are_no_more_than_a_room_may_have() -> void:
	for id: StringName in ROOMS:
		var layout: Node = _layout(id)
		var lights: int = _in_group(layout, LightSpot.GROUP)
		for node: Node in layout.get_node(^"Props").get_children():
			var prop := node.get("prop") as PropBase
			if String(prop.id).begins_with("castle_stick"):
				lights += 1
				check_equal(node.get("starts") as StringName, &"lit", "%s: %s" % [id, node.name])
			elif prop.id == &"castle_lamp":
				lights += 1
		check(lights >= 3 and lights <= LIGHTS, "%s: %d lights" % [id, lights])


func test_the_fights_have_places_for_foes_and_the_others_none() -> void:
	for id: StringName in ROOMS:
		var foes: Node = _layout(id).get_node_or_null(^"EnemySpawns")
		check_equal(foes != null and foes.get_child_count() >= 6, FIGHTS.has(id), "%s: where foes stand up" % id)


func test_each_has_what_lives_in_it() -> void:
	check_equal(_in_group(_layout(&"castle_table"), HandScript.GROUP), 1, "his hand")
	check_equal(_in_group(_layout(&"castle_library"), CatScript.GROUP), 1, "the cat")
	check_equal(_in_group(_layout(&"castle_stairs"), EyesScript.EYES), 1, "the clock's face")


## Four things hang under their names; one hook is empty, and only its plate is still polished for somebody.
func test_the_cupboard_has_a_name_under_every_hook_and_the_old_brooms_is_empty() -> void:
	var lying: Node = _layout(&"castle_cupboard").get_node(^"Lying")
	var hung: PackedFloat32Array = []
	var plates: Dictionary[float, String] = {}
	var empty: float = -1.0
	for node: Node in lying.get_children():
		var sprite := node as Sprite2D
		var art: String = NearPicture.file_of(sprite.texture).get_file()
		if art.begins_with("hung_"):
			hung.append(sprite.position.x)
		elif art.begins_with("hook_empty"):
			empty = sprite.position.x
		elif art.begins_with("plate_"):
			plates[sprite.position.x] = art
	check_equal(plates.size(), hung.size() + 1, "a name for each and one more")
	for x in hung:
		check(plates.has(x), "a name under what hangs at %s" % x)
	check(plates.get(empty, "").begins_with("plate_old_broom"), "the empty hook is the Old Broom's")


## Each step's front is a wall but for one way up, wide enough for four; what one gets up by lies in it.
func test_every_step_of_the_stairs_has_one_way_up_four_abreast() -> void:
	var layout: Node = _layout(&"castle_stairs")
	var steps: Dictionary[float, Array] = {}
	for node: Node in layout.get_node(^"Walls").get_children():
		if node is CollisionShape2D:
			var shape := node as CollisionShape2D
			var rect := Rect2(shape.position - (shape.shape as RectangleShape2D).size * 0.5, (shape.shape as RectangleShape2D).size)
			steps.get_or_add(rect.position.y, []).append(rect)
	check_equal(steps.size(), 6, "two flights of three")
	var ways: Array[Rect2] = []
	for node: Node in layout.get_node(^"Lying").get_children():
		var sprite := node as Sprite2D
		if sprite.name.begins_with("StairScarf") or sprite.name.begins_with("StairBooks"):
			ways.append(Rect2(sprite.position - sprite.texture.get_size() * 0.25, sprite.texture.get_size() * 0.5))
	for y: float in steps:
		var fronts: Array = steps[y]
		check_equal(fronts.size(), 2, "step at %s: a front either side" % y)
		fronts.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
		var way := Rect2((fronts[0] as Rect2).end.x, y, (fronts[1] as Rect2).position.x - (fronts[0] as Rect2).end.x, (fronts[0] as Rect2).size.y)
		check(way.size.x >= ABREAST, "step at %s: %s wide" % [y, way.size.x])
		check(ways.any(func(up: Rect2) -> bool: return up.grow(1.0).encloses(way.grow_individual(-8.0, 0.0, -8.0, 0.0))), "step at %s: something lies in its way up" % y)


func test_its_wall_is_its_own_art_and_no_void() -> void:
	for id: StringName in ROOMS:
		check_equal(PieceShape.ground_wall_rects(_layout(id)).size(), 0, "%s: the painted wall counts as no void" % id)

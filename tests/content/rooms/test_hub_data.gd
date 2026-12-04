extends "res://tests/support/suite.gd"
## The hub room (content/rooms/hub, docs/milestones/online-lobby.md, L1): a small, bare island
## floating in the void (hub awakening HA4, docs/milestones/hub-awakening.md, "The layout of the small
## island": its ground drawn from a shape, hub rework HR2, about 25 by 17 tiles, no cracks), the void
## round it all holes (HR-H2: a body falls in; a fall there costs nothing), the great rune circle in
## the middle (the run starter, hub awakening HA3: "the stone" in the rules' names), the Runekeeper on
## the landing north of it with the four spawns, the Armory's stands west, three dummies east, the
## fire pit (unlit) south-west and the multiplayer altar south-east, the joiners' spawns between them,
## each place a few steps from the next, all placed in its scene (props W8a: `RoomPlaces`); no premade
## staff and no prop yard (hub awakening HA-C: the cheat code gives the staffs). No scripts; the
## circle's art lies round its area in every state; nothing starts on the stone or in a wall.

const RoomData := preload("res://content/rooms/hub/hub.tres")
const RoomScan := preload("res://tests/content/rooms/room_scan.gd")

## Half the size of a body (a wizard, a dummy), in pixels.
const BODY_RADIUS: float = 12.0

var room_root: Node


func before_each() -> void:
	room_root = own((RoomData as RoomBase).scene.instantiate()) as Node


func _room() -> RoomBase:
	return RoomData as RoomBase


## The void's rectangles: the room's holes (the void round the island, HR-H2) and any
## walls (none: the island has no wall).
func _void_rects() -> Array[Rect2]:
	var found: Array[Rect2] = RoomScan.wall_rects(room_root)
	found.append_array(RoomPlaces.hole_rects(room_root))
	return found


## A body standing at `point`.
func _body(point: Vector2) -> Rect2:
	return Rect2(point - Vector2.ONE * BODY_RADIUS, Vector2.ONE * BODY_RADIUS * 2.0)


func test_resource_is_the_hub_where_a_fall_costs_nothing() -> void:
	var room: RoomBase = _room()
	check_equal(room.id, &"hub", "the id")
	check(room.scene != null, "the room has a scene")
	check_equal(room.places().player_spawns.size(), 4, "player spawns")
	check_equal(room.places().placed_at_of(EnemyBase).size(), 3, "three dummies")
	check(room.places().enemy_spawns.is_empty(), "no enemy spawns: no fight there")
	check(room.stand_up_after > 0.0, "a downed wizard stands up by itself in the hub")
	check(room.falls_free, "a fall into a hole costs nothing in the hub (HR-H2)")
	check(HubRules.area_of(room.places(), HubRules.ROLE_RUN_START).has_area(), "it has a teleporter stone")
	for dummy: EnemyBase in room.places().placed_of(EnemyBase):
		check_equal(dummy.id, &"training_dummy", "a training dummy")
	check_equal(room.places().problems(), PackedStringArray(), "every stand-in and zone has its data")


func test_the_other_rooms_have_no_stone_and_down_for_good() -> void:
	for path: String in ["res://content/rooms/crypt/arena_01.tres", "res://content/rooms/crypt/arena_02.tres"]:
		var room: RoomBase = load(path) as RoomBase
		check(not HubRules.area_of(room.places(), HubRules.ROLE_RUN_START).has_area(), "%s has no stone" % room.id)
		check(not HubRules.area_of(room.places(), HubRules.ROLE_PARTY_ALTAR).has_area(), "%s has no altar" % room.id)
		check(room.stand_up_after < 0.0, "%s downs for good" % room.id)


func test_scene_has_no_scripts() -> void:
	check_equal(RoomScan.scripts_below(room_root), 0, "scripts in the scene")


## The prop of `id` the room stands, and where its feet are (null and INF when it has none).
func _prop(id: StringName) -> PropBase:
	for data: PropBase in _room().places().placed_of(PropBase):
		if data.id == id:
			return data
	return null


func _prop_at(id: StringName) -> Vector2:
	var places: RoomPlaces = _room().places()
	for i in places.of_kind(PropBase):
		if (places.placed[i] as PropBase).id == id:
			return places.placed_at[i]
	return Vector2.INF


## Where layer `layer` of a prop whose feet are at `feet` is drawn (its bottom middle on the feet,
## moved by its offset).
func _layer_rect(layer: PropLayer, feet: Vector2) -> Rect2:
	var size := Vector2(layer.frame_size())
	return Rect2(feet + layer.offset - Vector2(size.x * 0.5, size.y), size)


## The run starter is a prop (props W8): the great rune circle (hub awakening HA3, in the stone's
## place), the one Flow lights, stood on where its own area is (W8b, the stone's 96 x 96), asleep at
## first; its art centred on its area in every look, wider than it (136 across, its glyph ring round
## the area), its lit runes on the floor over its carving, its column of light standing in it (the
## pillar on the floor, its veil of sparks over the bodies) and its mote mask never drawn; walked onto (it blocks nothing), invincible,
## and its lit look plays the stone's cue. Round it, room for its art: no wall under it.
func test_the_rune_circle_is_a_prop_on_its_area() -> void:
	var circle: PropBase = _prop(&"rune_circle")
	check(circle != null, "the room stands the great rune circle")
	if circle == null:
		return
	var feet: Vector2 = _prop_at(&"rune_circle")
	var area: Rect2 = HubRules.area_of(_room().places(), HubRules.ROLE_RUN_START)
	check_equal(area, Rect2(feet - Vector2(48, 48), Vector2(96, 96)), "the stone's 96 x 96 round its feet")
	check_equal(circle.states.list[0].state_id, HubRules.ASLEEP, "it starts asleep")
	check(circle.states.state_at(HubRules.LIT) >= 0 and circle.states.state_at(HubRules.UNLIT) >= 0, "it can be lit and go out")
	for state in circle.states.list:
		check(not state.blocks, "%s: walked onto" % state.state_id)
		var look: PropStateLook = circle.look_of(state.state_id)
		check(look != null, "%s has a look" % state.state_id)
		if look == null:
			continue
		var art: Rect2 = _layer_rect(look.layers[0], feet)
		check_equal(art.get_center(), area.get_center(), "%s: its carving centred on its area" % state.state_id)
		check(art.encloses(area), "%s: and round it" % state.state_id)
		for layer in look.layers:
			if layer.drawn == PropLayer.Drawn.HIDDEN:
				check(layer.has_mask(), "%s: a hidden layer is a mote mask" % state.state_id)
				continue
			var drawn_at: Rect2 = _layer_rect(layer, feet)
			check_equal(drawn_at.get_center().x, area.get_center().x, "%s: every layer centred on it" % state.state_id)
			if layer.frame_size() == look.layers[0].frame_size():
				check_equal(layer.drawn, PropLayer.Drawn.ON_FLOOR, "%s: its lit runes on the floor" % state.state_id)
				check_equal(drawn_at, art, "%s: and on its carving" % state.state_id)
			elif layer.drawn != PropLayer.Drawn.OVER_BODIES:
				check(art.has_point(drawn_at.end - Vector2(0.5, 0.5)), "%s: its column stands in it" % state.state_id)
	check(circle.invincible and circle.role == HubRules.ROLE_RUN_START, "invincible, the hub's run_start")
	check_equal(circle.look_of(HubRules.LIT).cue, &"stone_lit", "it plays the stone's cue as it lights")
	check_equal(circle.look_of(HubRules.UNLIT).cue, &"", "and none as it goes out")
	var drawn: Rect2 = _layer_rect(circle.look_of(HubRules.ASLEEP).layers[0], feet)
	for wall: Rect2 in _void_rects():
		check(not wall.intersects(drawn), "its art lies on the island, clear of %s" % wall)


## No rack and no prop yard (hub awakening HA-C, the owner's answer 5: "The chest code should give the
## staffs. They should not be in the hub", and no demo props): the hub places no item, every prop it
## places means something to the game (a `PropBase.role`, or the campfire, which the awakening's fire
## ring lights: hub awakening HA4), and it has no zone.
func test_the_hub_has_no_rack_staff_and_no_yard_prop() -> void:
	var places: RoomPlaces = _room().places()
	for i in places.placed.size():
		var thing: Resource = places.placed[i]
		check(thing is not StaffItem and ItemKinds.kind_of(thing) == &"", "no item lies in the hub: %s" % thing.resource_path)
		var prop := thing as PropBase
		if prop != null:
			check(prop.role != &"" or prop.id == &"fire_pit", "%s means something to the hub (no yard prop; the campfire, ring 4's to light)" % prop.id)
	for name: StringName in places.zone_names:
		check_equal(name, &"", "no named zone")


## The room's ground is drawn from its shape (hub rework HR2, tools/ground_shape.py): the room's
## `Floor` is the generated ground scene, its art opaque wherever a body may stand.
func _floor_image() -> Image:
	var floor_sprite := room_root.get_node_or_null("Floor") as Sprite2D
	return floor_sprite.texture.get_image() if floor_sprite != null and floor_sprite.texture != null else null


## Whether the floor's art is opaque at `point` (a body may stand there).
static func _ground_at(image: Image, point: Vector2) -> bool:
	var x: int = floori(point.x)
	var y: int = floori(point.y)
	return x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height() and image.get_pixel(x, y).a > 0.5


## The walls as a set of 8 px cells (a cell is in it when its middle is in a wall), so a check of
## thousands of cells does not walk every wall.
func _wall_cells(walls: Array[Rect2]) -> Dictionary:
	var cells: Dictionary = {}
	for wall: Rect2 in walls:
		var x: float = floorf(wall.position.x / 8.0) * 8.0
		while x < wall.end.x:
			var y: float = floorf(wall.position.y / 8.0) * 8.0
			while y < wall.end.y:
				if wall.has_point(Vector2(x + 4.0, y + 4.0)):
					cells[Vector2i(int(x / 8.0), int(y / 8.0))] = true
				y += 8.0
			x += 8.0
	return cells


func test_the_room_is_large_and_the_void_round_the_island_is_holes() -> void:
	var size: Vector2 = RoomPlaces.read(room_root).size
	check(size.x >= 1280.0 and size.y >= 800.0, "a large room: %s" % size)
	var floor_sprite := room_root.get_node_or_null("Floor") as Sprite2D
	check(floor_sprite != null, "the room's Floor is its drawn ground")
	if floor_sprite == null:
		return
	check_equal(floor_sprite.z_index, RoomBase.FLOOR_Z, "its floor under the marks")
	check_equal(floor_sprite.texture.get_size(), size, "the ground's art is the whole room")
	var image: Image = _floor_image()
	check_equal(RoomScan.wall_rects(room_root).size(), 0, "no wall: the void is holes (question 9)")
	var walls: Dictionary = _wall_cells(RoomScan.wall_rects(room_root))
	var holes: Dictionary = _wall_cells(RoomPlaces.hole_rects(room_root))
	check(holes.size() > 1000, "the void is holes (%d cells)" % holes.size())
	# Every 8-pixel cell of the room is floor, wall or hole, exactly one: the way off the island is a fall.
	var bad: int = 0
	for cy in int(size.y / 8.0):
		for cx in int(size.x / 8.0):
			var cell := Vector2i(cx, cy)
			var kinds: int = (1 if _ground_at(image, Vector2(cx * 8 + 4, cy * 8 + 4)) else 0) + (1 if walls.has(cell) else 0) + (1 if holes.has(cell) else 0)
			if kinds != 1:
				bad += 1
	check_equal(bad, 0, "cells that are not exactly one of floor, wall or hole")


func test_a_rooms_size_follows_nested_walls() -> void:
	# A wall body under a moved node: its rectangle counts where it really is.
	var layout := own(Node2D.new()) as Node2D
	var group := Node2D.new()
	group.position = Vector2(700.0, 500.0)
	layout.add_child(group)
	var body := StaticBody2D.new()
	body.collision_layer = RoomBase.WALL_LAYER
	body.position = Vector2(100.0, 50.0)
	group.add_child(body)
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(64.0, 32.0)
	shape.shape = box
	shape.position = Vector2(32.0, 16.0)
	body.add_child(shape)
	check_equal(RoomPlaces.read(layout).size, Vector2(864.0, 582.0), "the wall's far corner, through every parent")


func test_nothing_starts_in_a_wall_or_on_the_stone() -> void:
	var walls: Array[Rect2] = _void_rects()
	var stone: Rect2 = HubRules.area_of(_room().places(), HubRules.ROLE_RUN_START)
	for point: Vector2 in _room().places().player_spawns:
		check(not stone.intersects(_body(point)), "player spawn %s is off the stone, so a joiner puts it out" % point)
		for wall: Rect2 in walls:
			check(not wall.intersects(_body(point)), "player spawn %s is clear of the wall %s" % [point, wall])
	for point: Vector2 in _room().places().placed_at_of(EnemyBase):
		check(not stone.intersects(_body(point)), "dummy %s is off the stone" % point)
		for wall: Rect2 in walls:
			check(not wall.intersects(_body(point)), "dummy %s is clear of the wall %s" % [point, wall])
	for wall: Rect2 in walls:
		check(not wall.intersects(stone.grow(BODY_RADIUS)), "the stone has room round it (wall %s)" % wall)


## The island's edge gives off motes (a `MoteSource` line, props W7; the owner's pick, "A, mixed elements";
## hub rework HR2: drawn with the ground): the hidden rim node `Rim`, a sound look whose kind exists, in
## the elements' palette ramps in bands along it (the seam's), its points clockwise round the floor so
## every stretch has the ground on its right and the void on its left (all but a few at sharp corners,
## where a line through every fourth pixel of the edge cuts across).
func test_the_rim_of_motes_runs_round_the_island() -> void:
	var line := room_root.find_child("Rim", true, false) as Line2D
	check(line != null and line.is_in_group(MoteSource.GROUP), "the rim, a mote source")
	if line == null:
		return
	check(not line.visible and line.closed, "a hidden, closed Line2D")
	var look: MoteSource = MoteSource.of(line)
	check(look != null and look.problems(false).is_empty(), "a sound MoteSource")
	check(look != null and look.from == MoteSource.From.LINE and look.points.is_empty(), "a line along the node's own points")
	if look == null:
		return
	check(ResourceLoader.exists("res://content/motes/%s.tres" % look.kind), "its kind %s is a mote kind" % look.kind)
	check_equal(look.colours, [&"fire", &"spark", &"arc", &"ice", &"void"] as Array[StringName], "the elements' five materials")
	check(look.band_length > 0.0, "in bands along the rim, as its seam is drawn")
	var image: Image = _floor_image()
	var bad: int = 0
	var points: PackedVector2Array = line.points
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var mid: Vector2 = (a + b) * 0.5
		var way: Vector2 = (b - a).normalized()
		var left := Vector2(way.y, -way.x)
		if _ground_at(image, mid + left * 3.0) or not _ground_at(image, mid - left * 3.0):
			bad += 1
	check(points.size() > 500, "a rim all round a large island (%d points)" % points.size())
	check(bad * 50 <= points.size(), "stretches without the void on their left and ground on their right: %d of %d" % [bad, points.size()])
	for node: Node in room_root.find_children("*", "", true, false):
		if node.is_in_group(MoteSource.GROUP):
			var source: MoteSource = MoteSource.of(node)
			check(source != null and source.problems(MoteSource.art_of(node) != null).is_empty(), "%s is a sound source" % node.name)


func test_the_dummies_stand_together_away_from_the_stone() -> void:
	var spawns: PackedVector2Array = _room().places().placed_at_of(EnemyBase)
	var centre: Vector2 = HubRules.area_of(_room().places(), HubRules.ROLE_RUN_START).get_center()
	for i in spawns.size():
		check(spawns[i].distance_to(centre) > 160.0, "dummy %s is off to one side" % spawns[i])
		for j in range(i + 1, spawns.size()):
			var gap: float = spawns[i].distance_to(spawns[j])
			check(gap >= BODY_RADIUS * 4.0 and gap <= 160.0, "dummies %s and %s stand together, apart" % [spawns[i], spawns[j]])


func test_the_altar_stands_on_the_island() -> void:
	var altar: PropBase = _prop(&"hub_altar")
	check(altar != null, "the room stands the hub's altar")
	if altar == null:
		return
	check(altar.invincible and altar.role == HubRules.ROLE_PARTY_ALTAR, "invincible, the hub's party_altar")
	for state in altar.states.list:
		check(not state.blocks and not state.hittable, "%s: walked onto, never hit" % state.state_id)
	var area: Rect2 = _layer_rect(altar.look_of(altar.states.list[0].state_id).layers[0], _prop_at(&"hub_altar"))
	check(not area.intersects(HubRules.area_of(_room().places(), HubRules.ROLE_RUN_START)), "the altar is not the stone")
	check_equal(area, HubRules.area_of(_room().places(), HubRules.ROLE_PARTY_ALTAR), "the altar's art covers the altar (where A opens the room)")
	for wall: Rect2 in _void_rects():
		check(not wall.intersects(area), "the altar is clear of the wall %s" % wall)


## A joining machine's wizards arrive between the campfire and the altar, south of the circle (online
## lobby, decision 4; hub awakening HA4, "The layout of the small island"): a spawn for each seat, on
## the island, within 96 units of the circle's area (about a second's walk), clear of the walls, the
## stone, the altar (where A opens the room) and each other.
func test_joiners_arrive_south_of_the_circle() -> void:
	var room: RoomBase = _room()
	check_equal(room.places().joiner_spawns.size(), 4, "one for each seat")
	var walls: Array[Rect2] = _void_rects()
	var stone: Rect2 = HubRules.area_of(room.places(), HubRules.ROLE_RUN_START)
	for i in room.places().joiner_spawns.size():
		var point: Vector2 = room.places().joiner_spawns[i]
		check(not HubRules.area_of(room.places(), HubRules.ROLE_PARTY_ALTAR).intersects(_body(point)), "joiner spawn %s is off the altar" % point)
		check(point.y > stone.end.y, "joiner spawn %s is south of the circle" % point)
		check(point.x > _prop_at(&"fire_pit").x and point.x < _prop_at(&"hub_altar").x, "joiner spawn %s is between the campfire and the altar" % point)
		check(not stone.intersects(_body(point)), "joiner spawn %s is off the stone" % point)
		for wall: Rect2 in walls:
			check(not wall.intersects(_body(point)), "joiner spawn %s is clear of the wall %s" % [point, wall])
		for j in range(i + 1, room.places().joiner_spawns.size()):
			check(not _body(point).intersects(_body(room.places().joiner_spawns[j])), "joiner spawns %s and %s do not overlap" % [point, room.places().joiner_spawns[j]])
	for path: String in ["res://content/rooms/crypt/arena_01.tres", "res://content/rooms/crypt/arena_02.tres"]:
		check((load(path) as RoomBase).places().joiner_spawns.is_empty(), "%s has none: a joiner comes in away from danger" % path)


# --- The small island (hub awakening HA4) --------------------------------------------------------

## How far a point is from a rectangle (0 inside it).
static func _distance_to_rect(point: Vector2, rect: Rect2) -> float:
	return point.distance_to(point.clamp(rect.position, rect.end))


## Every spawn, player and joiner, is a step from the run starter: within 96 units of the circle's area
## (about a second at a wizard's 90 px a second: death to a new run stays about 3 seconds, "Nothing waits
## for the dark"), and every player spawn within 64 of the Runekeeper, on the landing with it.
func test_every_spawn_is_a_step_from_the_circle_and_the_runekeeper() -> void:
	var places: RoomPlaces = _room().places()
	var stone: Rect2 = HubRules.area_of(places, HubRules.ROLE_RUN_START)
	var keeper: Vector2 = _prop_at(&"runekeeper")
	check(keeper.is_finite(), "the Runekeeper stands in the hub")
	var spawns := PackedVector2Array()
	spawns.append_array(places.player_spawns)
	spawns.append_array(places.joiner_spawns)
	check_equal(spawns.size(), 8, "four player spawns and four joiners'")
	for point: Vector2 in spawns:
		check(_distance_to_rect(point, stone) <= 96.0, "spawn %s within 96 of the circle's area (%.0f)" % [point, _distance_to_rect(point, stone)])
	for point: Vector2 in places.player_spawns:
		check(point.distance_to(keeper) <= 64.0, "player spawn %s within 64 of the Runekeeper (%.0f)" % [point, point.distance_to(keeper)])
		check(point.y > keeper.y, "and south of it, on the landing")
		check(not _prop_body(&"runekeeper").intersects(_body(point)), "player spawn %s clear of the Runekeeper's body" % point)


## The rectangle the body of the prop of `id` fills where it stands (its `size` round its feet and offset).
func _prop_body(id: StringName) -> Rect2:
	var prop: PropBase = _prop(id)
	var feet: Vector2 = _prop_at(id)
	return Rect2(feet + prop.offset - prop.size * 0.5, prop.size)


## The Runekeeper on the landing, in its middle north of the circle, asleep (smoulder: the awakening's
## start); the fire pit placed unlit (ring 3's fire lights it by its own rule); the Armory's four stands
## together west of the circle; each on the island, clear of the void, off the circle's area.
func test_the_runekeeper_the_fire_pit_and_the_armory_stand_in_their_places() -> void:
	var stone: Rect2 = HubRules.area_of(_room().places(), HubRules.ROLE_RUN_START)
	var keeper: PropBase = _prop(&"runekeeper")
	check(keeper != null and keeper.role == PropBase.ROLE_GUIDE, "the Runekeeper, the hub's guide")
	if keeper == null:
		return
	check_equal(keeper.states.list[0].state_id, &"smoulder", "it starts asleep")
	var at: Vector2 = _prop_at(&"runekeeper")
	check(absf(at.x - stone.get_center().x) < 1.0 and at.y < stone.position.y, "north of the circle, in line with it: %s" % at)
	var pit: PropBase = _prop(&"fire_pit")
	check(pit != null, "the fire pit stands in the hub")
	if pit != null:
		check_equal(pit.states.list[0].state_id, &"unlit", "placed unlit")
	var stands: PackedVector2Array = PackedVector2Array()
	var places: RoomPlaces = _room().places()
	for i in places.of_kind(PropBase):
		if (places.placed[i] as PropBase).role == &"armory_stand":
			stands.append(places.placed_at[i])
	check_equal(stands.size(), 4, "the Armory's four stands")
	for point: Vector2 in stands:
		check(point.x < stone.position.x, "stand %s west of the circle" % point)
		for other: Vector2 in stands:
			check(point.distance_to(other) <= 128.0, "stands %s and %s together" % [point, other])
	var walls: Array[Rect2] = _void_rects()
	for id: StringName in [&"runekeeper", &"fire_pit", &"armory_stand", &"hub_altar"]:
		for i in places.of_kind(PropBase):
			var prop := places.placed[i] as PropBase
			if prop.id != id:
				continue
			var art: Rect2 = _layer_rect(prop.look_of(prop.states.list[0].state_id).layers[0], places.placed_at[i])
			check(not art.intersects(stone) or id == &"runekeeper" and not _prop_body(id).intersects(stone), "%s at %s off the circle's area" % [id, places.placed_at[i]])
			for wall: Rect2 in walls:
				check(not wall.intersects(art), "%s at %s: its art on the island, clear of %s" % [id, places.placed_at[i], wall])


## The island is small (about 25 by 17 tiles of floor, one outline, no cracks: the owner's answer 22,
## "remove the edge rifts for now"), every place of the shape file (the field's rings round each) on
## its floor at the thing it rings, and the room's only holes the void round the island: every hole
## cell is joined to the room's border through hole cells (no hole inside the island).
func test_the_island_is_small_with_no_cracks_and_its_places_on_its_floor() -> void:
	var shape: Dictionary = (load("res://content/rooms/hub/hub.shape.json") as JSON).data
	check_equal((shape["outlines"] as Array).size(), 1, "one outline")
	check_equal((shape.get("cracks", []) as Array).size(), 0, "no cracks")
	var image: Image = _floor_image()
	var used: Rect2i = image.get_used_rect()
	check(absf(used.size.x / 32.0 - 25.0) <= 1.5 and absf(used.size.y / 32.0 - 17.0) <= 1.5, "about 25 by 17 tiles: %s" % (Vector2(used.size) / 32.0))
	var things: Dictionary = {
		&"circle": _prop_at(&"rune_circle"), &"landing": _prop_at(&"runekeeper"), &"campfire": _prop_at(&"fire_pit"),
		&"altar": _prop_at(&"hub_altar"), &"armory": _mean(_placed_at_role(&"armory_stand")),
		&"training": _mean(_room().places().placed_at_of(EnemyBase)),
	}
	for place: Dictionary in shape["places"]:
		var at := Vector2(place["at"][0], place["at"][1])
		check(_ground_at(image, at), "the %s's place %s is on the floor" % [place["name"], at])
		var thing: Vector2 = things.get(StringName(place["name"]), Vector2.INF)
		# A prop's place is its feet; the Armory's and the training ring's the middle of their bodies.
		var near: float = 12.0 if place["name"] in ["armory", "training"] else 1.0
		check(thing.is_finite() and thing.distance_to(at) <= near, "the %s's rings round it (%s, the place %s)" % [place["name"], thing, at])
	check_equal(things.size(), (shape["places"] as Array).size(), "a place for each")
	var size: Vector2 = RoomPlaces.read(room_root).size
	var columns: int = int(size.x / 8.0)
	var rows: int = int(size.y / 8.0)
	var holes: Dictionary = _wall_cells(RoomPlaces.hole_rects(room_root))
	var reached: Dictionary = {}
	var frontier: Array[Vector2i] = []
	for cell: Vector2i in holes:
		if cell.x == 0 or cell.y == 0 or cell.x == columns - 1 or cell.y == rows - 1:
			reached[cell] = true
			frontier.append(cell)
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if holes.has(next) and not reached.has(next):
				reached[next] = true
				frontier.append(next)
	check_equal(reached.size(), holes.size(), "every hole is the void round the island (%d of %d reached from the border)" % [reached.size(), holes.size()])


func _placed_at_role(role: StringName) -> PackedVector2Array:
	var found := PackedVector2Array()
	var places: RoomPlaces = _room().places()
	for i in places.of_kind(PropBase):
		if (places.placed[i] as PropBase).role == role:
			found.append(places.placed_at[i])
	return found


static func _mean(points: PackedVector2Array) -> Vector2:
	if points.is_empty():
		return Vector2.INF
	var sum := Vector2.ZERO
	for point: Vector2 in points:
		sum += point
	return sum / float(points.size())


## The hub is never drawn mirrored (hub awakening HA4: its field's runes are painted into its baked
## art): no run's pool names it (no room kind) and it names no shape to be drawn again at layout.
func test_the_hub_is_never_drawn_mirrored() -> void:
	check(_room().kinds.is_empty(), "no room kind: no run's pool names the hub")
	check(_room().ground_shape == null, "it keeps its baked ground, never drawn at layout")


## No candle, lantern or decor stands in the hub (hub awakening, "What stands in the hub"): every prop
## it places has a role.
func test_no_candle_stands_in_the_hub() -> void:
	for prop: PropBase in _room().places().placed_of(PropBase):
		check(not String(prop.id).contains("candle") and not String(prop.id).contains("lantern"), "no %s" % prop.id)

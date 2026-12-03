extends "res://tests/support/suite.gd"
## The hub room (content/rooms/hub, docs/milestones/online-lobby.md, L1): a large island floating
## in the void (its ground drawn from a shape: hub rework HR2), the void round it and its cracks all
## holes (HR-H2: a body falls in; a fall there costs nothing), the great rune circle in the middle (the
## run starter, hub awakening HA3: "the stone" in the rules' names), three dummies together off to
## one side and the multiplayer altar, both props (props W8: content/props/rune_circle, hub_altar), the prop yard and the rack of premade staffs (items I6; the two showcase
## builds of crypt rework CR-S among them), all placed in its scene (props W8a: `RoomPlaces`). No
## scripts; the circle's art lies round its area in every state; nothing starts on the stone or in a
## wall; the yard is open floor; the rack lies on open floor.

const RoomData := preload("res://content/rooms/hub/hub.tres")
const RoomScan := preload("res://tests/content/rooms/room_scan.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")

## Half the size of a body (a wizard, a dummy), in pixels.
const BODY_RADIUS: float = 12.0

var room_root: Node


func before_each() -> void:
	room_root = own((RoomData as RoomBase).scene.instantiate()) as Node


func _room() -> RoomBase:
	return RoomData as RoomBase


## The void's rectangles: the room's holes (the void round the island and its cracks, HR-H2) and any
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
## pillar on the floor, its veil of sparks over the bodies) and its mote mask never drawn; walked onto (it blocks nothing), invincible, never in the yard,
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
	check(circle.invincible and circle.role == HubRules.ROLE_RUN_START, "invincible, the hub's run_start (so never in the yard)")
	check_equal(circle.look_of(HubRules.LIT).cue, &"stone_lit", "it plays the stone's cue as it lights")
	check_equal(circle.look_of(HubRules.UNLIT).cue, &"", "and none as it goes out")
	var drawn: Rect2 = _layer_rect(circle.look_of(HubRules.ASLEEP).layers[0], feet)
	for wall: Rect2 in _void_rects():
		check(not wall.intersects(drawn), "its art lies on the island, clear of %s" % wall)


## The yard (props W8): open floor on the island, clear of the walls, the stone, the altar and
## every spawn, with room round it.
func test_the_prop_yard_is_open_floor() -> void:
	var room: RoomBase = _room()
	var yard: Rect2 = room.places().zone(FlowScript.ZONE_PROP_YARD)
	check(yard.has_area(), "the hub has a prop yard")
	check(yard.size.x >= 256.0 and yard.size.y >= 96.0, "room for a row of props and to try spells: %s" % yard)
	for wall: Rect2 in _void_rects():
		check(not wall.intersects(yard), "clear of the wall %s" % wall)
	check(not yard.intersects(HubRules.area_of(room.places(), HubRules.ROLE_RUN_START).grow(32.0)), "clear of the stone")
	check(not yard.intersects(HubRules.area_of(room.places(), HubRules.ROLE_PARTY_ALTAR).grow(32.0)), "clear of the altar")
	for spawns: PackedVector2Array in [room.places().player_spawns, room.places().joiner_spawns, room.places().placed_at_of(EnemyBase)]:
		for point: Vector2 in spawns:
			check(not yard.intersects(_body(point).grow(32.0)), "clear of the spawn %s" % point)
	for other: String in ["res://content/rooms/crypt/arena_01.tres", "res://content/rooms/crypt/arena_02.tres"]:
		check(not (load(other) as RoomBase).places().zone(FlowScript.ZONE_PROP_YARD).has_area(), "%s has none" % other)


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
	check_equal(RoomScan.wall_rects(room_root).size(), 0, "no wall: the void is holes, the same void as in the cracks (question 9)")
	var walls: Dictionary = _wall_cells(RoomScan.wall_rects(room_root))
	var holes: Dictionary = _wall_cells(RoomPlaces.hole_rects(room_root))
	check(holes.size() > 1000, "the void and the cracks are holes (%d cells)" % holes.size())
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
			check(source != null and source.problems(false).is_empty(), "%s is a sound source" % node.name)


func test_the_dummies_stand_together_away_from_the_stone() -> void:
	var spawns: PackedVector2Array = _room().places().placed_at_of(EnemyBase)
	var centre: Vector2 = HubRules.area_of(_room().places(), HubRules.ROLE_RUN_START).get_center()
	for i in spawns.size():
		check(spawns[i].distance_to(centre) > 200.0, "dummy %s is off to one side" % spawns[i])
		for j in range(i + 1, spawns.size()):
			var gap: float = spawns[i].distance_to(spawns[j])
			check(gap >= BODY_RADIUS * 4.0 and gap <= 160.0, "dummies %s and %s stand together, apart" % [spawns[i], spawns[j]])


func test_the_altar_stands_on_the_island() -> void:
	var altar: PropBase = _prop(&"hub_altar")
	check(altar != null, "the room stands the hub's altar")
	if altar == null:
		return
	check(altar.invincible and altar.role == HubRules.ROLE_PARTY_ALTAR, "invincible, the hub's party_altar (so never in the yard)")
	for state in altar.states.list:
		check(not state.blocks and not state.hittable, "%s: walked onto, never hit" % state.state_id)
	var area: Rect2 = _layer_rect(altar.look_of(altar.states.list[0].state_id).layers[0], _prop_at(&"hub_altar"))
	check(not area.intersects(HubRules.area_of(_room().places(), HubRules.ROLE_RUN_START)), "the altar is not the stone")
	check_equal(area, HubRules.area_of(_room().places(), HubRules.ROLE_PARTY_ALTAR), "the altar's art covers the altar (where A opens the room)")
	for wall: Rect2 in _void_rects():
		check(not wall.intersects(area), "the altar is clear of the wall %s" % wall)


## A joining machine's wizards arrive beside the altar (online lobby, decision 4): a spawn for each
## seat, on the island, clear of the walls, the stone, the altar (where A opens the room) and each
## other.
func test_joiners_arrive_beside_the_altar() -> void:
	var room: RoomBase = _room()
	check_equal(room.places().joiner_spawns.size(), 4, "one for each seat")
	var walls: Array[Rect2] = _void_rects()
	for i in room.places().joiner_spawns.size():
		var point: Vector2 = room.places().joiner_spawns[i]
		check(not HubRules.area_of(room.places(), HubRules.ROLE_PARTY_ALTAR).intersects(_body(point)), "joiner spawn %s is off the altar" % point)
		check(point.distance_to(HubRules.area_of(room.places(), HubRules.ROLE_PARTY_ALTAR).get_center()) < 128.0, "joiner spawn %s is beside it" % point)
		check(not HubRules.area_of(room.places(), HubRules.ROLE_RUN_START).intersects(_body(point)), "joiner spawn %s is off the stone" % point)
		for wall: Rect2 in walls:
			check(not wall.intersects(_body(point)), "joiner spawn %s is clear of the wall %s" % [point, wall])
		for j in range(i + 1, room.places().joiner_spawns.size()):
			check(not _body(point).intersects(_body(room.places().joiner_spawns[j])), "joiner spawns %s and %s do not overlap" % [point, room.places().joiner_spawns[j]])
	for path: String in ["res://content/rooms/crypt/arena_01.tres", "res://content/rooms/crypt/arena_02.tres"]:
		check((load(path) as RoomBase).places().joiner_spawns.is_empty(), "%s has none: a joiner comes in away from danger" % path)


## The rack (items I6): the Wild star, and under it one row of the premade builds RACK_STEP apart,
## the two showcase builds of crypt rework CR-S at its ends, each on open floor: a body taking one
## stands clear of every hole, the stone, the altar and the yard.
const RACK_STEP: float = 64.0
const RACK_ROW: Array[StringName] = [&"patient_sentry", &"glacier_engine", &"hammer_of_the_faithless", &"corpse_bloom", &"death_from_every_sky", &"the_mutiny", &"frostfire_cascade"]


func test_the_rack_is_one_row_on_open_floor() -> void:
	var places: RoomPlaces = _room().places()
	var row: Array[Vector2] = []
	var ids: Array[StringName] = []
	for i in places.placed.size():
		var item := places.placed[i] as StaffItem
		if item == null:
			continue
		var at: Vector2 = places.placed_at[i]
		for hole: Rect2 in _void_rects():
			check(not hole.intersects(_body(at)), "%s at %s is clear of the hole %s" % [item.id, at, hole])
		check(not _body(at).intersects(HubRules.area_of(places, HubRules.ROLE_RUN_START)), "%s is off the stone" % item.id)
		check(not _body(at).intersects(HubRules.area_of(places, HubRules.ROLE_PARTY_ALTAR)), "%s is off the altar" % item.id)
		check(not _body(at).intersects(places.zone(FlowScript.ZONE_PROP_YARD)), "%s is out of the yard" % item.id)
		if RACK_ROW.has(item.id):
			row.append(at)
			ids.append(item.id)
	check_equal(ids, RACK_ROW, "the premade builds lie in one row, in this order")
	for i in range(1, row.size()):
		check_equal(row[i] - row[i - 1], Vector2(RACK_STEP, 0.0), "%s lies %d px right of %s" % [ids[i], int(RACK_STEP), ids[i - 1]])


## The rack's normal staffs (the owner, 2026-11-20, on #891: real, balanced builds beside the crazy
## ones, so players and bots have real choices): one row RACK_STEP apart ending left of the Wild
## star, each on a starter staff (a starter's mana and a cooldown, never the dev staff).
const NORMAL_ROW: Array[StringName] = [&"twin_bolt", &"frost_seeker", &"firebolt", &"wild_star"]


func test_the_normal_staffs_lie_in_a_row_by_the_wild_star() -> void:
	var places: RoomPlaces = _room().places()
	var row: Array[Vector2] = []
	var ids: Array[StringName] = []
	for i in places.placed.size():
		var item := places.placed[i] as StaffItem
		if item == null or not NORMAL_ROW.has(item.id):
			continue
		row.append(places.placed_at[i])
		ids.append(item.id)
		if item.id != &"wild_star":
			check(item.staff.cooldown > 0.0 and item.staff.max_mana <= 100.0, "%s is a fair staff" % item.id)
	check_equal(ids, NORMAL_ROW, "the normal staffs lie in one row, in this order, the Wild star last")
	for i in range(1, row.size()):
		check_equal(row[i] - row[i - 1], Vector2(RACK_STEP, 0.0), "%s lies %d px right of %s" % [ids[i], int(RACK_STEP), ids[i - 1]])

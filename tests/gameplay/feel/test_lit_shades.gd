extends "res://tests/support/suite.gd"
## The long shades of a room that names its light (gameplay/feel/lit_shades.gd, shade_rooms.gd, shade_pictures.gd):
## which way they fall, that they follow their things without a jump, and end with the floor. Where they lie on floor and
## bodies is test_shade_field.gd's, what the shader draws of it tests/screenshots/shot_long_shades.gd's; a prop's own
## easing test_prop_look.gd's.

const LitShadesScript := preload("res://gameplay/feel/lit_shades.gd")
const RoomsScript := preload("res://gameplay/feel/shade_rooms.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const STONE: Texture2D = preload("res://content/props/tombstone_ring/intact@2x.png")

var _shades: LitShadesScript = null


func before_each() -> void:
	CastShade.take_changed()
	_shades = LitShadesScript.new()
	root.add_child(_shades)
	own(_shades)


func _light(away: float = 0.0) -> ShadeLight:
	var light := ShadeLight.new()
	light.long = 2.0
	light.away = away
	return light


## A room 400 by 300 whose floor ends 40 px short of its right side, a light burning at each of `points`,
## laid as its number `number` at `at`, mirrored by `flip`; `own_way`: a way with walls and light of its own.
func _lay(light: ShadeLight, points: Array[Vector2] = [], at: Vector2 = Vector2.ZERO, flip: Vector2i = Vector2i.ZERO, number: int = 0, own_way: bool = false) -> Node2D:
	var layout := Node2D.new()
	own(layout)
	layout.position = at
	if flip != Vector2i.ZERO:
		layout.set_meta(PieceShape.GROUND_MIRROR_META, flip)
	var ground := Node2D.new()
	ground.name = String(PieceShape.GROUND_NODE)
	layout.add_child(ground)
	var body := StaticBody2D.new()
	ground.add_child(body)
	for wall: Rect2 in [Rect2(360, 0, 40, 300), Rect2(0, 292, 400, 8)]:
		var side := CollisionShape2D.new()
		side.shape = RectangleShape2D.new()
		(side.shape as RectangleShape2D).size = wall.size
		side.position = wall.get_center()
		body.add_child(side)
	for point in points:
		var marker := Marker2D.new()
		marker.position = point
		marker.add_to_group(ShadeLight.GROUP)
		layout.add_child(marker)
	var room := RoomBase.new()
	room.shade_light = light
	room.own_way = own_way
	_shades.lay(number, room, layout)
	return layout


func _thing(at: Vector2, height: float = 30.0, art: Texture2D = null) -> CastShade:
	var shade := CastShade.new()
	shade.ground = Rect2(-10, -10, 20, 10)
	shade.art = art
	shade.height = height
	shade.position = at
	root.add_child(shade)
	own(shade)
	return shade


func _of(node: CastShade) -> LitShadesScript.Shade:
	return _shades._of[node.get_instance_id()][0]


## How dark the shade of `node` is at its foot, as its row has it.
func _dark(node_id: int) -> float:
	var found: Array = _shades._of.get(node_id, [])
	return 0.0 if found.is_empty() else _number(found[0] as LitShadesScript.Shade, 12)


## Number `at` of the row of `shade` (shade_rows.gd, "A row").
func _number(shade: LitShadesScript.Shade, at: int) -> float:
	return _shades.rows[shade.row * LitShadesScript.RowsScript.WIDE + at]


## A way that goes in under a room's north wall stands in its own light to its end, whichever of the two is laid first; the
## room's floor stays where it is.
func test_a_way_under_a_rooms_wall_lies_in_its_own_light() -> void:
	var sun: ShadeLight = _light()
	var moon: ShadeLight = _light()
	var rooms: RoomsScript = _shades.rooms
	for way_first: bool in [false, true]:
		_shades.clear()
		for way: bool in [way_first, not way_first]:
			if way:
				_lay(moon, [] as Array[Vector2], Vector2(0, -60), Vector2i.ZERO, 1, true)
			else:
				_lay(sun, [Vector2(200, 250)] as Array[Vector2], Vector2(0, 200))
		var said: String = "the way first" if way_first else "the room first"
		var room: RoomsScript.LitRoom = rooms.rooms[0]
		check(rooms.room_at(Vector2(100, 230)).light == moon, "%s: under the wall it is the way's" % said)
		check(rooms.room_at(Vector2(100, 260)).light == sun, "%s: past it the room's" % said)
		check_equal(room.box, Rect2(0, 240, 400, 260), "%s: the room's own part" % said)
		check_equal(rooms.rooms[1].box, Rect2(0, -60, 400, 300), "%s: the way is whole" % said)
		# (Each is 38 cells high: the room's is five shorter from the top, its foot where it was.)
		check_equal([room.floor_size.y, rooms.rooms[1].floor_size.y], [33, 38], "%s: five cells of its floor are the way's" % said)
		var at: int = room.index * RoomsScript.ROW
		check_equal(Array(rooms.rows.slice(at, at + 4)), [0.0, 240.0, 400.0, 500.0], "%s: as the shader reads it" % said)
		check_equal(rooms.rows[at + RoomsScript.R_FLOOR_AT + 1], float(room.floor_at.y), "%s: its floor too" % said)


func test_a_thing_throws_a_shade_only_where_a_light_is_named() -> void:
	var thing := _thing(Vector2(100, 100))
	_shades.step(0.1)
	check_equal(_shades.count(), 0, "no room has a light")
	_lay(_light())
	_shades.step(0.1)
	check_equal(_shades.count(), 1, "its room is laid with one")
	_thing(Vector2(900, 100))
	_shades.step(0.1)
	check_equal(_shades.count(), 1, "one in a room without a light: none")
	for x: float in [900.0, 100.0, 900.0]:
		thing.position.x = x
		thing.force_update_transform()
		for n in 10:
			_shades.step(0.1)
		check_equal(_shades.count(), 1 if x < 400.0 else 0, "pushed to %s: that room's" % x)


func test_shades_run_away_from_the_light_in_every_mirroring() -> void:
	for flip: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		_shades.clear()
		var at := Vector2(1000, 500)
		_lay(_light(), [Vector2(100, 20)] as Array[Vector2], at, flip)
		var bank: Vector2 = at + Vector2(300.0 if flip.x != 0 else 100.0, 20.0)
		var thing := _thing(at + Vector2(200, 150))
		_shades.step(0.1)
		var shade: LitShadesScript.Shade = _of(thing)
		check(shade.light.is_equal_approx(bank), "%s: the light is mirrored across, and stays in the north (%s, %s)" % [flip, shade.light, bank])
		var end: Vector2 = (shade.quad[2] + shade.quad[3]) * 0.5
		check((end - thing.position).normalized().dot(bank.direction_to(thing.position)) > 0.98, "%s: and the shade runs away from it" % flip)
		thing.free()
		_shades.step(0.1)


func test_a_skys_shades_keep_their_way_and_fan_out_when_it_is_near() -> void:
	_lay(_light(), [], Vector2.ZERO, Vector2i(1, 1))
	var left := _thing(Vector2(60, 100))
	var right := _thing(Vector2(300, 100))
	_shades.step(0.1)
	for thing: CastShade in [left, right]:
		var quad: PackedVector2Array = _of(thing).quad
		var way: Vector2 = ((quad[2] + quad[3]) - (quad[0] + quad[1])).normalized()
		check(way.distance_to(Vector2(0, 1)) < 0.05, "endlessly far, mirrored: straight down (%s)" % way)
	_shades.clear()
	_lay(_light(400.0))
	_shades.step(0.1)
	check(_of(left).quad[2].x < 80.0 and _of(right).quad[3].x > 280.0, "near: apart")
	check(_of(left).light.is_equal_approx(_of(right).light), "from one place")


func test_a_skys_way_is_mirrored_across_alone() -> void:
	for flip: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		for away: float in [0.0, 5000.0]:
			_shades.clear()
			var light: ShadeLight = _light(away)
			light.way = Vector2(1, 1)
			_lay(light, [], Vector2.ZERO, flip)
			var thing := _thing(Vector2(200, 150))
			_shades.step(0.1)
			var way: Vector2 = _of(thing).light.direction_to(thing.position)
			check(way.distance_to(Vector2(-1.0 if flip.x != 0 else 1.0, 1.0).normalized()) < 0.02, "%s, %s off: south, its sideways part mirrored (%s)" % [flip, away, way])
			thing.free()
			_shades.step(0.1)


func test_a_way_that_stays_is_mirrored_in_no_room() -> void:
	for flip: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		_shades.clear()
		var light: ShadeLight = _light()
		light.way = Vector2(1.5, 0.5)
		light.stays = true
		_lay(light, [], Vector2.ZERO, flip)
		var thing := _thing(Vector2(200, 150))
		_shades.step(0.1)
		check(_of(thing).way.is_equal_approx(light.way.normalized()), "%s: the one moon over all rooms (%s)" % [flip, _of(thing).way])
		thing.free()
		_shades.step(0.1)


## Under an endless light every shade is the same wherever it lies: its box, carried along the ground by its height.
func test_an_endless_lights_shade_is_its_box_carried_along() -> void:
	var light: ShadeLight = _light()
	light.way = Vector2(1.5, 0.5)
	light.long = Vector2(1.5, 0.5).length()
	light.stays = true
	_lay(light)
	var near := _thing(Vector2(60, 60), 24.0)
	var far := _thing(Vector2(260, 200), 24.0)
	_shades.step(0.1)
	var one: PackedVector2Array = _of(near).quad
	var two: PackedVector2Array = _of(far).quad
	for n in 4:
		check((one[n] - near.position).distance_to(two[n] - far.position) < 0.01, "the same in both places")
	for corner: Vector2 in [Vector2(-9.9, -9.9), Vector2(9.9, -9.9), Vector2(9.9, -0.1), Vector2(-9.9, -0.1)]:
		check(Geometry2D.is_point_in_polygon(near.position + corner + Vector2(1.5, 0.5) * 24.0, one), "its top's shade is in the quad (%s)" % corner)


func test_a_shape_that_lies_under_its_foot_too_begins_before_it() -> void:
	_lay(_light())
	var thing := _thing(Vector2(100, 100), 40.0, STONE)
	thing.below = 0.25
	_shades.step(0.1)
	var quad: PackedVector2Array = _of(thing).quad
	check(minf(quad[0].y, quad[1].y) <= 100.0 - 20.0 + 0.01, "a quarter of its height, twice as long on the ground (%s)" % quad)


func test_a_light_of_its_own_moves_its_shade_alone() -> void:
	_lay(_light(), [Vector2(50, 20), Vector2(350, 20)] as Array[Vector2])
	var still := _thing(Vector2(60, 100))
	var walks := CastShade.new()
	walks.ground = Rect2(-10, -10, 20, 10)
	walks.height = 30.0
	walks.light = Vector2(250, 40)
	walks.position = Vector2(250, 150)
	root.add_child(walks)
	own(walks)
	for n in 10:
		_shades.step(0.1)
	check_equal(_shades._of[walks.get_instance_id()].size(), 1, "one shade, from its own light")
	var before: PackedVector2Array = _of(still).quad
	for n in 5:
		walks.light = Vector2(250 + n * 10, 40)
		_shades._take_changes()
		check(_of(walks).light == walks.light, "it follows its light")
		check(not _shades._unwritten.has(_of(still).row), "the still one is not worked out again")
		_shades.step(0.1)
	check_equal(_of(still).quad, before, "the still one lies as it did")


## Each spot a box's shade reaches, tried by walking to the light, is in its quad.
func test_a_quad_holds_all_of_its_shade() -> void:
	_lay(_light(), [Vector2(100, 20)] as Array[Vector2])
	for at: Vector2 in [Vector2(104, 80), Vector2(200, 40), Vector2(300, 200), Vector2(20, 60)]:
		var thing := _thing(at)
		_shades.step(0.1)
		var shade: LitShadesScript.Shade = _of(thing)
		var sides: PackedVector2Array = LitShadesScript.sides_of(shade.ground, shade.light)
		var out: int = 0
		for across in 11:
			var from: Vector2 = sides[0].lerp(sides[1], across / 10.0)
			for along in 11:
				var spot: Vector2 = from + shade.light.direction_to(from) * 60.0 * along / 10.0
				out += 0 if Geometry2D.is_point_in_polygon(spot, shade.quad) else 1
		check_equal(out, 0, "at %s" % at)
		for corner: Vector2 in [shade.ground.position, shade.ground.end, Vector2(shade.ground.end.x, shade.ground.position.y), Vector2(shade.ground.position.x, shade.ground.end.y)]:
			var one: Vector2 = shade.light.direction_to(sides[0])
			var two: Vector2 = shade.light.direction_to(sides[1])
			var own: Vector2 = shade.light.direction_to(corner)
			check(one.cross(own) >= -0.0001 and own.cross(two) >= -0.0001, "no corner is seen past its sides")


func test_a_shade_comes_goes_and_comes_back_without_a_jump() -> void:
	_lay(_light())
	var thing := _thing(Vector2(100, 100))
	var id: int = thing.get_instance_id()
	var last: float = 0.0
	for n in 30:
		_shades.step(LitShadesScript.FADE / 20.0)
		check(absf(_dark(id) - last) < 0.2, "it comes smoothly")
		last = _dark(id)
	check_equal(last, 1.0, "whole")
	thing.visible = false
	for n in 14:
		_shades.step(LitShadesScript.FADE / 20.0)
		check(absf(_dark(id) - last) < 0.2, "hidden, it goes smoothly")
		last = _dark(id)
	check(last > 0.0 and last < 1.0, "half gone")
	thing.visible = true
	_shades.step(LitShadesScript.FADE / 20.0)
	check(absf(_dark(id) - last) < 0.2, "shown again half way, it comes back from there")
	for n in 30:
		_shades.step(LitShadesScript.FADE / 20.0)
	check_equal(_dark(id), 1.0, "whole again")
	thing.free()
	_shades.step(LitShadesScript.FADE / 20.0)
	check(_dark(id) > 0.9, "its thing is gone: not at once")
	for n in 30:
		_shades.step(LitShadesScript.FADE / 20.0)
	check_equal(_shades.count(), 0, "then no more")


func test_a_frame_in_which_nothing_changes_does_nothing() -> void:
	_lay(_light())
	var thing := _thing(Vector2(100, 100))
	for n in 10:
		_shades.step(0.1)
	var written: int = _shades.written
	var placed: int = _shades.placed
	for n in 10:
		_shades.step(0.1)
	check_equal([_shades.written, _shades.placed], [written, placed], "no row written, no quad put anew")
	thing.height = 12.0
	_shades.step(0.1)
	check_equal(_number(_of(thing), 10), 24.0, "shorter: its row alone")
	check_equal([_shades.written, _shades.placed], [written + 1, placed], "one row, its quad as it was")


func test_a_gone_shades_row_is_the_next_ones() -> void:
	_lay(_light())
	var gone := _thing(Vector2(100, 100))
	_thing(Vector2(200, 100))
	_shades.step(0.1)
	var row: int = _of(gone).row
	gone.free()
	for n in 3:
		_shades.step(LitShadesScript.FADE)
	check_equal(_shades.room_of[row], -1, "gone: a free row")
	var next := _thing(Vector2(300, 100))
	_shades.step(0.1)
	check_equal([_of(next).row, _shades.room_of.size()], [row, 2], "the next takes it")
	check_equal(_shades.quads.slice(row * 4, row * 4 + 4), _of(next).quad, "with its own corners")
	check_equal(_shades.room_of[row], 0, "in its room")


func test_many_new_ones_come_a_few_a_frame() -> void:
	_lay(_light())
	for n in LitShadesScript.NEW_A_FRAME + 3:
		_thing(Vector2(20 + n * 30, 100))
	var swapped := _thing(Vector2(20, 200))
	swapped.replaces = true
	_shades.step(0.1)
	check_equal(_shades.count(), LitShadesScript.NEW_A_FRAME + 1, "some, and one that takes another's place at once")
	_shades.step(0.1)
	check_equal(_shades.count(), LitShadesScript.NEW_A_FRAME + 4, "then the rest")


func test_a_thing_between_two_lights_throws_two() -> void:
	_lay(_light(), [Vector2(50, 100), Vector2(350, 100)] as Array[Vector2])
	var thing := _thing(Vector2(100, 100))
	_shades.step(0.1)
	var both: Array = _shades._of[thing.get_instance_id()]
	check_equal(both.size(), 2, "one a light")
	check(both[0].share > both[1].share and is_equal_approx(both[0].share + both[1].share, 1.0), "the nearer's the darker")


func test_a_things_shade_answers_to_its_rooms_flames() -> void:
	var light: ShadeLight = _light()
	light.flames = true
	_lay(light)
	var thing := _thing(Vector2(150, 100))
	_shades.step(0.1)
	check_equal(_shades.count(), 0, "nothing burns yet")
	var spots: Array[Marker2D] = []
	for x: float in [100.0, 300.0]:
		var spot := Marker2D.new()
		spot.position = Vector2(x, 60)
		LightSpot.mark(spot, 1000.0, 1.0, 0.0, Color.WHITE)
		spot.set_meta(LightSpot.FOOT, Vector2(0, 40))
		root.add_child(own(spot))
		spots.append(spot)
	for n in 10:
		_shades.step(0.1)
	var both: Array = _shades._of[thing.get_instance_id()]
	check_equal(both.size(), 2, "one a flame")
	check(both[0].share > 0.8 and both[1].share < 0.2, "the nearer's the darker (%s, %s)" % [both[0].share, both[1].share])
	spots[0].free()
	var most: float = 0.0
	for n in 60:
		var was := Vector2(both[0].share, both[1].share)
		_shades.step(1.0 / 60.0)
		most = maxf(most, maxf(absf(both[0].share - was.x), absf(both[1].share - was.y)))
	check(most < 0.1, "it hands its shade over softly (%s)" % most)
	check(both[0].share == 0.0 and is_equal_approx(both[1].share, 1.0), "the other's alone (%s, %s)" % [both[0].share, both[1].share])


func test_the_floors_picture_is_clear_past_its_edge() -> void:
	_lay(_light())
	var lit: LitShadesScript.RoomsScript.LitRoom = _shades.rooms.rooms[0]
	var page: Image = _shades.rooms.page
	check_equal(lit.floor_size, Vector2i(50, 38), "a cell each 8 px")
	check_equal(page.get_pixelv(lit.floor_at + Vector2i(44, 10)).r, 1.0, "the floor's last cell")
	check_equal(page.get_pixelv(lit.floor_at + Vector2i(45, 10)).r, 0.0, "the edge")
	check_equal(page.get_pixelv(lit.floor_at - Vector2i.ONE).r, 0.0, "and round it")
	_lay(_light(), [], Vector2(400, 0), Vector2i(1, 0), 1)
	var mirrored: LitShadesScript.RoomsScript.LitRoom = _shades.rooms.rooms[1]
	page = _shades.rooms.page
	check_equal(page.get_pixelv(mirrored.floor_at + Vector2i(4, 10)).r, 0.0, "mirrored: the edge on the other side")
	check_equal(page.get_pixelv(mirrored.floor_at + Vector2i(5, 10)).r, 1.0, "and the floor from there")


func test_a_shape_is_its_arts_own_pixels() -> void:
	_lay(_light())
	var stone := _thing(Vector2(100, 100), 34.0, STONE)
	_thing(Vector2(200, 100), 34.0, STONE)
	_shades.step(0.1)
	check_equal(_shades.pictures._shapes.size(), 1, "one picture for both")
	var shape: LitShadesScript.PicturesScript.Shape = _of(stone).shape
	var page: Image = _shades.pictures.page
	var hole: int = 0
	var middle: int = shape.on_page.position.x + shape.on_page.size.x / 2
	for y in shape.on_page.size.y / 2:
		hole += 1 if page.get_pixel(middle, shape.on_page.position.y + y).a < 0.5 else 0
	check(hole > 4, "the ring's hole shows")
	check(shape.width <= ArtDetail.size_of(STONE).x and shape.left < 0.0, "as wide as it stands, round its foot")


## A plain sprite of a room's scene in the group casts one from its bottom middle.
func test_a_scenes_sprite_casts_its_own() -> void:
	var layout: Node2D = own(Node2D.new())
	var sprite := Sprite2D.new()
	sprite.texture = STONE
	ArtDetail.fit(sprite)
	sprite.position = Vector2(100, 100)
	sprite.add_to_group(CastShade.GROUP)
	sprite.set_meta(CastShade.CASTS, 40.0)
	layout.add_child(sprite)
	var room := RoomBase.new()
	room.shade_light = _light()
	_shades.rooms.lay(3, room, layout)
	_shades.rooms.lay(3, room, layout)
	check_equal(sprite.get_child_count(), 1, "one, however often it is laid")
	var shade := sprite.get_child(0) as CastShade
	check_equal([shade.height, shade.art], [40.0, STONE], "as high as it says, its own shape")
	root.add_child(layout)
	layout.visible = false
	check(shade.is_cast(), "its room out of view: still cast")
	sprite.visible = false
	check(not shade.is_cast(), "itself hidden: no more")
	check_equal(sprite.position + shade.position * sprite.scale, Vector2(100, 100 + ArtDetail.size_of(STONE).y * 0.5), "from its foot")


## A room without long shades is one on purpose, never one forgotten: the hub, the ways and the bridges too.
func test_every_room_names_its_light_or_says_why_it_has_none() -> void:
	var read: int = 0
	for id: StringName in root.get_node("Registry").call("get_ids", &"rooms"):
		var room := root.get_node("Registry").call("get_resource", &"rooms", id) as RoomBase
		if room == null or room.scene == null:
			continue
		read += 1
		check(room.shade_light != null or room.no_shade_light_because != "", "%s names no light, so nothing in it throws a long shade. Name its place's in its .tres: `shade_light`, the ShadeLight file beside its place's rooms (content/rooms/README.md, \"Long shades\"); or, if it is to have none, say why in `no_shade_light_because`" % id)
		check(room.shade_light == null or room.no_shade_light_because == "", "%s names a light and says why it has none: take one of the two out" % id)
	check(read > 100, "every room was read (%d)" % read)


## A light that is the room's flames needs one: a spot that says where it stands, or a prop that lights.
func test_every_room_lit_by_its_flames_has_one() -> void:
	var read: int = 0
	for id: StringName in root.get_node("Registry").call("get_ids", &"rooms"):
		var room := root.get_node("Registry").call("get_resource", &"rooms", id) as RoomBase
		if room == null or room.scene == null or room.shade_light == null or not room.shade_light.flames:
			continue
		read += 1
		var layout: Node = room.scene.instantiate()
		var burns: bool = layout.find_children("*", "", true, false).any(func(node: Node) -> bool: return node.has_meta(LightSpot.FOOT))
		for prop: PropBase in RoomPlaces.read(layout).placed_of(PropBase):
			burns = burns or prop.looks.any(func(look: PropStateLook) -> bool: return look.light_reach > 0.0)
		layout.free()
		check(burns, "%s: its shades answer to flames, but nothing in it has `light_foot` or is a prop that lights" % id)
	check(read >= 3, "every such room was read (%d)" % read)


## Nothing throws a shade in a room that names no light: a thing made to would stand there without one.
func test_every_room_with_a_live_shade_has_its_light() -> void:
	for id: StringName in root.get_node("Registry").call("get_ids", &"rooms"):
		var room := root.get_node("Registry").call("get_resource", &"rooms", id) as RoomBase
		if room == null or room.shade_light != null or room.scene == null:
			continue
		var layout: Node = room.build()
		for node: Node in layout.find_children("*", "", true, false):
			var placed := node as RoomPlacement
			var prop: PropBase = placed.get("prop") as PropBase if placed != null else null
			if prop != null:
				check(not prop.looks.any(func(look: PropStateLook) -> bool: return look != null and look.casts > 0.0), "%s: %s casts a shade, but the room names no shade_light" % [id, prop.id])
		layout.free()


## A floor asks for its shades once it is baked into one picture (`FloorBake`): a room with a light must be one that can be.
func test_every_room_with_a_light_has_a_floor_that_can_be_baked() -> void:
	var read: int = 0
	for id: StringName in root.get_node("Registry").call("get_ids", &"rooms"):
		var room := root.get_node("Registry").call("get_resource", &"rooms", id) as RoomBase
		if room == null or room.shade_light == null or room.scene == null:
			continue
		var layout: Node = room.build()
		read += 1
		var why: PackedStringArray = PackedStringArray()
		var lying: Node = layout.get_node_or_null(NodePath(FloorBakeScript.LYING))
		if lying != null:
			for child: Node in lying.get_children():
				if child is Sprite2D and not FloorBakeScript._plain(child as Sprite2D, true):
					why.append(child.name)
		check(FloorBakeScript.bakeable(layout), "%s: its floor cannot be baked, so it shows no shade (%s)" % [id, ", ".join(why)])
		layout.free()
	check(read > 20, "the rooms with a light were read (%d)" % read)


## A thing stands where its picture ends (lit_body.gdshaderinc): on its own ground, clear of the line, or its own shade lies on it in bands.
func test_every_thing_that_throws_a_shade_stands_on_its_own_ground() -> void:
	var read: int = 0
	for prop: PropBase in root.get_node("Registry").call("get_all", &"props"):
		for look: PropStateLook in prop.looks:
			if look == null or look.casts <= 0.0:
				continue
			read += 1
			for layer: PropLayer in look.layers:
				var under: float = layer.offset.y - prop.ground_rect().end.y
				check(under <= LitShadesScript.OWN.w - 1.0, "%s: its picture ends %s px under its ground" % [prop.id, under])
	check(read > 20, "the things that throw one were read (%d)" % read)


## A sprite may name a simpler picture for its shade, some of it before the foot.
func test_a_scenes_sprite_casts_the_picture_it_names() -> void:
	var layout: Node2D = own(Node2D.new())
	var sprite := Sprite2D.new()
	sprite.texture = PlaceholderTexture2D.new()
	(sprite.texture as PlaceholderTexture2D).size = Vector2(20, 40)
	sprite.add_to_group(CastShade.GROUP)
	sprite.set_meta(CastShade.CASTS, 40.0)
	sprite.set_meta(CastShade.CASTS_ART, STONE)
	sprite.set_meta(CastShade.CASTS_BELOW, 10.0)
	layout.add_child(sprite)
	var room := RoomBase.new()
	room.shade_light = _light()
	_shades.rooms.lay(3, room, layout)
	var shade := sprite.get_child(0) as CastShade
	check_equal([shade.art, shade.region, shade.below], [STONE, Rect2i(), 0.25], "the named picture, whole, a quarter of its height before the foot")


## A training dummy is no prop and never walks: its scene has its shade.
func test_a_dummy_casts_its_own() -> void:
	var dummy: Node = own((load("res://content/enemies/training_dummy/training_dummy.tscn") as PackedScene).instantiate())
	var shades: Array[Node] = dummy.find_children("*", "CastShade", true, false)
	check_equal(shades.size(), 1, "one")
	check((shades[0] as CastShade).height > 0.0 and (shades[0] as CastShade).art != null, "as tall as it stands, its own shape")

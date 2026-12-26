extends "res://tests/support/suite.gd"
## The long shades of a room that names its light (gameplay/feel/lit_shades.gd, shade_rooms.gd, shade_pictures.gd):
## which way they fall, that they follow their things without a jump, know every other they may lie over, and end
## with the floor. What the shader draws of it is tests/screenshots/shot_long_shades.gd's; a prop's own easing test_prop_look.gd's.

const LitShadesScript := preload("res://gameplay/feel/lit_shades.gd")
const CastShadesScript := preload("res://gameplay/feel/cast_shades.gd")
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
## laid as its number `number` at `at`, mirrored by `flip`.
func _lay(light: ShadeLight, points: Array[Vector2] = [], at: Vector2 = Vector2.ZERO, flip: Vector2i = Vector2i.ZERO, number: int = 0) -> Node2D:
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
	return 0.0 if found.is_empty() else _shades._rows.get_pixel(3, (found[0] as LitShadesScript.Shade).row).r


func test_a_room_with_a_light_has_its_own_shades_and_the_others_the_gardens() -> void:
	var gardens := CastShadesScript.new()
	gardens.lit = _shades
	root.add_child(gardens)
	own(gardens)
	var thing := _thing(Vector2(100, 100))
	_shades.step(0.1)
	gardens.step()
	check(_shades.count() == 0 and not gardens.drawn.is_empty(), "no room has a light: the gardens' sun")
	_lay(_light())
	_shades.step(0.1)
	gardens.step()
	check(_shades.count() == 1 and gardens.drawn.is_empty(), "its room is laid with a light: its own")
	var other := _thing(Vector2(900, 100))
	_shades.step(0.1)
	gardens.step()
	check(_shades.count() == 1 and gardens.drawn.size() >= 4, "one in a room without a light: the gardens'")
	var before: int = _shades.plain_changes
	thing.height = 20.0
	_shades.step(0.1)
	check_equal(_shades.plain_changes, before, "a change in a lit room is none of the gardens'")
	other.height = 20.0
	_shades.step(0.1)
	check(_shades.plain_changes > before, "one outside is")


func test_a_thing_pushed_out_of_the_light_has_the_gardens_shade_again() -> void:
	var gardens := CastShadesScript.new()
	gardens.lit = _shades
	root.add_child(gardens)
	own(gardens)
	_lay(_light())
	var thing := _thing(Vector2(100, 100))
	for x: float in [100.0, 900.0, 100.0]:
		thing.position.x = x
		thing.force_update_transform()
		for n in 10:
			_shades.step(0.1)
			gardens.step()
		check_equal([_shades.count(), gardens.drawn.is_empty()], [1, true] if x < 400.0 else [0, false], "at %s: one shade, of the room it is in" % x)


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


func test_shades_that_may_meet_know_each_other() -> void:
	_lay(_light())
	var things: Array[CastShade] = [_thing(Vector2(100, 100)), _thing(Vector2(104, 130)), _thing(Vector2(300, 100))]
	_shades.step(0.1)
	check(_of(things[0]).met.has(_of(things[1]).row) and _of(things[1]).met.has(_of(things[0]).row), "one over another's: both know")
	check(_of(things[2]).met.is_empty(), "far off: none")
	for thing: CastShade in things.slice(0, 2):
		var list: Color = _shades._rows.get_pixel(LitShadesScript.LIST, _of(thing).row)
		check_equal([list.r, list.g], [0.0, 1.0], "both lists in one order")
	things[1].position.x = 200.0
	things[1].force_update_transform()
	_shades.step(0.1)
	check(_of(things[0]).met.is_empty() and _of(things[1]).met.is_empty(), "moved off: no more")
	things[1].position.x = 104.0
	things[1].force_update_transform()
	_shades.step(0.1)
	things[1].free()
	_shades.step(1.0)
	_shades.step(1.0)
	check(_of(things[0]).met.is_empty(), "gone: no more")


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
	check_equal(_shades._rows.get_pixel(2, _of(thing).row).b, 24.0, "shorter: its row alone")
	check_equal([_shades.written, _shades.placed], [written + 1, placed], "one row, its quad as it was")


func test_a_gone_shades_quad_is_the_next_ones() -> void:
	_lay(_light())
	var gone := _thing(Vector2(100, 100))
	_thing(Vector2(200, 100))
	_shades.step(0.1)
	var quads: LitShadesScript.QuadsScript = _shades._quads[0]
	gone.free()
	for n in 3:
		_shades.step(LitShadesScript.FADE)
	check_equal(quads._place_of.size(), 1, "gone: its quad too")
	check_equal(quads._points.slice(0, 4), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), "nothing is drawn of it")
	var next := _thing(Vector2(300, 100))
	_shades.step(0.1)
	check_equal(quads._points.size(), 8, "the next takes its place")
	check_equal(quads._points.slice(0, 4), _of(next).quad, "with its own quad")
	check_equal(quads._uvs[0].x, float(_of(next).row) + 0.5, "and its own row")


## A room whose floor found no room on the page ends no shade: its item is as large as its quads.
func test_a_room_without_a_floors_picture_is_culled_by_its_quads() -> void:
	_lay(_light())
	_shades.rooms.rooms[0].floor_size = Vector2i.ZERO
	_thing(Vector2(100, 250), 300.0)
	_shades.step(0.1)
	await process_frame
	var box: Rect2 = RenderingServer.debug_canvas_item_get_rect((_shades.get_child(0) as CanvasItem).get_canvas_item())
	check(box.end.y > 800.0, "past the room (%s)" % box)


## An item a room, no larger than it: the engine leaves the rooms a view does not see out of it.
func test_each_rooms_shades_are_an_item_of_its_own() -> void:
	var nodes: Array[CastShade] = []
	for n in 3:
		_lay(_light(), [], Vector2(400 * n, 0), Vector2i.ZERO, n)
		for k in 2:
			# High ones, whose quads reach far past the room.
			nodes.append(_thing(Vector2(400 * n + 100 + 100 * k, 250), 300.0))
	for n in 3:
		_shades.step(0.1)
	await process_frame
	check_equal(_shades.get_child_count(), 3, "one a room")
	check_equal(RenderingServer.debug_canvas_item_get_rect(_shades.get_canvas_item()).size, Vector2.ZERO, "none on the look's own")
	for n in 3:
		var item := _shades.get_child(n) as CanvasItem
		check(item.use_parent_material, "in the one material")
		check_equal(RenderingServer.debug_canvas_item_get_rect(item.get_canvas_item()), Rect2(400 * n, 0, 400, 300).grow(8.0), "its box is its room's, a cell round it")
	var drawn: Array[int] = [_shades._quads[0].redrawn, _shades._quads[1].redrawn, _shades._quads[2].redrawn]
	check(drawn.min() > 0, "each is drawn")
	nodes[0].position.x += 5.0
	nodes[0].force_update_transform()
	_shades.step(0.1)
	await process_frame
	check_equal([_shades._quads[0].redrawn, _shades._quads[1].redrawn, _shades._quads[2].redrawn], [drawn[0] + 1, drawn[1], drawn[2]], "one moves: its room's alone is drawn anew")
	nodes[0].position.x += 400.0
	nodes[0].force_update_transform()
	_shades.step(0.1)
	check_equal([_shades._quads[0]._place_of.size(), _shades._quads[1]._place_of.size()], [1, 3], "into the next room: that one's")
	_shades.clear()
	check_equal(_shades.get_child_count(), 0, "another world: none")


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


## A room that names no light has the castle gardens' sun: only the gardens' rooms may have things that cast
## a shade and no light of their own.
func test_every_room_with_a_live_shade_has_its_light() -> void:
	for id: StringName in root.get_node("Registry").call("get_ids", &"rooms"):
		var room := root.get_node("Registry").call("get_resource", &"rooms", id) as RoomBase
		if room == null or room.shade_light != null or room.scene == null or room.resource_path.contains("/gardens/"):
			continue
		var layout: Node = room.build()
		for node: Node in layout.find_children("*", "", true, false):
			var placed := node as RoomPlacement
			var prop: PropBase = placed.get("prop") as PropBase if placed != null else null
			if prop != null:
				check(not prop.looks.any(func(look: PropStateLook) -> bool: return look != null and look.casts > 0.0), "%s: %s casts a shade, but the room names no shade_light" % [id, prop.id])
		layout.free()

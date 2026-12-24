extends "res://tests/support/suite.gd"
## Where the ground is so bright that light does not show on it (gameplay/feel/ground/ground_glare.gd):
## worked out from the rooms' shapes and their materials' colours. How the shots look on it is
## measured by tests/screenshots/shot_ground_contrast.gd.

const GlareScript := preload("res://gameplay/feel/ground/ground_glare.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SHORE: RoomBase = preload("res://content/rooms/shore/shore_trial/shore_trial.tres")
## A room 128 x 64 px: turf, its left half dry sand.
const HALF_SAND: Dictionary = {"ground": "turf", "size": [128, 64], "areas": [{"ground": "sand", "points": [[0, 0], [64, 0], [64, 64], [0, 64]]}]}

var _glare: GlareScript


func before_each() -> void:
	super.before_each()
	_glare = GlareScript.new(root.get_node("Registry") as RegistryScript)


func after_each() -> void:
	_glare.forget()
	_glare.step()
	super.after_each()


func test_only_pale_ground_glares() -> void:
	for item: Array in [["sand", 0.9], ["wet_sand", 0.8]]:
		var bright: float = _glare.picture_of({"ground": item[0], "size": [32, 32]}, Vector2i.ZERO).get_pixel(0, 0).r
		check(bright >= float(item[1]), "%s glares (%.2f)" % [item[0], bright])
	for dark: String in ["turf", "earth", "flagstone", "landing_square", "grave_earth", "landing_path"]:
		check(_glare.picture_of({"ground": dark, "size": [32, 32]}, Vector2i.ZERO) == null, "%s does not: its shots are as they were" % dark)


func test_a_room_glares_on_its_sand_alone_mirrored_as_it_is_laid() -> void:
	var plain: Image = _glare.picture_of(HALF_SAND, Vector2i.ZERO)
	check(plain.get_pixel(1, 1).r > 0.9 and plain.get_pixel(6, 1).r == 0.0, "the sand's half glares, the turf's does not")
	var turned: Image = _glare.picture_of(HALF_SAND, Vector2i(1, 0))
	check(turned.get_pixel(1, 1).r == 0.0 and turned.get_pixel(6, 1).r > 0.9, "and the other half in a mirrored room")


func test_its_rock_and_its_pits_are_dark() -> void:
	var framed: Dictionary = {"ground": "sand", "size": [256, 256], "frame": {"inset": 32}, "pits": [{"centre": [128, 128], "radii": [40, 40]}], "areas": [{"ground": "turf", "centre": [64, 64], "radii": [24, 24]}]}
	var picture: Image = _glare.picture_of(framed, Vector2i.ZERO)
	check(picture.get_pixel(0, 8).r == 0.0 and picture.get_pixel(15, 15).r == 0.0, "the rock round it")
	check(picture.get_pixel(8, 8).r == 0.0, "a pit in it")
	check(picture.get_pixel(4, 4).r == 0.0, "a round patch of turf")
	check(picture.get_pixel(12, 4).r > 0.9, "but not its sand")
	var island: Image = _glare.picture_of({"ground": "sand", "size": [256, 256], "outlines": [{"centre": [128, 128], "radii": [60, 60]}]}, Vector2i.ZERO)
	check(island.get_pixel(8, 8).r > 0.9 and island.get_pixel(1, 1).r == 0.0, "an island's void is dark")


## Through the ground's own part of Feel: a room laid is told, stepped and let go.
func test_a_room_laid_by_the_game_sets_the_shaders_map() -> void:
	var ground: Node = root.get_node("Feel").find_child("Ground", true, false)
	var bus: EventBus = EventBus.of(root)
	var laid: Node = own(SHORE.build()) as Node
	root.add_child(laid)
	bus.room_built.emit(SHORE.id, 0, laid)
	ground._process(0.0)
	var glare: GlareScript = ground.get("glare") as GlareScript
	check(glare.map != null and glare.map_at() != Vector4.ZERO, "the shore laid: its map")
	var dark: Node = own(Node2D.new()) as Node
	root.add_child(dark)
	bus.room_built.emit(&"none_such", 0, dark)
	ground._process(0.0)
	check(glare.map == null, "a new, dark world: none")


## Every shot, mote and warning shader that adds light over the floor goes by how much the ground glares.
func test_the_shaders_light_goes_by_the_ground() -> void:
	for path: String in ["core/projectiles/shot_head.gdshaderinc", "core/projectiles/shot_beam.gdshaderinc", "core/projectiles/shot_arc.gdshader", "core/projectiles/shot_blast.gdshader", "core/projectiles/shot_flash.gdshader", "core/projectiles/shot_swing.gdshaderinc", "core/projectiles/shot_still.gdshader", "core/projectiles/shot_status.gdshader", "content/spells/carriers/beam/beam.gdshader", "content/spells/carriers/pool/pool.gdshader", "content/spells/carriers/rocket/rocket.gdshader", "gameplay/feel/mote.gdshader", "gameplay/feel/portal_motes.gdshader", "gameplay/feel/telegraph.gdshader", "gameplay/feel/telegraph_ring.gdshader"]:
		var code: String = FileAccess.get_file_as_string("res://" + path)
		check(["shed_light(", "glare_ball(", "glare_burst(", "ground_glares > 0.0", "glare_at(world)"].any(func(way: String) -> bool: return code.contains(way)), "%s goes by the ground's glare" % path)


func test_the_map_covers_the_laid_rooms_and_goes_with_the_world() -> void:
	_glare.step()
	check_equal(_glare.map_at(), Vector4.ZERO, "no room laid: no map")
	var laid := own(Node2D.new()) as Node2D
	root.add_child(laid)
	laid.position = Vector2(3200.0, -640.0)
	_glare.lay(4, SHORE, laid)
	_glare.step()
	check(_glare.map != null and _glare.map_rect.encloses(Rect2(laid.position, Vector2(1024.0, 576.0))), "the shore's map covers it where it stands")
	check(_at(laid.position + Vector2(400.0, 300.0)) > 0.9, "its dry sand glares")
	check(_at(laid.position + Vector2(860.0, 300.0)) == 0.0, "its moss does not")
	var dark := Color(0.1, 0.1, 0.5)
	check(_glare.letters(dark, laid.position + Vector2(400.0, 300.0)).get_luminance() > 0.65, "a dark word is light over the sand")
	check_equal(_glare.letters(dark, laid.position + Vector2(860.0, 300.0)), dark, "and its own colour over the moss")
	check_equal(_glare.letters(dark, laid.position - Vector2(9000.0, 0.0)), dark, "and off the map")
	_glare.lay(4, null, laid)
	_glare.step()
	check(_glare.map == null, "a dark room laid in its place takes it away")
	_glare.lay(4, SHORE, laid)
	_glare.forget()
	_glare.step()
	check_equal(_glare.map_at(), Vector4.ZERO, "and so does a new world")


func _at(point: Vector2) -> float:
	var cell: Vector2 = (point - _glare.map_rect.position) / _glare.map_rect.size * _glare.map.get_size()
	return _glare.map.get_image().get_pixelv(Vector2i(cell)).r

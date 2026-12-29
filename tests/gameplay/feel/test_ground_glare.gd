extends "res://tests/support/suite.gd"
## Where the ground is so bright that light does not show on it (gameplay/feel/ground/ground_glare.gd):
## worked out from the rooms' shapes and their materials' colours. How well the
## shots, the same on every ground, are seen on it is measured by tests/screenshots/shot_ground_contrast.gd.

const ShaderSource := preload("res://tests/support/shader_source.gd")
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
		check(_glare.picture_of({"ground": dark, "size": [32, 32]}, Vector2i.ZERO) == null, "%s does not: the marks on it are light" % dark)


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


## The marks on the floor go by how much the ground glares; every shot, mote and other spell look is the
## same on every ground (the owner, 2026-12-29: "Remove the custom shots on bright backgrounds").
func test_only_the_marks_on_the_floor_ask_the_ground() -> void:
	var asking: Array[String] = []
	for folder: String in ["res://core", "res://gameplay", "res://content", "res://hud", "res://art"]:
		_asking_in(folder, asking)
	asking.sort()
	check_equal(asking, ["res://gameplay/feel/telegraph.gdshader", "res://gameplay/feel/telegraph_ring.gdshader", "res://gameplay/feel/watch_face.gdshader"] as Array[String], "the warnings and the watch's face alone")


## Into `asking` every shader of `folder` that reads the ground's glare, its includes counted.
func _asking_in(folder: String, asking: Array[String]) -> void:
	for entry: String in DirAccess.get_directories_at(folder):
		_asking_in(folder.path_join(entry), asking)
	for entry: String in DirAccess.get_files_at(folder):
		if entry.ends_with(".gdshader") and ShaderSource.of(load(folder.path_join(entry)) as Shader).contains("ground_glare"):
			asking.append(folder.path_join(entry))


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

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
	for dark: String in ["turf", "earth", "flagstone", "landing_square", "grave_earth", "shallows"]:
		check(_glare.picture_of({"ground": dark, "size": [32, 32]}, Vector2i.ZERO) == null, "%s does not: its shots are as they were" % dark)


func test_a_room_glares_on_its_sand_alone_mirrored_as_it_is_laid() -> void:
	var plain: Image = _glare.picture_of(HALF_SAND, Vector2i.ZERO)
	check(plain.get_pixel(1, 1).r > 0.9 and plain.get_pixel(6, 1).r == 0.0, "the sand's half glares, the turf's does not")
	var turned: Image = _glare.picture_of(HALF_SAND, Vector2i(1, 0))
	check(turned.get_pixel(1, 1).r == 0.0 and turned.get_pixel(6, 1).r > 0.9, "and the other half in a mirrored room")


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

extends "res://tests/support/suite.gd"
## The sea at rest (gameplay/feel/surf.gd): worked out from a room's own shape, the same coast in all four
## mirrorings, under everything, and only where a room asks for it (`RoomBase.sea`).

const SurfScript := preload("res://gameplay/feel/surf.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const CoverFlatShader: Shader = preload("res://gameplay/feel/cover_flat.gdshader")
const LONG: RoomBase = preload("res://content/rooms/shore/shore_long/shore_long.tres")

var _surf: SurfScript


func before_each() -> void:
	super.before_each()
	_surf = SurfScript.new()


func _laid(room: RoomBase, mirror: int = 0) -> Node2D:
	var layout := own(room.build()) as Node2D
	layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i(mirror & 1, mirror >> 1))
	return layout


## How far out to sea `at` is by the map of `sprite` (px; below 0: on the sand).
func _out(sprite: Sprite2D, at: Vector2) -> float:
	var image: Image = sprite.texture.get_image()
	var cell := Vector2i(((at - sprite.position) / sprite.scale).floor())
	return (image.get_pixelv(cell).r - 0.5) * 2.0 * SurfScript.RANGE


func test_the_coast_is_the_shapes_own() -> void:
	var sprite: Sprite2D = _surf.lay(_laid(LONG), LONG)
	check(sprite != null and _surf.count() == 1, "a sea is laid")
	check(_out(sprite, Vector2(480.0, 440.0)) > 60.0, "the bay's middle is deep")
	check(_out(sprite, Vector2(480.0, 300.0)) < 0.0, "above its top is sand")
	check(_out(sprite, Vector2(100.0, 420.0)) < 0.0, "and so are its arms, as low as the bay is water")
	check_equal(sprite.z_index, RoomBase.FLOOR_Z, "under every body, cover and mark")


func test_a_mirrored_room_mirrors_its_sea() -> void:
	var plain: Sprite2D = _surf.lay(_laid(LONG), LONG)
	var size: Vector2 = PieceShape.of_room(LONG).size
	for mirror in [PieceShape.MIRROR_X, PieceShape.MIRROR_Y, PieceShape.MIRROR_X | PieceShape.MIRROR_Y]:
		var turned: Sprite2D = _surf.lay(_laid(LONG, mirror), LONG)
		for at: Vector2 in [Vector2(488.0, 440.0), Vector2(104.0, 424.0), Vector2(776.0, 392.0)]:
			var there := Vector2(size.x - at.x if mirror & PieceShape.MIRROR_X else at.x, size.y - at.y if mirror & PieceShape.MIRROR_Y else at.y)
			# A cell's edge may fall to either side: within a cell and a half.
			check(absf(_out(turned, there) - _out(plain, at)) < SurfScript.COAST_CELL * 1.5, "mirrored %d, %s" % [mirror, at])


func test_a_layout_has_one_sea() -> void:
	var layout: Node2D = _laid(LONG)
	_surf.lay(layout, LONG)
	check(_surf.lay(layout, LONG) == null, "laid again, no second")


func test_a_room_with_no_water_has_none() -> void:
	var dry := LONG.duplicate() as RoomBase
	dry.id = &"dry"
	var shape := JSON.new()
	shape.data = (LONG.ground_shape.data as Dictionary).duplicate(true)
	shape.data["areas"] = []
	dry.ground_shape = shape
	check(_surf.lay(_laid(LONG), dry) == null, "nothing to lap at")


## Opted in: the rooms with a look for their sea are the shore's, and the clear water is off until one is given.
func test_no_other_place_has_changed_its_water() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var with_sea: int = 0
	for item: Resource in registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.sea != null:
			with_sea += 1
			check_equal(room.biome, &"shore", "%s is the shore's" % room.id)
			check_equal(room.sea.problems("it"), PackedStringArray(), "%s: its sea is sound" % room.id)
	check(with_sea >= 6, "the beach's rooms have it (%d)" % with_sea)
	var off: Variant = RenderingServer.shader_get_parameter_default(CoverFlatShader.get_rid(), &"clear_water")
	check(off == null or (off as Color).a == 0.0, "the clear water is off by default")


func test_a_still_view_holds_it() -> void:
	var sprite: Sprite2D = _surf.lay(_laid(LONG), LONG)
	_surf.moving = false
	_surf.step(1.0)
	check_equal((sprite.material as ShaderMaterial).get_shader_parameter(&"clock"), 0.0, "still")
	_surf.moving = true
	_surf.step(1.0)
	check_equal((sprite.material as ShaderMaterial).get_shader_parameter(&"clock"), 1.0, "and on")

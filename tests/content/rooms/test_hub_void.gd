extends "res://tests/support/suite.gd"
## The hub's deep void as the room lays it (hub awakening HA6, docs/milestones/hub-awakening.md, "The
## void"; content/rooms/hub/hub.tscn's `Void`): four layers, each a `Parallax2D` at its own scroll, far
## stars, the huge slow shapes, far debris and the near motes, in place of the opaque `Void` sprite;
## every layer's picture under 1 MB and the far stars, the void's own dark, drawn past the room by its
## scroll wherever the camera is (the split screen's views too); the near layer's motes leave only off
## the island (`void_deep`, from its mask), never over its floor or the rock face under it.

const RoomData := preload("res://content/rooms/hub/hub.tres")
const PartyCameraScript := preload("res://gameplay/feel/party_camera.gd")

## The layers, farthest first, by name.
const LAYERS: PackedStringArray = ["FarStars", "Shapes", "Debris", "NearMotes"]
const MB: int = 1024 * 1024
## How near the island a mote of the void may leave (world units): its drift in its life.
const CLEAR: float = 24.0
## The picture's size at the cameras' zoom 1 (the layout's size times its scale) and Godot's own
## `Parallax2D` offset: (the view's middle less half the picture) times one less its scroll.
const PICTURE: Vector2 = Vector2(1280.0, 720.0)

var room_root: Node


func before_each() -> void:
	room_root = own((RoomData as RoomBase).scene.instantiate()) as Node


func _layer(layer_name: String) -> Parallax2D:
	return room_root.get_node_or_null(NodePath("Void/" + layer_name)) as Parallax2D


func test_four_layers_each_a_parallax_in_place_of_the_opaque_sprite() -> void:
	check(room_root.get_node_or_null(^"Void") is Node2D and not room_root.get_node(^"Void") is Sprite2D, "the void is no opaque sprite")
	var last_scroll: float = 0.0
	var last_z: int = -100
	for layer_name: String in LAYERS:
		var layer: Parallax2D = _layer(layer_name)
		if layer == null:
			check(false, "a layer %s, a Parallax2D" % layer_name)
			continue
		check(layer.is_in_group(&"void_layer"), "%s is a void layer" % layer_name)
		check(layer.scroll_scale.x > last_scroll and is_equal_approx(layer.scroll_scale.x, layer.scroll_scale.y), "%s scrolls at its own rate, more than the layer behind it (%s)" % [layer_name, layer.scroll_scale])
		check(layer.z_index > last_z and layer.z_index < RoomBase.FLOOR_Z, "%s drawn over the layer behind it, under the floor (z %d)" % [layer_name, layer.z_index])
		last_scroll = layer.scroll_scale.x
		last_z = layer.z_index
	check(_layer("NearMotes") != null and is_equal_approx(_layer("NearMotes").scroll_scale.x, 1.0), "the near motes move with the island: the motes are drawn in the world")


func test_every_layers_picture_is_under_a_megabyte() -> void:
	var seen: Dictionary = {}
	for sprite: Node in room_root.get_node(^"Void").find_children("*", "Sprite2D", true, false):
		var texture: Texture2D = (sprite as Sprite2D).texture
		if texture == null or seen.has(texture.resource_path):
			continue
		seen[texture.resource_path] = true
		var file := FileAccess.open(texture.resource_path, FileAccess.READ)
		check(file != null and file.get_length() < MB, "%s is under 1 MB" % texture.resource_path)
		var image: Image = texture.get_image()
		check(image != null and image.get_width() * image.get_height() * 4 <= 8 * MB, "%s is small in memory too (%s)" % [texture.resource_path, image.get_size() if image != null else Vector2i.ZERO])
	check(seen.size() >= 4, "the stars, the ring, the debris and the motes' mask (%d pictures)" % seen.size())


## The far stars are the void's own dark: wherever the cameras are within the room's limits, at any
## zoom they may take, each view sees only stars, even a split screen's view while another view's camera
## drives the layer.
func test_the_far_stars_reach_past_the_room_by_their_scroll() -> void:
	var stars := room_root.get_node_or_null(^"Void/FarStars/Stars") as Sprite2D
	if stars == null:
		check(false, "the far stars' sprite")
		return
	check(stars.region_enabled and stars.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED, "one tile, repeated over its region")
	var image: Image = stars.texture.get_image()
	var opaque: bool = true
	for y in range(0, image.get_height(), 7):
		for x in range(0, image.get_width(), 7):
			opaque = opaque and image.get_pixel(x, y).a >= 1.0
	check(opaque, "opaque: nothing behind it shows")
	var drawn := Rect2(stars.position, stars.region_rect.size * stars.scale)
	var scroll: float = _layer("FarStars").scroll_scale.x
	var room := Rect2(Vector2.ZERO, (RoomData as RoomBase).places().size)
	var worst: Rect2 = Rect2()
	var first: bool = true
	for zoom: float in [PartyCameraScript.MIN_ZOOM, 0.6, 0.8, PartyCameraScript.MAX_ZOOM]:
		var view: Vector2 = Vector2(PictureGrid.SIZE) / zoom
		var low: Vector2 = view * 0.5
		var high: Vector2 = room.size - view * 0.5
		for driver: Vector2 in _corners(low, high):
			var shift: Vector2 = (driver - PICTURE * 0.5) * (1.0 - scroll)
			for seen_from: Vector2 in _corners(low, high):
				var need := Rect2(seen_from - view * 0.5 - shift, view)
				worst = need if first else worst.merge(need)
				first = false
	check(drawn.encloses(worst), "the stars cover %s, every view needs %s" % [drawn, worst])


func _corners(low: Vector2, high: Vector2) -> Array[Vector2]:
	return [low, high, Vector2(low.x, high.y), Vector2(high.x, low.y), (low + high) * 0.5]


func test_the_near_motes_leave_only_off_the_island() -> void:
	var node: Node = room_root.get_node_or_null(^"Void/NearMotes/Motes")
	var source: MoteSource = MoteSource.of(node) if node != null else null
	if source == null:
		check(false, "the near layer's mote source")
		return
	check_equal(source.kind, &"void_deep", "the hub's own void motes")
	check_equal(source.from, MoteSource.From.MASK, "from its mask")
	check(node.is_in_group(MoteSource.GROUP), "a mote source the spectacle reads")
	var mask: Sprite2D = MoteSource.art_of(node)
	check(mask != null and not mask.visible and mask.is_in_group(&"void_motes_mask"), "its mask, never drawn, the void's own")
	check(ResourceLoader.exists("res://content/motes/void_deep.tres"), "the kind is content/motes/void_deep.tres")
	if mask == null:
		return
	var floor_image: Image = load("res://art/grounds/hub/hub_ground_floor.png").get_image()
	var under_image: Image = load("res://art/grounds/hub/hub_ground_under@2x.png").get_image()
	var image: Image = mask.texture.get_image()
	var spots: int = 0
	var over: Array[Vector2] = []
	var cell: Vector2 = mask.scale
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a <= 0.0:
				continue
			spots += 1
			var at: Vector2 = mask.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell
			for k in 9:
				var probe: Vector2 = at + (Vector2.ZERO if k == 8 else Vector2.from_angle(TAU * float(k) / 8.0) * CLEAR)
				if _drawn(floor_image, probe, 1.0) or _drawn(under_image, probe, 2.0):
					over.append(at)
					break
	check(spots > 10000, "motes leave from all round the void (%d places)" % spots)
	check(over.is_empty(), "never within %.0f of the island: %s" % [CLEAR, over.slice(0, 5)])


## Whether `image` (at `detail` art pixels a world unit, from the room's corner) is drawn at `at`.
func _drawn(image: Image, at: Vector2, detail: float) -> bool:
	var p := Vector2i((at * detail).floor())
	return p.x >= 0 and p.y >= 0 and p.x < image.get_width() and p.y < image.get_height() and image.get_pixelv(p).a > 0.0

extends "res://tests/support/suite.gd"
## Art on a shared page (core/base/texture_page.gd) is measured from its own picture, never the page's:
## `get_image` of a region fetches the whole page back from the GPU, and the first body to show a status
## stood the web's game still for about 90 ms so (2026-12-25). Each region here is moved to a blank page
## once made, so what still reads its page finds nothing.

const BodyOutlinesScript := preload("res://gameplay/feel/body_outlines.gd")
const SharedPageTask := preload("res://core/loading/shared_page_task.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")
const CRYSTAL: Texture2D = preload("res://art/tilesets/crypt/puzzle/puzzle_crystal@2x.svg")

const SIZE := Vector2i(32, 48)
const SOLID := Rect2i(8, 4, 16, 40)


func _blank(page: Texture2D) -> Texture2D:
	return ImageTexture.create_from_image(Image.create_empty(page.get_width(), page.get_height(), false, Image.FORMAT_RGBA8))


## A region on a page whose pixels are gone, of a picture solid in SOLID.
func _region() -> Texture2D:
	var image := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill_rect(SOLID, Color.WHITE)
	var beside := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	var region := TexturePage.regions_of([ImageTexture.create_from_image(image), ImageTexture.create_from_image(beside)] as Array[Texture2D])[0] as AtlasTexture
	region.atlas = _blank(region.atlas)
	check(region.get_image().get_used_rect().size == Vector2i.ZERO, "the page is blank")
	return region


func _sprite() -> Sprite2D:
	var sprite := own(Sprite2D.new()) as Sprite2D
	sprite.texture = _region()
	return sprite


func test_a_bodys_outline() -> void:
	var outlines := BodyOutlinesScript.new()
	var row: int = outlines.measure(7, _sprite())
	check(row > 0, "measured")
	check(absf(outlines.tail[row].y - outlines.head[row].y - float(SOLID.size.y)) <= 2.0, "as tall as its art")


func test_the_box_a_part_shows_in() -> void:
	check_equal(BodyPart.opaque_rect(_sprite()).size, Vector2(SOLID.size), "its clear margins left out")


func test_a_staffs_outline() -> void:
	var spans: PackedVector4Array = StaffMorph.profile(_sprite())
	var found: bool = false
	for span in spans:
		found = found or span.x <= span.y or span.z <= span.w
	check(found, "its art is found")


func test_an_items_silhouette() -> void:
	var made: Texture2D = LootLooksScript.silhouette_of(_region())
	check_equal(made.get_image().get_used_rect(), SOLID, "its art's shape")


func test_where_the_eyes_are() -> void:
	# The sheet's column of the middle look is the fifth (`Face._measure_eyes`).
	var image := Image.create_empty(16 * 9, 16, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(16 * 4 + 3, 5, 9, 4), Color.WHITE)
	var region := TexturePage.regions_of([ImageTexture.create_from_image(image), _region()] as Array[Texture2D])[0] as AtlasTexture
	region.atlas = _blank(region.atlas)
	var eyes := own(Sprite2D.new()) as Sprite2D
	eyes.texture = region
	eyes.hframes = 9
	check_equal(Face._measure_eyes(eyes)[0].size, Vector2(9.0, 4.0), "the eyes' own box")


func test_where_the_eyes_of_the_faces_own_page_are() -> void:
	var region := Face.shared_sheets()[0] as AtlasTexture
	var page: Texture2D = region.atlas
	region.atlas = _blank(page)
	var eyes := own(Sprite2D.new()) as Sprite2D
	eyes.texture = region
	eyes.hframes = 10
	eyes.vframes = 6
	var boxes: Dictionary[int, Rect2] = Face._measure_eyes(eyes)
	check(boxes[0].size.x < eyes.get_rect().size.x, "found on the sheet it is a copy of (%s)" % boxes[0].size)
	region.atlas = page


## Art on a shared page is read from the page's copy in memory, from the picture itself or any region of it,
## with no asking of the GPU.
func test_shared_art_is_read_from_the_copy_in_memory() -> void:
	TexturePage.forget_shared()
	var image: Image = CRYSTAL.get_image()
	image.convert(Image.FORMAT_RGBA8)
	check(TexturePage.kept_image_of(CRYSTAL) == null, "on no page yet")
	var build := TexturePage.SharedBuild.new()
	build.side = 256
	build.begin_place(&"a_test")
	build.gather(CRYSTAL)
	build.seal()
	var region: Texture2D = TexturePage.shared_of(CRYSTAL, &"a_test")
	check(region is AtlasTexture, "on the page")
	# A release build keeps no image of the page.
	TexturePage._images.erase((region as AtlasTexture).atlas)
	for asked: Texture2D in [CRYSTAL, region]:
		var kept: Image = TexturePage.kept_image_of(asked)
		check(kept != null and kept.get_data() == image.get_data(), "its own pixels")
		check(ArtPixels.image_of(asked).get_data() == image.get_data(), "and so read")
	TexturePage.forget_shared()


## Every staff's head, and all a foe or a boss is drawn with that is too big for a page, is kept beside the
## pages: asked of the GPU, a head took 6 to 19 ms of the frame a wizard first burned in (2026-12-25).
func test_art_too_big_for_a_page_is_kept_too() -> void:
	SharedPageTask.built = false
	SharedPageTask.build_now(root)
	var registry: Node = root.get_node(^"/root/Registry")
	var worn: Array[Texture2D] = []
	for item: Resource in registry.call(&"get_all", &"wizard"):
		if item is StaffBase and (item as StaffBase).head != null:
			worn.append((item as StaffBase).head)
	check(worn.size() >= 3, "staffs to look at (%d)" % worn.size())
	for folder: StringName in [&"enemies", &"bosses"]:
		for one: Resource in registry.call(&"get_all", folder):
			var scene: PackedScene = (one as EnemyBase).scene
			var body: Node = own(scene.instantiate()) if scene != null else null
			if body != null:
				for sprite: Sprite2D in body.find_children("*", "Sprite2D", true, false):
					if sprite.texture is CompressedTexture2D:
						worn.append(sprite.texture)
	var beside: int = 0
	for texture: Texture2D in worn:
		beside += 0 if TexturePage.is_shared(texture) else 1
		var kept: Image = TexturePage.kept_image_of(texture)
		check(kept != null and Vector2(kept.get_size()) == texture.get_size(), "%s: kept" % texture.resource_path)
	check(beside >= 3, "some of it on no page (%d)" % beside)
	var most: int = 0
	for squeezed: PackedByteArray in TexturePage._kept.values():
		most += squeezed.size()
	check(most < 4 * 1024 * 1024, "all of it in %d KB" % (most / 1024))
	print("kept: %d pictures, %d KB" % [TexturePage._kept.size(), most / 1024])
	TexturePage.forget_shared()
	SharedPageTask.built = false


## A kept sheet of frames is squeezed in strips: it comes back as it was, and so does any other picture.
func test_a_kept_picture_comes_back_to_the_pixel() -> void:
	const FRAME: int = TexturePage.KEPT_STRIP
	for size: Vector2i in [Vector2i(40, 7), Vector2i(FRAME, FRAME * 2), Vector2i(FRAME * 3, FRAME), Vector2i(FRAME * 3, FRAME * 2), Vector2i(FRAME * 3 + 5, FRAME * 2)]:
		var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		for y in size.y:
			for x in size.x:
				image.set_pixel(x, y, Color8(x % 256, y, x / 256, 255 - y))
		var texture := ImageTexture.create_from_image(image)
		TexturePage.SharedBuild._squeeze(texture, image.duplicate() as Image)
		check(TexturePage.kept_image_of(texture).get_data() == image.get_data(), "%s" % size)
		TexturePage._kept.erase(texture)


## The pixels that show and the colours they have, against each asked of the image alone; in a picture with
## no alpha too, and in one with its smaller copies behind it.
func test_the_pixels_read_are_the_image_s() -> void:
	var seen := RandomNumberGenerator.new()
	seen.seed = 5
	var full := Image.create_empty(16, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 16:
			full.set_pixel(x, y, Color8(seen.randi_range(0, 3) * 85, 255 - seen.randi_range(0, 1), seen.randi_range(0, 1) * 255, seen.randi_range(126, 129)))
	var opaque := full.duplicate() as Image
	opaque.convert(Image.FORMAT_RGB8)
	var smaller := full.duplicate() as Image
	smaller.generate_mipmaps()
	var part := Rect2i(3, 2, 9, 5)
	for image: Image in [full, opaque, smaller]:
		var texture: Texture2D = ImageTexture.create_from_image(image)
		var shown := PackedVector2Array()
		var counts: Dictionary = {}
		for y in range(part.position.y, part.end.y):
			for x in range(part.position.x, part.end.x):
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a >= 0.5:
					shown.append(Vector2(x - part.position.x, y - part.position.y))
					var rgba: int = Color(pixel, 1.0).to_rgba32()
					counts[rgba] = int(counts.get(rgba, 0)) + 1
		check(ArtPixels.pixels_of(texture, part) == shown, "the pixels that show")
		var counted: Dictionary = ArtPixels.count_colours(texture, {}, part)
		check(counted == counts and counted.keys() == counts.keys(), "their colours, in the order met")

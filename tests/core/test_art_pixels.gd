extends "res://tests/support/suite.gd"
## A frame of a sheet is read alone (core/base/art_pixels.gd): its own pixels, its own colours, its places
## told from its own corner.

const FRAME := Rect2i(16, 8, 8, 8)


## A sheet, red all over but for its FRAME: clear, with a green block of 4 by 3 in it at (2, 1) and a hole in
## the block's middle row.
func _sheet() -> Texture2D:
	var image := Image.create_empty(64, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	image.fill_rect(FRAME, Color.TRANSPARENT)
	image.fill_rect(Rect2i(FRAME.position + Vector2i(2, 1), Vector2i(4, 3)), Color.GREEN)
	image.fill_rect(Rect2i(FRAME.position + Vector2i(3, 2), Vector2i(2, 1)), Color.TRANSPARENT)
	return ImageTexture.create_from_image(image)


func test_a_frames_own_colours() -> void:
	check_equal(ArtPixels.count_colours(_sheet(), {}, FRAME), {Color.GREEN.to_rgba32(): 10}, "none of the sheet about it")


func test_the_pixels_that_show() -> void:
	var found: PackedVector2Array = ArtPixels.pixels_of(_sheet(), FRAME)
	check_equal(found.size(), 10, "the block's, less its hole")
	check_equal(found[0], Vector2(2, 1), "from the frame's corner")
	check_equal(ArtPixels.pixels_of(_sheet(), FRAME, 4), PackedVector2Array([Vector2(2, 1), Vector2(2, 2), Vector2(4, 3)]), "every fourth")
	check_equal(ArtPixels.shown_in(_sheet(), FRAME), found, "looked at one by one, the same")


func test_the_ends_of_the_rows() -> void:
	check_equal(ArtPixels.shown_in(_sheet(), FRAME, 1, true), PackedVector2Array([Vector2(2, 1), Vector2(5, 1), Vector2(2, 2), Vector2(5, 2), Vector2(2, 3), Vector2(5, 3)]), "first and last of each")
	check_equal(ArtPixels.shown_in(_sheet(), FRAME, 5, true), PackedVector2Array(), "none looked at shows")
	check_equal(ArtPixels.shown_in(_sheet(), FRAME, 2, true), PackedVector2Array([Vector2(2, 2)]), "one that is both is told once")


func test_an_area_hanging_off_the_picture() -> void:
	check_equal(ArtPixels.shown_in(_sheet(), Rect2i(62, 30, 8, 8), 1, true), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]), "what is on it, off to the right and below")
	check_equal(ArtPixels.shown_in(_sheet(), Rect2i(-2, -1, 4, 2), 1, true), PackedVector2Array([Vector2(2, 1), Vector2(3, 1)]), "and to the left and above, from the area's corner")


func test_off_the_picture_nothing_shows() -> void:
	check(ArtPixels.pixels_of(_sheet(), Rect2i(100, 100, 8, 8)).is_empty(), "no pixels")
	check(ArtPixels.shown_in(_sheet(), Rect2i(100, 100, 8, 8)).is_empty(), "nor any looked at")

extends "res://tests/support/suite.gd"
## The game's pixel font (core/display/pixel_font.gd, ART4 part 4): every theme's default from the
## start, every size and outline the game draws made, every character the game writes on it, lines
## as the old default font's (layouts unchanged), whole-pixel advances, and its sheet all whole
## pixels (white, clear or solid).

const FontCells := preload("res://tests/support/font_cells.gd")
const FONTS_MOST_MB: float = 85.0
## A word as it must read, size by size of the thin face (a table of cells beside another drawing's sheet reads as garbage).
const READS: Dictionary[int, String] = {
	11: """
##         ##
###       ###
# ##     ## #
#   #   #   #   #####   #     #   #####
#    # #    #  #     #  #     #  #     #
#     #     #  #     #  #     #  #     #
#           #  #     #  #     #  #     #
#           #  #     #   #   #   ######
#           #  #     #    # #    #
#           #  #     #    ###    #
#           #   #####      #      ######""",
	14: """
#
#
#          #
#
#          #   ########   #######
#          #  #          #       #
#          #  #          #       #
#          #  #          #       #
#          #  #          #       #
#          #  #          ########
#          #  #          #
#          #  #          #
#          #  #          #
#########  #   ########   ########""",
}
const WORDS: Dictionary[int, String] = {11: "Move", 14: "Lice"}


func test_it_is_every_themes_default_font() -> void:
	check(ThemeDB.fallback_font == PixelFont.font(), "the fallback font is the pixel font")
	check(ThemeDB.get_default_theme().default_font == PixelFont.font(), "the engine's default theme's font is the pixel font")
	var label: Label = own(Label.new()) as Label
	root.add_child(label)
	check(label.get_theme_font(&"font") == PixelFont.font(), "a label draws with it")
	# Installed before the HUD and Feel warm the default font (Display is an autoload before them).
	GlyphWarmup.warm_game()
	check(GlyphWarmup._warmed.has(PixelFont.font()), "the glyph warm-up noted the pixel font, not the engine's")


func test_every_size_the_game_draws_is_made() -> void:
	var font: FontFile = PixelFont.font()
	var cached: Array[Vector2i] = font.get_size_cache_list(0)
	for size: Vector2i in GlyphWarmup.GAME_SIZES:
		check(PixelFont.has_size(size.x, size.y), "%d px, outline %d, is one of the font's" % [size.x, size.y])
		check(cached.has(size), "%d px, outline %d, has its cache" % [size.x, size.y])


func test_every_character_the_game_writes_has_a_glyph() -> void:
	var font: FontFile = PixelFont.font()
	var text: String = GlyphWarmup.EXTRA
	for code: int in range(GlyphWarmup.FIRST, GlyphWarmup.LAST + 1):
		text += String.chr(code)
	for size: int in [8, 12, 40]:
		var cache := Vector2i(size, 0)
		for i: int in text.length():
			var code: int = text.unicode_at(i)
			check(font.get_glyph_advance(0, size, code).x > 0.0, "%s at %d px has an advance" % [String.chr(code), size])
			check(font.get_glyph_size(0, cache, code).x > 0.0, "%s at %d px has a glyph" % [String.chr(code), size])


func test_lines_are_the_old_fonts_and_advances_whole_pixels() -> void:
	var font: FontFile = PixelFont.font()
	# The engine's default font's ascent and descent at the sizes the game used it at.
	var old: Dictionary[int, Vector2i] = {8: Vector2i(9, 3), 10: Vector2i(11, 3), 12: Vector2i(13, 4), 14: Vector2i(15, 5), 16: Vector2i(18, 5), 40: Vector2i(43, 12)}
	for size: int in old:
		check_equal(Vector2i(roundi(font.get_ascent(size)), roundi(font.get_descent(size))), old[size], "%d px: the old line" % size)
		for code: String in ["0", "1", "W", "i", " ", "m"]:
			var advance: float = font.get_char_size(code.unicode_at(0), size).x
			check(advance == roundf(advance), "%d px: %s advances a whole pixel (%s)" % [size, code, advance])


func test_a_size_is_drawn_by_the_largest_face_under_it() -> void:
	var faces: Array[Dictionary] = [{"size": 8}, {"size": 10}, {"size": 16}]
	check_equal(PixelFont.face_of(8, faces), Vector2i(8, 1), "its own face")
	check_equal(PixelFont.face_of(9, faces), Vector2i(8, 1), "the face under it")
	check_equal(PixelFont.face_of(20, faces), Vector2i(16, 1), "never a smaller face doubled while a face is under it")
	check_equal(PixelFont.face_of(32, faces), Vector2i(16, 2), "the last face doubled past twice its size")
	check_equal(PixelFont.face_of(6, faces), Vector2i(8, 1), "the smallest under the smallest face")
	var real: Array[Dictionary] = []
	real.assign(PixelFont.METRICS.data["faces"])
	for size: int in range(PixelFont.FIRST_SIZE, PixelFont.LAST_SIZE + 1):
		check_equal(PixelFont.face_of(size, real).y, 1, "%d px: drawn by a face at its own art pixel" % size)


func test_the_sheet_is_whole_pixels() -> void:
	var sheet: Image = PixelFont.SHEET
	check(sheet.get_width() > 0 and sheet.get_height() > 0, "the sheet loads")
	# Every pixel clear or solid white.
	var bad: int = 0
	for y: int in sheet.get_height():
		for x: int in sheet.get_width():
			var c: Color = sheet.get_pixel(x, y)
			if c.a != 0.0 and (c.a != 1.0 or c.r != 1.0 or c.g != 1.0 or c.b != 1.0):
				bad += 1
	check_equal(bad, 0, "no pixel half clear or not white")


## The sheet the game loaded and the table of its cells are of one drawing (a stale import or half an update has old cells).
func test_each_sheet_is_the_one_its_cells_are_for() -> void:
	check(FontCells.is_of_one_drawing(PixelFont.SHEET, PixelFont.METRICS.data), "the game's face: import again, or run tools/font_art.py")
	check(FontCells.is_of_one_drawing(ThinFont.SHEET, ThinFont.METRICS.data), "the thin face: import again, or run tools/thin_font_art.py")
	var other: Image = ThinFont.SHEET.duplicate() as Image
	other.set_pixel(3, 3, Color(1.0, 1.0, 1.0, 1.0 - roundf(other.get_pixel(3, 3).a)))
	check(not FontCells.is_of_one_drawing(other, ThinFont.METRICS.data), "a pixel's difference tells")


func test_the_cells_hold_the_letters_they_say() -> void:
	var words: int = 0
	for face: Dictionary in ThinFont.METRICS.data["faces"]:
		var size: int = int(face["size"])
		if READS.has(size):
			words += 1
			var read: PackedStringArray = FontCells.rows(FontCells.line(ThinFont.SHEET, ThinFont.METRICS.data, face, WORDS[size], 1))
			check_equal("\n" + "\n".join(read), READS[size], "%s at %d" % [WORDS[size], size])
	check_equal(words, READS.size(), "every word was read")


## Every glyph of every size and outline is its own cell of the sheet, though each cache has only its row's pixels.
func test_every_glyph_is_its_cell_of_the_sheet() -> void:
	var faces: Array[Dictionary] = []
	faces.assign(PixelFont.METRICS.data["faces"])
	var by_size: Dictionary[int, Dictionary] = {}
	for face: Dictionary in faces:
		by_size[int(face["size"])] = face
	for size: int in range(PixelFont.FIRST_SIZE, PixelFont.LAST_SIZE + 1):
		_check_cells(PixelFont.font(), PixelFont.SHEET, PixelFont.METRICS.data, by_size[PixelFont.face_of(size, faces).x], size)
	for face: Dictionary in ThinFont.METRICS.data["faces"]:
		_check_cells(ThinFont.font(), ThinFont.SHEET, ThinFont.METRICS.data, face, int(face["size"]))


func _check_cells(font: FontFile, sheet: Image, metrics: Dictionary, face: Dictionary, size: int) -> void:
	var chars: String = metrics["chars"]
	var cell_height: int = int(face["cell_height"])
	for outline: int in BitmapFont.MAX_OUTLINE + 1:
		var cache := Vector2i(size, outline)
		var page: Image = font.get_texture_image(0, cache, 0)
		var row: int = 0 if outline == 0 else (1 if outline < BitmapFont.HEAVY else 2)
		var wrong: String = ""
		for i: int in chars.length():
			var glyph: Array = face["glyphs"][i]
			var cell := Rect2i(int(glyph[0]), int(face["top"]) + int(glyph[1]) + row * cell_height, int(glyph[2]), cell_height)
			var drawn := Rect2i(font.get_glyph_uv_rect(0, cache, chars.unicode_at(i)))
			if drawn.size != cell.size or page.get_region(drawn).get_data() != sheet.get_region(cell).get_data():
				wrong += chars[i]
		check_equal(wrong, "", "%d px, outline %d: every glyph is its cell" % [size, outline])


## The fonts' textures are on the GPU from the start to the end, one for each size and outline: a standing guard on what they
## hold (2026-12-27: 76 MB; 227 MB while each held all three rows).
func test_the_fonts_textures_keep_to_their_budget() -> void:
	var bytes: int = 0
	for font: FontFile in [PixelFont.font(), ThinFont.font()]:
		for cache: Vector2i in font.get_size_cache_list(0):
			for texture: int in font.get_texture_count(0, cache):
				bytes += font.get_texture_image(0, cache, texture).get_data_size()
	var megabytes: float = bytes / 1048576.0
	print("BENCH: the fonts' textures: %.1f MB" % megabytes)
	check(megabytes > 1.0 and megabytes <= FONTS_MOST_MB, "%.1f MB, within %.0f" % [megabytes, FONTS_MOST_MB])


# --- The HUD's thin face (core/display/thin_font.gd, HUD redesign H1) ---------------------------

func test_the_thin_face_has_every_role_size_and_the_warmed_sizes() -> void:
	var font: FontFile = ThinFont.font()
	var cached: Array[Vector2i] = font.get_size_cache_list(0)
	for role: int in UiText.VARIATIONS.size():
		for size: int in [UiText.NORMAL[role], UiText.LARGE[role]]:
			check(ThinFont.sizes().has(size), "%s's %d is one of the thin face's" % [UiText.VARIATIONS[role], size])
	for size: Vector2i in GlyphWarmup.THIN_SIZES:
		check(ThinFont.has_size(size.x, size.y), "thin %d, outline %d, is made" % [size.x, size.y])
		check(cached.has(size), "thin %d, outline %d, has its cache" % [size.x, size.y])
	check(not ThinFont.has_size(12, 0), "a size with no face of its own is not made (never scaled)")
	GlyphWarmup.warm_game()
	check(GlyphWarmup._warmed.has(font), "the glyph warm-up noted the thin face")


func test_the_thin_face_has_every_character_the_game_writes() -> void:
	var font: FontFile = ThinFont.font()
	var text: String = GlyphWarmup.EXTRA
	for code: int in range(GlyphWarmup.FIRST, GlyphWarmup.LAST + 1):
		text += String.chr(code)
	for size: int in ThinFont.sizes():
		for i: int in text.length():
			var code: int = text.unicode_at(i)
			check(font.get_glyph_advance(0, size, code).x > 0.0, "thin %s at %d has an advance" % [String.chr(code), size])
			check(font.get_glyph_size(0, Vector2i(size, 0), code).x > 0.0, "thin %s at %d has a glyph" % [String.chr(code), size])


func test_thin_advances_are_picture_pixels_and_lines_whole_layout_pixels() -> void:
	var font: FontFile = ThinFont.font()
	var halves: int = 0
	for size: int in ThinFont.sizes():
		var ascent: float = font.get_ascent(size)
		var descent: float = font.get_descent(size)
		check(ascent == roundf(ascent) and descent == roundf(descent), "thin %d: its line is whole layout pixels (%s, %s)" % [size, ascent, descent])
		# The cap height in picture pixels fits under the ascent (half a layout pixel a picture pixel).
		check(ascent * 2.0 >= float(size), "thin %d: the caps fit its ascent" % size)
		for code: String in ["0", "1", "W", "i", " ", "m", "a"]:
			var advance: float = font.get_char_size(code.unicode_at(0), size).x
			check(advance * 2.0 == roundf(advance * 2.0), "thin %d: %s advances whole picture pixels (%s)" % [size, code, advance])
			if advance != roundf(advance):
				halves += 1
	check(halves > 0, "some advances are half a layout pixel: not rounded up as the game's face's")
	# Glyph pixels are picture pixels: a glyph's size is half its sheet cell.
	var cell_width: float = float(ThinFont.METRICS.data["faces"][1]["glyphs"]["A".unicode_at(0) - 32][2])
	check_equal(font.get_glyph_size(0, Vector2i(7, 0), "A".unicode_at(0)).x, cell_width * 0.5, "a sheet pixel is half a layout pixel")


func test_the_game_face_is_unchanged_by_the_thin_face() -> void:
	# The thin face is its own FontFile: the default font stays the game's face, its advances whole.
	check(ThemeDB.fallback_font == PixelFont.font(), "the default font is still the game's face")
	check(PixelFont.font() != ThinFont.font(), "two fonts")
	for size: int in [8, 12]:
		var advance: float = PixelFont.font().get_char_size("i".unicode_at(0), size).x
		check(advance == roundf(advance), "%d px: the game's face advances whole layout pixels" % size)


func test_the_thin_sheet_is_whole_pixels() -> void:
	var sheet: Image = ThinFont.SHEET
	check(sheet.get_width() > 0 and sheet.get_height() > 0, "the sheet loads")
	var bad: int = 0
	for y: int in sheet.get_height():
		for x: int in sheet.get_width():
			var c: Color = sheet.get_pixel(x, y)
			if c.a != 0.0 and (c.a != 1.0 or c.r != 1.0 or c.g != 1.0 or c.b != 1.0):
				bad += 1
	check_equal(bad, 0, "no pixel half clear or not white")


# --- The text roles and the "Text size" setting (core/display/ui_text.gd) -----------------------

func test_the_roles_are_the_project_themes_variations_at_normal() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	check(theme != null, "a project theme")
	for role: int in UiText.VARIATIONS.size():
		var variation: StringName = UiText.VARIATIONS[role]
		check_equal(theme.get_type_variation_base(variation), &"Label", "%s is a Label's" % variation)
		check(theme.get_font(&"font", variation) == ThinFont.font(), "%s draws in the thin face" % variation)
	# The theme file's own sizes are Normal's (the editor shows them; Display sets them as it starts).
	var file: Theme = load("res://hud/theme/spellmerge_theme.tres") as Theme
	for role: int in UiText.VARIATIONS.size():
		check_equal(file.get_font_size(&"font_size", UiText.VARIATIONS[role]), UiText.NORMAL[role], "%s's size in the theme file" % UiText.VARIATIONS[role])


func test_large_is_a_face_up_for_every_role() -> void:
	for role: int in UiText.VARIATIONS.size():
		check_equal(UiText.size_for(role as UiText.Role, TextSize.NORMAL), UiText.NORMAL[role], "Normal")
		check_equal(UiText.size_for(role as UiText.Role, TextSize.LARGE), UiText.LARGE[role], "Large")
		check(UiText.LARGE[role] > UiText.NORMAL[role], "Large is larger")
		check(role == 0 or UiText.LARGE[role] > UiText.LARGE[role - 1], "no two roles share a face at Large")
	check_equal(UiText.size_for(UiText.Role.BODY, 99), UiText.NORMAL[UiText.Role.BODY], "an unknown size is the default")


func test_a_label_of_a_role_follows_the_text_size() -> void:
	var theme: Theme = Theme.new()
	UiText.install(theme)
	var label: Label = own(Label.new()) as Label
	label.theme = theme
	label.theme_type_variation = UiText.variation_of(UiText.Role.BODY)
	label.text = "Text size"
	root.add_child(label)
	check(label.get_theme_font(&"font") == ThinFont.font(), "the label draws in the thin face")
	check_equal(label.get_theme_font_size(&"font_size"), 7, "body at Normal")
	var normal_width: float = label.get_minimum_size().x
	UiText.apply(TextSize.LARGE, theme)
	# A theme's change reaches its controls deferred, by the next frame.
	await root.get_tree().process_frame
	check_equal(UiText.size_of(UiText.Role.BODY), 9, "the size asked of the role follows")
	check_equal(label.get_theme_font_size(&"font_size"), 9, "the label follows with no code of its own")
	check(label.get_minimum_size().x > normal_width, "and is laid out again, wider")
	UiText.apply(TextSize.NORMAL, theme)
	await root.get_tree().process_frame
	check_equal(label.get_theme_font_size(&"font_size"), 7, "back to Normal")


func test_the_text_size_event_reaches_the_project_theme() -> void:
	var events: EventBus = EventBus.of(root)
	check(events != null, "the event bus")
	# Outside a tick a view's handler runs at once (ViewLater).
	var label: Label = own(Label.new()) as Label
	label.theme_type_variation = UiText.variation_of(UiText.Role.TITLE)
	label.text = "Settings"
	root.add_child(label)
	check_equal(label.get_theme_font_size(&"font_size"), 14, "a title at Normal")
	events.text_size_changed.emit(TextSize.LARGE)
	check_equal(ThemeDB.get_project_theme().get_font_size(&"font_size", &"ThinTitle"), 16, "Display applied Large to the project theme")
	await root.get_tree().process_frame
	check_equal(label.get_theme_font_size(&"font_size"), 16, "a title of the project theme follows")
	events.text_size_changed.emit(TextSize.NORMAL)
	check_equal(ThemeDB.get_project_theme().get_font_size(&"font_size", &"ThinTitle"), 14, "and Normal again")
	check_equal(UiText.text_size, TextSize.NORMAL, "the text size is Normal again")

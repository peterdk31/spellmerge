class_name BitmapFont
extends RefCounted
## How a FontFile is made from a glyph sheet and its metrics (the format `tools/font_art.py` writes),
## shared by the game's face (`PixelFont`) and the HUD's thin face (`ThinFont`): a font with no font
## data, only caches, one a font size and outline size, each glyph a region of a row of its
## face's band of the sheet. A face's band has three rows: the glyphs, their one-pixel outline, and that outline
## with a pixel's hard shadow down and right; outline 0 draws the first, 1 to HEAVY - 1 the second,
## HEAVY to MAX_OUTLINE the third. Every cache has a texture of its own on the GPU, so each is handed its
## own row only (`pages_of`): the whole band in each cost 150 MB more. Nothing is ever rasterized while the game runs. View only.

## The outline sizes made (Godot's outline size, any of which draws the one-pixel outline).
const MAX_OUTLINE: int = 4
## The outline size from which the outline also has a hard shadow.
const HEAVY: int = 3
## A face's rows on the sheet: the glyphs, their outline, the outline with its shadow.
const ROWS: int = 3


## A new, empty bitmap FontFile: hard pixels, no hinting, no fallback, the pen on whole pixels.
static func new_file() -> FontFile:
	var file := FontFile.new()
	file.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	file.generate_mipmaps = false
	file.multichannel_signed_distance_field = false
	file.allow_system_fallback = false
	file.hinting = TextServer.HINTING_NONE
	file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	file.fixed_size = 0
	return file


## `face`'s band of `sheet` as a page for each of its rows (ROWS: glyphs, outline, shadow). The band's
## glyphs run over several lines, each line its three rows one under the other; a page is its own row of
## every line.
static func pages_of(sheet: Image, face: Dictionary) -> Array[Image]:
	var cell: int = int(face["cell_height"])
	var width: int = sheet.get_width()
	var lines: int = floori(float(face["height"]) / float(cell * ROWS))
	var pages: Array[Image] = []
	for row: int in ROWS:
		var page: Image = Image.create_empty(width, lines * cell, false, sheet.get_format())
		for line: int in lines:
			page.blit_rect(sheet, Rect2i(0, int(face["top"]) + (line * ROWS + row) * cell, width, cell), Vector2i(0, line * cell))
		pages.append(page)
	return pages


## The row a font of outline size `outline` draws.
static func row_of(outline: int) -> int:
	return 0 if outline == 0 else (1 if outline < HEAVY else 2)


## Font size `size` (every outline up to MAX_OUTLINE) added to `file`, drawn by `face` (one entry of
## the metrics' "faces") from `pages` (its rows, already scaled by `scale` where scaled), its line
## `line` (ascent, descent in layout pixels). `metrics` is the whole metrics file (its "detail": sheet
## pixels a layout pixel, "pad" and "chars"). Each glyph's advance is its width and the face's gap,
## rounded up to a whole `advance_step` of layout pixels (1.0: the pen on whole layout pixels;
## 1 / detail: on the sheet's own pixels).
static func add_size(file: FontFile, size: int, metrics: Dictionary, face: Dictionary, pages: Array[Image], scale: int, line: Vector2, advance_step: float) -> void:
	var detail: float = float(metrics["detail"])
	var pad: int = int(metrics["pad"])
	var chars: String = metrics["chars"]
	var unit: float = float(scale) / detail
	var cell_height: int = int(face["cell_height"])
	var gap: int = int(face["gap"])
	var glyphs: Array = face["glyphs"]
	# The pen at the baseline: the cell's top is the face's ascent and the pad above it, its left
	# edge the pad left of half the gap (the glyph's left bearing).
	var left: int = floori(float(gap) * 0.5) - pad
	var top: int = -(int(face["ascent"]) + pad)
	file.set_cache_ascent(0, size, line.x)
	file.set_cache_descent(0, size, line.y)
	for outline: int in range(0, MAX_OUTLINE + 1):
		var cache := Vector2i(size, outline)
		file.set_texture_image(0, cache, 0, pages[row_of(outline)])
		for i: int in chars.length():
			var code: int = chars.unicode_at(i)
			var glyph: Array = glyphs[i]
			var cell := Rect2(float(glyph[0]), floorf(float(glyph[1]) / float(ROWS)), float(glyph[2]), float(cell_height))
			if outline == 0:
				var advance: float = float(int(glyph[3]) + gap) * unit
				file.set_glyph_advance(0, size, code, Vector2(ceilf(advance / advance_step) * advance_step, 0.0))
			file.set_glyph_offset(0, cache, code, Vector2(float(left), float(top)) * unit)
			file.set_glyph_size(0, cache, code, cell.size * unit)
			file.set_glyph_uv_rect(0, cache, code, Rect2(cell.position * scale, cell.size * scale))
			file.set_glyph_texture_idx(0, cache, code, 0)

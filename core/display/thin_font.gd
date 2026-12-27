class_name ThinFont
extends RefCounted
## The HUD's thin face (HUD redesign H1; the owner's choice of 2026-12-07: "Draw our own thin
## face"): an original pixel face with one-pixel strokes at the 1280 x 720 picture's own pixels, half
## a layout pixel each. `tools/thin_font_art.py` draws it at every cap height a text role takes
## (`UiText`), onto one glyph sheet (`art/ui/fonts/thin.png`, imported as an Image) with its metrics
## (`thin.json`); this makes its one FontFile from them (`BitmapFont`, as the game's face).
##
## **A font size is a face's cap height in picture pixels** (6 is the labels' face, 14 the titles'),
## and only the sheet's faces are made, each drawn as it is (never scaled: `has_size`). Unlike the
## game's face (`PixelFont`), a glyph's advance is in picture pixels, not rounded up to a whole
## layout pixel, so the one-pixel gaps stay one pixel. Its line is whole layout pixels (`line_of`):
## the ascent the face's, the descent the face's and its outline's pixel, each rounded up, so text
## laid out in lines stays on the layout's pixels. Outlines as the game's face's: 1 and 2 the
## one-pixel outline, 3 and 4 with a pixel's hard shadow.
##
## Nothing is ever rasterized while the game runs (core/README.md, "The render thread"); the glyph
## warm-up notes its caches (`GlyphWarmup.warm_game`). View only.

const SHEET: Image = preload("res://art/ui/fonts/thin.png")
const METRICS: JSON = preload("res://art/ui/fonts/thin.json")
## Each size's cache scale: a hair under 1. Godot's text server rounds a bitmap font's advances to
## whole units and floors each glyph's place to a whole unit (a layout pixel here) only while its
## cache scale is exactly 1 (`TextServerAdvanced::_font_get_glyph_advance`, `_font_draw_glyph`, Godot
## 4.7), which would put a glyph after a half-pixel advance a picture pixel early. Under 1 it keeps
## them as they are; a place is then off by about a millionth of a layout pixel a glyph, always
## under, so every glyph pixel still covers its picture pixel's centre (the font sheet's screenshot,
## `tests/screenshots/shot_thin_font.gd`, draws them).
const UNROUNDED: float = 1.0 - 1.0 / 1048576.0

static var _font: FontFile = null


## The thin face's font, made the first time it is asked for.
static func font() -> FontFile:
	if _font == null:
		_font = make()
	return _font


## The font sizes made: the sheet's faces' cap heights, smallest first.
static func sizes() -> Array[int]:
	var out: Array[int] = []
	for face: Dictionary in METRICS.data["faces"]:
		out.append(int(face["size"]))
	return out


## Whether the font draws text of `size` with an outline of `outline`.
static func has_size(size: int, outline: int) -> bool:
	return sizes().has(size) and outline >= 0 and outline <= BitmapFont.MAX_OUTLINE


## A face's line in layout pixels (ascent, descent), whole layout pixels: its ascent, and its
## descent with the outline's pixel under it, each rounded up.
static func line_of(face: Dictionary, detail: float) -> Vector2:
	return Vector2(ceilf(float(face["ascent"]) / detail), ceilf(float(int(face["descent"]) + 1) / detail))


## A new FontFile of every face and outline from the sheet and its metrics, each glyph's advance a
## whole picture pixel, drawn where it falls (UNROUNDED).
static func make() -> FontFile:
	var data: Dictionary = METRICS.data
	var detail: float = float(data["detail"])
	var file: FontFile = BitmapFont.new_file()
	for face: Dictionary in data["faces"]:
		var size: int = int(face["size"])
		BitmapFont.add_size(file, size, data, face, BitmapFont.pages_of(SHEET, face), 1, line_of(face, detail), 1.0 / detail)
		file.set_cache_scale(0, size, UNROUNDED)
	return file

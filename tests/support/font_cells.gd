extends RefCounted
## What a text of a bitmap font (`PixelFont`, `ThinFont`) must look like, put together from its glyph sheet and its table of
## cells alone, not by the font: whole pixels of the sheet, a pixel a pixel. `tests/core/test_pixel_font.gd` reads letters
## in it; `tests/smoke/renderer_shaders.gd` draws the same text with the font and compares.


## Whether `sheet` (as the game loads it) is the one `metrics`' cells were made with: their "sheet" is its fingerprint.
static func is_of_one_drawing(sheet: Image, metrics: Dictionary) -> bool:
	var pixels: Image = sheet.duplicate() as Image
	pixels.convert(Image.FORMAT_LA8)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(pixels.get_data())
	return hash.finish().hex_encode() == String(metrics["sheet"])


## The pixels `text` fills in `face` (an entry of `metrics`' "faces"), from the pen's start on the baseline. `step`: what each
## letter's advance is rounded up to, in the sheet's pixels.
static func line(sheet: Image, metrics: Dictionary, face: Dictionary, text: String, step: int) -> Dictionary[Vector2i, bool]:
	var on: Dictionary[Vector2i, bool] = {}
	var pad: int = int(metrics["pad"])
	var gap: int = int(face["gap"])
	var pen: int = 0
	for letter: String in text:
		var cell: Array = face["glyphs"][String(metrics["chars"]).find(letter)]
		for y in int(face["cell_height"]):
			for x in int(cell[2]):
				if sheet.get_pixel(int(cell[0]) + x, int(face["top"]) + int(cell[1]) + y).a > 0.5:
					on[Vector2i(pen + x + floori(float(gap) * 0.5) - pad, y - int(face["ascent"]) - pad)] = true
		pen += ceili(float(int(cell[3]) + gap) / float(step)) * step
	return on


## `on` as rows of # and spaces, to be read.
static func rows(on: Dictionary[Vector2i, bool]) -> PackedStringArray:
	var box := Rect2i(on.keys()[0] as Vector2i, Vector2i.ONE)
	for at: Vector2i in on:
		box = box.merge(Rect2i(at, Vector2i.ONE))
	var out: PackedStringArray = PackedStringArray()
	for y in range(box.position.y, box.end.y):
		var row: String = ""
		for x in range(box.position.x, box.end.x):
			row += "#" if on.has(Vector2i(x, y)) else " "
		out.append(row.rstrip(" "))
	return out

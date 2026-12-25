class_name ArtPixels
extends RefCounted
## What a picture is made of, read from its pixels: the colours it is mostly drawn in and the pixels
## that show. One reader for everything that takes its look from art rather than numbers: a room's
## walls and floor (`RoomBase.surface_colors`, `floor_colors`), a light spot's colour (`LightSpot`),
## a body breaking into motes of its own art and a mote source's mask (gameplay/feel). A pixel shows
## when its alpha is at least a half. Static only; it reads textures and keeps nothing.

## The colours of art that count, at most; a colour on fewer pixels than MIN_SHARE of the most common
## one's is left out (a speck of trim).
const SHADES: int = 3
const MIN_SHARE: float = 0.1


## The colours of the art `texture` (only its `region` when one is given: a frame of a sheet): its
## most common ones, lightest first (light, base, shadow; always three, a colour repeated when it
## has fewer). Empty when there is no art to read.
static func colours_of(texture: Texture2D, region: Rect2i = Rect2i()) -> PackedColorArray:
	return three(top_colours(count_colours(texture, {}, region)))


## The pixels of `texture` (within `region` when it has one) that show, as positions in the region,
## every `step`-th of them in reading order. Empty for no texture.
static func pixels_of(texture: Texture2D, region: Rect2i = Rect2i(), step: int = 1) -> PackedVector2Array:
	var found := PackedVector2Array()
	var image: Image = image_of(texture)
	if image == null:
		return found
	var area: Rect2i = _area_of(image, region)
	var texels: PackedInt32Array = _texels(image, area)
	var width: int = area.size.x
	var n: int = 0
	for y in area.size.y:
		for x in width:
			if texels[y * width + x] < 0:
				if n % maxi(step, 1) == 0:
					found.append(Vector2(x, y))
				n += 1
	return found


## The pixels of `texture` that show in `area` (what of it is on the picture), looked at every `step`-th across
## and down, as positions in the area; with `ends`, only the first and the last of each row.
static func shown_in(texture: Texture2D, area: Rect2i, step: int = 1, ends: bool = false) -> PackedVector2Array:
	var found := PackedVector2Array()
	var image: Image = image_of(texture)
	if image == null:
		return found
	var there: Rect2i = Rect2i(Vector2i.ZERO, image.get_size()).intersection(area)
	var texels: PackedInt32Array = _texels(image, there)
	var width: int = there.size.x
	var corner: Vector2 = there.position - area.position
	var every: int = maxi(step, 1)
	for y in range(0, there.size.y, every):
		var row: int = y * width
		var from: int = 0
		while from < width and texels[row + from] >= 0:
			from += every
		if from >= width:
			continue
		if not ends:
			for x in range(from, width, every):
				if texels[row + x] < 0:
					found.append(corner + Vector2(x, y))
			continue
		found.append(corner + Vector2(from, y))
		var last: int = floori(float(width - 1) / float(every)) * every
		while texels[row + last] >= 0:
			last -= every
		if last > from:
			found.append(corner + Vector2(last, y))
	return found


## The part of its texture `sprite` shows: its frame of a sheet, of its region when it has one (empty with
## no texture).
static func frame_of(sprite: Sprite2D) -> Rect2i:
	if sprite == null or sprite.texture == null:
		return Rect2i()
	var sheet: Rect2i = Rect2i(sprite.region_rect) if sprite.region_enabled else Rect2i(Vector2i.ZERO, Vector2i(sprite.texture.get_size()))
	var size: Vector2i = sheet.size / Vector2i(maxi(sprite.hframes, 1), maxi(sprite.vframes, 1))
	return Rect2i(sheet.position + Vector2i(sprite.frame % maxi(sprite.hframes, 1), sprite.frame / maxi(sprite.hframes, 1)) * size, size)


## Adds the pixels of `texture` that show (of its `region` only, when one is given) to `counts`
## (RGBA32 -> pixels) and returns it.
static func count_colours(texture: Texture2D, counts: Dictionary, region: Rect2i = Rect2i()) -> Dictionary:
	var image: Image = image_of(texture)
	if image == null:
		return counts
	for texel in _texels(image, _area_of(image, region)):
		if texel < 0:
			var rgba: int = (texel & 0xFF) << 24 | (texel & 0xFF00) << 8 | (texel & 0xFF0000) >> 8 | 0xFF
			counts[rgba] = int(counts.get(rgba, 0)) + 1
	return counts


## The most common colours of `counts` (RGBA32 -> pixels), most common first: at most SHADES, none on
## fewer than MIN_SHARE of the most common one's pixels. Empties `counts`' top colours.
static func top_colours(counts: Dictionary) -> PackedColorArray:
	var found := PackedColorArray()
	var most: int = 0
	for rgba: int in counts:
		most = maxi(most, int(counts[rgba]))
	while found.size() < SHADES and not counts.is_empty():
		var top: int = most_common(counts)
		if float(counts[top]) < float(most) * MIN_SHARE:
			break
		found.append(Color.hex(top))
		counts.erase(top)
	return found


## `colours` as three shades, lightest first: light, base, shadow (a colour repeated when there are
## fewer; empty for none).
static func three(colours: PackedColorArray) -> PackedColorArray:
	var sorted: Array[Color] = []
	for colour in colours:
		sorted.append(colour)
	sorted.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() > b.get_luminance())
	match sorted.size():
		0:
			return PackedColorArray()
		1:
			return PackedColorArray([sorted[0], sorted[0], sorted[0]])
		2:
			return PackedColorArray([sorted[0], sorted[0], sorted[1]])
	return PackedColorArray([sorted[0], sorted[1], sorted[2]])


## The colour of `counts` (RGBA32 -> pixels) on the most pixels, -1 for none.
static func most_common(counts: Dictionary) -> int:
	var best: int = -1
	var most: int = 0
	for rgba: int in counts:
		if int(counts[rgba]) > most:
			most = int(counts[rgba])
			best = rgba
	return best


## `texture`'s image to read (decompressed; not to change: a texture may hand out the one it keeps), or null
## when there is none. What reads art while playing reads it here: from memory where it is on a
## shared page (`TexturePage.kept_image_of`), else from its own picture. `get_image` of a region would fetch its whole page back
## from the GPU (about 90 ms in a browser, 2026-12-25).
static func image_of(texture: Texture2D) -> Image:
	if texture == null:
		return null
	var image: Image = TexturePage.kept_image_of(texture)
	if image == null:
		image = TexturePage.source_of(texture).get_image()
	if image == null or image.is_empty():
		return null
	if image.is_compressed():
		image.decompress()
	return image


## `image`'s pixels in `area` (on it), an int each, row by row: red in the lowest byte, alpha in the highest,
## so a pixel that shows (an alpha of a half or more) is a negative number. Read far faster than `get_pixel`;
## only the area is copied, as a sheet of frames may be a hundred times the frame asked for.
static func _texels(image: Image, area: Rect2i) -> PackedInt32Array:
	if not area.has_area():
		return PackedInt32Array()
	var part: Image = image.get_region(area)
	if part.has_mipmaps():
		part.clear_mipmaps()
	if part.get_format() != Image.FORMAT_RGBA8:
		part.convert(Image.FORMAT_RGBA8)
	return part.get_data().to_int32_array()


static func _area_of(image: Image, region: Rect2i) -> Rect2i:
	var area := Rect2i(Vector2i.ZERO, image.get_size())
	return area.intersection(region) if region.has_area() else area

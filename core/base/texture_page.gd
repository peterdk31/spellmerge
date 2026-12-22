class_name TexturePage
extends RefCounted
## Textures drawn one after another put on one page, so they are one draw call (the performance pass
## of 2026-11-21, round two: "an enemy is 1 draw call instead of 2", "a candle is 1 call instead of
## 2"). Godot draws a run of canvas items in one call only while they read one texture (and one
## material); an enemy's body and its face's sheets, or a candle's wax and its flame's frames, each
## in a file of its own, are a call each. `regions_of(textures)` copies their pixels side by side
## onto one page (a row, GAP clear pixels apart) and hands back an `AtlasTexture` on it for each, the
## same size: drawn as the texture was (nearest filtering, into the same rect), it puts the same
## pixels on screen. Each region keeps its texture's detail (`ArtDetail.mark`): a 2x sprite and a 1x
## sheet may share a page, each drawn at its own size in the world. An `AtlasTexture` given is copied by its region (a strip's frame).
##
## Made once for each list of textures (a kind's body and face, a decal's art) and kept: every enemy
## of a kind, every candle, shares its page, so neighbours of one kind batch as well. A region given
## again (a look set up a second time) stands for the texture it was made from. When a texture's
## pixels cannot be read (none, compressed past reading) the textures are handed back as they are.
## View only: nothing of the game reads it. Not state, made at load or a spawn, never a frame.
##
## **The shared pages** (the drawing audit's follow-up, 2026-12-14: in a fight, about half a frame's
## draw calls were the y-sorted bodies, each kind's page, each prop layer's and each decal's file a
## call of its own as their neighbours by y changed texture): the small art of every foe kind, prop
## and room is packed once onto a few big pages (`SharedBuild`, behind the loading screen before the
## first play: `core/loading/shared_page_task.gd`), so bodies, props and decals of any kind standing
## by each other read one texture and are one call. `shared_of(texture)` is a texture's region on them
## (the texture itself when it is on none), and `regions_of` hands back the shared regions when every
## texture asked is on them. Same pixels, same rect, nearest: the picture is the same.

## Clear pixels between two textures on a page, so a scaled draw's edge never reads its neighbour.
const GAP: int = 2

## The regions made, by the list of textures they were made from.
static var _made: Dictionary = {}
## Each region's own texture (a region given again stands for it).
static var _source: Dictionary[Texture2D, Texture2D] = {}
## The pages' images, by page (for tests: a headless run reads these, not the GPU's copy).
static var _images: Dictionary[Texture2D, Image] = {}
## The shared pages' side (WebGL 2 promises textures this big), and the biggest texture put on them,
## wide (a strip of frames side by side) and tall (a bigger one, a floor or the hub's long strips, keeps
## its own).
const SHARED_SIDE: int = 2048
const SHARED_WIDEST: int = 1024
const SHARED_MOST: int = 512
## Each texture on the shared pages, its region there (`SharedBuild.seal`).
static var _shared_regions: Dictionary[Texture2D, AtlasTexture] = {}
## The shared pages made (for tests and the census).
static var shared_pages: Array[Texture2D] = []
## Tinted copies on the shared pages, by their texture and then by the tint (`tinted_of`).
static var _tinted: Dictionary[Texture2D, Dictionary] = {}


## A copy of each of `textures` on one page, in order (null stays null; a texture listed twice is
## one copy); `textures` itself when one cannot be copied.
static func regions_of(textures: Array[Texture2D]) -> Array[Texture2D]:
	var sources: Array[Texture2D] = []
	for texture: Texture2D in textures:
		sources.append(_source.get(texture, texture) as Texture2D if texture != null else null)
	var known: Variant = _made.get(sources, null)
	if known != null:
		return known
	var on_shared: Array[Texture2D] = _shared_list(sources)
	if not on_shared.is_empty():
		_made[sources] = on_shared
		return on_shared
	var made: Array[Texture2D] = _page(sources)
	_made[sources] = made
	for i in made.size():
		if made[i] != null and made[i] != sources[i]:
			_source[made[i]] = sources[i]
	return made


## `texture`'s region on the shared pages, or `texture` itself when it is on none (null: null).
static func shared_of(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	return _shared_regions.get(_source.get(texture, texture), texture) as Texture2D


## A copy of `texture` on the shared pages with `tint` multiplied in, as `modulate` would draw it (each
## channel rounded to a byte: within 1/255 of a modulated draw, which rounds after blending; invisible),
## or null when none was made (a glow no scene starts with, a boss's phase: drawn modulated). Drawn with a white
## modulate, it batches with the white-modulated art beside it, which a tinted modulate never does (a
## change of modulate between two items is a new draw call in Godot's 2D renderer).
static func tinted_of(texture: Texture2D, tint: Color) -> Texture2D:
	if texture == null:
		return null
	var by_tint: Dictionary = _tinted.get(_source.get(texture, texture), {})
	return by_tint.get(tint, null) as Texture2D


## How many textures (and tinted copies) are on the shared pages.
static func shared_count() -> int:
	var count: int = _shared_regions.size()
	for by_tint: Dictionary in _tinted.values():
		count += by_tint.size()
	return count


## Whether `texture` is on the shared pages.
static func is_shared(texture: Texture2D) -> bool:
	return texture != null and _shared_regions.has(_source.get(texture, texture) as Texture2D)


## Forgets the shared pages (tests; a texture shown from them keeps its region).
static func forget_shared() -> void:
	for region: AtlasTexture in _shared_regions.values():
		_source.erase(region)
	_shared_regions.clear()
	for page: Texture2D in shared_pages:
		_images.erase(page)
	shared_pages.clear()
	for by_tint: Dictionary in _tinted.values():
		for region: Texture2D in by_tint.values():
			_source.erase(region)
	_tinted.clear()
	_made.clear()


## The shared regions of `sources` in order (null stays null), or empty when one is on no shared page
## or none is given.
static func _shared_list(sources: Array[Texture2D]) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var any: bool = false
	for texture: Texture2D in sources:
		if texture == null:
			out.append(null)
			continue
		var region: AtlasTexture = _shared_regions.get(texture, null)
		if region == null:
			return []
		out.append(region)
		any = true
	return out if any else []


## The texture `region` was copied from (itself when it is no page's).
static func source_of(region: Texture2D) -> Texture2D:
	return _source.get(region, region) as Texture2D


## The pixels a region holds, from its page's own image (null for none; for tests).
static func pixels_of(region: Texture2D) -> Image:
	var atlas := region as AtlasTexture
	var page: Image = _images.get(atlas.atlas, null) if atlas != null else null
	return page.get_region(Rect2i(atlas.region)) if page != null else null


static func _page(sources: Array[Texture2D]) -> Array[Texture2D]:
	var images: Array[Image] = []
	var at: Dictionary[Texture2D, int] = {}
	var width: int = 0
	var height: int = 0
	for texture: Texture2D in sources:
		if texture == null or at.has(texture):
			continue
		var image: Image = _image_of(texture)
		if image == null:
			return sources.duplicate()
		at[texture] = width
		images.append(image)
		width += image.get_width() + GAP
		height = maxi(height, image.get_height())
	if images.is_empty():
		return sources.duplicate()
	var page := Image.create_empty(width - GAP, height, false, Image.FORMAT_RGBA8)
	var x: int = 0
	for image: Image in images:
		page.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(x, 0))
		x += image.get_width() + GAP
	var page_texture := ImageTexture.create_from_image(page)
	_images[page_texture] = page
	var made: Array[Texture2D] = []
	var regions: Dictionary[Texture2D, AtlasTexture] = {}
	for texture: Texture2D in sources:
		if texture == null:
			made.append(null)
			continue
		if not regions.has(texture):
			var region := AtlasTexture.new()
			region.atlas = page_texture
			region.region = Rect2(Vector2(at[texture], 0.0), texture.get_size())
			# Drawn as finely as its source (a 2x sprite stays at half size: ArtDetail).
			ArtDetail.mark(region, ArtDetail.of(texture))
			regions[texture] = region
		made.append(regions[texture])
	return made


## `texture`'s pixels as RGBA8 (an atlas region's own), or null when they cannot be read.
static func _image_of(texture: Texture2D) -> Image:
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return null
	image = image.duplicate() as Image
	if image.is_compressed() and image.decompress() != OK:
		return null
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	if Vector2(image.get_size()) != texture.get_size():
		return null
	return image


## Builds the shared pages in parts (a LoadTask's units): `gather` the content's art, `read` its pixels
## a few textures a call, then `seal` packs them, shelf by shelf, onto pages of SHARED_SIDE and makes
## the regions. Textures already shared, unreadable or bigger than SHARED_MOST a side are left out.
class SharedBuild:
	extends RefCounted

	## Folders whose art is left off (set before `gather`: a floor's art, which is baked, never drawn
	## among the bodies).
	var skip_dirs: PackedStringArray = PackedStringArray()
	var _textures: Array[Texture2D] = []
	## The tint each texture is put on with (white: its own pixels), and each texture's source (a
	## tinted copy's untinted texture).
	var _tints: Array[Color] = []
	var _seen: Dictionary[Object, bool] = {}
	var _tint_seen: Dictionary[String, bool] = {}
	var _images: Array[Image] = []
	var _read: int = 0

	## Every texture of `what` (a Resource's stored properties, arrays and sub-resources; a scene's
	## nodes' properties, their scripts' texture constants and the scenes it holds), at any depth.
	func gather(what: Variant) -> void:
		if what is Texture2D:
			_take(what as Texture2D)
		elif what is Array:
			for item: Variant in what:
				gather(item)
		elif what is Dictionary:
			for item: Variant in (what as Dictionary).values():
				gather(item)
		elif what is PackedScene:
			if _seen.has(what):
				return
			_seen[what] = true
			var state: SceneState = (what as PackedScene).get_state()
			for node in state.get_node_count():
				for at in state.get_node_property_count(node):
					var value: Variant = state.get_node_property_value(node, at)
					if value is Script:
						# Its texture constants (a face's sheets), not what else it preloads.
						for constant: Variant in (value as Script).get_script_constant_map().values():
							if constant is Texture2D:
								_take(constant as Texture2D)
					else:
						gather(value)
				_scene_tints(state, node)
				var instance: PackedScene = state.get_node_instance(node)
				if instance != null:
					gather(instance)
		elif what is Resource and not (what is Script) and not (what is Shader):
			if _seen.has(what):
				return
			_seen[what] = true
			for property: Dictionary in (what as Resource).get_property_list():
				if int(property.usage) & PROPERTY_USAGE_STORAGE and property.name != "script":
					gather((what as Resource).get(property.name))

	## A copy of `texture` with `tint` multiplied in, on the pages too (`tinted_of`). White adds none.
	func tint(texture: Texture2D, tint_by: Color) -> void:
		if texture == null or tint_by == Color.WHITE or not (texture is CompressedTexture2D):
			return
		var key: String = "%d %s" % [texture.get_instance_id(), tint_by]
		if _tint_seen.has(key):
			return
		_tint_seen[key] = true
		_textures.append(texture)
		_tints.append(tint_by)

	## A scene node whose script names texture constants drawn tinted (`PAGE_TINTED`, their names)
	## and the property that tints them (`PAGE_TINT`, a Color; a face's eyes and its glow): a tinted
	## copy of each for the node's value, so it draws from the page with a white modulate.
	func _scene_tints(state: SceneState, node: int) -> void:
		var script: Script = null
		var tint_by: Variant = null
		var tint_name: StringName = &""
		for at in state.get_node_property_count(node):
			if state.get_node_property_name(node, at) == &"script":
				script = state.get_node_property_value(node, at) as Script
		if script == null:
			return
		var constants: Dictionary = script.get_script_constant_map()
		if not constants.has(&"PAGE_TINT") or not constants.has(&"PAGE_TINTED"):
			return
		tint_name = constants[&"PAGE_TINT"]
		for at in state.get_node_property_count(node):
			if state.get_node_property_name(node, at) == tint_name:
				tint_by = state.get_node_property_value(node, at)
		if not (tint_by is Color):
			return
		for name: StringName in constants[&"PAGE_TINTED"]:
			tint(constants.get(name, null) as Texture2D, tint_by as Color)

	## How many textures were gathered.
	func count() -> int:
		return _textures.size()

	## Reads the next `most` textures' pixels. True once every one is read.
	func read(most: int) -> bool:
		var end: int = mini(_read + most, _textures.size())
		while _read < end:
			var image: Image = TexturePage._image_of(_textures[_read])
			_images.append(_tinted_image(image, _tints[_read]) if image != null else null)
			_read += 1
		return _read >= _textures.size()

	## Packs what was read onto shared pages and makes their regions. Returns how many pages it made.
	func seal() -> int:
		read(_textures.size())
		var pages: Array[Image] = []
		var used: PackedInt32Array = PackedInt32Array()
		# The tallest first, each on the first shelf with room for it, so a shelf holds pictures of
		# about one height and its end is filled by later ones (in the order gathered, half a page went
		# to the gaps). A tie keeps the order gathered: the same pages every time.
		var order: Array[int] = []
		for i in _textures.size():
			if _images[i] != null:
				order.append(i)
		order.sort_custom(func(a: int, b: int) -> bool:
			var tall_a: int = _images[a].get_height()
			var tall_b: int = _images[b].get_height()
			return a < b if tall_a == tall_b else tall_a > tall_b)
		# Where each texture goes (page, x, y; page -1: none), and the shelves (page, y, the x free from).
		var places: Array[Vector3i] = []
		places.resize(_textures.size())
		places.fill(Vector3i(-1, 0, 0))
		var shelves: Array[Vector3i] = []
		for i: int in order:
			var image: Image = _images[i]
			var w: int = image.get_width()
			var h: int = image.get_height()
			var on: int = 0
			while on < shelves.size() and shelves[on].z + w > SHARED_SIDE:
				on += 1
			if on == shelves.size():
				if pages.is_empty() or used[-1] + h > SHARED_SIDE:
					pages.append(Image.create_empty(SHARED_SIDE, SHARED_SIDE, false, Image.FORMAT_RGBA8))
					used.append(0)
				shelves.append(Vector3i(pages.size() - 1, used[-1], 0))
				used[-1] += h + GAP
			var shelf: Vector3i = shelves[on]
			pages[shelf.x].blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(shelf.z, shelf.y))
			places[i] = Vector3i(shelf.x, shelf.z, shelf.y)
			shelves[on].z += w + GAP
		var made: Array[Texture2D] = []
		for p in pages.size():
			# Only as tall as its shelves (video memory).
			var image: Image = pages[p].get_region(Rect2i(0, 0, SHARED_SIDE, maxi(used[p] - GAP, 1)))
			var texture := ImageTexture.create_from_image(image)
			# The page's CPU copy, for tests (`pixels_of`); a release build keeps none.
			if OS.is_debug_build():
				TexturePage._images[texture] = image
			TexturePage.shared_pages.append(texture)
			made.append(texture)
		for i in _textures.size():
			if places[i].x < 0:
				continue
			var source: Texture2D = _textures[i]
			var region := AtlasTexture.new()
			region.atlas = made[places[i].x]
			region.region = Rect2(Vector2(places[i].y, places[i].z), source.get_size())
			ArtDetail.mark(region, ArtDetail.of(source))
			TexturePage._source[region] = source
			if _tints[i] == Color.WHITE:
				TexturePage._shared_regions[source] = region
			else:
				if not TexturePage._tinted.has(source):
					TexturePage._tinted[source] = {}
				(TexturePage._tinted[source] as Dictionary)[_tints[i]] = region
		_images.clear()
		# A list asked for before is on the shared pages from now on (no kind's page of its own).
		TexturePage._made.clear()
		return made.size()

	## `image` with `tint_by` multiplied in, each channel rounded to the nearest byte as the GPU
	## writes a modulated texel (white: `image` itself).
	static func _tinted_image(image: Image, tint_by: Color) -> Image:
		if tint_by == Color.WHITE:
			return image
		var bytes: PackedByteArray = image.get_data()
		var by: PackedFloat32Array = PackedFloat32Array([tint_by.r, tint_by.g, tint_by.b, tint_by.a])
		for i in bytes.size():
			bytes[i] = clampi(roundi(float(bytes[i]) * by[i % 4]), 0, 255)
		return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, bytes)

	func _take(texture: Texture2D) -> void:
		if _seen.has(texture) or TexturePage._shared_regions.has(texture) or TexturePage._source.has(texture):
			return
		_seen[texture] = true
		# Imported art only (a texture made in code may change; its pixels may not be readable yet).
		if not (texture is CompressedTexture2D):
			return
		for dir: String in skip_dirs:
			if texture.resource_path.begins_with(dir):
				return
		var size: Vector2 = texture.get_size()
		if size.x < 1.0 or size.y < 1.0 or size.x > SHARED_WIDEST or size.y > SHARED_MOST:
			return
		_textures.append(texture)
		_tints.append(Color.WHITE)

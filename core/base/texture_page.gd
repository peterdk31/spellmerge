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
## The shared pages' side (WebGL 2 promises textures this big), and the biggest side of a texture put
## on them (a bigger one, a floor or a long strip, keeps its own).
const SHARED_SIDE: int = 2048
const SHARED_MOST: int = 512
## Each texture on the shared pages, its region there (`SharedBuild.seal`).
static var _shared: Dictionary[Texture2D, AtlasTexture] = {}
## The shared pages made (for tests and the census).
static var shared_pages: Array[Texture2D] = []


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
	return _shared.get(_source.get(texture, texture), texture) as Texture2D


## Whether `texture` is on the shared pages.
static func is_shared(texture: Texture2D) -> bool:
	return texture != null and _shared.has(_source.get(texture, texture) as Texture2D)


## Forgets the shared pages (tests; a texture shown from them keeps its region).
static func forget_shared() -> void:
	for region: AtlasTexture in _shared.values():
		_source.erase(region)
	_shared.clear()
	for page: Texture2D in shared_pages:
		_images.erase(page)
	shared_pages.clear()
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
		var region: AtlasTexture = _shared.get(texture, null)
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
	var _seen: Dictionary[Object, bool] = {}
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

	## How many textures were gathered.
	func count() -> int:
		return _textures.size()

	## Reads the next `most` textures' pixels. True once every one is read.
	func read(most: int) -> bool:
		var end: int = mini(_read + most, _textures.size())
		while _read < end:
			_images.append(TexturePage._image_of(_textures[_read]))
			_read += 1
		return _read >= _textures.size()

	## Packs what was read onto shared pages and makes their regions. Returns how many pages it made.
	func seal() -> int:
		read(_textures.size())
		var pages: Array[Image] = []
		var used: PackedInt32Array = PackedInt32Array()
		var places: Array[Vector3i] = []
		var x: int = 0
		var y: int = 0
		var row: int = 0
		var page: Image = null
		for i in _textures.size():
			var image: Image = _images[i]
			if image == null:
				places.append(Vector3i(-1, 0, 0))
				continue
			var w: int = image.get_width()
			var h: int = image.get_height()
			if page != null and x + w > SHARED_SIDE:
				x = 0
				y += row + GAP
				row = 0
			if page == null or y + h > SHARED_SIDE:
				page = Image.create_empty(SHARED_SIDE, SHARED_SIDE, false, Image.FORMAT_RGBA8)
				pages.append(page)
				used.append(0)
				x = 0
				y = 0
				row = 0
			page.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(x, y))
			places.append(Vector3i(pages.size() - 1, x, y))
			used[pages.size() - 1] = maxi(used[pages.size() - 1], y + h)
			x += w + GAP
			row = maxi(row, h)
		var made: Array[Texture2D] = []
		for p in pages.size():
			# Only as tall as its shelves (video memory).
			var image: Image = pages[p].get_region(Rect2i(0, 0, SHARED_SIDE, maxi(used[p], 1)))
			var texture := ImageTexture.create_from_image(image)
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
			TexturePage._shared[source] = region
			TexturePage._source[region] = source
		_images.clear()
		return made.size()

	func _take(texture: Texture2D) -> void:
		if _seen.has(texture) or TexturePage._shared.has(texture) or TexturePage._source.has(texture):
			return
		_seen[texture] = true
		# Imported art only (a texture made in code may change; its pixels may not be readable yet).
		if not (texture is CompressedTexture2D):
			return
		for dir: String in skip_dirs:
			if texture.resource_path.begins_with(dir):
				return
		var size: Vector2 = texture.get_size()
		if size.x < 1.0 or size.y < 1.0 or size.x > SHARED_MOST or size.y > SHARED_MOST:
			return
		_textures.append(texture)

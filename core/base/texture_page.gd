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
## **The shared pages** (the drawing audit's follow-up, 2026-12-14; a page a place since 2026-12-23): in
## a fight, about half a frame's draw calls were the y-sorted bodies, each kind's page, each prop
## layer's and each decal's file a call of its own as their neighbours by y changed texture. So the
## small art of all that may stand in one **place** (a biome, or the hub) is packed once onto one page of
## that place's (`SharedBuild`, behind the loading screen before the first play:
## `core/loading/shared_page_task.gd`), and bodies, props and decals of any kind standing by each other
## read one texture and are one call. Art met in several places is on the page of each, so one place's
## page never fills up with another's art. `shared_of(texture, place)` is a texture's region on the
## place's page, and `regions_of` hands back shared regions when every texture asked is on one. Asked for
## a place that lacks it (a prop or a foe met where nothing says it may be), a texture comes from the
## first place that has it: the same pixels, at worst a draw call more. On no page it is itself.

## **How the spells light a picture is told by its region** (`lit_as`; 2026-12-27): a thing, a creature (softer) or its own
## colours whatever shines (a face's). One shader draws them all (gameplay/feel/lit_body.gdshader) and must be told which,
## for a material for each would break a batch wherever a face lies over its body or a foe stands by a pillar. So a shared
## region begins MARK of a texel to the right for each step of `Lit`: too little to move a pixel, and read exactly on the web, whose
## renderer is the one that needs it (`LitBodies.can_read_pages`).

## How the spells light a picture on a shared page.
enum Lit { THING, CREATURE, OWN_COLOURS }
## Texels a region is moved for each step of `Lit` (lit_body.gdshaderinc's `MARK`).
const MARK: float = 1.0 / 512.0

## Clear pixels between two textures on a page, so a scaled draw's edge never reads its neighbour.
const GAP: int = 2

## Any place: whichever has the art.
const ANYWHERE: StringName = &""

## The regions made, by the list of textures they were made from.
static var _made: Dictionary = {}
## Each region's own texture (a region given again stands for it).
static var _source: Dictionary[Texture2D, Texture2D] = {}
## The pages' images, by page (for tests: a headless run reads these, not the GPU's copy; a release build
## keeps none of the shared pages').
static var _images: Dictionary[Texture2D, Image] = {}
## The pixels (RGBA8, squeezed: a page's would take 14 MB plain) of each texture on the shared pages, and of
## what a body wears that is too big for one (`SharedBuild.keep`), in every build (`kept_image_of`).
static var _kept: Dictionary[Texture2D, PackedByteArray] = {}
## Which pixels of a body's texture show, a bit each (`shown_of`), made with the pages for what bodies wear.
static var _shown: Dictionary[Texture2D, PackedByteArray] = {}
## The shared pages' side (WebGL 2 promises textures this big), and the biggest texture put on them,
## wide (a strip of frames side by side) and tall (a bigger one, a floor or the hub's long strips, keeps
## its own).
const SHARED_SIDE: int = 2048
const SHARED_WIDEST: int = 1024
const SHARED_MOST: int = 512
## The biggest texture kept in memory though on no page (pixels): a staff's head in all its directions, a
## boss's sheet of eyes, never a floor.
const KEPT_MOST: int = 2048 * 1024
## A kept sheet of more than one row of frames this large (px, a staff's) is squeezed as strips a frame wide, one under
## another (`_strips_of`): a frame is nearly the one below it (a head in each caster's colours), and squeezes a third to
## a half smaller close by it.
const KEPT_STRIP: int = 96
## By place, in the order built: each texture on its page and its region there (`SharedBuild.seal_next`).
static var _shared_regions: Dictionary[StringName, Dictionary] = {}
## The shared pages made, all places' (for tests and the census), and each one's place.
static var shared_pages: Array[Texture2D] = []
static var _place_of_page: Dictionary[Texture2D, StringName] = {}
## How each shared region is lit.
static var _lit: Dictionary[Texture2D, int] = {}
## By place: the tinted copies on its page, by their texture and then by the tint (`tinted_of`).
static var _tinted: Dictionary[StringName, Dictionary] = {}


## A copy of each of `textures` on one page, in order (null stays null; a texture listed twice is
## one copy); `textures` itself when one cannot be copied. The regions on the shared page of `place`
## when all of them are on it, else on the first place's that has them all.
static func regions_of(textures: Array[Texture2D], place: StringName = ANYWHERE) -> Array[Texture2D]:
	var sources: Array[Texture2D] = []
	for texture: Texture2D in textures:
		sources.append(_source.get(texture, texture) as Texture2D if texture != null else null)
	var on_shared: Array[Texture2D] = _shared_list(sources, place)
	if not on_shared.is_empty():
		return on_shared
	var known: Variant = _made.get(sources, null)
	if known != null:
		return known
	var made: Array[Texture2D] = _page(sources)
	_made[sources] = made
	for i in made.size():
		if made[i] != null and made[i] != sources[i]:
			_source[made[i]] = sources[i]
	return made


## `texture`'s region on the shared page of `place`, else on the first place's that has it, else
## `texture` itself (null: null).
static func shared_of(texture: Texture2D, place: StringName = ANYWHERE) -> Texture2D:
	if texture == null:
		return null
	var source: Texture2D = source_of(texture)
	var at: StringName = _place_with([source] as Array[Texture2D], place)
	return _shared_regions[at][source] as Texture2D if at != ANYWHERE else texture


## A copy of `texture` on the shared pages with `tint` multiplied in, as `modulate` would draw it (each
## channel rounded to a byte: within 1/255 of a modulated draw, which rounds after blending; invisible),
## or null when none was made (a glow no scene starts with, a boss's phase: drawn modulated). Drawn with a white
## modulate, it batches with the white-modulated art beside it, which a tinted modulate never does (a
## change of modulate between two items is a new draw call in Godot's 2D renderer). Of a region on a
## place's page the copy on that place's, so what is drawn beside it stays on one page; of the texture
## itself the first place's that has one.
static func tinted_of(texture: Texture2D, tint: Color) -> Texture2D:
	if texture == null:
		return null
	var source: Texture2D = source_of(texture)
	var place: StringName = place_of(texture)
	if place != ANYWHERE:
		return _tint_in(place, source, tint)
	for other: StringName in _tinted:
		var found: Texture2D = _tint_in(other, source, tint)
		if found != null:
			return found
	return null


static func _tint_in(place: StringName, source: Texture2D, tint: Color) -> Texture2D:
	var by_tint: Dictionary = (_tinted.get(place, {}) as Dictionary).get(source, {})
	return by_tint.get(tint, null) as Texture2D


## How the spells light `region`, as it tells the shader itself (`Lit`; -1: it is on no shared page).
static func lit_as(region: Texture2D) -> int:
	return _lit.get(region, -1)


## The place whose shared page `region` is on (ANYWHERE: none's).
static func place_of(region: Texture2D) -> StringName:
	var atlas := region as AtlasTexture
	return place_of_page(atlas.atlas) if atlas != null else ANYWHERE


## The place the shared page `page` is of (ANYWHERE: no shared page).
static func place_of_page(page: Texture2D) -> StringName:
	return _place_of_page.get(page, ANYWHERE)


## The places that have a shared page, in the order built.
static func shared_places() -> Array[StringName]:
	return _shared_regions.keys()


## The shared pages of `place`: one, unless its art fills more than one (a test says so long before).
static func pages_of(place: StringName) -> Array[Texture2D]:
	return shared_pages.filter(func(page: Texture2D) -> bool: return place_of_page(page) == place)


## The textures on the shared pages of `place`, untinted.
static func textures_of(place: StringName) -> Array[Texture2D]:
	var found: Array[Texture2D] = []
	found.assign((_shared_regions.get(place, {}) as Dictionary).keys())
	return found


## How many textures (and tinted copies) are on the shared pages, one on several places' counted on each.
static func shared_count() -> int:
	var count: int = 0
	for place: StringName in _shared_regions:
		count += _shared_regions[place].size()
	for by_source: Dictionary in _tinted.values():
		for by_tint: Dictionary in by_source.values():
			count += by_tint.size()
	return count


## Whether `texture` is on a shared page.
static func is_shared(texture: Texture2D) -> bool:
	return texture != null and _place_with([source_of(texture)] as Array[Texture2D], ANYWHERE) != ANYWHERE


## Forgets the shared pages (tests; a texture shown from them keeps its region).
static func forget_shared() -> void:
	for by_source: Dictionary in _shared_regions.values():
		for region: AtlasTexture in by_source.values():
			_source.erase(region)
	_shared_regions.clear()
	_lit.clear()
	for page: Texture2D in shared_pages:
		_images.erase(page)
	shared_pages.clear()
	_kept.clear()
	_shown.clear()
	_place_of_page.clear()
	for by_source: Dictionary in _tinted.values():
		for by_tint: Dictionary in by_source.values():
			for region: Texture2D in by_tint.values():
				_source.erase(region)
	_tinted.clear()
	_made.clear()


## `place` when every one of `sources` (null aside) is on its page, else the first place on whose page
## they all are; ANYWHERE when there is none, or nothing to find.
static func _place_with(sources: Array[Texture2D], place: StringName) -> StringName:
	if sources.count(null) == sources.size():
		return ANYWHERE
	if _shared_regions.has(place) and _has_all(_shared_regions[place], sources):
		return place
	for other: StringName in _shared_regions:
		if other != place and _has_all(_shared_regions[other], sources):
			return other
	return ANYWHERE


static func _has_all(regions: Dictionary, sources: Array[Texture2D]) -> bool:
	for texture: Texture2D in sources:
		if texture != null and not regions.has(texture):
			return false
	return true


## The shared regions of `sources` in order (null stays null) on one place's page, `place`'s first, or
## empty when no place has them all or none is given.
static func _shared_list(sources: Array[Texture2D], place: StringName) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var at: StringName = _place_with(sources, place)
	if at != ANYWHERE:
		for texture: Texture2D in sources:
			out.append(_shared_regions[at][texture] as Texture2D if texture != null else null)
	return out


## The texture `region` was copied from (itself when it is no page's).
static func source_of(region: Texture2D) -> Texture2D:
	return _source.get(region, region) as Texture2D


## The pixels a region holds, from its page's own image (null for none; for tests).
static func pixels_of(region: Texture2D) -> Image:
	var atlas := region as AtlasTexture
	var page: Image = _images.get(atlas.atlas, null) if atlas != null else null
	return page.get_region(Rect2i(atlas.region)) if page != null else null


## A copy of `texture`'s own pixels (untinted, RGBA8) when it is on a shared page or kept beside them, from
## memory (null: neither).
## `Texture2D.get_image` asks the GPU for them, which in a browser waits for all it has yet to draw; so what
## reads art while playing asks here first (`ArtPixels.image_of`).
static func kept_image_of(texture: Texture2D) -> Image:
	var source: Texture2D = source_of(texture)
	if source == null or not _kept.has(source):
		return null
	var size := Vector2i(source.get_size())
	var laid: Vector2i = _strips_size(size)
	var data: PackedByteArray = _kept[source].decompress(laid.x * laid.y * 4, FileAccess.COMPRESSION_ZSTD)
	var strips: Image = Image.create_from_data(laid.x, laid.y, false, Image.FORMAT_RGBA8, data)
	if laid == size:
		return strips
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for strip in size.x / KEPT_STRIP:
		image.blit_rect(strips, Rect2i(0, strip * size.y, KEPT_STRIP, size.y), Vector2i(strip * KEPT_STRIP, 0))
	return image


## How large a picture of `size` is cut into strips: itself where it is no such sheet.
static func _strips_size(size: Vector2i) -> Vector2i:
	if size.x <= KEPT_STRIP or size.y <= KEPT_STRIP or size.x % KEPT_STRIP != 0 or size.y % KEPT_STRIP != 0:
		return size
	return Vector2i(KEPT_STRIP, size.y * (size.x / KEPT_STRIP))


## `image` cut into strips, one under another; itself where it is no sheet of such frames.
static func _strips_of(image: Image) -> Image:
	var size: Vector2i = image.get_size()
	var laid: Vector2i = _strips_size(size)
	if laid == size:
		return image
	var out: Image = Image.create_empty(laid.x, laid.y, false, image.get_format())
	for strip in size.x / KEPT_STRIP:
		out.blit_rect(image, Rect2i(strip * KEPT_STRIP, 0, KEPT_STRIP, size.y), Vector2i(0, strip * size.y))
	return out


## Which pixels of `texture`'s own show (an alpha over a half), row by row, a bit each, the lowest first (`BitMap`'s
## order); empty when they cannot be read. A body's shade is drawn from it (gameplay/feel/shade_rows.gd). Made behind
## the loading screen for what the pages hold of the foes and what is kept beside them, else as it is first asked for.
static func shown_of(texture: Texture2D) -> PackedByteArray:
	var source: Texture2D = source_of(texture)
	if source == null:
		return PackedByteArray()
	if not _shown.has(source):
		_shown[source] = _shown_in(ArtPixels.image_of(source))
	return _shown[source]


static func _shown_in(image: Image) -> PackedByteArray:
	if image == null or image.is_empty():
		return PackedByteArray()
	var shows := BitMap.new()
	shows.create_from_image_alpha(image, 0.5)
	return (shows.get("data") as Dictionary)["data"]


static func _page(sources: Array[Texture2D]) -> Array[Texture2D]:
	var images: Array[Image] = []
	var at: Dictionary[Texture2D, int] = {}
	var width: int = 0
	var height: int = 0
	for texture: Texture2D in sources:
		if texture == null or at.has(texture):
			continue
		# From memory where it is kept (a boss's art): asking the GPU for it stops a browser (`kept_image_of`).
		var image: Image = kept_image_of(texture)
		if image == null:
			image = _image_of(texture)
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
	# (The page's CPU copy, for tests, as the shared pages'.)
	if OS.is_debug_build():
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


## Builds the shared pages in parts (a LoadTask's units): `gather` each place's content's art
## (`begin_place`, then what may stand there), `read` its pixels a few textures a call (one on several
## places' pages once), then `seal_next` packs a place a call onto a page of SHARED_SIDE and makes its
## regions. Unreadable textures and those bigger than SHARED_WIDEST or SHARED_MOST are left out.
class SharedBuild:
	extends RefCounted

	## Folders whose art is left off (set before `gather`: a floor's art, which is baked, never drawn
	## among the bodies).
	var skip_dirs: PackedStringArray = PackedStringArray()
	## What is told of a place first stays on its first page if its art ever fills more than one: the
	## foes, who are drawn the most and stand the closest, then all else.
	const FOES: int = 0
	const REST: int = 1

	## The side of a page (a test's may be smaller).
	var side: int = SHARED_SIDE
	## By place: the pictures on its page (their numbers in `_textures`), each FOES or REST, and what of its content was seen.
	var _pictures: Dictionary[StringName, Dictionary] = {}
	var _seen_in: Dictionary[StringName, Dictionary] = {}
	## The place being gathered.
	var _place: StringName = &""
	var _rank: int = REST
	## The pictures of every place, each once, and their numbers by texture and tint (`_put`).
	var _textures: Array[Texture2D] = []
	var _numbers: Dictionary[Array, int] = {}
	## The tint each texture is put on with (white: its own pixels), and each texture's source (a
	## tinted copy's untinted texture).
	var _tints: Array[Color] = []
	## How the spells light each texture (`Lit`): OWN_COLOURS where a script says so (`PAGE_OWN_COLOURS`), CREATURE where
	## only foes hold it (wherever they were met: a room's own foes come with the room), else THING.
	var _lit_as: Dictionary[Texture2D, int] = {}
	var _in_foe: bool = false
	var _seen: Dictionary = {}
	var _images: Array[Image] = []
	## Textures on no page whose pixels are kept all the same (`keep`), and how many of them are.
	var _beside: Array[Texture2D] = []
	var _kept_beside: int = 0
	var _seen_beside: Dictionary = {}
	var _keeping: bool = false
	var _read: int = 0
	var _sealed: int = 0

	## What is gathered from now on is `place`'s (again: added to what it has), of `rank` (FOES, REST).
	## The foes' first: what was seen already keeps its rank.
	func begin_place(place: StringName, rank: int = REST) -> void:
		_place = place
		_rank = rank
		if not _pictures.has(place):
			_pictures[place] = {}
			_seen_in[place] = {}
		_seen = _seen_in[place]

	## Whether `what` (a Resource) was met in any place's content so far.
	func met(what: Resource) -> bool:
		for seen: Dictionary in _seen_in.values():
			if seen.has(what):
				return true
		return false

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
						var constants: Dictionary = (value as Script).get_script_constant_map()
						for constant: Variant in constants.values():
							if constant is Texture2D:
								_take(constant as Texture2D)
						for name: StringName in constants.get(&"PAGE_OWN_COLOURS", []):
							_lit_as[constants[name] as Texture2D] = Lit.OWN_COLOURS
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
			var was_in_foe: bool = _in_foe
			_in_foe = what is EnemyBase or (_in_foe and not what is PropBase)
			var script := (what as Resource).get_script() as Script
			var read_only: Array = script.get_script_constant_map().get(&"PAGE_BESIDE", []) if script != null else []
			for property: Dictionary in (what as Resource).get_property_list():
				if not int(property.usage) & PROPERTY_USAGE_STORAGE or property.name == "script":
					continue
				if read_only.has(StringName(property.name)):
					_keep_read_only((what as Resource).get(property.name))
				else:
					gather((what as Resource).get(property.name))
			_in_foe = was_in_foe

	## Every imported picture of `what` (as `gather` finds them; not a frame cut from one, an `AtlasTexture`) is
	## kept in memory (`kept_image_of`) though it goes on no page: a boss's, a wizard's staff's, measured and
	## broken into motes while playing. After the pages' own are gathered.
	func keep(what: Variant) -> void:
		_seen = _seen_beside
		_keeping = true
		gather(what)
		_keeping = false
		_seen = _seen_in.get(_place, {})

	## Keeps the pictures of a property its script says is only read, never drawn (`PAGE_BESIDE`, the properties'
	## names; the shape a prop throws): one or an array of them.
	func _keep_read_only(what: Variant) -> void:
		if what is Texture2D:
			_keep(what as Texture2D)
		elif what is Array:
			for item: Variant in what:
				_keep_read_only(item)

	## Keeps `texture`: one `keep` found that is on no page, or one gathered for a page and too big for it.
	func _keep(texture: Texture2D) -> void:
		var size: Vector2 = texture.get_size()
		if texture is CompressedTexture2D and size.x * size.y <= KEPT_MOST and not _beside.has(texture) and not _numbers.has([texture, Color.WHITE]):
			_beside.append(texture)

	## A copy of `texture` with `tint` multiplied in, on the pages too (`tinted_of`). White adds none.
	func tint(texture: Texture2D, tint_by: Color) -> void:
		if _keeping or texture == null or tint_by == Color.WHITE or not (texture is CompressedTexture2D):
			return
		_put(texture, tint_by)

	## `texture`, tinted by `tint_by`, goes on the page of the place being gathered.
	func _put(texture: Texture2D, tint_by: Color) -> void:
		var key: Array = [texture, tint_by]
		if not _numbers.has(key):
			_numbers[key] = _textures.size()
			_textures.append(texture)
			_tints.append(tint_by)
		if _lit_as.get(texture, Lit.CREATURE) == Lit.CREATURE:
			_lit_as[texture] = Lit.CREATURE if _in_foe else Lit.THING
		var number: int = _numbers[key]
		_pictures[_place][number] = mini(_rank, _pictures[_place].get(number, _rank))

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

	## How many places there are pages of.
	func places() -> int:
		return _pictures.size()

	## How many pictures were gathered, one of several places once, and kept beside them.
	func count() -> int:
		return _textures.size() + _beside.size()

	## Reads the next `most` textures' pixels. True once every one is read.
	func read(most: int) -> bool:
		var end: int = mini(_read + most, _textures.size())
		while _read < end:
			var image: Image = TexturePage._image_of(_textures[_read])
			_squeeze(_textures[_read], image)
			if _is_foes(_read):
				_keep_shown(_textures[_read], image)
			_images.append(_tinted_image(image, _tints[_read]) if image != null else null)
			_read += 1
			most -= 1
		while _read >= _textures.size() and most > 0 and _kept_beside < _beside.size():
			if not TexturePage._kept.has(_beside[_kept_beside]):
				var image: Image = TexturePage._image_of(_beside[_kept_beside])
				_squeeze(_beside[_kept_beside], image)
				_keep_shown(_beside[_kept_beside], image)
			_kept_beside += 1
			most -= 1
		return _read >= _textures.size() and _kept_beside >= _beside.size()

	## Whether picture `number` is a foe's anywhere.
	func _is_foes(number: int) -> bool:
		return _pictures.values().any(func(ranks: Dictionary) -> bool: return int(ranks.get(number, REST)) == FOES)

	## Which pixels of `texture` show (`shown_of`) is kept too, once: no body waits for it in play.
	static func _keep_shown(texture: Texture2D, image: Image) -> void:
		if image != null and not TexturePage._shown.has(texture):
			TexturePage._shown[texture] = TexturePage._shown_in(image)

	## `texture`'s pixels `image` are kept, once.
	static func _squeeze(texture: Texture2D, image: Image) -> void:
		if image != null and not TexturePage._kept.has(texture):
			image.clear_mipmaps()
			TexturePage._kept[texture] = TexturePage._strips_of(image).get_data().compress(FileAccess.COMPRESSION_ZSTD)

	## Packs every place at once (`seal_next`). Returns how many pages were made.
	func seal() -> int:
		var before: int = TexturePage.shared_pages.size()
		while not seal_next():
			pass
		return TexturePage.shared_pages.size() - before

	## Packs the next place's pictures onto its page (a second when they do not fit) and makes their
	## regions. True once every place is packed.
	func seal_next() -> bool:
		read(count())
		if _sealed < _pictures.size():
			var place: StringName = _pictures.keys()[_sealed]
			_seal_place(place, _pictures[place])
			_sealed += 1
		if _sealed < _pictures.size():
			return false
		_images.clear()
		# The kinds' own pages made before are asked for no more.
		TexturePage._made.clear()
		return true

	func _seal_place(place: StringName, ranks: Dictionary) -> void:
		# The tallest first (`PagePacker`). A tie keeps the order gathered: the same pages every time.
		var order: Array = ranks.keys().filter(func(i: int) -> bool: return _images[i] != null)
		order.sort_custom(func(a: int, b: int) -> bool:
			var tall_a: int = _images[a].get_height()
			var tall_b: int = _images[b].get_height()
			return a < b if tall_a == tall_b else tall_a > tall_b)
		var packer := PagePacker.new(side, GAP)
		var spots: Array[Vector3i] = _packed(order, packer)
		if packer.pages() > 1:
			# Too much for one page: the foes' first, so what spills is a prop's or a decal's.
			var foes: Array = order.filter(func(i: int) -> bool: return ranks[i] == FOES)
			order = foes + order.filter(func(i: int) -> bool: return ranks[i] != FOES)
			packer = PagePacker.new(side, GAP)
			spots = _packed(order, packer)
		var pages: Array[Texture2D] = []
		for page in packer.pages():
			# Only as tall as its pictures (video memory).
			var image := Image.create_empty(side, packer.height_of(page), false, Image.FORMAT_RGBA8)
			for k in order.size():
				if spots[k].x == page:
					var picture: Image = _images[order[k]]
					image.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(spots[k].y, spots[k].z))
			var texture := ImageTexture.create_from_image(image)
			# The page's CPU copy, for tests (`pixels_of`); a release build keeps none.
			if OS.is_debug_build():
				TexturePage._images[texture] = image
			TexturePage.shared_pages.append(texture)
			TexturePage._place_of_page[texture] = place
			pages.append(texture)
		TexturePage._shared_regions[place] = {}
		TexturePage._tinted[place] = {}
		for k in order.size():
			var source: Texture2D = _textures[order[k]]
			var region := AtlasTexture.new()
			region.atlas = pages[spots[k].x]
			var lit: int = _lit_as[source]
			region.region = Rect2(Vector2(spots[k].y + lit * MARK, spots[k].z), source.get_size())
			TexturePage._lit[region] = lit
			ArtDetail.mark(region, ArtDetail.of(source))
			TexturePage._source[region] = source
			var tint_by: Color = _tints[order[k]]
			if tint_by == Color.WHITE:
				TexturePage._shared_regions[place][source] = region
			else:
				var by_source: Dictionary = TexturePage._tinted[place]
				if not by_source.has(source):
					by_source[source] = {}
				by_source[source][tint_by] = region

	## Where `packer` puts each of the pictures `order`, in order.
	func _packed(order: Array, packer: PagePacker) -> Array[Vector3i]:
		var spots: Array[Vector3i] = []
		for i: int in order:
			spots.append(packer.place(_images[i].get_size()))
		return spots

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
		if _seen.has(texture) or TexturePage._source.has(texture):
			return
		_seen[texture] = true
		# Imported art only (a texture made in code may change; its pixels may not be readable yet), or
		# a frame cut from it (a candle's flame, a `SpriteFrames` over a strip): a picture of its own.
		var art: Texture2D = (texture as AtlasTexture).atlas if texture is AtlasTexture else texture
		if not (art is CompressedTexture2D):
			return
		for dir: String in skip_dirs:
			if art.resource_path.begins_with(dir):
				return
		var size: Vector2 = texture.get_size()
		if size.x < 1.0 or size.y < 1.0:
			return
		if _keeping or size.x > SHARED_WIDEST or size.y > SHARED_MOST:
			_keep(texture)
			return
		_put(texture, Color.WHITE)

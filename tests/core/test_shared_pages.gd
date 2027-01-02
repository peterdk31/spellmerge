extends "res://tests/support/suite.gd"
## The shared texture pages (core/base/texture_page.gd, "The shared pages"; the drawing audit's
## follow-up, 2026-12-14): the small art of all that may stand in one place (the hub, a biome) packed onto
## one page of that place's behind the loading screen (core/loading/shared_page_task.gd), so the y-sorted
## bodies of any kind batch, however many places the game has. Each region holds its texture's own pixels
## at its own size and detail (the same picture); a place's foes, props and decals are on its page; two
## kinds of foe, a prop's layer and a laid decal draw from one page; the ground art stays off it; a
## texture on no page draws as it is.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const SharedPageTask := preload("res://core/loading/shared_page_task.gd")
const GroundLayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const ImpData: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const HuskData: EnemyBase = preload("res://content/enemies/bone_husk/bone_husk.tres")
const Pillar: PropBase = preload("res://content/props/crypt_pillar/crypt_pillar.tres")
const Arena01: PackedScene = preload("res://content/rooms/crypt/arena_01.tscn")

## The rows a place's page may take before the guard fails: the last 350 of TexturePage.SHARED_SIDE's
## 2,048 are the room to act in (a foe's art takes some 40 rows, a tombstone's 110).
const ROWS_MOST: int = 1700

var _world: AiFixture


func before_each() -> void:
	TexturePage.forget_shared()
	LaidPlaces.forget()
	SharedPageTask.built = false
	SharedPageTask.build_now(root)
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()
	TexturePage.forget_shared()
	LaidPlaces.forget()
	SharedPageTask.built = false


func _rgba(texture: Texture2D) -> PackedByteArray:
	var image: Image = texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image.get_data()


func _page_of(texture: Texture2D) -> Texture2D:
	return (texture as AtlasTexture).atlas if texture is AtlasTexture else null


func _content() -> PlaceContent:
	return PlaceContent.of(root.get_node(^"/root/Registry"))


func test_the_task_builds_one_page_a_place_of_the_content_s_own_pixels() -> void:
	check(SharedPageTask.built, "built")
	var places: Array[StringName] = _content().places()
	check(places.size() >= 3, "the hub's and each biome's (%s)" % [places])
	check_equal(TexturePage.shared_places(), places, "a page for every place")
	for place: StringName in places:
		var count: int = 0
		for source: Texture2D in TexturePage.textures_of(place):
			var region: Texture2D = TexturePage.shared_of(source, place)
			var named: String = "%s in %s" % [source.resource_path, place]
			check(region is AtlasTexture and TexturePage.place_of(region) == place, "%s: on the place's page" % named)
			check_equal(region.get_size(), source.get_size(), "%s: its own size" % named)
			check_equal(ArtDetail.of(region), ArtDetail.of(source), "%s: its own detail" % named)
			check(TexturePage.pixels_of(region).get_data() == _rgba(source), "%s: its own pixels" % named)
			check(TexturePage.kept_image_of(region).get_data() == _rgba(source), "%s: the same kept" % named)
			check(not source.resource_path.begins_with("res://art/grounds/"), "no ground art: %s" % named)
			count += 1
		check(count > 20, "%s: its foes', props' and decals' art (%d)" % [place, count])
	var kept: int = 0
	for squeezed: PackedByteArray in TexturePage._kept.values():
		kept += squeezed.size()
	print("test_shared_pages: %d pictures kept in %d KB" % [TexturePage._kept.size(), kept / 1024])
	check(kept < 8 * 1024 * 1024, "all their pixels are kept in a few MB (%d KB)" % (kept / 1024))


## One page a place is what makes its bodies one draw call. Told while there is still room, so that new
## art never meets a full page: past ROWS_MOST this fails, though everything still draws.
func test_no_place_s_page_is_filling_up() -> void:
	for place: StringName in TexturePage.shared_places():
		var pages: Array[Texture2D] = TexturePage.pages_of(place)
		check_equal(pages.size(), 1, "%s: its small art fits one page, so its bodies stay one draw call" % place)
		var rows: int = pages[0].get_height()
		check(rows <= ROWS_MOST, "The shared texture page of '%s' is filling up: %d of %d rows, and this test stops at %d. Past the last row its bodies read two textures and stop batching. Make room: smaller or fewer frames in the place's biggest strips, or art met in one place only named by that place (core/base/place_content.gd)." % [place, rows, TexturePage.SHARED_SIDE, ROWS_MOST])
		check(pages[0].get_width() <= TexturePage.SHARED_SIDE, "%s: no wider than WebGL 2 promises" % place)


## The places with no foes of their own: the hub.
const NO_FOES: Array[StringName] = [&"hub"]


## Every foe, prop and room that may be met in a place has all its small art on that place's page.
func test_each_place_s_foes_props_and_decals_are_on_its_own_page() -> void:
	var registry: Node = root.get_node(^"/root/Registry")
	var content: PlaceContent = _content()
	var run_content: RunContent = registry.call(&"run_content")
	for place: StringName in content.places():
		var on_page: Array[Texture2D] = TexturePage.textures_of(place)
		var standing: Array[Resource] = []
		standing.append_array(run_content.rooms.filter(func(room: RoomBase) -> bool: return room.biome == place))
		var rooms: int = standing.size()
		for foe: Resource in registry.call(&"get_all", &"enemies"):
			if (foe as EnemyBase).biomes.has(place):
				standing.append(foe)
		check(rooms > 0, "%s: rooms to look at" % place)
		check(NO_FOES.has(place) or standing.size() > rooms, "%s: foes to look at" % place)
		for run: RunDefinition in registry.call(&"get_all", &"runs"):
			for rules: MapRules in run.every_rules():
				if rules.biome != place:
					continue
				for rule: KindRule in rules.kinds:
					for from: StringName in rules.rooms_from(run_content, rule.kind):
						standing.append_array(run_content.templates_for(from, rule.kind))
		for item: Resource in standing:
			for texture: Texture2D in _small_art(item):
				check(on_page.has(texture), "%s: %s's %s is on its page" % [place, item.resource_path, texture.resource_path])
	# A prop, or a foe of no biome, is on the page of each place whose rooms place it (above), or, placed by
	# none, on every one's or on that of the boss that leaves it.
	for folder: StringName in [&"props", &"enemies"]:
		for item: Resource in registry.call(&"get_all", folder):
			if content.alone.has(item):
				continue
			for texture: Texture2D in _small_art(item):
				check(TexturePage.is_shared(texture), "%s's %s is on a page" % [item.resource_path, texture.resource_path])


## Regression (kept staffs KS2): the Sendoff's slingshot, which its kind of room stands in its one room, took 48 rows of every
## place's page and filled the graveyard's. Such a prop is on none, and its pixels are kept, as its shade is read in play.
func test_what_a_kind_of_room_stands_alone_is_on_no_page() -> void:
	var alone: Array[Resource] = _content().alone
	check(alone.any(func(prop: PropBase) -> bool: return prop.id == &"sendoff_sling"), "the slingshot is one")
	check(alone.any(func(prop: PropBase) -> bool: return FolkBase.is_cage(prop.id)), "a folk's cage is one")
	for prop: PropBase in alone:
		for layer: PropLayer in prop.looks[0].layers:
			check(not TexturePage.is_shared(layer.texture), "%s: on no page" % layer.texture.resource_path)
			check(TexturePage.kept_image_of(layer.texture) != null, "%s: kept" % layer.texture.resource_path)
			check(TexturePage.shared_of(layer.texture, &"graveyard") == layer.texture, "%s: drawn with its own art" % layer.texture.resource_path)


## A place that borrows holds of the other only the rooms its table asks for; the castle, which has a shop of its own,
## borrows none (another's pillars would fill its page).
func test_a_place_holds_only_the_rooms_its_table_borrows() -> void:
	check_equal(_borrowed_by(&"castle"), [] as Array[StringName], "what the castle borrows")
	var gardens: Array[StringName] = _borrowed_by(&"gardens")
	check(gardens.has(&"crypt_magician") and not gardens.has(&"crypt_shop"), "the gardens borrow what they have none of alone: %s" % [gardens])


func _borrowed_by(place: StringName) -> Array[StringName]:
	var borrowed: Array[StringName] = []
	for item: Resource in _content().of_place[place]:
		if item is RoomBase and (item as RoomBase).biome != place and not (item as RoomBase).walkway:
			borrowed.append((item as RoomBase).id)
	return borrowed


## The textures the pages take of `item` alone.
func _small_art(item: Resource) -> Array[Texture2D]:
	var build := TexturePage.SharedBuild.new()
	build.skip_dirs = SharedPageTask.SKIP_DIRS
	build.begin_place(&"asked")
	build.gather(item)
	return build._textures


## Regression: the shapes the shore's palms and trunks throw took a tenth of its page, though nothing draws them: a shade
## is drawn from pictures of its own (ShadePictures). Their pixels are kept, so none is read back while playing.
func test_a_thrown_shape_is_kept_beside_the_pages() -> void:
	var thrown: int = 0
	var props: Array = root.get_node(^"/root/Registry").call(&"get_all", &"props")
	# A shape may also be a picture that is drawn (a whole tombstone's, thrown by its broken look): that one is on its page.
	var drawn: Array[Texture2D] = []
	for prop: PropBase in props:
		for look: PropStateLook in prop.looks:
			for layer: PropLayer in look.layers:
				drawn.append_array([layer.texture] + layer.others)
	for prop: PropBase in props:
		for look: PropStateLook in prop.looks:
			for art: Texture2D in [look.casts_art] + look.casts_others:
				if art == null:
					continue
				thrown += 1
				check(TexturePage.kept_image_of(art) != null, "%s: its pixels are kept" % art.resource_path)
				if drawn.has(art):
					continue
				for place: StringName in TexturePage.shared_places():
					check(not TexturePage.textures_of(place).has(art), "%s: not on the page of %s" % [art.resource_path, place])
	check(thrown > 0, "props that throw a shape of their own")


## Should a place's art ever fill more than a page, its foes' is all on the first: a crowd stays one
## texture, and what spills is a prop's or a decal's.
func test_what_spills_onto_a_second_page_is_never_a_foe_s() -> void:
	TexturePage.forget_shared()
	var build := TexturePage.SharedBuild.new()
	build.skip_dirs = SharedPageTask.SKIP_DIRS
	build.side = 1024
	SharedPageTask.gather(build, _content())
	build.seal()
	var pages: Array[Texture2D] = TexturePage.pages_of(&"graveyard")
	check(pages.size() > 1, "a graveyard on smaller pages takes several (%d)" % pages.size())
	var foes: int = 0
	for foe: Resource in root.get_node(^"/root/Registry").call(&"get_all", &"enemies"):
		if not (foe as EnemyBase).biomes.has(&"graveyard"):
			continue
		foes += 1
		for texture: Texture2D in _small_art(foe):
			check(_page_of(TexturePage.shared_of(texture, &"graveyard")) == pages[0], "%s's %s on the first" % [foe.resource_path, texture.resource_path])
	check(foes > 1, "foes to look at (%d)" % foes)


## A foe of several sprites (the Grave Lantern: a body, its flame, its face) is drawn whole from the page
## of the place it stands in, whatever it is made of; a snapshot's sync keeps it there.
func test_every_sprite_of_a_foe_of_several_is_drawn_from_the_page() -> void:
	var layout: Node = own(Node.new())
	layout.set_meta(RoomBase.BIOME_META, &"graveyard")
	LaidPlaces.lay(0, null, layout)
	var looked_at: int = 0
	for foe: EnemyBase in root.get_node(^"/root/Registry").call(&"get_all", &"enemies"):
		if not foe.biomes.has(&"graveyard"):
			continue
		var body: Actor = _world.enemy(foe.scene, foe, Vector2.ZERO)
		var look := body.get_node_or_null(^"CreatureLook") as CreatureLook
		for again in 2:
			for sprite: Node in [body.get_node(^"Sprite")] + body.get_node(^"Sprite").find_children("*", "Sprite2D", true, false):
				if (sprite as Sprite2D).texture == null or (sprite as Sprite2D).material != null or not TexturePage.is_shared((sprite as Sprite2D).texture):
					continue
				looked_at += 1
				check_equal(TexturePage.place_of((sprite as Sprite2D).texture), &"graveyard", "%s's %s" % [foe.id, sprite.name])
			if look != null:
				look.sync()
	check(looked_at > 2, "sprites looked at (%d)" % looked_at)


## What a boss's attacks dig is on the pages of the places it fights in, and on no other's (the Spade's grave).
func test_what_is_dug_is_on_the_page_of_the_place_it_is_dug_in() -> void:
	var registry: Node = root.get_node(^"/root/Registry")
	var grave := registry.call(&"get_resource", &"props", &"dug_grave") as PropBase
	var spade := registry.call(&"get_resource", &"bosses", &"spade") as EnemyBase
	var content: PlaceContent = PlaceContent.of(registry)
	for place: StringName in content.places():
		check_equal(content.of_place[place].has(grave), spade.biomes.has(place), "the grave in %s" % place)


## The packing wastes little, whatever order the art comes in (graveyard GY5: short pictures on tall
## shelves took half a page), and lays no picture over another.
func test_the_pages_are_packed_tightly_and_nothing_overlaps() -> void:
	for page: Texture2D in TexturePage.shared_pages:
		var place: StringName = TexturePage.place_of_page(page)
		var regions: Array[Rect2] = []
		for made: AtlasTexture in TexturePage._source.keys():
			if made.atlas == page:
				regions.append(made.region)
		var filled: float = 0.0
		var overlaps: int = 0
		for i in regions.size():
			filled += regions[i].get_area()
			for j in range(i + 1, regions.size()):
				if regions[i].intersects(regions[j]):
					overlaps += 1
		check_equal(overlaps, 0, "%s: no two pictures overlap" % place)
		var share: float = filled / page.get_size().x / page.get_size().y
		# (A page with little on it yet is as tall as its tallest picture, with room left beside that.)
		check(share > 0.8 or page.get_height() < TexturePage.SHARED_SIDE / 4, "%s: the art fills the page it takes: %.2f of it" % [place, share])


## A foe met in two places is drawn from the page of the one it stands in, its tinted eyes too; art asked
## for in a place that has none of it comes from one that does.
func test_a_foe_draws_from_the_page_of_the_place_it_stands_in() -> void:
	for place: StringName in HuskData.biomes:
		var layout: Node = own(Node.new())
		layout.set_meta(RoomBase.BIOME_META, place)
		LaidPlaces.lay(0, null, layout)
		var husk: Actor = _world.enemy(HuskData.scene, HuskData, Vector2.ZERO)
		check_equal(TexturePage.place_of(AiFixture.art_of(husk)), place, "its body on the %s's page" % place)
		for layer: Texture2D in (husk.get_node(^"Face") as Face).layer_textures():
			check_equal(TexturePage.place_of(layer), place, "its face on the %s's page" % place)
	check(HuskData.biomes.size() > 1, "met in two places")
	var other: Texture2D = null
	for texture: Texture2D in TexturePage.textures_of(&"graveyard"):
		if TexturePage.shared_places().all(func(place: StringName) -> bool: return place == &"graveyard" or not TexturePage.textures_of(place).has(texture)):
			other = texture
	check(other != null and TexturePage.place_of(TexturePage.shared_of(other, &"hub")) == &"graveyard", "a grave's art asked for in the hub comes from the graveyard's page")


## A foe drawn in loose parts (docs/milestones/enemy-looks.md): each of its parts and its face from the
## page of the place it stands in, so it is one draw call and batches with the bodies by it.
func test_a_foe_in_parts_draws_whole_from_its_place_s_page() -> void:
	var seen: int = 0
	for foe: EnemyBase in root.get_node(^"/root/Registry").call(&"get_all", &"enemies"):
		for place: StringName in foe.biomes:
			var room := RoomBase.new()
			room.biome = place
			LaidPlaces.lay(0, room, own(Node.new()))
			var body: Actor = _world.enemy(foe.scene, foe, Vector2.ZERO)
			var look := body.get_node_or_null(^"CreatureLook") as CreatureLook
			if look == null or look.manner == null or look.parts().is_empty():
				continue
			seen += 1
			for part: BodyPart in look.parts():
				if part.texture.get_width() > TexturePage.SHARED_WIDEST or part.texture.get_height() > TexturePage.SHARED_MOST:
					# Too big to share: the Pallbearer's slab, turned to every side.
					check(part is TurnedPart, "%s: its %s is too big for a page" % [foe.id, part.name])
					continue
				check_equal(TexturePage.place_of(part.texture), place, "%s in the %s: its %s" % [foe.id, place, part.name])
			for layer: Texture2D in (body.get_node(^"Face") as Face).layer_textures():
				check_equal(TexturePage.place_of(layer), place, "%s in the %s: its face" % [foe.id, place])
	check(seen >= 15, "foes in parts, in each of their places (%d)" % seen)


## A boss is big and stands alone: its body's sprites are on no place's page, whatever place it stands in (they are on
## one of its own: tests/gameplay/ai/test_enemy_page.gd). Only the shared face comes from the place's.
func test_a_boss_s_own_art_stays_off_the_places_pages() -> void:
	var bosses: int = 0
	for boss: EnemyBase in _content_bosses():
		bosses += 1
		var body: Actor = _world.enemy(boss.scene, boss, Vector2.ZERO)
		var sprite := body.get_node(^"Sprite") as Sprite2D
		var layers: Array[Node] = sprite.find_children("*", "Sprite2D", true, false)
		layers.append(sprite)
		for layer: Node in layers:
			var texture: Texture2D = (layer as Sprite2D).texture
			check(texture == null or not TexturePage.is_shared(texture), "%s: its %s is on no place's page" % [boss.id, layer.name])
	check(bosses > 0, "there is a boss")


func _content_bosses() -> Array[EnemyBase]:
	var found: Array[EnemyBase] = []
	for item: Resource in root.get_node(^"/root/Registry").call(&"get_all", &"bosses"):
		if item is EnemyBase:
			found.append(item as EnemyBase)
	return found


## A borrowed room stands in the borrower's place, a bridge in that of the room it leaves, the hub's one
## room in the hub; the start room laid again (its piece was let go as the party went far) changes none.
## Ground lays them as it hears `room_built` and `piece_laid`, and a new world forgets the last one's.
func test_a_laid_piece_knows_its_place() -> void:
	var borrowed: Node = own(Node.new())
	borrowed.set_meta(RoomBase.BIOME_META, &"graveyard")
	var bridge: Node = own(Node.new())
	bridge.set_meta(PieceShape.BRIDGE_ENDS_META, PackedInt32Array([1, 0, 0, 2]))
	var crypt := RoomBase.new()
	crypt.biome = &"crypt"
	LaidPlaces.lay(0, crypt, own(Node.new()))
	LaidPlaces.lay(1, crypt, borrowed)
	LaidPlaces.lay(2, crypt, bridge)
	check_equal(LaidPlaces.of_piece(0), &"crypt", "its template's")
	check_equal(LaidPlaces.of_piece(1), &"graveyard", "a borrowed room: the borrower's")
	check_equal(LaidPlaces.of_piece(2), &"graveyard", "a bridge: its first end's")
	check_equal(LaidPlaces.of_piece(RoomGrid.NO_PLACE), &"crypt", "in no piece: the first room's")
	var ground := own(GroundLayoutScript.new()) as GroundLayoutScript
	ground._on_piece_laid(&"", 0, own(Node.new()))
	check_equal(LaidPlaces.of_piece(1), &"graveyard", "the start room laid again: the others stand where they stood")
	ground.registry = root.get_node(^"/root/Registry")
	ground._on_room_built(&"hub", 0, own(Node.new()))
	check_equal(LaidPlaces.of_piece(1), &"hub", "a new world forgets the last one's")


func test_foes_of_two_kinds_draw_from_one_page() -> void:
	var imp: Actor = _world.imp()
	var husk: Actor = _world.enemy(HuskData.scene, HuskData, Vector2(64.0, 0.0))
	var page: Texture2D = _page_of(AiFixture.art_of(imp))
	check(page != null and TexturePage.shared_pages.has(page), "the imp's body is on the shared page")
	for part in (husk.get_node(^"CreatureLook") as CreatureLook).parts():
		check(_page_of(part.texture) == page, "the husk's %s on the same page" % part.name)
	for body: Actor in [imp, husk]:
		for layer: Texture2D in (body.get_node(^"Face") as Face).layer_textures():
			check(_page_of(layer) == page, "%s's face on the same page" % body.name)


func test_a_prop_s_layer_and_a_laid_decal_draw_from_it_too() -> void:
	var layer: PropLayer = Pillar.looks[0].layers[0]
	var sprite := Sprite2D.new()
	own(sprite)
	layer.dress(sprite)
	check(TexturePage.shared_pages.has(_page_of(sprite.texture)), "a pillar's layer drawn from the shared page")
	check(TexturePage.source_of(sprite.texture) == layer.texture, "a copy of its own art")
	var layout: Node = own(Arena01.instantiate())
	var floor_textures: Array[Texture2D] = []
	var floor_node: Node = layout.get_node_or_null(^"Floor")
	if floor_node != null:
		for node: Node in floor_node.find_children("*", "Sprite2D", true, false):
			floor_textures.append((node as Sprite2D).texture)
	var changed: int = GroundLayoutScript.share_decals(layout)
	check(changed > 0, "the room's decals put on the page (%d)" % changed)
	if floor_node != null:
		var nodes: Array[Node] = floor_node.find_children("*", "Sprite2D", true, false)
		for i in nodes.size():
			check((nodes[i] as Sprite2D).texture == floor_textures[i], "the floor's art is left as it is")


func test_with_no_pages_everything_draws_the_same() -> void:
	TexturePage.forget_shared()
	LaidPlaces.forget()
	var layer: PropLayer = Pillar.looks[0].layers[0]
	check(TexturePage.shared_of(layer.texture) == layer.texture, "a texture on no page is itself")
	var sprite := Sprite2D.new()
	own(sprite)
	layer.dress(sprite)
	check(sprite.texture == layer.texture, "dressed with its own art")
	var imp: Actor = _world.imp()
	var body: Texture2D = AiFixture.art_of(imp)
	check(body != null and not TexturePage.is_shared(body), "a body in parts is on a page of its own, or on none")


## A foe's eyes are drawn from a copy of the eye sheet tinted by its glow, with a white modulate (a
## change of modulate between two items is a new draw call): each byte the sheet's times the glow,
## rounded, as the GPU writes a modulated texel.
func test_a_foe_s_eyes_are_its_tinted_copy_with_a_white_modulate() -> void:
	var imp: Actor = _world.imp()
	var face := imp.get_node(^"Face") as Face
	var eyes := face.layer_textures()[0]
	check(face.glow != Color.WHITE, "the imp's eyes glow")
	check(TexturePage.tinted_of(Face.EYES_SHEET, face.glow) == eyes, "drawn from the tinted copy")
	var sprite: Sprite2D = null
	for child: Node in face.get_children():
		if child is Sprite2D and (child as Sprite2D).texture == eyes:
			sprite = child as Sprite2D
	check(sprite != null and sprite.modulate == Color.WHITE, "with a white modulate")
	check(_page_of(eyes) == _page_of(AiFixture.art_of(imp)), "on the body's page")
	var want: PackedByteArray = _rgba(Face.EYES_SHEET)
	for i in want.size():
		want[i] = clampi(roundi(float(want[i]) * [face.glow.r, face.glow.g, face.glow.b, face.glow.a][i % 4]), 0, 255)
	check(TexturePage.pixels_of(eyes).get_data() == want, "the sheet's bytes times the glow")
	face.lift_eyes(10, Color.RED)
	check(sprite.texture != eyes and sprite.modulate == Color.RED, "lifted over the dark: the sheet, modulated")
	face.lower_eyes()
	check(sprite.texture == eyes and sprite.modulate == Color.WHITE, "lowered: the tinted copy again")


## A region tells how the spells light it (`TexturePage.Lit`), and the shader reads it off where the region begins: one
## material for bodies, props and faces is what keeps a crowd in few draw calls (2026-12-27). A room's own foes, met with
## the room, are foes too.
func test_a_region_tells_how_the_spells_light_it() -> void:
	var imp: Actor = _world.imp()
	check_equal(TexturePage.lit_as((imp.get_node(^"Face") as Face).layer_textures()[0]), TexturePage.Lit.OWN_COLOURS, "eyes keep their colours")
	check_equal(TexturePage.lit_as(TexturePage.shared_of(Pillar.looks[0].layers[0].texture)), TexturePage.Lit.THING, "a pillar")
	check_equal(TexturePage.lit_as(Face.EYES_SHEET), -1, "on no page: nothing told")
	var foes: int = 0
	for place: StringName in TexturePage.shared_places():
		check_equal(TexturePage.lit_as(TexturePage.shared_of(Face.BROWS_SHEET, place)), TexturePage.Lit.OWN_COLOURS, "%s: brows too" % place)
		for source: Texture2D in TexturePage._shared_regions[place]:
			var region := TexturePage._shared_regions[place][source] as AtlasTexture
			var lit: int = TexturePage.lit_as(region)
			if source.resource_path.begins_with("res://content/enemies/"):
				foes += 1
				check_equal(lit, TexturePage.Lit.CREATURE, "%s: %s" % [place, source.resource_path])
			check_equal(roundi(fposmod(region.region.position.x, 1.0) / TexturePage.MARK), lit, "read off the region")
	check(foes > 100, "the foes' art (%d)" % foes)

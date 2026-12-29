extends "res://tests/support/suite.gd"
## An enemy's body and its face on one page a kind (gameplay/ai/creature_look.gd, `_put_on_page`;
## the owner's choice of 2026-11-21, after #900: "an enemy is 1 draw call instead of 2"): set up, a
## body of one sprite wearing the shared face draws its body, its eyes and its brows from one page,
## each a copy of its own art (so the same pixels on screen), every enemy of its kind from the same
## page; set up again it stays on that page; its poses' strips go on the page too. A boss (phases, a layered body)
## has its parts on a page of its kind's. The game's enemies are drawn in loose parts, from the
## page of the place they stand in: tests/core/test_shared_pages.gd guards that for every one of them.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const SharedPageTask := preload("res://core/loading/shared_page_task.gd")
const ImpData: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const BODY_ART: Texture2D = preload("res://content/enemies/shooting_dummy/idle@2x.svg")
const MaterializeScript := preload("res://gameplay/feel/spawn_motions/materialize.gd")

var _world: AiFixture


func before_each() -> void:
	# A kind's own page, as drawn with no shared pages (tests/core/test_shared_pages.gd has those; a
	# test before this one may have built them, Flow's loading).
	TexturePage.forget_shared()
	SharedPageTask.built = false
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()


## The body sprite's and the face's two layers' textures of `body`.
func _drawn(body: Actor) -> Array[Texture2D]:
	var face := body.get_node(^"Face") as Face
	var layers: Array[Texture2D] = [(body.get_node(^"Sprite") as Sprite2D).texture]
	layers.append_array(face.layer_textures())
	return layers


func _pixels(texture: Texture2D) -> PackedByteArray:
	var image: Image = texture.get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image.get_data()


func test_an_imp_s_body_and_face_are_one_page_of_their_own_pixels() -> void:
	var scene: PackedScene = AiFixture.one_sprite(BODY_ART)
	var imp: Actor = _world.enemy(scene, ImpData, Vector2.ZERO)
	var other: Actor = _world.enemy(scene, ImpData, Vector2(64.0, 0.0))
	var drawn: Array[Texture2D] = _drawn(imp)
	check_equal(drawn.size(), 3, "a body and two face layers")
	var page: Texture2D = (drawn[0] as AtlasTexture).atlas if drawn[0] is AtlasTexture else null
	check(page != null, "the body is a region of a page")
	var sources: Array[Texture2D] = [BODY_ART, Face.EYES_SHEET, Face.BROWS_SHEET]
	for i in drawn.size():
		var region := drawn[i] as AtlasTexture
		check(region != null and region.atlas == page, "layer %d on the body's page" % i)
		if region == null:
			continue
		check(TexturePage.source_of(region) == sources[i], "layer %d: a copy of its own art" % i)
		check_equal(region.get_size(), sources[i].get_size(), "layer %d: its own size" % i)
		check(TexturePage.pixels_of(region).get_data() == _pixels(sources[i]), "layer %d: its own pixels" % i)
	check(_drawn(other) == drawn, "another imp: the same page and regions")
	var look := imp.get_node(^"CreatureLook") as CreatureLook
	look.setup(imp)
	check(_drawn(imp) == drawn, "set up again: still the same regions")


## Every boss: its parts with no material of the scene's are regions of one page, each its own art's pixels, so those
## drawn one after another are one draw call (the Spade's seven were a call each, 2026-12-28). Set up again they stay.
func test_a_boss_s_parts_are_on_one_page_of_their_own_pixels() -> void:
	var paged: int = 0
	for boss: EnemyBase in root.get_node(^"/root/Registry").call(&"get_all", &"bosses"):
		var body: Actor = _world.enemy(boss.scene, boss, Vector2.ZERO)
		var look := body.get_node_or_null(^"CreatureLook") as CreatureLook
		if look == null or look.sprite == null:
			continue
		for again in 2:
			var pages: Dictionary[Texture2D, bool] = {}
			var own: Dictionary[Texture2D, bool] = {}
			var wide: int = 0
			for layer in look._pageable_layers(true):
				if layer.texture == null:
					continue
				var region := layer.texture as AtlasTexture
				if region == null or TexturePage.source_of(region) == region:
					own[layer.texture] = true
					continue
				paged += 1
				pages[region.atlas] = true
				wide = maxi(wide, region.atlas.get_width())
				var source: Texture2D = TexturePage.source_of(region)
				check_equal(region.get_size(), source.get_size(), "%s's %s: its own size" % [boss.id, layer.name])
				check_equal(ArtDetail.of(region), ArtDetail.of(source), "%s's %s: its own detail" % [boss.id, layer.name])
				check(TexturePage.pixels_of(region).get_data() == _pixels(source), "%s's %s: its own pixels" % [boss.id, layer.name])
			check(pages.size() <= 1, "%s: one page (%d)" % [boss.id, pages.size()])
			var left: int = TexturePage.SHARED_SIDE
			for texture: Texture2D in own:
				left = mini(left, texture.get_width())
			check(own.is_empty() or (own.size() == 1 and pages.is_empty()) or wide + TexturePage.GAP + left > TexturePage.SHARED_SIDE - TexturePage.GAP, "%s: every part there is room for is on it (%d files, %d px wide)" % [boss.id, own.size(), wide])
			check(wide <= TexturePage.SHARED_SIDE, "%s: no wider than WebGL 2 promises (%d)" % [boss.id, wide])
			look.sync()
	check(paged > 60, "parts looked at (%d)" % paged)


## A shader is never handed a region, which it would read as the whole page: the Castaway's canopy leaves out what its
## pole hides by the pole's own picture.
func test_no_shader_of_a_boss_is_handed_a_page_s_region() -> void:
	var handed: int = 0
	for boss: EnemyBase in root.get_node(^"/root/Registry").call(&"get_all", &"bosses"):
		var body: Actor = _world.enemy(boss.scene, boss, Vector2.ZERO)
		var look := body.get_node_or_null(^"CreatureLook") as CreatureLook
		if look == null:
			continue
		look.step(1.0 / 60.0)
		for item: Node in body.find_children("*", "CanvasItem", true, false):
			var paint := (item as CanvasItem).material as ShaderMaterial
			if paint == null or paint.shader == null:
				continue
			for uniform: Dictionary in paint.shader.get_shader_uniform_list():
				var value: Variant = paint.get_shader_parameter(uniform.name)
				if value is Texture2D:
					handed += 1
					check(not value is AtlasTexture, "%s's %s: %s" % [boss.id, item.name, uniform.name])
	check(handed > 0, "pictures handed (%d)" % handed)


func test_its_poses_go_on_the_page_too() -> void:
	var body: Actor = AiFixture.one_sprite(BODY_ART).instantiate() as Actor
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var strip := ImageTexture.create_from_image(Image.create(64, 32, false, Image.FORMAT_RGBA8))
	look.windup_texture = strip
	body.data = ImpData
	_world.wire(body)
	own(body)
	root.add_child(body)
	body.ticking = false
	var page: Texture2D = ((body.get_node(^"Sprite") as Sprite2D).texture as AtlasTexture).atlas
	check(look.windup_texture is AtlasTexture and (look.windup_texture as AtlasTexture).atlas == page, "the windup strip on the body's page")
	check_equal(look.windup_texture.get_size(), Vector2(64, 32), "its own size, so its frames are as many")
	check(look.hurt_texture == null, "no hurt pose: none")


## Regression (the review of 2026-11-21): the materialize look's lit rows draw from the texture's
## RID, which for a region is its page's, so a region's cut is moved to where it lies on the page.
func test_a_lit_row_of_a_paged_body_is_cut_from_its_place_on_the_page() -> void:
	var strip := ImageTexture.create_from_image(Image.create(64, 32, false, Image.FORMAT_RGBA8))
	var body := ImageTexture.create_from_image(Image.create(32, 32, false, Image.FORMAT_RGBA8))
	var paged: Array[Texture2D] = TexturePage.regions_of([body, strip] as Array[Texture2D])
	var region := paged[1] as AtlasTexture
	var cut := Rect2(32.0, 10.0, 32.0, 1.0)
	check_equal(MaterializeScript.on_page(region, cut), Rect2(region.region.position + cut.position, cut.size), "the strip's frame cut where the strip lies on the page")
	check_equal(MaterializeScript.on_page(body, cut), cut, "a texture of its own: as it is")
